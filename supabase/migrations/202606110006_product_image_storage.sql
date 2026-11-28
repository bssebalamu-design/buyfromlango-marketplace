insert into storage.buckets (id, name, public)
values ('product_images', 'product_images', true)
on conflict (id) do update
set public = excluded.public;

create policy "authenticated users can upload product images"
  on storage.objects for insert to authenticated
  with check (
    bucket_id = 'product_images'
    and (storage.foldername(name))[2] = auth.uid()::text
  );

create policy "anyone can view product images"
  on storage.objects for select to public
  using (bucket_id = 'product_images');

create policy "uploaders can update their product images"
  on storage.objects for update to authenticated
  using (
    bucket_id = 'product_images'
    and (storage.foldername(name))[2] = auth.uid()::text
  )
  with check (
    bucket_id = 'product_images'
    and (storage.foldername(name))[2] = auth.uid()::text
  );
