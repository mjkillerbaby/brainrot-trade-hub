create table if not exists public.site_settings (
  singleton boolean primary key default true check (singleton),
  owner_id uuid references auth.users (id) on delete set null
);

insert into public.site_settings (singleton, owner_id)
values (true, null)
on conflict (singleton) do nothing;

alter table public.site_settings enable row level security;
revoke all on table public.site_settings from anon, authenticated;

create or replace function public.is_site_owner()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.site_settings
    where singleton = true
      and owner_id = (select auth.uid())
  );
$$;

revoke all on function public.is_site_owner() from public;
grant execute on function public.is_site_owner() to authenticated;

create table if not exists public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  display_name text not null default 'Player',
  created_at timestamptz not null default now()
);

revoke all on table public.profiles from anon, authenticated;

create or replace function public.protect_profile_display_name()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  new.display_name := btrim(new.display_name);

  if length(new.display_name) < 1 or length(new.display_name) > 24 then
    raise exception 'Display name must be between 1 and 24 characters.';
  end if;

  if lower(new.display_name) = 'owner' then
    if (select auth.uid()) is not null and not public.is_site_owner() then
      raise exception 'The Owner display name is reserved.';
    end if;
    new.display_name := 'Owner';
  end if;

  return new;
end;
$$;

drop trigger if exists protect_profile_display_name on public.profiles;
create trigger protect_profile_display_name
before insert or update of display_name on public.profiles
for each row execute function public.protect_profile_display_name();

create or replace function public.create_profile_for_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id, display_name)
  values (new.id, 'Player')
  on conflict (id) do nothing;
  return new;
end;
$$;

revoke all on function public.create_profile_for_new_user() from public;

drop trigger if exists create_profile_after_signup on auth.users;
create trigger create_profile_after_signup
after insert on auth.users
for each row execute function public.create_profile_for_new_user();

alter table public.profiles enable row level security;
grant select, insert, update on public.profiles to authenticated;

drop policy if exists "Authenticated users can read profiles" on public.profiles;
create policy "Authenticated users can read profiles"
on public.profiles for select to authenticated
using (true);

drop policy if exists "Users can create their own profile" on public.profiles;
create policy "Users can create their own profile"
on public.profiles for insert to authenticated
with check (id = (select auth.uid()));

drop policy if exists "Users can update their own profile" on public.profiles;
create policy "Users can update their own profile"
on public.profiles for update to authenticated
using (id = (select auth.uid()))
with check (id = (select auth.uid()));

create table if not exists public.chat_messages (
  id bigint generated always as identity primary key,
  user_id uuid not null references public.profiles (id) on delete cascade,
  body text not null check (length(btrim(body)) between 1 and 240),
  created_at timestamptz not null default now()
);

revoke all on table public.chat_messages from anon, authenticated;
revoke all on sequence public.chat_messages_id_seq from anon, authenticated;

alter table public.chat_messages enable row level security;
grant select, insert on public.chat_messages to authenticated;
grant usage, select on sequence public.chat_messages_id_seq to authenticated;

drop policy if exists "Authenticated users can read chat" on public.chat_messages;
create policy "Authenticated users can read chat"
on public.chat_messages for select to authenticated
using (true);

drop policy if exists "Users can send chat as themselves" on public.chat_messages;
create policy "Users can send chat as themselves"
on public.chat_messages for insert to authenticated
with check (user_id = (select auth.uid()));

do $$
begin
  if not exists (
    select 1
    from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'chat_messages'
  ) then
    alter publication supabase_realtime add table public.chat_messages;
  end if;
end;
$$;
