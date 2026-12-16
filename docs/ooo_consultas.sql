-- MAIA · Fuera de oficina: consultas y reclamos a RR.HH.
-- Correr UNA sola vez en Supabase → SQL Editor. Se puede repetir sin problema.
-- Cada persona ve y escribe solo en sus consultas; los sectores RRHH y Admin ven y contestan todas. Nadie puede borrar (queda el historial).

create table if not exists ooo_consultas (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid(),
  solicitud_id text,
  solicitud_txt text,
  estado text not null default 'abierta' check (estado in ('abierta', 'resuelta')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists ooo_consultas_mensajes (
  id uuid primary key default gen_random_uuid(),
  consulta_id uuid not null references ooo_consultas(id) on delete cascade,
  autor_id uuid not null default auth.uid(),
  de_rrhh boolean not null default false,
  texto text not null check (length(btrim(texto)) > 0),
  created_at timestamptz not null default now()
);

create index if not exists ooo_consultas_user_idx on ooo_consultas (user_id, updated_at desc);
create index if not exists ooo_consultas_mensajes_idx on ooo_consultas_mensajes (consulta_id, created_at);

-- ¿La persona que está usando la base es de RR.HH. o Admin?
create or replace function ooo_es_rrhh() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from profiles where id = auth.uid() and sector in ('RRHH', 'Admin'));
$$;

alter table ooo_consultas enable row level security;
alter table ooo_consultas_mensajes enable row level security;

drop policy if exists "ooo_consultas_ver" on ooo_consultas;
create policy "ooo_consultas_ver" on ooo_consultas for select to authenticated
  using (user_id = auth.uid() or ooo_es_rrhh());

drop policy if exists "ooo_consultas_crear" on ooo_consultas;
create policy "ooo_consultas_crear" on ooo_consultas for insert to authenticated
  with check (user_id = auth.uid());

drop policy if exists "ooo_consultas_cambiar" on ooo_consultas;
create policy "ooo_consultas_cambiar" on ooo_consultas for update to authenticated
  using (user_id = auth.uid() or ooo_es_rrhh())
  with check (user_id = auth.uid() or ooo_es_rrhh());

drop policy if exists "ooo_consultas_mensajes_ver" on ooo_consultas_mensajes;
create policy "ooo_consultas_mensajes_ver" on ooo_consultas_mensajes for select to authenticated
  using (exists (select 1 from ooo_consultas c where c.id = consulta_id and (c.user_id = auth.uid() or ooo_es_rrhh())));

drop policy if exists "ooo_consultas_mensajes_crear" on ooo_consultas_mensajes;
create policy "ooo_consultas_mensajes_crear" on ooo_consultas_mensajes for insert to authenticated
  with check (
    autor_id = auth.uid()
    and (not de_rrhh or ooo_es_rrhh())
    and exists (select 1 from ooo_consultas c where c.id = consulta_id and (c.user_id = auth.uid() or ooo_es_rrhh()))
  );

revoke all on ooo_consultas, ooo_consultas_mensajes from anon;
grant select, insert, update on ooo_consultas to authenticated;
grant select, insert on ooo_consultas_mensajes to authenticated;
