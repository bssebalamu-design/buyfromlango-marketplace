alter table public.products
  add column if not exists show_seller_number boolean not null default true;

update public.products
set show_seller_number = true
where position('sms' in lower(btrim(coalesce(source, '')))) > 0
  and show_seller_number is distinct from true;

create or replace function public.ensure_sms_listing_phone_visible()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if position('sms' in lower(btrim(coalesce(new.source, '')))) > 0 then
    new.show_seller_number := true;
  end if;
  return new;
end;
$$;

drop trigger if exists products_sms_phone_visible on public.products;
create trigger products_sms_phone_visible
before insert or update of source, show_seller_number on public.products
for each row
execute function public.ensure_sms_listing_phone_visible();

notify pgrst, 'reload schema';
