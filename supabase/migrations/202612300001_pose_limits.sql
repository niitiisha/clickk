begin;
alter table public.click_libraries add constraint click_pose_count check (jsonb_typeof(data->'poses')='array' and jsonb_array_length(data->'poses')<=20 and octet_length(data::text)<=131072);
create function click_admin.pose_allowed(object_name text) returns boolean language plpgsql volatile security definer set search_path='' as $$
declare prefix text := auth.uid()::text || '/';
begin
 if prefix is null or not starts_with(object_name,prefix) or substring(object_name from length(prefix)+1) !~ '^pose_[0-9_]+[.](jpg|jpeg|png|webp|gif|heic)$' then return false; end if;
 perform pg_advisory_xact_lock(hashtextextended(prefix,0));
 return (select count(*)<20 from storage.objects where bucket_id='click-poses' and starts_with(name,prefix) and name<>object_name);
end; $$;
revoke all on function click_admin.pose_allowed(text) from public,anon;
grant execute on function click_admin.pose_allowed(text) to authenticated;
create policy click_limit on storage.objects as restrictive for all to authenticated using (true) with check (bucket_id<>'click-poses' or click_admin.pose_allowed(name));
update storage.buckets set file_size_limit=400000 where id='click-poses';
commit;
