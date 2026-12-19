-- APOSTILA 2027 — servidor de cadastros (Supabase, plano gratuito)
-- Como ativar (5 minutos, uma vez só):
-- 1) Crie conta em supabase.com e um projeto novo (ex.: apostila-2027)
-- 2) No projeto: SQL Editor > New query > cole TODO este arquivo > Run
-- 3) Em Settings > API, copie a Project URL e a chave anon/public
-- 4) Envie essas duas informações para o Muse preencher no app e gerar o APK novo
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

create table if not exists public.a27_admin (id int primary key, admin_hash text not null);
alter table public.a27_admin enable row level security;
insert into public.a27_admin (id, admin_hash)
values (1, '6a254772f728496eb61e38069c1d68249a7c37eb01482b084e17ae70171e30e1')
on conflict (id) do update set admin_hash = excluded.admin_hash;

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

create or replace function public.a27_admin_list(p_admin_hash text)
returns table(email text, blocked boolean, created_at timestamptz, last_login timestamptz)
language plpgsql security definer set search_path = public as $$
begin
  if not exists (select 1 from a27_admin where admin_hash = p_admin_hash) then
    raise exception 'admin invalido';
  end if;
  return query select a.email, a.blocked, a.created_at, a.last_login
               from a27_accounts a order by a.created_at;
end $$;

create or replace function public.a27_admin_action(p_admin_hash text, p_email text, p_action text, p_new_hash text)
returns text language plpgsql security definer set search_path = public as $$
begin
  if not exists (select 1 from a27_admin where admin_hash = p_admin_hash) then
    raise exception 'admin invalido';
  end if;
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

grant execute on function public.a27_register(text,text,text) to anon;
grant execute on function public.a27_login(text,text,text) to anon;
grant execute on function public.a27_admin_list(text) to anon;
grant execute on function public.a27_admin_action(text,text,text,text) to anon;
