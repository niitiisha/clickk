begin;
create or replace function public.click_username(requested text default null) returns text language plpgsql security definer set search_path='' as $$
declare uid uuid := auth.uid(); handle text;
begin
 if uid is null then raise exception 'Sign in required'; end if;
 if requested is null then
  loop
   select username into handle from click_admin.usernames where user_id=uid;
   if found then return handle; end if;
   insert into click_admin.usernames values(uid,'click_'||left(gen_random_uuid()::text,8)) on conflict do nothing returning username into handle;
   if found then return handle; end if;
  end loop;
 end if;
 handle:=lower(trim(requested));
 if handle !~ '^[a-z0-9_]{3,20}$' then raise exception 'Invalid username'; end if;
 insert into click_admin.usernames values(uid,handle) on conflict(user_id) do update set username=excluded.username;
 return handle;
end; $$;
revoke all on function public.click_username(text) from public,anon;
grant execute on function public.click_username(text) to authenticated;
insert into click_admin.usernames select id,'click_'||left(gen_random_uuid()::text,8) from auth.users on conflict do nothing;
commit;
