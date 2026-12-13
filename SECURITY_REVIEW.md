# Roizon Shop — security work performed

## Implemented in this build
- Added seller dashboard action **«Выйти со всех устройств»** using Supabase Auth `signOut({scope:'global'})`.
- Added a confirmation prompt and honest status message: Supabase revokes refresh sessions globally; already-issued access JWTs may remain valid until their configured expiry.
- Normal **«Выйти»** now explicitly signs out only the current session (`scope:'local'`).
- Added `security_hardening.sql`: seller authorization resolves the authenticated UID against the exact configured seller email in `auth.users`, then policies use that helper rather than relying only on a JWT email string.
- Added `security_verification.sql` with read-only checks for RLS, grants, policies and RPC execution rights.
- Existing checkout SQL uses a SECURITY DEFINER transactional RPC that validates item ids/quantities, re-reads authoritative prices and stock, locks rows, decrements stock and inserts order atomically. Direct anon order-table insertion is revoked.
- Visitor review insertion remains revoked.

## Important existing architecture / limitations
- The storefront currently directs buyers to MAX/Telegram to arrange purchase; the transactional order RPC exists in SQL but the current frontend does not call it. Therefore the app's present UX is not an online checkout and no claim is made that online checkout was tested end-to-end.
- CSP still contains `unsafe-inline` for scripts/styles to preserve current compatibility. Removing it requires moving inline event/style constructs and validating the deployment; it is not represented as completed.
- Product-image bucket is public for image reads. Writes are seller-authenticated and constrained to the seller UID folder and accepted image MIME metadata. Public bucket means URLs are readable by anyone; do not store private images there.
- The migration and verification SQL are supplied but must be run in the user's Supabase SQL Editor. The assistant cannot execute them against the remote project or verify its live state.
- Global logout revokes refresh tokens/sessions. Previously minted access JWTs can remain usable until expiration; choose a suitably short Auth JWT lifetime in Supabase for tighter revocation windows.
- Backups are a Supabase project/plan/dashboard capability, not safely enabled by browser code or this SQL. Check Project Settings/Database/Backups, confirm plan retention, and export a manual backup before schema changes.

## Recommended manual checks
1. Run `security_hardening.sql` in Supabase SQL Editor.
2. Run `security_verification.sql`; confirm RLS is true on all four tables and inspect grants/policies.
3. Login as seller; create/edit/delete a test product and create/delete a promo.
4. In a separate anonymous browser, confirm active catalog and approved reviews are readable, inactive products and seller orders/promocodes are not readable, and review INSERT is denied.
5. In seller panel click **Выйти со всех устройств**; confirm current panel closes. Test another device/browser: it should require re-authentication after its access token expires/revalidates.
6. Check backups/retention in Supabase dashboard and take a manual export before production changes.
