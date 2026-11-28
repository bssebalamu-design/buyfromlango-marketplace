alter table public.users
  add column if not exists user_id uuid unique
    references auth.users (id) on delete cascade,
  add column if not exists location text;

alter table public.users
  alter column role set default 'user';

do $$
begin
  if exists (
    select 1
    from information_schema.columns
    where table_schema = 'public'
      and table_name = 'users'
      and column_name = 'pin'
  ) then
    execute 'alter table public.users alter column pin drop not null';
  end if;
end
$$;

create or replace function public.link_auth_user_profile()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog
as $$
begin
  if new.phone is not null and new.phone_confirmed_at is not null then
    update public.users as profile
    set user_id = new.id
    where profile.ctid = (
      select candidate.ctid
      from public.users as candidate
      where regexp_replace(candidate.phone, '[^0-9]', '', 'g') =
            regexp_replace(new.phone, '[^0-9]', '', 'g')
        and candidate.user_id is null
        and not exists (
          select 1
          from public.users as linked
          where linked.user_id = new.id
        )
      limit 1
    );
  end if;

  return new;
end;
$$;

alter function public.link_auth_user_profile() owner to postgres;

revoke all on function public.link_auth_user_profile()
  from public, anon, authenticated;

drop trigger if exists on_auth_user_link_profile on auth.users;
create trigger on_auth_user_link_profile
  after insert or update of phone, phone_confirmed_at on auth.users
  for each row execute function public.link_auth_user_profile();

do $$
declare
  auth_profile record;
begin
  for auth_profile in
    select id, phone
    from auth.users
    where phone is not null
      and phone_confirmed_at is not null
  loop
    update public.users as profile
    set user_id = auth_profile.id
    where profile.ctid = (
      select candidate.ctid
      from public.users as candidate
      where regexp_replace(candidate.phone, '[^0-9]', '', 'g') =
            regexp_replace(auth_profile.phone, '[^0-9]', '', 'g')
        and candidate.user_id is null
        and not exists (
          select 1
          from public.users as linked
          where linked.user_id = auth_profile.id
        )
      limit 1
    );
  end loop;
end
$$;

alter table public.users enable row level security;
revoke all on table public.users from public, anon, authenticated;
grant select (id, user_id, phone, name, location, role)
  on table public.users to authenticated;
grant insert (user_id, phone, name, location)
  on table public.users to authenticated;
grant update (name, location, role)
  on table public.users to authenticated;

do $$
declare
  existing_policy record;
begin
  for existing_policy in
    select policyname
    from pg_policies
    where schemaname = 'public'
      and tablename = 'users'
  loop
    execute format(
      'drop policy %I on public.users',
      existing_policy.policyname
    );
  end loop;
end
$$;

create policy "users can read their own profile"
  on public.users for select to authenticated
  using (user_id = auth.uid());

create policy "users can create their own profile"
  on public.users for insert to authenticated
  with check (user_id = auth.uid());

create policy "users can update their own profile"
  on public.users for update to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());
