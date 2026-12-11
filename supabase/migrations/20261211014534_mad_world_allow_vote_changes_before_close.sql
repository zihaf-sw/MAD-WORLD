-- Keep one ballot per player and accept changes only during its server-side window.
create or replace function public.mad_world_submit_vote(p_lobby_id uuid, p_round integer, p_choice text)
returns void language plpgsql security definer set search_path = pg_catalog
as $$
declare
  v_user uuid := auth.uid();
  v_lobby public.mad_world_lobbies%rowtype;
  v_elapsed numeric;
  v_opens_at integer;
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  if p_choice is null or p_choice not in ('pass', 'compromise', 'reject') then raise exception 'Invalid choice'; end if;
  if not exists (select 1 from public.mad_world_players p where p.lobby_id = p_lobby_id and p.user_id = v_user) then
    raise exception 'Join the world before voting';
  end if;
  v_lobby := mad_world_internal.advance_lobby(p_lobby_id);
  if v_lobby.status = 'running' and not exists (
    select 1 from public.mad_world_players p
    where p.lobby_id=p_lobby_id and p.user_id=v_user and p.admitted_to_match
  ) then raise exception 'Match already in progress'; end if;
  if v_lobby.status <> 'running' or v_lobby.started_at is null then raise exception 'The world has not started'; end if;
  v_elapsed := extract(epoch from clock_timestamp() - v_lobby.started_at);
  if p_round is null or p_round not between 1 and 46 then raise exception 'Voting is closed for this bill'; end if;
  v_opens_at := v_lobby.investment_seconds + (p_round - 1) * v_lobby.round_seconds;
  if v_elapsed < v_opens_at or v_elapsed >= v_opens_at + v_lobby.ballot_seconds then
    raise exception 'Voting is closed for this bill';
  end if;

  insert into public.mad_world_votes as ballot (lobby_id, user_id, round_number, choice)
  values (p_lobby_id, v_user, p_round, p_choice)
  on conflict (lobby_id, user_id, round_number)
  do update set choice = excluded.choice, updated_at = clock_timestamp()
  where ballot.choice is distinct from excluded.choice;
end;
$$;

