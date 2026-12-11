-- Live single-world MVP: server-authoritative clocks, votes, prices and trades.
alter table public.mad_world_lobbies
  add column if not exists recruitment_deadline timestamptz,
  add column if not exists started_at timestamptz,
  add column if not exists market jsonb not null default '{"HUMN":12400,"HAPP":9800,"CATX":17600,"TERRA":22400,"DREAM":8100,"BANK":15300}'::jsonb,
  add column if not exists last_settled_round integer not null default 0,
  add column if not exists last_result jsonb;

alter table public.mad_world_players
  add column if not exists holdings jsonb not null default '{}'::jsonb;

drop policy if exists mad_world_players_read on public.mad_world_players;
drop policy if exists mad_world_own_player_read on public.mad_world_players;
create policy mad_world_own_player_read on public.mad_world_players
  for select to authenticated using (user_id=(select auth.uid()));

create or replace function public.mad_world_get_roster(p_lobby_id uuid)
returns table(user_id uuid,nickname text,joined_at timestamptz)
language plpgsql security definer set search_path=pg_catalog,public
as $$
begin
  if auth.uid() is null then raise exception 'Authentication required'; end if;
  if not exists(select 1 from public.mad_world_players where lobby_id=p_lobby_id and user_id=auth.uid()) then raise exception 'Join the world first'; end if;
  return query select p.user_id,p.nickname,p.joined_at from public.mad_world_players p where p.lobby_id=p_lobby_id order by p.joined_at;
end;
$$;

drop function if exists public.mad_world_join(text,text);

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
  select capacity into v_capacity from public.mad_world_servers where slug=p_server_slug;
  if v_capacity is null then raise exception 'Unknown server'; end if;

  select id into v_lobby from public.mad_world_lobbies
    where server_slug=p_server_slug and status in ('waiting','running') for update;
  if v_lobby is null then
    insert into public.mad_world_lobbies(server_slug,recruitment_deadline)
      values(p_server_slug,now()+interval '30 seconds') returning id into v_lobby;
  end if;
  select recruitment_deadline into v_deadline from public.mad_world_lobbies where id=v_lobby;

  insert into public.mad_world_players(lobby_id,user_id,nickname)
    select v_lobby,v_user,trim(p_nickname)
    where (select count(*) from public.mad_world_players where mad_world_players.lobby_id=v_lobby) < v_capacity
  on conflict (lobby_id,user_id) do update set nickname=excluded.nickname;
  if not exists(select 1 from public.mad_world_players where mad_world_players.lobby_id=v_lobby and mad_world_players.user_id=v_user) then
    raise exception 'Server is full';
  end if;
  return query select v_lobby,p_server_slug,(select count(*) from public.mad_world_players where mad_world_players.lobby_id=v_lobby),v_deadline;
end;
$$;

create or replace function public.mad_world_submit_vote(p_lobby_id uuid,p_round integer,p_choice text)
returns void language plpgsql security definer set search_path = pg_catalog, public
as $$
declare v_user uuid:=auth.uid(); v_start timestamptz; v_status text; v_elapsed numeric;
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  if p_choice not in ('pass','compromise','reject') then raise exception 'Invalid choice'; end if;
  if not exists(select 1 from public.mad_world_players where lobby_id=p_lobby_id and user_id=v_user) then raise exception 'Join the world before voting'; end if;
  select started_at,status into v_start,v_status from public.mad_world_lobbies where id=p_lobby_id for update;
  if v_status <> 'running' or v_start is null then raise exception 'The world has not started'; end if;
  v_elapsed:=extract(epoch from now()-v_start);
  if p_round not between 1 and 46 or v_elapsed < 10+(p_round-1)*6 or v_elapsed >= 15+(p_round-1)*6 then
    raise exception 'Voting is closed for this bill';
  end if;
  insert into public.mad_world_votes(lobby_id,user_id,round_number,choice)
    values(p_lobby_id,v_user,p_round,p_choice)
  on conflict(lobby_id,user_id,round_number) do update set choice=excluded.choice,updated_at=now();
end;
$$;

create or replace function public.mad_world_get_game_state(p_lobby_id uuid)
returns jsonb language plpgsql security definer set search_path = pg_catalog, public
as $$
declare
  v_user uuid:=auth.uid(); v_lobby public.mad_world_lobbies%rowtype; v_elapsed numeric;
  v_resolve integer; v_round integer; v_choice text; v_delta integer; v_market jsonb;
  v_cash bigint; v_holdings jsonb; v_vote text; v_count bigint;
  v_deadline timestamptz; v_results jsonb;
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  if not exists(select 1 from public.mad_world_players where lobby_id=p_lobby_id and user_id=v_user) then raise exception 'Join the world first'; end if;
  select * into v_lobby from public.mad_world_lobbies where id=p_lobby_id for update;
  if v_lobby.status='waiting' and coalesce(v_lobby.recruitment_deadline,v_lobby.created_at+interval '30 seconds') <= now() then
    update public.mad_world_lobbies set status='running',started_at=coalesce(recruitment_deadline,created_at+interval '30 seconds'),round_number=0
      where id=p_lobby_id returning * into v_lobby;
  end if;
  if v_lobby.status='running' and v_lobby.started_at is not null then
    v_elapsed:=extract(epoch from now()-v_lobby.started_at);
    v_resolve:=least(46,greatest(0,floor((v_elapsed-10)/6)::integer));
    for v_round in (v_lobby.last_settled_round+1)..v_resolve loop
      select choice into v_choice from (
        select choice,count(*) as tally from public.mad_world_votes
          where lobby_id=p_lobby_id and round_number=v_round group by choice
        order by tally desc, random() limit 1
      ) totals;
      if v_choice is null then v_choice:=(array['pass','compromise','reject'])[1+floor(random()*3)::int]; end if;
      v_delta:=case v_choice when 'pass' then 6 when 'compromise' then 1 else -5 end;
      update public.mad_world_lobbies set happiness=greatest(-150,least(150,happiness+v_delta)),
        round_number=v_round,last_settled_round=v_round,
        market=jsonb_build_object(
          'HUMN',greatest(100,round((market->>'HUMN')::numeric*(1+case v_choice when 'pass' then .012 when 'reject' then -.008 else .002 end))::bigint),
          'HAPP',greatest(100,round((market->>'HAPP')::numeric*(1+case v_choice when 'pass' then .018 when 'reject' then -.012 else .003 end))::bigint),
          'CATX',greatest(100,round((market->>'CATX')::numeric*(1+case v_choice when 'pass' then -.004 when 'reject' then .006 else .001 end))::bigint),
          'TERRA',greatest(100,round((market->>'TERRA')::numeric*(1+case v_choice when 'pass' then .009 when 'reject' then -.006 else .002 end))::bigint),
          'DREAM',greatest(100,round((market->>'DREAM')::numeric*(1+case v_choice when 'pass' then .004 when 'reject' then -.003 else .001 end))::bigint),
          'BANK',greatest(100,round((market->>'BANK')::numeric*(1+case v_choice when 'pass' then .003 when 'reject' then .008 else .002 end))::bigint)
        ), last_result=jsonb_build_object('round',v_round,'choice',v_choice,'happiness_change',v_delta)
        where id=p_lobby_id returning market into v_market;
      v_choice:=null;
    end loop;
    select * into v_lobby from public.mad_world_lobbies where id=p_lobby_id;
    if v_elapsed>=300 then
      update public.mad_world_lobbies set status='finished' where id=p_lobby_id returning * into v_lobby;
    end if;
  end if;
  select cash,holdings into v_cash,v_holdings from public.mad_world_players where lobby_id=p_lobby_id and user_id=v_user;
  select choice into v_vote from public.mad_world_votes where lobby_id=p_lobby_id and user_id=v_user and round_number=v_lobby.round_number+1;
  if v_lobby.status='waiting' then v_deadline:=coalesce(v_lobby.recruitment_deadline,v_lobby.created_at+interval '30 seconds');
  elsif v_lobby.status='running' then v_deadline:=v_lobby.started_at+make_interval(secs=>10+(v_lobby.round_number)*6+5);
  end if;
  if v_lobby.status='finished' then
    select jsonb_agg(jsonb_build_object('nickname',p.nickname,'cash',p.cash,'holdings',p.holdings,'role',r.role_id)
      order by p.cash desc) into v_results from public.mad_world_players p
      left join public.mad_world_private_roles r on r.lobby_id=p.lobby_id and r.user_id=p.user_id where p.lobby_id=p_lobby_id;
  end if;
  select count(*) into v_count from public.mad_world_players where lobby_id=p_lobby_id;
  return jsonb_build_object('id',v_lobby.id,'status',v_lobby.status,'server_now',now(),'player_count',v_count,'recruitment_deadline',v_lobby.recruitment_deadline,
    'started_at',v_lobby.started_at,'ends_at',case when v_lobby.started_at is not null then v_lobby.started_at+interval '300 seconds' end,
    'vote_deadline',v_deadline,'round_number',v_lobby.round_number,'happiness',v_lobby.happiness,'market',v_lobby.market,
    'voting_open',coalesce(v_lobby.status='running' and extract(epoch from now()-v_lobby.started_at)>=10+v_lobby.round_number*6 and extract(epoch from now()-v_lobby.started_at)<15+v_lobby.round_number*6,false),
    'last_result',v_lobby.last_result,'my_vote',v_vote,'cash',v_cash,'holdings',v_holdings,'results',v_results);
end;
$$;

create or replace function public.mad_world_trade(p_lobby_id uuid,p_ticker text,p_quantity integer,p_side text)
returns jsonb language plpgsql security definer set search_path = pg_catalog, public
as $$
declare v_user uuid:=auth.uid(); v_lobby public.mad_world_lobbies%rowtype; v_player public.mad_world_players%rowtype;
  v_price bigint; v_owned integer; v_total bigint;
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  if p_ticker not in ('HUMN','HAPP','CATX','TERRA','DREAM','BANK') or p_quantity not between 1 and 10000 or p_side not in ('buy','sell') then raise exception 'Invalid order'; end if;
  select * into v_lobby from public.mad_world_lobbies where id=p_lobby_id for update;
  if v_lobby.status<>'running' then raise exception 'Trading is only available during a live match'; end if;
  select * into v_player from public.mad_world_players where lobby_id=p_lobby_id and user_id=v_user for update;
  if not found then raise exception 'Join the world first'; end if;
  v_price:=(v_lobby.market->>p_ticker)::bigint; v_total:=v_price*p_quantity;
  v_owned:=coalesce((v_player.holdings->>p_ticker)::integer,0);
  if p_side='buy' then
    if v_player.cash<v_total then raise exception 'Not enough cash'; end if;
    update public.mad_world_players set cash=cash-v_total,holdings=jsonb_set(holdings,array[p_ticker],to_jsonb(v_owned+p_quantity),true)
      where lobby_id=p_lobby_id and user_id=v_user returning * into v_player;
  else
    if v_owned<p_quantity then raise exception 'Not enough shares'; end if;
    update public.mad_world_players set cash=cash+v_total,holdings=jsonb_set(holdings,array[p_ticker],to_jsonb(v_owned-p_quantity),true)
      where lobby_id=p_lobby_id and user_id=v_user returning * into v_player;
  end if;
  return jsonb_build_object('cash',v_player.cash,'holdings',v_player.holdings,'price',v_price,'market',v_lobby.market);
end;
$$;

revoke all on function public.mad_world_join(text,text) from public, anon;
revoke all on function public.mad_world_submit_vote(uuid,integer,text) from public, anon;
revoke all on function public.mad_world_get_game_state(uuid) from public, anon;
revoke all on function public.mad_world_trade(uuid,text,integer,text) from public, anon;
revoke all on function public.mad_world_get_roster(uuid) from public, anon;
grant execute on function public.mad_world_join(text,text) to authenticated;
grant execute on function public.mad_world_submit_vote(uuid,integer,text) to authenticated;
grant execute on function public.mad_world_get_game_state(uuid) to authenticated;
grant execute on function public.mad_world_trade(uuid,text,integer,text) to authenticated;
grant execute on function public.mad_world_get_roster(uuid) to authenticated;
