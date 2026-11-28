create or replace function public.open_bulk_demand_chat(p_demand_id uuid)
returns uuid
language plpgsql
security definer
set search_path = pg_catalog, pg_temp
as $$
declare
  v_buyer_user_id uuid;
  v_buyer_phone text;
  v_seller_phone text := auth.jwt() ->> 'phone';
  v_product_name text;
  v_product_key text := 'bulk-demand:' || p_demand_id::text;
  v_conversation_id uuid;
  v_existing_conversation_id uuid;
begin
  if auth.uid() is null or v_seller_phone is null
    or length(v_seller_phone) < 8 then
    raise exception 'A verified phone session is required';
  end if;

  select d.buyer_user_id, buyer.phone,
         coalesce(nullif(trim(d.product_name), ''), 'Bulk demand')
  into v_buyer_user_id, v_buyer_phone, v_product_name
  from public.bulk_demands d
  join auth.users buyer on buyer.id = d.buyer_user_id
  where d.id = p_demand_id
    and d.status = 'active';

  if not found then
    raise exception 'The active buyer demand or verified buyer is unavailable';
  end if;
  if v_buyer_user_id = auth.uid() then
    raise exception 'You cannot start a conversation on your own demand';
  end if;
  if v_buyer_phone is null or length(v_buyer_phone) < 8 then
    raise exception 'The buyer phone number is unavailable';
  end if;
  if v_buyer_phone = v_seller_phone then
    raise exception 'You cannot start a conversation with your own phone number';
  end if;

  insert into public.chat_conversations (
    product_id,
    listing_title,
    created_by
  )
  values (
    v_product_key,
    'Bulk demand: ' || v_product_name,
    auth.uid()
  )
  returning id into v_conversation_id;

  insert into public.chat_conversation_keys (
    conversation_id,
    product_id,
    buyer_phone,
    seller_phone
  )
  values (
    v_conversation_id,
    v_product_key,
    v_buyer_phone,
    v_seller_phone
  )
  on conflict (product_id, buyer_phone, seller_phone) do nothing;

  select k.conversation_id
  into v_existing_conversation_id
  from public.chat_conversation_keys k
  where k.product_id = v_product_key
    and k.buyer_phone = v_buyer_phone
    and k.seller_phone = v_seller_phone;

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
