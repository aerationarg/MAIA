-- MAIA · Academia (gestor de capacitaciones)
-- Correr una sola vez en Supabase → SQL Editor. Es seguro repetirlo.
-- Una sola tabla con una fila por registro; "lista" dice de cuál se trata:
--   'capacitaciones' = catálogo, 'matriz' = quién debe hacer qué, 'registro' = lo que hizo cada persona.
-- La app la usa SOLO a través de una capa (acadLeer / acadGuardar / acadBorrar): cuando exista el sitio Academia Aeration en SharePoint, se cambia esa capa y se copian los datos.
-- Ojo: la restricción de quién ve qué (coordinador = su sector, persona = lo suyo) la aplica la app al cargar, igual que va a pasar con el flujo de SharePoint.

create table if not exists academia_items (
  id uuid primary key default gen_random_uuid(),
  lista text not null,                 -- 'capacitaciones' | 'matriz' | 'registro'
  persona text,                        -- email de la persona (solo registro)
  ref text,                            -- id de la capacitación (registro y matriz)
  datos jsonb not null default '{}'::jsonb,
  creado_por text,
  created_at timestamptz default now(),
  updated_at timestamptz default now()
);

create index if not exists academia_items_lista_idx on academia_items (lista, created_at);
create index if not exists academia_items_persona_idx on academia_items (lista, persona);
create index if not exists academia_items_ref_idx on academia_items (lista, ref);

alter table academia_items enable row level security;
drop policy if exists "academia_items_authenticated_all" on academia_items;
create policy "academia_items_authenticated_all" on academia_items for all to authenticated using (true) with check (true);
