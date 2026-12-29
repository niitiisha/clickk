begin;
create table public.click_profile_details(user_id uuid primary key references auth.users(id) on delete cascade, mobile text, date_of_birth date, gender text, avatar text);
alter table public.click_profile_details enable row level security;
revoke all on public.click_profile_details from public,anon,authenticated;
grant select,insert,update on public.click_profile_details to authenticated;
create policy own_details on public.click_profile_details for all to authenticated using (user_id=(select auth.uid())) with check (user_id=(select auth.uid()));
create view click_admin.all_profiles as select p.click_name,p.google_name,p.username,p.account_email,p.google_email,d.mobile,d.date_of_birth,d.gender,d.avatar,p.created_at,p.last_sign_in_at,p.user_id from click_admin.profiles p left join public.click_profile_details d using(user_id);
revoke all on click_admin.all_profiles from public,anon,authenticated;
commit;
