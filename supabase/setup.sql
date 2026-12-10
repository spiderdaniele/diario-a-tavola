-- =====================================================================
--  Diario a tavola · configurazione del database Supabase
--  Da incollare in: Supabase > SQL Editor > New query > Run
--  Si può rieseguire senza danni (usa "if not exists" / "or replace").
-- =====================================================================

-- ---------- 1. Tabella dei proprietari (chi può scrivere) -------------
-- Dopo aver creato il tuo utente (Authentication > Users > Add user),
-- esegui in fondo a questo file l'INSERT con la tua email.
create table if not exists public.proprietari (
  user_id uuid primary key references auth.users(id) on delete cascade
);
alter table public.proprietari enable row level security;
-- nessuna policy: la tabella non è leggibile né scrivibile dal sito.

-- Funzione usata da tutte le regole: "l'utente collegato è il proprietario?"
create or replace function public.is_owner()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (select 1 from public.proprietari where user_id = auth.uid());
$$;

-- ---------- 2. Ristoranti --------------------------------------------
create table if not exists public.ristoranti (
  id            uuid primary key default gen_random_uuid(),
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now(),
  nome          text not null,
  citta         text,
  indirizzo     text,
  cucina        text,                       -- es. "Pesce", "Pizzeria", "Giapponese"
  data_visita   date,
  voto          numeric(2,1) check (voto between 0 and 5),   -- da 0 a 5, mezzi voti ammessi
  prezzo        smallint check (prezzo between 1 and 4),     -- 1 = €, 4 = €€€€
  con_chi       text,
  piatti        text,                       -- piatti assaggiati
  note          text,
  ci_tornerei   boolean,
  link_mappa    text,
  telefono      text,                       -- per prenotare
  link_prenotazione text,                   -- link di prenotazione online
  su_thefork    boolean not null default true,   -- se false, il menu non propone TheFork
  su_tripadvisor boolean not null default true,
  copertina     text                        -- percorso della foto di copertina nello storage
);

-- per database creati con una versione precedente dello script
alter table public.ristoranti add column if not exists telefono text;
alter table public.ristoranti add column if not exists link_prenotazione text;
alter table public.ristoranti add column if not exists su_thefork boolean not null default true;
alter table public.ristoranti add column if not exists su_tripadvisor boolean not null default true;

-- ---------- 3. Foto --------------------------------------------------
create table if not exists public.foto (
  id             uuid primary key default gen_random_uuid(),
  created_at     timestamptz not null default now(),
  ristorante_id  uuid not null references public.ristoranti(id) on delete cascade,
  path           text not null,             -- foto grande (circa 1600 px)
  thumb_path     text not null,             -- miniatura (circa 600 px)
  didascalia     text,
  ordine         int not null default 0
);
create index if not exists foto_ristorante_idx on public.foto (ristorante_id, ordine);

-- aggiorna updated_at a ogni modifica
create or replace function public.tocca_updated_at()
returns trigger language plpgsql as $$
begin new.updated_at = now(); return new; end; $$;
drop trigger if exists ristoranti_updated on public.ristoranti;
create trigger ristoranti_updated before update on public.ristoranti
  for each row execute function public.tocca_updated_at();

-- ---------- 4. Regole di sicurezza (RLS) ------------------------------
alter table public.ristoranti enable row level security;
alter table public.foto       enable row level security;

drop policy if exists "lettura pubblica"     on public.ristoranti;
drop policy if exists "scrive il proprietario" on public.ristoranti;
create policy "lettura pubblica" on public.ristoranti
  for select to anon, authenticated using (true);
create policy "scrive il proprietario" on public.ristoranti
  for all to authenticated using (public.is_owner()) with check (public.is_owner());

drop policy if exists "lettura pubblica"     on public.foto;
drop policy if exists "scrive il proprietario" on public.foto;
create policy "lettura pubblica" on public.foto
  for select to anon, authenticated using (true);
create policy "scrive il proprietario" on public.foto
  for all to authenticated using (public.is_owner()) with check (public.is_owner());

-- ---------- 4b. Permessi sulle tabelle -------------------------------
-- Nei progetti nuovi Supabase non li concede più in automatico.
grant usage on schema public to anon, authenticated;
grant select on public.ristoranti, public.foto to anon, authenticated;
grant insert, update, delete on public.ristoranti, public.foto to authenticated;
grant execute on function public.is_owner() to anon, authenticated;

-- ---------- 5. Spazio per le foto (Storage) ---------------------------
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('foto', 'foto', true, 5242880, array['image/webp','image/jpeg','image/png'])
on conflict (id) do update
  set public = true,
      file_size_limit = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "foto: carica il proprietario"   on storage.objects;
drop policy if exists "foto: modifica il proprietario" on storage.objects;
drop policy if exists "foto: elimina il proprietario"  on storage.objects;
create policy "foto: carica il proprietario" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'foto' and public.is_owner());
create policy "foto: modifica il proprietario" on storage.objects
  for update to authenticated
  using (bucket_id = 'foto' and public.is_owner());
create policy "foto: elimina il proprietario" on storage.objects
  for delete to authenticated
  using (bucket_id = 'foto' and public.is_owner());
-- La lettura delle foto è pubblica perché il bucket è "public".

-- ---------- 6. Registra te stesso come proprietario -------------------
-- Sostituisci l'email con quella dell'utente creato in Authentication > Users,
-- poi seleziona solo questa riga ed eseguila (o riesegui tutto il file).
-- insert into public.proprietari (user_id)
-- select id from auth.users where email = 'LA-TUA-EMAIL@esempio.it'
-- on conflict do nothing;
