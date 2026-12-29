begin;
create schema click_admin;
revoke all on schema click_admin from public, anon, authenticated;
create table click_admin.usernames (
 user_id uuid primary key references auth.users(id) on delete cascade,
 username text not null check (length(trim(username))>0 and username=trim(username))
);
alter table click_admin.usernames enable row level security;
create unique index click_username_unique on click_admin.usernames(lower(username));
create view click_admin.profiles as
select u.id as user_id, u.email as account_email,
 coalesce(g.identity_data->>'full_name',g.identity_data->>'name') as google_name,
 g.identity_data->>'email' as google_email,
 u.raw_user_meta_data->>'click_display_name' as click_name,
 n.username, u.created_at, u.last_sign_in_at
from auth.users u left join auth.identities g on g.user_id=u.id and g.provider='google'
left join click_admin.usernames n on n.user_id=u.id;
revoke all on all tables in schema click_admin from public,anon,authenticated;
commit;
