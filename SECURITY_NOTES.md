# Roizon_shop — security hardening notes

## Changes in this build
- Removed hard-coded seller credentials and the browser-only seller bypass. Seller dashboard now requires configured Supabase Auth.
- Seller sign-in accepts email only (no username-to-email alias).
- Promo code lookup uses a narrow SECURITY DEFINER RPC that returns only the discount percent; anonymous users no longer receive SELECT access to the promo table.
- SQL order RPC rejects oversized carts, duplicate product IDs, and excessively long notes/promo codes; price and stock remain server-derived and locked transactionally.
- Product image input is limited to JPEG/PNG/WebP and 5 MiB; uploaded images are decoded, resized and re-encoded as JPEG before storage.
- Added deployment security headers via `vercel.json` and `_headers` (use the one supported by your host).
- Hardened browser storage parsing and allowed image URL schemes.

## Required owner-side steps
1. Fill `config.js` with your Supabase project URL and **anon/public** key only. Never put `service_role` or secret keys in browser files.
2. Create/confirm the seller account in Supabase Auth using the exact email `ramir_cola_ne_nyzna@roizon-shop.com` (or update the seller email predicates in `setup.sql` consistently). Use a unique strong password and enable MFA in the Supabase account/project setup where available.
3. Run the updated `setup.sql` in Supabase SQL Editor. Review existing policies first: permissive policies from older SQL runs can combine with new policies and unintentionally broaden access.
4. Deploy with HTTPS. Ensure the hosting provider actually applies `vercel.json` or `_headers`; these files are not automatically honored by every static host.
5. Supabase Storage bucket `product-images` remains public for product image viewing; write policies restrict uploads/updates/deletes to the seller UID folder. Public images are therefore readable by anyone with their URL.

## Important limits
- This is a static storefront. Rate limiting, bot protection, CAPTCHA, server-side request logging, and secure order/contact workflows require a server-side edge function or gateway and cannot be reliably implemented in browser JavaScript alone.
- Existing anonymous customer flow remains unchanged (as requested).
- CSP permits inline scripts because the current storefront uses inline event handlers. Escaping is applied to dynamic text, but a future refactor to event delegation/non-inline handlers would allow a stricter CSP.
- Run a policy audit in Supabase before production; SQL cannot automatically remove every unknown legacy policy created under arbitrary names.
