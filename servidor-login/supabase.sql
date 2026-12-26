-- APOSTILA 2027 — servidor de cadastros (Supabase, plano gratuito)
-- Como ativar (5 minutos, uma vez só):
-- 1) Crie conta em supabase.com e um projeto novo (ex.: apostila-2027)
-- 2) No projeto: SQL Editor > New query > cole TODO este arquivo > Run
-- 3) Em Settings > API, copie a Project URL e a chave anon/public
-- 4) Rode a linha do ÚLTIMO PASSO (fim do arquivo) para criar a senha do Admin
-- A chave anon pode ficar no app: quem protege os dados são as funções abaixo.
-- Senhas nunca são guardadas em texto puro, só o hash SHA-256.

create table if not exists public.a27_accounts (
  email text primary key,
  pass_hash text not null,
  device_id text,
  blocked boolean not null default false,
  created_at timestamptz not null default now(),
  last_login timestamptz
);
alter table public.a27_accounts enable row level security;
-- sem policies: ninguém acessa a tabela direto, só pelas funções

-- A senha do Admin NÃO fica no app nem neste arquivo: só o hash bcrypt, no banco.
create extension if not exists pgcrypto with schema extensions;
create table if not exists public.a27_admin (id int primary key, admin_hash text not null);
alter table public.a27_admin enable row level security;
-- apaga o hash antigo (SHA-256), que ficou público no app e no GitHub
delete from public.a27_admin where admin_hash not like '$2%';
create table if not exists public.a27_admin_fail (at timestamptz not null default now());
alter table public.a27_admin_fail enable row level security;

create or replace function public.a27_register(p_email text, p_hash text, p_device text)
returns text language plpgsql security definer set search_path = public as $$
begin
  if exists (select 1 from a27_accounts where email = lower(p_email)) then return 'exists'; end if;
  insert into a27_accounts(email, pass_hash, device_id, last_login)
  values (lower(p_email), p_hash, p_device, now());
  return 'ok';
end $$;

create or replace function public.a27_login(p_email text, p_hash text, p_device text)
returns text language plpgsql security definer set search_path = public as $$
declare a a27_accounts%rowtype;
begin
  select * into a from a27_accounts where email = lower(p_email);
  if not found or a.pass_hash <> p_hash then return 'invalid'; end if;
  if a.blocked then return 'blocked'; end if;
  -- senha certa = mesma conta: atualiza o aparelho vinculado (baixar/atualizar nao bloqueia)
  update a27_accounts set device_id = p_device, last_login = now() where email = a.email;
  return 'ok';
end $$;

-- remove as funções antigas, que aceitavam o hash público
drop function if exists public.a27_admin_list(text);
drop function if exists public.a27_admin_action(text,text,text,text);

-- confere a senha do Admin; 10 erros em 15 minutos travam as tentativas
create or replace function public.a27_admin_check(p_pass text)
returns text language plpgsql security definer set search_path = public, extensions as $$
declare h text;
begin
  lock table a27_admin_fail in exclusive mode; -- impede tentativas em paralelo
  delete from a27_admin_fail where at < now() - interval '15 minutes';
  if (select count(*) from a27_admin_fail) >= 10 then return 'locked'; end if;
  select admin_hash into h from a27_admin where id = 1;
  if h is null then return 'unset'; end if;
  if p_pass is null or crypt(p_pass, h) <> h then
    insert into a27_admin_fail default values;
    return 'invalid';
  end if;
  return 'ok';
end $$;

create function public.a27_admin_list(p_admin_pass text)
returns json language plpgsql security definer set search_path = public as $$
declare st text := a27_admin_check(p_admin_pass);
begin
  if st <> 'ok' then return json_build_object('status', st); end if;
  return json_build_object('status', 'ok', 'rows', coalesce((
    select json_agg(json_build_object('email', email, 'blocked', blocked,
             'created_at', created_at, 'last_login', last_login) order by created_at)
    from a27_accounts), '[]'::json));
end $$;

create function public.a27_admin_action(p_admin_pass text, p_email text, p_action text, p_new_hash text)
returns text language plpgsql security definer set search_path = public as $$
declare st text := a27_admin_check(p_admin_pass);
begin
  if st <> 'ok' then return st; end if;
  if p_action = 'block' then
    update a27_accounts set blocked = not blocked where email = lower(p_email);
  elsif p_action = 'reset' then
    update a27_accounts set pass_hash = p_new_hash where email = lower(p_email);
  elsif p_action = 'unbind' then
    update a27_accounts set device_id = null where email = lower(p_email);
  elsif p_action = 'delete' then
    delete from a27_accounts where email = lower(p_email);
  else
    return 'acao invalida';
  end if;
  return 'ok';
end $$;

revoke execute on function public.a27_admin_check(text) from public, anon, authenticated;
grant execute on function public.a27_register(text,text,text) to anon;
grant execute on function public.a27_login(text,text,text) to anon;
grant execute on function public.a27_admin_list(text) to anon;
grant execute on function public.a27_admin_action(text,text,text,text) to anon;

-- ÚLTIMO PASSO (só no SQL Editor, nunca salve a senha em arquivo):
-- troque SUA-SENHA-NOVA por uma senha longa, tire os dois traços e rode a linha.
-- insert into public.a27_admin values (1, extensions.crypt('SUA-SENHA-NOVA', extensions.gen_salt('bf',10))) on conflict (id) do update set admin_hash = excluded.admin_hash;
