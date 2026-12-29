begin;
create or replace function public.click_username_available(candidate text) returns boolean language sql stable security definer set search_path='' as $$
select auth.uid() is not null and lower(trim(candidate)) ~ '^[a-z0-9_]{3,20}$' and not exists (select 1 from click_admin.usernames where lower(username)=lower(trim(candidate)) and user_id<>auth.uid());
$$;
revoke all on function public.click_username_available(text) from public,anon;
grant execute on function public.click_username_available(text) to authenticated;
commit;
