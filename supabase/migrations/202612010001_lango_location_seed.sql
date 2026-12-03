create table if not exists public.districts (
  id bigint generated always as identity primary key,
  name text not null unique,
  subregion text not null default 'Lango'
);

create table if not exists public.subcounties (
  id bigint generated always as identity primary key,
  district_id bigint not null
    references public.districts(id) on delete cascade,
  name text not null,
  unique (district_id, name)
);

create table if not exists public.wards (
  id bigint generated always as identity primary key,
  subcounty_id bigint not null
    references public.subcounties(id) on delete cascade,
  name text not null,
  unique (subcounty_id, name)
);

create index if not exists idx_subcounties_district
  on public.subcounties (district_id);
create index if not exists idx_wards_subcounty
  on public.wards (subcounty_id);

insert into public.districts (name) values
  ('Alebtong'), ('Amolatar'), ('Amuria'), ('Apac'), ('Dokolo'),
  ('Kaberamaido'), ('Kole'), ('Kwania'), ('Lira'), ('Otuke'), ('Oyam')
on conflict do nothing;

insert into public.subcounties (district_id, name)
select d.id, s.name
from public.districts d
join (values
  ('Alebtong', 'Alebtong Town Council'), ('Alebtong', 'Adwir'),
  ('Alebtong', 'Amugu'), ('Alebtong', 'Anara'), ('Alebtong', 'Awei'),
  ('Alebtong', 'Omoro'), ('Alebtong', 'Apala'), ('Alebtong', 'Akokoro'),
  ('Alebtong', 'Aloi'), ('Alebtong', 'Abako'),
  ('Amolatar', 'Amolatar Town Council'), ('Amolatar', 'Agikdak'),
  ('Amolatar', 'Arwotcek'), ('Amolatar', 'Etam'), ('Amolatar', 'Namasale'),
  ('Amolatar', 'Aputi'), ('Amolatar', 'Awelo'), ('Amolatar', 'Namasale TC'),
  ('Amolatar', 'Kyoga'),
  ('Amuria', 'Amuria Town Council'), ('Amuria', 'Kuju'), ('Amuria', 'Wera'),
  ('Amuria', 'Asamuk'), ('Amuria', 'Orungo'), ('Amuria', 'Morungatuny'),
  ('Amuria', 'Abarilela'), ('Amuria', 'Acowa'), ('Amuria', 'Apeduru'),
  ('Amuria', 'Obalanga'), ('Amuria', 'Ogolai'), ('Amuria', 'Akatiti'),
  ('Amuria', 'Wera TC'),
  ('Apac', 'Apac Town Council'), ('Apac', 'Aduku'), ('Apac', 'Ibuje'),
  ('Apac', 'Akokoro'), ('Apac', 'Chegere'), ('Apac', 'Apac'),
  ('Apac', 'Aduku TC'), ('Apac', 'Atik'), ('Apac', 'Ibung'),
  ('Apac', 'Namokora'), ('Apac', 'Ongongo'),
  ('Dokolo', 'Dokolo Town Council'), ('Dokolo', 'Batta'),
  ('Dokolo', 'Kangai'), ('Dokolo', 'Kwera'), ('Dokolo', 'Okwongodul'),
  ('Dokolo', 'Adeknino'), ('Dokolo', 'Agwata'), ('Dokolo', 'Amwoma'),
  ('Dokolo', 'Dokolo'), ('Dokolo', 'Kabula'), ('Dokolo', 'Kangai TC'),
  ('Kaberamaido', 'Kaberamaido Town Council'), ('Kaberamaido', 'Ochero'),
  ('Kaberamaido', 'Bululu'), ('Kaberamaido', 'Kalaki'),
  ('Kaberamaido', 'Kobulubulu'), ('Kaberamaido', 'Apeleun'),
  ('Kaberamaido', 'Kaberamaido'), ('Kaberamaido', 'Alwa'),
  ('Kaberamaido', 'Kakure'), ('Kaberamaido', 'Kalaki TC'),
  ('Kole', 'Kole Town Council'), ('Kole', 'Ayer'), ('Kole', 'Aboke'),
  ('Kole', 'Akalo'), ('Kole', 'Bala'), ('Kole', 'Okwerodot'),
  ('Kole', 'Aboke TC'), ('Kole', 'Alito'),
  ('Kwania', 'Kwania Town Council'), ('Kwania', 'Chawente'),
  ('Kwania', 'Inomo'), ('Kwania', 'Nambieso'), ('Kwania', 'Ibuje'),
  ('Kwania', 'Aduku'), ('Kwania', 'Aduku TC'), ('Kwania', 'Akali'),
  ('Lira', 'Lira City'), ('Lira', 'Lira Town Council'),
  ('Lira', 'Adekokwok'), ('Lira', 'Barlwala'), ('Lira', 'Ogur'),
  ('Lira', 'Wiodyek'), ('Lira', 'Adyel'), ('Lira', 'Agali'),
  ('Lira', 'Agweng'), ('Lira', 'Aromo'), ('Lira', 'Barr'),
  ('Lira', 'Erute'), ('Lira', 'Itek'), ('Lira', 'Ojwang'),
  ('Otuke', 'Otuke Town Council'), ('Otuke', 'Adwari'),
  ('Otuke', 'Ogwete'), ('Otuke', 'Okwang'), ('Otuke', 'Olilim'),
  ('Otuke', 'Orum'), ('Otuke', 'Ogor'), ('Otuke', 'Alango'),
  ('Oyam', 'Oyam Town Council'), ('Oyam', 'Aber'), ('Oyam', 'Iceme'),
  ('Oyam', 'Minakulu'), ('Oyam', 'Ngai'), ('Oyam', 'Kamdini'),
  ('Oyam', 'Aduku'), ('Oyam', 'Otwal'), ('Oyam', 'Myene'), ('Oyam', 'Oyam')
) as s(district_name, name) on s.district_name = d.name
on conflict do nothing;

insert into public.wards (subcounty_id, name)
select sc.id, w.name
from public.subcounties sc
join public.districts d on d.id = sc.district_id
join (values
  ('Lira', 'Lira City', 'Adyel Ward'),
  ('Lira', 'Lira City', 'Central Ward'),
  ('Lira', 'Lira City', 'Railway Ward'),
  ('Lira', 'Lira City', 'Obanga Ber'),
  ('Lira', 'Adekokwok', 'Adekokwok'),
  ('Lira', 'Adekokwok', 'Ojwang'),
  ('Lira', 'Ogur', 'Ogur'),
  ('Lira', 'Barlwala', 'Barlwala'),
  ('Alebtong', 'Alebtong Town Council', 'Central'),
  ('Alebtong', 'Alebtong Town Council', 'Awei'),
  ('Alebtong', 'Adwir', 'Adwir'),
  ('Alebtong', 'Amugu', 'Amugu'),
  ('Amolatar', 'Amolatar Town Council', 'Central'),
  ('Amolatar', 'Agikdak', 'Agikdak'),
  ('Amolatar', 'Namasale', 'Namasale'),
  ('Amuria', 'Amuria Town Council', 'Central'),
  ('Amuria', 'Kuju', 'Kuju'),
  ('Amuria', 'Wera', 'Wera'),
  ('Apac', 'Apac Town Council', 'Central'),
  ('Apac', 'Aduku', 'Aduku'),
  ('Apac', 'Ibuje', 'Ibuje'),
  ('Dokolo', 'Dokolo Town Council', 'Central'),
  ('Dokolo', 'Dokolo Town Council', 'Batta'),
  ('Dokolo', 'Kangai', 'Kangai'),
  ('Dokolo', 'Kwera', 'Kwera'),
  ('Kaberamaido', 'Kaberamaido Town Council', 'Central'),
  ('Kaberamaido', 'Ochero', 'Ochero'),
  ('Kaberamaido', 'Bululu', 'Bululu'),
  ('Kole', 'Kole Town Council', 'Central'),
  ('Kole', 'Ayer', 'Ayer'),
  ('Kole', 'Aboke', 'Aboke'),
  ('Kwania', 'Kwania Town Council', 'Central'),
  ('Kwania', 'Chawente', 'Chawente'),
  ('Kwania', 'Inomo', 'Inomo'),
  ('Kwania', 'Nambieso', 'Nambieso'),
  ('Otuke', 'Otuke Town Council', 'Central Ward'),
  ('Otuke', 'Otuke Town Council', 'Otuke Ward'),
  ('Otuke', 'Adwari', 'Adwari'),
  ('Otuke', 'Ogwete', 'Ogwete'),
  ('Otuke', 'Okwang', 'Okwang'),
  ('Otuke', 'Olilim', 'Olilim'),
  ('Otuke', 'Orum', 'Orum'),
  ('Otuke', 'Ogor', 'Ogor'),
  ('Otuke', 'Alango', 'Alango'),
  ('Oyam', 'Oyam Town Council', 'Central'),
  ('Oyam', 'Aber', 'Aber'),
  ('Oyam', 'Iceme', 'Iceme'),
  ('Oyam', 'Minakulu', 'Minakulu'),
  ('Oyam', 'Ngai', 'Ngai'),
  ('Oyam', 'Kamdini', 'Kamdini')
) as w(district_name, subcounty_name, name)
  on w.district_name = d.name and w.subcounty_name = sc.name
on conflict do nothing;

alter table public.districts enable row level security;
alter table public.subcounties enable row level security;
alter table public.wards enable row level security;

revoke all on table public.districts, public.subcounties, public.wards
  from public, anon, authenticated;
grant select on table public.districts, public.subcounties, public.wards
  to anon, authenticated;

drop policy if exists "districts are publicly readable" on public.districts;
create policy "districts are publicly readable"
  on public.districts for select to anon, authenticated
  using (true);
drop policy if exists "subcounties are publicly readable" on public.subcounties;
create policy "subcounties are publicly readable"
  on public.subcounties for select to anon, authenticated
  using (true);
drop policy if exists "wards are publicly readable" on public.wards;
create policy "wards are publicly readable"
  on public.wards for select to anon, authenticated
  using (true);
