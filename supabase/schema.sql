-- Run this file in Supabase SQL Editor.
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  email text unique not null,
  display_name text,
  role text not null default 'student' check (role in ('student','admin')),
  created_at timestamptz not null default now()
);

create table if not exists public.study_history (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  activity_type text not null,
  title text,
  score text,
  details jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create table if not exists public.platform_content (
  id bigint generated always as identity primary key,
  content_type text not null check (content_type in ('notice','reading','vocabulary','writing_prompt','speaking_topic')),
  title text not null,
  body text not null default '',
  is_published boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into public.profiles (id, email, display_name, role)
  values (new.id, new.email, coalesce(new.raw_user_meta_data->>'display_name','Student'), 'student')
  on conflict (id) do update set email = excluded.email;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users
for each row execute procedure public.handle_new_user();

create or replace function public.is_admin()
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.profiles where id = auth.uid() and role = 'admin');
$$;

alter table public.profiles enable row level security;
alter table public.study_history enable row level security;
alter table public.platform_content enable row level security;

drop policy if exists "read own profile or admin" on public.profiles;
create policy "read own profile or admin" on public.profiles for select to authenticated
using (id = auth.uid() or public.is_admin());
drop policy if exists "update own display name" on public.profiles;
revoke update on public.profiles from authenticated;
grant update (display_name) on public.profiles to authenticated;
create policy "update own display name" on public.profiles for update to authenticated
using (id = auth.uid()) with check (id = auth.uid());
drop policy if exists "students insert own history" on public.study_history;
create policy "students insert own history" on public.study_history for insert to authenticated
with check (user_id = auth.uid());
drop policy if exists "read own history or admin" on public.study_history;
create policy "read own history or admin" on public.study_history for select to authenticated
using (user_id = auth.uid() or public.is_admin());
drop policy if exists "admins manage content" on public.platform_content;
create policy "admins manage content" on public.platform_content for all to authenticated
using (public.is_admin()) with check (public.is_admin());
drop policy if exists "students read published content" on public.platform_content;
create policy "students read published content" on public.platform_content for select to authenticated
using (is_published = true or public.is_admin());

-- IMPORTANT: create your account through the app first, then replace the email below
-- and run this statement to grant your account the admin role.
-- Never let users choose their role in the public registration form.
-- update public.profiles set role = 'admin' where email = 'YOUR_ADMIN_EMAIL';
