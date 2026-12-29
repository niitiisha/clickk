begin;
create table public.click_libraries(owner_id uuid primary key references auth.users(id) on delete cascade, revision bigint not null, data jsonb not null);
alter table public.click_libraries enable row level security;
revoke all on public.click_libraries from public,anon,authenticated;
grant select,insert,update on public.click_libraries to authenticated;
create policy click_library_owner on public.click_libraries for all to authenticated using (owner_id=(select auth.uid())) with check (owner_id=(select auth.uid()));
insert into storage.buckets(id,name,public) values ('click-poses','click-poses',false);
create policy click_pose_owner on storage.objects for all to authenticated using (bucket_id='click-poses' and (storage.foldername(name))[1]=(select auth.uid()::text)) with check (bucket_id='click-poses' and (storage.foldername(name))[1]=(select auth.uid()::text));
commit;
