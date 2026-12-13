-- Read-only verification queries. Run after security_hardening.sql.
select tablename, rowsecurity
from pg_tables where schemaname='public'
  and tablename in ('products','orders','promocodes','reviews') order by tablename;

select table_name, grantee, privilege_type
from information_schema.table_privileges
where table_schema='public' and table_name in ('products','orders','promocodes','reviews')
  and grantee in ('anon','authenticated') order by table_name,grantee,privilege_type;

select schemaname, tablename, policyname, permissive, roles, cmd
from pg_policies where schemaname in ('public','storage')
  and tablename in ('products','orders','promocodes','reviews','objects')
order by schemaname,tablename,policyname;

select routine_name, grantee, privilege_type
from information_schema.routine_privileges
where routine_schema='public'
  and routine_name in ('roizon_place_order','roizon_validate_promo','roizon_is_seller')
order by routine_name,grantee;
