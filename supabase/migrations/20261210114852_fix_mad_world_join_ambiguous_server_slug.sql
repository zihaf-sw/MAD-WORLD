create or replace function public.mad_world_join(p_server_slug text, p_nickname text)
returns table(lobby_id uuid, server_slug text, player_count bigint, recruitment_deadline timestamptz)
language plpgsql security definer set search_path = pg_catalog, public
as $$
declare
  v_user uuid := auth.uid();
  v_lobby uuid;
  v_capacity integer;
  v_deadline timestamptz;
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  if char_length(trim(p_nickname)) not between 1 and 20 then raise exception 'Nickname must be 1-20 characters'; end if;
  if p_server_slug <> 'genesis' then raise exception 'Only WORLD 01 is currently open'; end if;
  select s.capacity into v_capacity from public.mad_world_servers as s where s.slug=p_server_slug;
  if v_capacity is null then raise exception 'Unknown server'; end if;

  select l.id into v_lobby from public.mad_world_lobbies as l
    where l.server_slug=p_server_slug and l.status in ('waiting','running') for update;
  if v_lobby is null then
    insert into public.mad_world_lobbies(server_slug,recruitment_deadline)
      values(p_server_slug,now()+interval '30 seconds') returning id into v_lobby;
  end if;
  select l.recruitment_deadline into v_deadline from public.mad_world_lobbies as l where l.id=v_lobby;

  insert into public.mad_world_players(lobby_id,user_id,nickname)
    select v_lobby,v_user,trim(p_nickname)
    where (select count(*) from public.mad_world_players as mp where mp.lobby_id=v_lobby) < v_capacity
  on conflict (lobby_id,user_id) do update set nickname=excluded.nickname;
  if not exists(select 1 from public.mad_world_players as mp where mp.lobby_id=v_lobby and mp.user_id=v_user) then
    raise exception 'Server is full';
  end if;
  return query select v_lobby,p_server_slug,
    (select count(*) from public.mad_world_players as mp where mp.lobby_id=v_lobby),v_deadline;
end;
$$;
