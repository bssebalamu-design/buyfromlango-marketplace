alter table public.users
  add column if not exists account_status text not null default 'active'
  check (account_status in ('active', 'disabled', 'deleted')); 

create or replace function public.disable_my_account()
returns void
language plpgsql
security definer
set search_path = pg_catalog, public
as $$
begin
  if auth.uid() is null then
    raise exception 'A signed-in account is required';
  end if;

  update public.users
  set account_status = 'disabled'
  where user_id = auth.uid();

  if not found then
    raise exception 'Account profile was not found';
  end if;
end;
$$;

revoke all on function public.disable_my_account() from public, anon, authenticated;
grant execute on function public.disable_my_account() to authenticated;

create or replace function public.delete_my_listing(p_listing_id text)
returns void
language plpgsql
security definer
set search_path = pg_catalog, public
as $$
declare
  v_phone text := regexp_replace(coalesce(auth.jwt() ->> 'phone', ''), '[^0-9]', '', 'g');
begin
  if auth.uid() is null then
    raise exception 'A signed-in account is required';
  end if;

  update public.products
  set status = 'deleted'
  where id::text = p_listing_id
    and (
      farmer_id = auth.uid()
      or (
        v_phone <> ''
        and regexp_replace(coalesce(farmer_phone, ''), '[^0-9]', '', 'g') = v_phone
      )
    );

  if not found then
    raise exception 'Listing was not found or you do not own it';
  end if;
end;
$$;

revoke all on function public.delete_my_listing(text) from public, anon, authenticated;
grant execute on function public.delete_my_listing(text) to authenticated;
