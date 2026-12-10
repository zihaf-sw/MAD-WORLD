-- MAD WORLD isolated schema objects in the existing Supabase project.
create table if not exists public.mad_world_servers (
  slug text primary key check (slug in ('genesis','nexus','area51','utopia','chaos')),
  name text not null,
  capacity integer not null default 50 check (capacity between 15 and 50),
  created_at timestamptz not null default now()
);

insert into public.mad_world_servers (slug,name) values
  ('genesis','GENESIS'), ('nexus','NEXUS'), ('area51','AREA 51'), ('utopia','UTOPIA'), ('chaos','CHAOS')
on conflict (slug) do nothing;

create table if not exists public.mad_world_lobbies (
  id uuid primary key default gen_random_uuid(),
  server_slug text not null references public.mad_world_servers(slug),
  status text not null default 'waiting' check (status in ('waiting','running','finished')),
  round_number integer not null default 0 check (round_number >= 0),
  happiness integer not null default 50 check (happiness between -150 and 150),
  created_at timestamptz not null default now()
);
create unique index if not exists mad_world_one_open_lobby_per_server
  on public.mad_world_lobbies(server_slug) where status in ('waiting','running');

create table if not exists public.mad_world_players (
  lobby_id uuid not null references public.mad_world_lobbies(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  nickname text not null check (char_length(nickname) between 1 and 20),
  cash bigint not null default 1000000 check (cash >= 0),
  joined_at timestamptz not null default now(),
  primary key (lobby_id,user_id)
);
create index if not exists mad_world_players_lobby_idx on public.mad_world_players(lobby_id);

create table if not exists public.mad_world_private_roles (
  lobby_id uuid not null references public.mad_world_lobbies(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  role_id text not null check (role_id in ('alien','ai_robot','happiness_evangelist','berserker','industrial_spy','balance_advocate','general_investor')),
  assigned_at timestamptz not null default now(),
  primary key (lobby_id,user_id)
);

create table if not exists public.mad_world_votes (
  lobby_id uuid not null references public.mad_world_lobbies(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  round_number integer not null check (round_number > 0),
  choice text not null check (choice in ('pass','compromise','reject')),
  updated_at timestamptz not null default now(),
  primary key (lobby_id,user_id,round_number)
);

alter table public.mad_world_servers enable row level security;
alter table public.mad_world_lobbies enable row level security;
alter table public.mad_world_players enable row level security;
alter table public.mad_world_private_roles enable row level security;
alter table public.mad_world_votes enable row level security;

drop policy if exists mad_world_servers_read on public.mad_world_servers;
create policy mad_world_servers_read on public.mad_world_servers
  for select to anon, authenticated using (true);

drop policy if exists mad_world_lobbies_read on public.mad_world_lobbies;
create policy mad_world_lobbies_read on public.mad_world_lobbies
  for select to anon, authenticated using (true);

drop policy if exists mad_world_players_read on public.mad_world_players;
create policy mad_world_players_read on public.mad_world_players
  for select to authenticated using (true);

drop policy if exists mad_world_own_role_read on public.mad_world_private_roles;
create policy mad_world_own_role_read on public.mad_world_private_roles
  for select to authenticated using (user_id = (select auth.uid()));

drop policy if exists mad_world_own_vote_read on public.mad_world_votes;
create policy mad_world_own_vote_read on public.mad_world_votes
  for select to authenticated using (user_id = (select auth.uid()));

create or replace function public.mad_world_join(p_server_slug text, p_nickname text)
returns table(lobby_id uuid, server_slug text, player_count bigint)
language plpgsql security definer set search_path = pg_catalog, public
as $$
declare
  v_user uuid := auth.uid();
  v_lobby uuid;
  v_capacity integer;
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  if char_length(trim(p_nickname)) not between 1 and 20 then raise exception 'Nickname must be 1-20 characters'; end if;
  select capacity into v_capacity from public.mad_world_servers where slug=p_server_slug;
  if v_capacity is null then raise exception 'Unknown server'; end if;

  select id into v_lobby from public.mad_world_lobbies
    where server_slug=p_server_slug and status in ('waiting','running');
  if v_lobby is null then
    begin
      insert into public.mad_world_lobbies(server_slug) values (p_server_slug) returning id into v_lobby;
    exception when unique_violation then
      select id into v_lobby from public.mad_world_lobbies
        where server_slug=p_server_slug and status in ('waiting','running');
    end;
  end if;

  insert into public.mad_world_players(lobby_id,user_id,nickname)
    select v_lobby,v_user,trim(p_nickname)
    where (select count(*) from public.mad_world_players where mad_world_players.lobby_id=v_lobby) < v_capacity
  on conflict (lobby_id,user_id) do update set nickname=excluded.nickname;
  if not exists(select 1 from public.mad_world_players where mad_world_players.lobby_id=v_lobby and mad_world_players.user_id=v_user) then
    raise exception 'Server is full';
  end if;
  return query select v_lobby,p_server_slug,(select count(*) from public.mad_world_players where mad_world_players.lobby_id=v_lobby);
end;
$$;

create or replace function public.mad_world_draw_role(p_lobby_id uuid)
returns text
language plpgsql security definer set search_path = pg_catalog, public
as $$
declare
  v_user uuid := auth.uid();
  v_role text;
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  if not exists(select 1 from public.mad_world_players where lobby_id=p_lobby_id and user_id=v_user) then
    raise exception 'Join the lobby before drawing a role';
  end if;
  insert into public.mad_world_private_roles(lobby_id,user_id,role_id)
  values (p_lobby_id,v_user,
    (array['alien','ai_robot','happiness_evangelist','berserker','industrial_spy','balance_advocate','general_investor'])[1+floor(random()*7)::int])
  on conflict (lobby_id,user_id) do nothing;
  select role_id into v_role from public.mad_world_private_roles where lobby_id=p_lobby_id and user_id=v_user;
  return v_role;
end;
$$;

create or replace function public.mad_world_submit_vote(p_lobby_id uuid,p_round integer,p_choice text)
returns void
language plpgsql security definer set search_path = pg_catalog, public
as $$
declare v_user uuid := auth.uid();
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  if p_choice not in ('pass','compromise','reject') then raise exception 'Invalid choice'; end if;
  if not exists(select 1 from public.mad_world_players where lobby_id=p_lobby_id and user_id=v_user) then
    raise exception 'Join the lobby before voting';
  end if;
  insert into public.mad_world_votes(lobby_id,user_id,round_number,choice)
    values(p_lobby_id,v_user,p_round,p_choice)
  on conflict(lobby_id,user_id,round_number) do update set choice=excluded.choice,updated_at=now();
end;
$$;

revoke all on function public.mad_world_join(text,text) from public;
revoke all on function public.mad_world_draw_role(uuid) from public;
revoke all on function public.mad_world_submit_vote(uuid,integer,text) from public;
grant execute on function public.mad_world_join(text,text) to authenticated;
grant execute on function public.mad_world_draw_role(uuid) to authenticated;
grant execute on function public.mad_world_submit_vote(uuid,integer,text) to authenticated;

do $$
begin
  if exists(select 1 from pg_publication where pubname='supabase_realtime') then
    begin
      execute 'alter publication supabase_realtime add table public.mad_world_lobbies, public.mad_world_players';
    exception when duplicate_object then null;
    end;
  end if;
end $$;

