-- 1. Create the table (if it doesn't exist)
create table if not exists public.bulk_demands (
  id uuid primary key default gen_random_uuid(),
  buyer_user_id uuid references auth.users (id) on delete set null,
  buyer_phone text not null,
  product_name text not null,
  quantity numeric not null check (quantity > 0),
  unit text not null default 'KG',
  target_price numeric not null check (target_price > 0),
  district text not null,
  status text not null default 'active'
    check (status in ('active', 'fulfilled', 'cancelled')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- 2. Add columns if the table already existed
alter table public.bulk_demands
  add column if not exists buyer_user_id uuid references auth.users (id) on delete set null,
  add column if not exists buyer_phone text,
  add column if not exists product_name text,
  add column if not exists quantity numeric,
  add column if not exists unit text default 'KG',
  add column if not exists target_price numeric,
  add column if not exists district text,
  add column if not exists status text default 'active',
  add column if not exists created_at timestamptz default now(),
  add column if not exists updated_at timestamptz default now();

-- 3. Enable Row Level Security
alter table public.bulk_demands enable row level security;

-- 4. Drop old policies to prevent conflicts
drop policy if exists "active bulk demands are public" on public.bulk_demands;
drop policy if exists "buyers can create bulk demands" on public.bulk_demands;
drop policy if exists "buyers can update their bulk demands" on public.bulk_demands;
drop policy if exists "buyers can delete their bulk demands" on public.bulk_demands;

-- 5. Create new policies
create policy "active bulk demands are public"
  on public.bulk_demands for select
  using (status = 'active');

create policy "buyers can create bulk demands"
  on public.bulk_demands for insert to authenticated
  with check (buyer_user_id = auth.uid());

create policy "buyers can update their bulk demands"
  on public.bulk_demands for update to authenticated
  using (buyer_user_id = auth.uid())
  with check (buyer_user_id = auth.uid());

create policy "buyers can delete their bulk demands"
  on public.bulk_demands for delete to authenticated
  using (buyer_user_id = auth.uid());

-- 6. Enable Realtime (Corrected syntax)
do $$
begin
  if not exists (
    select 1
    from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'bulk_demands'
  ) then
    alter publication supabase_realtime add table public.bulk_demands;
  end if;
end
$$;