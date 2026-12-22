-- VidaPlena · Médicos — executar uma vez no SQL Editor do Supabase
-- Projeto gocgnbbtkvfgsrggcxgk. Não contém segredos.

create extension if not exists pgcrypto;

create table if not exists public.candidaturas_medicos (
  id uuid primary key default gen_random_uuid(),
  nome text not null,
  especialidade text not null,
  cedula text not null,
  email text not null,
  telefone text not null,
  disponibilidade text not null,
  modalidades text[] not null default '{}',
  resumo text not null,
  consentimento boolean not null default false,
  referencia text,
  origem text,
  documentos jsonb,
  bi_path text,
  cartao_path text,
  cv_path text,
  foto_url text,
  estado text not null default 'Nova'
    check (estado in ('Nova','Em análise','Entrevista marcada','Aprovado','Rejeitado')),
  publicar boolean not null default false,
  entrevista_em timestamptz,
  notas_adm text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.medicos_publicos (
  id uuid primary key default gen_random_uuid(),
  candidatura_id text unique not null,
  nome text not null,
  especialidade text not null,
  resumo text,
  modalidades text[] not null default '{}',
  foto_url text,
  publicar boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.candidaturas_medicos enable row level security;
alter table public.medicos_publicos enable row level security;

-- Público só submete candidatura; nunca lista/lê candidaturas.
drop policy if exists candidaturas_insert_publico on public.candidaturas_medicos;
create policy candidaturas_insert_publico
on public.candidaturas_medicos for insert
to anon, authenticated
with check (consentimento = true and estado = 'Nova' and publicar = false);

-- ADM: só os dois emails da equipa, via JWT do Clerk já ligado ao Supabase.
drop policy if exists candidaturas_select_adm on public.candidaturas_medicos;
create policy candidaturas_select_adm
on public.candidaturas_medicos for select
to authenticated
using ((auth.jwt() ->> 'email') in ('vidaplena640@gmail.com','vladimiro.prata2vlad@gmail.com'));

drop policy if exists candidaturas_update_adm on public.candidaturas_medicos;
create policy candidaturas_update_adm
on public.candidaturas_medicos for update
to authenticated
using ((auth.jwt() ->> 'email') in ('vidaplena640@gmail.com','vladimiro.prata2vlad@gmail.com'))
with check ((auth.jwt() ->> 'email') in ('vidaplena640@gmail.com','vladimiro.prata2vlad@gmail.com'));

drop policy if exists candidaturas_delete_adm on public.candidaturas_medicos;
create policy candidaturas_delete_adm
on public.candidaturas_medicos for delete
to authenticated
using ((auth.jwt() ->> 'email') in ('vidaplena640@gmail.com','vladimiro.prata2vlad@gmail.com'));

-- Página principal só lê médicos aprovados marcados publicar.
drop policy if exists medicos_publicos_select_publico on public.medicos_publicos;
create policy medicos_publicos_select_publico
on public.medicos_publicos for select
to anon, authenticated
using (publicar = true);

drop policy if exists medicos_publicos_write_adm on public.medicos_publicos;
create policy medicos_publicos_write_adm
on public.medicos_publicos for all
to authenticated
using ((auth.jwt() ->> 'email') in ('vidaplena640@gmail.com','vladimiro.prata2vlad@gmail.com'))
with check ((auth.jwt() ->> 'email') in ('vidaplena640@gmail.com','vladimiro.prata2vlad@gmail.com'));

grant insert on public.candidaturas_medicos to anon, authenticated;
grant select, update, delete on public.candidaturas_medicos to authenticated;
grant select on public.medicos_publicos to anon, authenticated;
grant insert, update, delete on public.medicos_publicos to authenticated;

-- Bucket privado para BI/cartão/CV. Nunca público.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('documentos-medicos','documentos-medicos',false,3145728,
        array['application/pdf','image/jpeg','image/png'])
on conflict (id) do update
set public = false,
    file_size_limit = excluded.file_size_limit,
    allowed_mime_types = excluded.allowed_mime_types;

-- Público só faz upload; não lê, não lista, não apaga.
drop policy if exists documentos_medicos_insert_publico on storage.objects;
create policy documentos_medicos_insert_publico
on storage.objects for insert
to anon, authenticated
with check (bucket_id = 'documentos-medicos');

-- ADM lê/apaga documentos; abertura na ADM usa signed URL temporária.
drop policy if exists documentos_medicos_select_adm on storage.objects;
create policy documentos_medicos_select_adm
on storage.objects for select
to authenticated
using (bucket_id = 'documentos-medicos'
  and (auth.jwt() ->> 'email') in ('vidaplena640@gmail.com','vladimiro.prata2vlad@gmail.com'));

drop policy if exists documentos_medicos_delete_adm on storage.objects;
create policy documentos_medicos_delete_adm
on storage.objects for delete
to authenticated
using (bucket_id = 'documentos-medicos'
  and (auth.jwt() ->> 'email') in ('vidaplena640@gmail.com','vladimiro.prata2vlad@gmail.com'));
