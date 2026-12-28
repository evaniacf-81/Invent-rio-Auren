-- =====================================================================
-- Inventário de Estoque · Auren — banco de dados no Supabase
-- Como usar: no painel do Supabase, abra SQL Editor › New query,
-- cole este arquivo inteiro e toque em Run. Pode rodar de novo sem perder dados.
--
-- Quem entra no aplicativo:
--  • Se não houver nenhum administrador cadastrado nem pré-cadastrado, a PRIMEIRA pessoa que fizer
--    o "Primeiro acesso" vira administradora.
--  • Para já deixar a equipe pronta, rode depois deste arquivo o bloco de pré-cadastro (e-mail, nome, perfil)
--    no mesmo SQL Editor. Os e-mails não ficam neste repositório, que é público.
--  • Quem o administrador pré-cadastrar (aba Usuários › Incluir novo contador, com o e-mail)
--    já recebe o perfil escolhido ao fazer o "Primeiro acesso", mas também espera a aprovação.
--  • Todos ficam "Aguardando" até um administrador tocar em Aprovar (o cadastro não confirma o e-mail).
-- Perfis: admin (administra tudo), contador (conta), consulta (gestor: só acompanha).
-- =====================================================================

create extension if not exists pgcrypto;

-- ---------- pessoas ----------
create table if not exists public.perfis (
  id uuid primary key references auth.users(id) on delete cascade,
  nome text,
  email text,
  papel text not null default 'contador' check (papel in ('admin', 'contador', 'consulta')),
  ativo boolean not null default false,
  criado_em timestamptz not null default now()
);

create table if not exists public.equipe_previa (
  email text primary key,
  nome text,
  papel text not null default 'contador' check (papel in ('admin', 'contador', 'consulta')),
  incluido_por text,
  criado_em timestamptz not null default now()
);

-- ---------- inventário ----------
create table if not exists public.inventarios (
  id text primary key,
  nome text not null,
  centro text,
  centros text[],
  complexo text,
  itens jsonb,
  deposito text,
  local text,
  doc_sap text,
  status text not null default 'aberto',
  tolerancia numeric default 0,
  lat double precision,
  lng double precision,
  raio numeric,
  criado_em timestamptz not null default now(),
  fechado_em timestamptz
);

create table if not exists public.materiais (
  id bigint generated always as identity primary key,
  centro text not null,
  material text not null,
  descricao text,
  deposito text,
  um text,
  saldo numeric default 0,
  valor numeric default 0,
  ean text,
  localizacao text,
  cod_ant text
);
create index if not exists materiais_centro_idx on public.materiais (centro, deposito);
create index if not exists materiais_ean_idx on public.materiais (ean);

create table if not exists public.contagens (
  id text primary key,
  inventario_id text not null references public.inventarios(id) on delete cascade,
  centro text,
  deposito text,
  material text,
  descricao_livre text,
  codigo_lido text,
  origem text,
  quantidade numeric not null,
  rodada int not null default 1,
  observacao text,
  localizacao text,
  usuario_id uuid,
  usuario_nome text,
  lido_em timestamptz not null default now(),
  lat double precision,
  lng double precision,
  precisao_m numeric,
  fora_area boolean default false,
  dispositivo text,
  anulada boolean not null default false,
  motivo_anulacao text,
  anulada_por text,
  anulada_em timestamptz
);
create index if not exists contagens_inv_idx on public.contagens (inventario_id, lido_em);

create table if not exists public.assinaturas (
  id text primary key,
  inventario_id text not null references public.inventarios(id) on delete cascade,
  rodada int not null default 1,
  usuario_id uuid,
  usuario_nome text,
  assinado_em timestamptz not null default now(),
  imagem text,
  lat double precision,
  lng double precision,
  qtd_leituras int
);

create table if not exists public.auditoria (
  id uuid primary key default gen_random_uuid(),
  ts timestamptz not null default now(),
  usuario_id uuid,
  usuario_nome text,
  acao text,
  detalhe text
);

create or replace view public.vw_resumo_materiais with (security_invoker = true) as
  select centro, deposito, count(*)::int as itens from public.materiais group by centro, deposito;

-- ---------- quem é quem (usado pelas regras de acesso) ----------
create or replace function public.meu_papel() returns text
  language sql stable security definer set search_path = public as
$$ select papel from public.perfis where id = auth.uid() and ativo $$;

create or replace function public.eh_ativo() returns boolean
  language sql stable security definer set search_path = public as
$$ select coalesce((select ativo from public.perfis where id = auth.uid()), false) $$;

create or replace function public.eh_admin() returns boolean
  language sql stable security definer set search_path = public as
$$ select coalesce(public.meu_papel() = 'admin', false) $$;

-- ---------- cria o perfil quando a pessoa faz o "Primeiro acesso" ----------
create or replace function public.novo_usuario() returns trigger
  language plpgsql security definer set search_path = public as
$$
declare
  pre public.equipe_previa%rowtype;
  primeiro boolean;
begin
  select * into pre from public.equipe_previa where lower(email) = lower(new.email);
  select not exists (select 1 from public.perfis where papel = 'admin')
     and not exists (select 1 from public.equipe_previa where papel = 'admin') into primeiro;
  insert into public.perfis (id, nome, email, papel, ativo)
  values (
    new.id,
    coalesce(nullif(new.raw_user_meta_data->>'nome', ''), pre.nome, split_part(new.email, '@', 1)),
    lower(new.email),
    case when primeiro then 'admin' when pre.email is not null then pre.papel else 'contador' end,
    primeiro -- todos os outros esperam a aprovação de um administrador
  )
  on conflict (id) do nothing;
  if pre.email is not null then delete from public.equipe_previa where email = pre.email; end if;
  return new;
end
$$;

drop trigger if exists ao_criar_usuario on auth.users;
create trigger ao_criar_usuario after insert on auth.users
  for each row execute function public.novo_usuario();

-- ---------- regras de acesso ----------
alter table public.perfis enable row level security;
alter table public.equipe_previa enable row level security;
alter table public.inventarios enable row level security;
alter table public.materiais enable row level security;
alter table public.contagens enable row level security;
alter table public.assinaturas enable row level security;
alter table public.auditoria enable row level security;

drop policy if exists perfis_ler on public.perfis;
create policy perfis_ler on public.perfis for select to authenticated using (id = auth.uid() or public.eh_admin());
drop policy if exists perfis_admin on public.perfis;
create policy perfis_admin on public.perfis for update to authenticated using (public.eh_admin()) with check (public.eh_admin());

drop policy if exists previa_admin on public.equipe_previa;
create policy previa_admin on public.equipe_previa for all to authenticated using (public.eh_admin()) with check (public.eh_admin());

drop policy if exists inv_ler on public.inventarios;
create policy inv_ler on public.inventarios for select to authenticated using (public.eh_ativo());
drop policy if exists inv_incluir on public.inventarios;
create policy inv_incluir on public.inventarios for insert to authenticated with check (public.eh_admin());
drop policy if exists inv_alterar on public.inventarios;
create policy inv_alterar on public.inventarios for update to authenticated using (public.eh_admin()) with check (public.eh_admin());

drop policy if exists mat_ler on public.materiais;
create policy mat_ler on public.materiais for select to authenticated using (public.eh_ativo());
drop policy if exists mat_incluir on public.materiais;
create policy mat_incluir on public.materiais for insert to authenticated with check (public.eh_admin());
drop policy if exists mat_apagar on public.materiais;
create policy mat_apagar on public.materiais for delete to authenticated using (public.eh_admin());

drop policy if exists cont_ler on public.contagens;
create policy cont_ler on public.contagens for select to authenticated using (public.eh_ativo());
drop policy if exists cont_incluir on public.contagens;
create policy cont_incluir on public.contagens for insert to authenticated
  with check (usuario_id = auth.uid() and public.meu_papel() in ('admin', 'contador'));
drop policy if exists cont_anular on public.contagens;
create policy cont_anular on public.contagens for update to authenticated using (public.eh_admin()) with check (public.eh_admin());

drop policy if exists ass_ler on public.assinaturas;
create policy ass_ler on public.assinaturas for select to authenticated using (public.eh_ativo());
drop policy if exists ass_incluir on public.assinaturas;
create policy ass_incluir on public.assinaturas for insert to authenticated
  with check (usuario_id = auth.uid() and public.meu_papel() in ('admin', 'contador'));

drop policy if exists aud_ler on public.auditoria;
create policy aud_ler on public.auditoria for select to authenticated using (public.eh_admin());
drop policy if exists aud_incluir on public.auditoria;
create policy aud_incluir on public.auditoria for insert to authenticated with check (usuario_id is null or usuario_id = auth.uid());

-- nada apaga contagens, assinaturas ou auditoria pelo aplicativo: erros são anulados com motivo
grant select on public.vw_resumo_materiais to authenticated;

-- as funções de regra só valem para quem entrou; a do cadastro só roda pelo gatilho
revoke execute on function public.meu_papel(), public.eh_ativo(), public.eh_admin(), public.novo_usuario() from public, anon;
revoke execute on function public.novo_usuario() from authenticated;
grant execute on function public.meu_papel(), public.eh_ativo(), public.eh_admin() to authenticated;
