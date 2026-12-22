-- MAIA · Auditorías internas con más de un auditor (hasta 3, de la misma área)
-- Correr una sola vez en Supabase → SQL Editor. Es seguro repetirlo.
-- Sin esto, las auditorías con un solo auditor siguen funcionando igual; solo hace falta para programar con 2 o 3.

alter table public.auditorias_internas add column if not exists auditores jsonb;   -- [{id, nombre}, ...] (el primero también queda en auditor_id)
