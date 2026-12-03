alter table public.products
  add column if not exists image_urls text[] not null default array[]::text[];

update public.products
set image_urls = array[image_url]
where cardinality(image_urls) = 0
  and nullif(trim(image_url), '') is not null;

alter table public.products
  drop constraint if exists products_image_urls_max_three;

alter table public.products
  add constraint products_image_urls_max_three
  check (cardinality(image_urls) <= 3);
