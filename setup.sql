-- Roizon_shop extended schema. Replace ramir_cola_ne_nyzna@roizon-shop.com with seller's lower-case email before running.
create extension if not exists pgcrypto;
create table if not exists public.products (
 id uuid primary key default gen_random_uuid(), name text not null, description text default '',
 price numeric(12,2) not null check(price >= 0), stock integer not null default 0 check(stock >= 0),
 image_url text, image_urls text[] not null default '{}', category text default '', brand text default '',
 sizes text[] not null default '{}', colors text[] not null default '{}', featured boolean not null default false,
 active boolean not null default true, created_at timestamptz not null default now()
);
alter table public.products add column if not exists image_urls text[] not null default '{}';
alter table public.products add column if not exists category text default '';
alter table public.products add column if not exists brand text default '';
alter table public.products add column if not exists sizes text[] not null default '{}';
alter table public.products add column if not exists colors text[] not null default '{}';
alter table public.products add column if not exists featured boolean not null default false;
alter table public.products add column if not exists active boolean not null default true;
alter table public.products enable row level security;
drop policy if exists "Public can view products" on public.products;
create policy "Catalog and seller can view products" on public.products for select using (active=true or (auth.jwt()->>'email')='ramir_cola_ne_nyzna@roizon-shop.com');
drop policy if exists "Seller inserts products" on public.products;
create policy "Seller inserts products" on public.products for insert to authenticated with check ((auth.jwt()->>'email')='ramir_cola_ne_nyzna@roizon-shop.com');
drop policy if exists "Seller updates products" on public.products;
create policy "Seller updates products" on public.products for update to authenticated using ((auth.jwt()->>'email')='ramir_cola_ne_nyzna@roizon-shop.com') with check ((auth.jwt()->>'email')='ramir_cola_ne_nyzna@roizon-shop.com');
drop policy if exists "Seller deletes products" on public.products;
create policy "Seller deletes products" on public.products for delete to authenticated using ((auth.jwt()->>'email')='ramir_cola_ne_nyzna@roizon-shop.com');
revoke all on public.products from anon, authenticated;
grant select on public.products to anon, authenticated; grant insert,update,delete on public.products to authenticated;
drop policy if exists "Seller-only product writes guard" on public.products;
create policy "Seller-only product writes guard" on public.products as restrictive for all using (active=true or (auth.jwt()->>'email')='ramir_cola_ne_nyzna@roizon-shop.com') with check ((auth.jwt()->>'email')='ramir_cola_ne_nyzna@roizon-shop.com');

create table if not exists public.orders (
 id uuid primary key default gen_random_uuid(), order_number text unique not null, customer_name text not null,
 phone text not null, note text default '', delivery_method text not null default 'pickup', address text default '', items jsonb not null, subtotal numeric(12,2) not null,
 discount numeric(12,2) not null default 0, total numeric(12,2) not null, promo_code text,
 status text not null default 'new' check(status in ('new','confirmed','completed','cancelled')), restocked_at timestamptz, created_at timestamptz not null default now()
);
alter table public.orders add column if not exists delivery_method text not null default 'pickup';
alter table public.orders add column if not exists address text default '';
alter table public.orders add column if not exists restocked_at timestamptz;
alter table public.orders enable row level security;
drop policy if exists "Seller reads orders" on public.orders;
create policy "Seller reads orders" on public.orders for select to authenticated using ((auth.jwt()->>'email')='ramir_cola_ne_nyzna@roizon-shop.com');
drop policy if exists "Seller updates orders" on public.orders;
create policy "Seller updates orders" on public.orders for update to authenticated using ((auth.jwt()->>'email')='ramir_cola_ne_nyzna@roizon-shop.com') with check ((auth.jwt()->>'email')='ramir_cola_ne_nyzna@roizon-shop.com');
revoke all on public.orders from anon,authenticated;
grant select on public.orders to authenticated;
grant update(status) on public.orders to authenticated;
drop policy if exists "Orders seller-only restrictive guard" on public.orders;
create policy "Orders seller-only restrictive guard" on public.orders as restrictive for all using ((auth.jwt()->>'email')='ramir_cola_ne_nyzna@roizon-shop.com') with check ((auth.jwt()->>'email')='ramir_cola_ne_nyzna@roizon-shop.com');

create table if not exists public.promocodes (
 id uuid primary key default gen_random_uuid(), code text unique not null, percent integer not null check(percent between 1 and 90),
 usage_limit integer, used_count integer not null default 0, active boolean not null default true, created_at timestamptz not null default now()
);
alter table public.promocodes enable row level security;
drop policy if exists "Public reads active promos" on public.promocodes;
drop policy if exists "Seller reads promos" on public.promocodes;
create policy "Seller reads promos" on public.promocodes for select to authenticated using ((auth.jwt()->>'email')='ramir_cola_ne_nyzna@roizon-shop.com');
drop policy if exists "Seller manages promos" on public.promocodes;
create policy "Seller manages promos" on public.promocodes for all to authenticated using ((auth.jwt()->>'email')='ramir_cola_ne_nyzna@roizon-shop.com') with check ((auth.jwt()->>'email')='ramir_cola_ne_nyzna@roizon-shop.com');
revoke all on public.promocodes from anon;
grant select,insert,update,delete on public.promocodes to authenticated;
drop policy if exists "Promo seller-only restrictive guard" on public.promocodes;
create policy "Promo seller-only restrictive guard" on public.promocodes as restrictive for all using ((auth.jwt()->>'email')='ramir_cola_ne_nyzna@roizon-shop.com') with check ((auth.jwt()->>'email')='ramir_cola_ne_nyzna@roizon-shop.com');
-- Public promo verification returns only a discount percentage; it never exposes the promo inventory.
create or replace function public.roizon_validate_promo(p_code text) returns jsonb
language plpgsql security definer set search_path=public as $$
declare p public.promocodes%rowtype;
begin
 if p_code is null or length(trim(p_code)) not between 1 and 40 then return null; end if;
 select * into p from public.promocodes where code=upper(trim(p_code)) and active=true;
 if not found or (p.usage_limit is not null and p.used_count>=p.usage_limit) then return null; end if;
 return jsonb_build_object('percent',p.percent);
end; $$;
revoke all on function public.roizon_validate_promo(text) from public;
grant execute on function public.roizon_validate_promo(text) to anon,authenticated;

create table if not exists public.reviews (
 id uuid primary key default gen_random_uuid(), product_id uuid not null references public.products(id) on delete cascade,
 customer_name text not null, rating integer not null check(rating between 1 and 5), body text not null,
 approved boolean not null default false, created_at timestamptz not null default now()
);
alter table public.reviews enable row level security;
drop policy if exists "Public reads approved reviews" on public.reviews;
create policy "Public reads approved reviews" on public.reviews for select using (approved=true or (auth.jwt()->>'email')='ramir_cola_ne_nyzna@roizon-shop.com');
drop policy if exists "Visitors submit reviews" on public.reviews;
drop policy if exists "Review pending insert guard" on public.reviews;
drop policy if exists "Seller moderates reviews" on public.reviews;
create policy "Seller moderates reviews" on public.reviews for update to authenticated using ((auth.jwt()->>'email')='ramir_cola_ne_nyzna@roizon-shop.com') with check ((auth.jwt()->>'email')='ramir_cola_ne_nyzna@roizon-shop.com');
drop policy if exists "Seller deletes reviews" on public.reviews;
create policy "Seller deletes reviews" on public.reviews for delete to authenticated using ((auth.jwt()->>'email')='ramir_cola_ne_nyzna@roizon-shop.com');
revoke all on public.reviews from anon,authenticated;
grant select on public.reviews to anon,authenticated; grant update,delete on public.reviews to authenticated;
revoke insert on public.reviews from anon, authenticated;
drop policy if exists "Review public read guard" on public.reviews;
create policy "Review public read guard" on public.reviews as restrictive for select using (approved=true or (auth.jwt()->>'email')='ramir_cola_ne_nyzna@roizon-shop.com');
drop policy if exists "Review seller update guard" on public.reviews;
create policy "Review seller update guard" on public.reviews as restrictive for update using ((auth.jwt()->>'email')='ramir_cola_ne_nyzna@roizon-shop.com') with check ((auth.jwt()->>'email')='ramir_cola_ne_nyzna@roizon-shop.com');
drop policy if exists "Review seller delete guard" on public.reviews;
create policy "Review seller delete guard" on public.reviews as restrictive for delete using ((auth.jwt()->>'email')='ramir_cola_ne_nyzna@roizon-shop.com');
drop policy if exists "Review pending insert guard" on public.reviews;

-- Transactional checkout: checks stock, applies an active promo, reserves stock and inserts order atomically.
drop function if exists public.roizon_place_order(jsonb,text,text,text,text);
create or replace function public.roizon_place_order(p_items jsonb,p_customer_name text,p_phone text,p_note text default '',p_promo text default null,p_delivery_method text default 'pickup',p_address text default '')
returns jsonb language plpgsql security definer set search_path=public as $$
declare item jsonb; prod public.products%rowtype; qty integer; subtotal numeric(12,2):=0; discount numeric(12,2):=0; total numeric(12,2); promo public.promocodes%rowtype; has_promo boolean:=false; snapshot jsonb:='[]'::jsonb; order_id uuid; order_no text;
begin
 if p_items is null or jsonb_typeof(p_items)<>'array' or jsonb_array_length(p_items)=0 then raise exception 'Корзина пуста'; end if;
 if jsonb_array_length(p_items)>50 then raise exception 'Слишком много позиций'; end if;
 if exists(select 1 from jsonb_array_elements(p_items) as t(value) group by value->>'product_id' having count(*)>1) then raise exception 'Повторяющиеся позиции корзины'; end if;
 if length(coalesce(p_note,''))>1000 then raise exception 'Комментарий слишком длинный'; end if;
 if p_promo is not null and length(p_promo)>40 then raise exception 'Некорректный промокод'; end if;
 if length(trim(p_customer_name)) not between 1 and 100 or length(trim(p_phone)) not between 5 and 30 then raise exception 'Проверьте имя и телефон'; end if;
 if p_delivery_method not in ('pickup','delivery') then raise exception 'Неверный способ получения'; end if;
 if p_delivery_method='delivery' and length(trim(coalesce(p_address,'')))<5 then raise exception 'Укажите адрес доставки'; end if;
 for item in select value from jsonb_array_elements(p_items) loop
  qty:=(item->>'quantity')::integer; if qty<1 or qty>99 then raise exception 'Некорректное количество'; end if;
  select * into prod from public.products where id=(item->>'product_id')::uuid and active=true for update;
  if not found then raise exception 'Товар больше недоступен'; end if;
  if prod.stock<qty then raise exception 'Недостаточно остатка для товара: %',prod.name; end if;
  subtotal:=subtotal+prod.price*qty;
  snapshot:=snapshot||jsonb_build_array(jsonb_build_object('product_id',prod.id,'name',prod.name,'price',prod.price,'quantity',qty));
 end loop;
 if p_promo is not null and trim(p_promo)<>'' then
  select * into promo from public.promocodes where code=upper(trim(p_promo)) and active=true for update;
  if not found or (promo.usage_limit is not null and promo.used_count>=promo.usage_limit) then raise exception 'Промокод недействителен или лимит исчерпан'; end if;
  has_promo:=true; discount:=round(subtotal*promo.percent/100,2);
 end if;
 total:=greatest(0,subtotal-discount);
 for item in select value from jsonb_array_elements(p_items) loop
  update public.products set stock=stock-(item->>'quantity')::integer where id=(item->>'product_id')::uuid;
 end loop;
 if has_promo then update public.promocodes set used_count=used_count+1 where id=promo.id; end if;
 order_no:='RZ-'||upper(substr(replace(gen_random_uuid()::text,'-',''),1,8));
 insert into public.orders(order_number,customer_name,phone,note,delivery_method,address,items,subtotal,discount,total,promo_code)
 values(order_no,trim(p_customer_name),trim(p_phone),coalesce(trim(p_note),''),p_delivery_method,coalesce(trim(p_address),''),snapshot,subtotal,discount,total,case when has_promo then promo.code else null end) returning id into order_id;
 return jsonb_build_object('id',order_id,'order_number',order_no,'subtotal',subtotal,'discount',discount,'total',total);
end; $$;
revoke all on function public.roizon_place_order(jsonb,text,text,text,text,text,text) from public;
grant execute on function public.roizon_place_order(jsonb,text,text,text,text,text,text) to anon,authenticated;

-- Public image bucket; uploads are restricted to authenticated seller and seller's UID folder.
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types) values('product-images','product-images',true,5242880,array['image/jpeg','image/png','image/webp']) on conflict(id) do update set public=true,file_size_limit=5242880,allowed_mime_types=array['image/jpeg','image/png','image/webp'];
drop policy if exists "Public reads product images" on storage.objects;
create policy "Public reads product images" on storage.objects for select using(bucket_id='product-images');
drop policy if exists "Seller uploads product images" on storage.objects;
create policy "Seller uploads product images" on storage.objects for insert to authenticated with check(bucket_id='product-images' and (auth.jwt()->>'email')='ramir_cola_ne_nyzna@roizon-shop.com' and (storage.foldername(name))[1]=auth.uid()::text and metadata->>'mimetype' in ('image/jpeg','image/png','image/webp'));
drop policy if exists "Seller updates product images" on storage.objects;
create policy "Seller updates product images" on storage.objects for update to authenticated using(bucket_id='product-images' and (auth.jwt()->>'email')='ramir_cola_ne_nyzna@roizon-shop.com' and (storage.foldername(name))[1]=auth.uid()::text and metadata->>'mimetype' in ('image/jpeg','image/png','image/webp')) with check(bucket_id='product-images' and (auth.jwt()->>'email')='ramir_cola_ne_nyzna@roizon-shop.com' and (storage.foldername(name))[1]=auth.uid()::text and metadata->>'mimetype' in ('image/jpeg','image/png','image/webp'));
drop policy if exists "Seller deletes product images" on storage.objects;
create policy "Seller deletes product images" on storage.objects for delete to authenticated using(bucket_id='product-images' and (auth.jwt()->>'email')='ramir_cola_ne_nyzna@roizon-shop.com' and (storage.foldername(name))[1]=auth.uid()::text and metadata->>'mimetype' in ('image/jpeg','image/png','image/webp'));

-- Restock items if seller marks an order cancelled (only once per transition).
create or replace function public.roizon_restock_cancelled_order() returns trigger language plpgsql security definer set search_path=public as $$
declare line jsonb;
begin
 if old.status is distinct from 'cancelled' and new.status='cancelled' and new.restocked_at is null then
  for line in select value from jsonb_array_elements(new.items) loop
   update public.products set stock=stock+(line->>'quantity')::integer where id=(line->>'product_id')::uuid;
  end loop;
  update public.orders set restocked_at=now() where id=new.id;
  new.restocked_at:=now();
 end if;
 return new;
end; $$;
create or replace function public.roizon_prevent_reopen_cancelled() returns trigger language plpgsql as $$ begin if old.status='cancelled' and new.status<>'cancelled' then raise exception 'Отменённый заказ нельзя повторно открыть'; end if; return new; end; $$;
drop trigger if exists roizon_order_status_guard on public.orders;
create trigger roizon_order_status_guard before update of status on public.orders for each row execute function public.roizon_prevent_reopen_cancelled();
drop trigger if exists roizon_order_restock on public.orders;
create trigger roizon_order_restock after update of status on public.orders for each row execute function public.roizon_restock_cancelled_order();
revoke all on function public.roizon_restock_cancelled_order() from public;
revoke all on function public.roizon_prevent_reopen_cancelled() from public;

-- User-generated review submission is disabled; INSERT privileges and policies are revoked.
