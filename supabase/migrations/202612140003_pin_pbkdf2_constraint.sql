alter table public.users
  add constraint pin_must_be_pbkdf2
  check (pin is null or pin like 'pbkdf2$%')
  not valid;
