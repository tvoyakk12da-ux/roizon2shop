-- Roizon Shop hardening migration (safe to re-run).
-- Seller is resolved from auth.users by exact configured email and the signed-in UID,
-- instead of trusting only the JWT email text in every policy.
create or replace function public.roizon_is_seller()
returns boolean
language sql
stable
security definer
set search_path = pg_catalog, public, auth
as $$
  select exists (
    select 1 from auth.users u
    where u.id = auth.uid()
      and lower(u.email) = 'ramir_cola_ne_nyzna@roizon-shop.com'
  );
$$;
revoke all on function public.roizon_is_seller() from public;
grant execute on function public.roizon_is_seller() to anon, authenticated;

-- Products: public can read active products; only the mapped seller can write.
drop policy if exists "Catalog and seller can view products" on public.products;
create policy "Catalog and seller can view products" on public.products for select
  using (active = true or public.roizon_is_seller());
drop policy if exists "Seller inserts products" on public.products;
create policy "Seller inserts products" on public.products for insert to authenticated
  with check (public.roizon_is_seller());
drop policy if exists "Seller updates products" on public.products;
create policy "Seller updates products" on public.products for update to authenticated
  using (public.roizon_is_seller()) with check (public.roizon_is_seller());
drop policy if exists "Seller deletes products" on public.products;
create policy "Seller deletes products" on public.products for delete to authenticated
  using (public.roizon_is_seller());
drop policy if exists "Seller-only product writes guard" on public.products;
create policy "Seller-only product writes guard" on public.products as restrictive for all
  using (active = true or public.roizon_is_seller())
  with check (public.roizon_is_seller());
revoke all on public.products from anon, authenticated;
grant select on public.products to anon, authenticated;
grant insert, update, delete on public.products to authenticated;

-- Orders: only seller may read/update. Public checkout is only through the validated RPC.
drop policy if exists "Seller reads orders" on public.orders;
create policy "Seller reads orders" on public.orders for select to authenticated
  using (public.roizon_is_seller());
drop policy if exists "Seller updates orders" on public.orders;
create policy "Seller updates orders" on public.orders for update to authenticated
  using (public.roizon_is_seller()) with check (public.roizon_is_seller());
drop policy if exists "Orders seller-only restrictive guard" on public.orders;
create policy "Orders seller-only restrictive guard" on public.orders as restrictive for all
  using (public.roizon_is_seller()) with check (public.roizon_is_seller());
revoke all on public.orders from anon, authenticated;
grant select on public.orders to authenticated;
grant update(status) on public.orders to authenticated;

-- Promocodes: seller-only table access; public gets only the percentage via RPC.
drop policy if exists "Seller reads promos" on public.promocodes;
create policy "Seller reads promos" on public.promocodes for select to authenticated
  using (public.roizon_is_seller());
drop policy if exists "Seller manages promos" on public.promocodes;
create policy "Seller manages promos" on public.promocodes for all to authenticated
  using (public.roizon_is_seller()) with check (public.roizon_is_seller());
drop policy if exists "Promo seller-only restrictive guard" on public.promocodes;
create policy "Promo seller-only restrictive guard" on public.promocodes as restrictive for all
  using (public.roizon_is_seller()) with check (public.roizon_is_seller());
revoke all on public.promocodes from anon, authenticated;
grant select, insert, update, delete on public.promocodes to authenticated;
revoke all on function public.roizon_validate_promo(text) from public;
grant execute on function public.roizon_validate_promo(text) to anon, authenticated;

-- Reviews remain readable when approved; visitor insertion stays revoked.
drop policy if exists "Public reads approved reviews" on public.reviews;
create policy "Public reads approved reviews" on public.reviews for select
  using (approved = true or public.roizon_is_seller());
drop policy if exists "Seller moderates reviews" on public.reviews;
create policy "Seller moderates reviews" on public.reviews for update to authenticated
  using (public.roizon_is_seller()) with check (public.roizon_is_seller());
drop policy if exists "Seller deletes reviews" on public.reviews;
create policy "Seller deletes reviews" on public.reviews for delete to authenticated
  using (public.roizon_is_seller());
drop policy if exists "Review public read guard" on public.reviews;
create policy "Review public read guard" on public.reviews as restrictive for select
  using (approved = true or public.roizon_is_seller());
drop policy if exists "Review seller update guard" on public.reviews;
create policy "Review seller update guard" on public.reviews as restrictive for update
  using (public.roizon_is_seller()) with check (public.roizon_is_seller());
drop policy if exists "Review seller delete guard" on public.reviews;
create policy "Review seller delete guard" on public.reviews as restrictive for delete
  using (public.roizon_is_seller());
revoke all on public.reviews from anon, authenticated;
grant select on public.reviews to anon, authenticated;
grant update, delete on public.reviews to authenticated;
revoke insert on public.reviews from anon, authenticated;

-- Storage policies bind to the same seller identity and UID-owned folder.
drop policy if exists "Seller uploads product images" on storage.objects;
create policy "Seller uploads product images" on storage.objects for insert to authenticated
  with check (bucket_id='product-images' and public.roizon_is_seller()
    and (storage.foldername(name))[1]=auth.uid()::text
    and metadata->>'mimetype' in ('image/jpeg','image/png','image/webp'));
drop policy if exists "Seller updates product images" on storage.objects;
create policy "Seller updates product images" on storage.objects for update to authenticated
  using (bucket_id='product-images' and public.roizon_is_seller()
    and (storage.foldername(name))[1]=auth.uid()::text
    and metadata->>'mimetype' in ('image/jpeg','image/png','image/webp'))
  with check (bucket_id='product-images' and public.roizon_is_seller()
    and (storage.foldername(name))[1]=auth.uid()::text
    and metadata->>'mimetype' in ('image/jpeg','image/png','image/webp'));
drop policy if exists "Seller deletes product images" on storage.objects;
create policy "Seller deletes product images" on storage.objects for delete to authenticated
  using (bucket_id='product-images' and public.roizon_is_seller()
    and (storage.foldername(name))[1]=auth.uid()::text
    and metadata->>'mimetype' in ('image/jpeg','image/png','image/webp'));

-- Ensure public order creation cannot write directly to the table; only the RPC can.
revoke insert, update, delete on public.orders from anon;
revoke insert on public.orders from authenticated;
revoke all on function public.roizon_place_order(jsonb,text,text,text,text,text,text) from public;
grant execute on function public.roizon_place_order(jsonb,text,text,text,text,text,text) to anon, authenticated;

-- Explicitly keep review submissions disabled.
revoke insert on public.reviews from anon, authenticated;
