-- Calendário da Campanha (D&D) — rode este arquivo inteiro no Supabase > SQL Editor.

-- 1) Tabelas ---------------------------------------------------------------
create table if not exists public.participants (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(btrim(name)) between 2 and 30),
  created_at timestamptz not null default now()
);
-- nomes únicos sem diferenciar maiúsculas/minúsculas
create unique index if not exists participants_name_unique on public.participants (lower(btrim(name)));

-- Código de edição (guardado só como hash). Tabela sem nenhuma política: o navegador nunca lê.
create table if not exists public.participant_secrets (
  participant_id uuid primary key references public.participants(id) on delete cascade,
  code_hash text not null
);

-- Uma linha por participante e dia. A chave primária impede duplicados.
-- Dia sem linha = "não respondeu".
create table if not exists public.availability (
  participant_id uuid not null references public.participants(id) on delete cascade,
  day smallint not null check (day between 1 and 31),
  status text not null check (status in ('available','unavailable','maybe')),
  updated_at timestamptz not null default now(),
  primary key (participant_id, day)
);

-- 2) RLS: leitura pública, nenhuma escrita direta -----------------------------
alter table public.participants enable row level security;
alter table public.participant_secrets enable row level security;
alter table public.availability enable row level security;

drop policy if exists "leitura publica" on public.participants;
drop policy if exists "leitura publica" on public.availability;
create policy "leitura publica" on public.participants for select to anon, authenticated using (true);
create policy "leitura publica" on public.availability for select to anon, authenticated using (true);

revoke all on public.participants, public.availability, public.participant_secrets from anon, authenticated;
grant select on public.participants, public.availability to anon, authenticated;

-- 3) Funções: toda escrita passa por aqui e exige o código de edição ----------
create or replace function public.hash_code(p_code text) returns text
language sql immutable as $$
  select encode(sha256(convert_to(upper(regexp_replace(coalesce(p_code,''), '[^A-Za-z0-9]', '', 'g')), 'utf8')), 'hex');
$$;
revoke all on function public.hash_code(text) from public, anon, authenticated;

create or replace function public.create_participant(p_name text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_id uuid; v_code text; v_name text := btrim(coalesce(p_name,''));
begin
  if char_length(v_name) not between 2 and 30 then raise exception 'nome_invalido'; end if;
  if (select count(*) from participants) >= 40 then raise exception 'campanha_cheia'; end if;
  if exists (select 1 from participants where lower(btrim(name)) = lower(v_name)) then raise exception 'nome_em_uso'; end if;
  v_code := upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 12));
  insert into participants(name) values (v_name) returning id into v_id;
  insert into participant_secrets(participant_id, code_hash) values (v_id, hash_code(v_code));
  return jsonb_build_object('id', v_id, 'code', v_code);
end $$;

create or replace function public.login_participant(p_name text, p_code text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare r record;
begin
  select p.id, p.name into r
    from participants p join participant_secrets s on s.participant_id = p.id
   where lower(btrim(p.name)) = lower(btrim(coalesce(p_name,''))) and s.code_hash = hash_code(p_code);
  if not found then raise exception 'codigo_invalido'; end if;
  return jsonb_build_object('id', r.id, 'name', r.name);
end $$;

-- p_status = null (ou '') remove a marcação do dia.
create or replace function public.set_availability(p_participant_id uuid, p_code text, p_day int, p_status text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not exists (select 1 from participant_secrets where participant_id = p_participant_id and code_hash = hash_code(p_code)) then
    raise exception 'codigo_invalido';
  end if;
  if p_day not between 1 and 31 then raise exception 'dia_invalido'; end if;
  if p_status is null or p_status = '' then
    delete from availability where participant_id = p_participant_id and day = p_day;
  elsif p_status in ('available','unavailable','maybe') then
    insert into availability(participant_id, day, status) values (p_participant_id, p_day, p_status)
    on conflict (participant_id, day) do update set status = excluded.status, updated_at = now();
  else
    raise exception 'status_invalido';
  end if;
end $$;

revoke all on function public.create_participant(text), public.login_participant(text, text), public.set_availability(uuid, text, int, text) from public;
grant execute on function public.create_participant(text), public.login_participant(text, text), public.set_availability(uuid, text, int, text) to anon, authenticated;

-- 4) Realtime (se der erro "already member of publication", ignore: já estava ativo)
alter publication supabase_realtime add table public.participants, public.availability;
