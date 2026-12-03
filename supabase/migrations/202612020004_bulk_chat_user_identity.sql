create table if not exists public.chat_user_conversation_keys (
  conversation_id uuid primary key
    references public.chat_conversations (id) on delete cascade,
  product_id text not null,
  buyer_user_id uuid not null references auth.users (id) on delete cascade,
  seller_user_id uuid not null references auth.users (id) on delete cascade,
  unique (product_id, buyer_user_id, seller_user_id),
  check (buyer_user_id <> seller_user_id)
);

alter table public.chat_user_conversation_keys enable row level security;
revoke all on table public.chat_user_conversation_keys
  from public, anon, authenticated;

create or replace function public.is_chat_participant(p_conversation_id text)
returns boolean
language sql
stable
security definer
set search_path = pg_catalog, pg_temp
as $$
  select auth.uid() is not null
    and (
      exists (
        select 1
        from public.chat_user_conversation_keys k
        where k.conversation_id::text = p_conversation_id
          and auth.uid() in (k.buyer_user_id, k.seller_user_id)
      )
      or (
        auth.jwt() ->> 'phone' is not null
        and exists (
          select 1
          from public.chat_conversation_keys k
          where k.conversation_id::text = p_conversation_id
            and (auth.jwt() ->> 'phone') in (k.buyer_phone, k.seller_phone)
        )
      )
    );
$$;

revoke all on function public.is_chat_participant(text)
  from public, anon, authenticated;
grant execute on function public.is_chat_participant(text) to authenticated;

create or replace function public.open_bulk_demand_chat(p_demand_id uuid)
returns uuid
language plpgsql
security definer
set search_path = pg_catalog, pg_temp
as $$
declare
  v_buyer_user_id uuid;
  v_seller_user_id uuid := auth.uid();
  v_product_name text;
  v_product_key text := 'bulk-demand:' || p_demand_id::text;
  v_conversation_id uuid;
  v_existing_conversation_id uuid;
begin
  if v_seller_user_id is null then
    raise exception 'An authenticated session is required';
  end if;

  select d.buyer_user_id,
         coalesce(nullif(trim(d.product_name), ''), 'Bulk demand')
  into v_buyer_user_id, v_product_name
  from public.bulk_demands d
  where d.id = p_demand_id
    and d.status = 'active';

  if not found or v_buyer_user_id is null then
    raise exception 'The active buyer demand or buyer account is unavailable';
  end if;
  if v_buyer_user_id = v_seller_user_id then
    raise exception 'You cannot start a conversation on your own demand';
  end if;

  insert into public.chat_conversations (
    product_id,
    listing_title,
    created_by
  )
  values (
    v_product_key,
    'Bulk demand: ' || v_product_name,
    v_seller_user_id
  )
  returning id into v_conversation_id;

  insert into public.chat_user_conversation_keys (
    conversation_id,
    product_id,
    buyer_user_id,
    seller_user_id
  )
  values (
    v_conversation_id,
    v_product_key,
    v_buyer_user_id,
    v_seller_user_id
  )
  on conflict (product_id, buyer_user_id, seller_user_id) do nothing;

  select k.conversation_id
  into v_existing_conversation_id
  from public.chat_user_conversation_keys k
  where k.product_id = v_product_key
    and k.buyer_user_id = v_buyer_user_id
    and k.seller_user_id = v_seller_user_id;

  if v_existing_conversation_id is null then
    raise exception 'Could not create or find the bulk demand conversation';
  end if;
  if v_existing_conversation_id <> v_conversation_id then
    delete from public.chat_conversations
    where id = v_conversation_id;
    v_conversation_id := v_existing_conversation_id;
  end if;

  return v_conversation_id;
end;
$$;

revoke all on function public.open_bulk_demand_chat(uuid)
  from public, anon, authenticated;
grant execute on function public.open_bulk_demand_chat(uuid) to authenticated;
