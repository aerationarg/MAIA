-- MAIA · Procesos IA · Fichas de modelos de equipos (sacadas de los catálogos)
-- Correr una sola vez en Supabase → SQL Editor. Es seguro repetirlo: no borra nada.

create table if not exists procesos_modelos (
  id uuid primary key default gen_random_uuid(),
  empresa text not null,
  doc_id text not null,               -- documento de Cfg Procesos IA (categoría Equipos)
  archivo text not null,              -- catálogo del que salió
  site_id text,
  item_id text,
  tipo text not null default 'otro',
  marca text default '',
  serie text default '',
  modelo text not null,
  material text default '',
  datos jsonb not null default '[]'::jsonb,
  pagina int,
  pagina_estado text default 'sin_pagina',
  de_curva boolean default false,
  notas text default '',
  estado text not null default 'a_revisar' check (estado in ('a_revisar', 'revisada', 'descartada')),
  creado_por_nombre text,
  revisado_por_nombre text,
  revisado_at timestamptz,
  created_at timestamptz default now(),
  updated_at timestamptz default now()
);

create index if not exists procesos_modelos_tipo_idx on procesos_modelos (empresa, tipo);
create index if not exists procesos_modelos_archivo_idx on procesos_modelos (empresa, archivo);

alter table procesos_modelos enable row level security;
drop policy if exists "procesos_modelos_authenticated_all" on procesos_modelos;
create policy "procesos_modelos_authenticated_all" on procesos_modelos for all to authenticated using (true) with check (true);

-- Para que MAIA vea la tabla enseguida
notify pgrst, 'reload schema';
