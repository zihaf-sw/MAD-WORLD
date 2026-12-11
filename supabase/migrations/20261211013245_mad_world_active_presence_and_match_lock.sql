-- Membership holds the seat and results. Each visible browser reports its own activity.
alter table public.mad_world_players
  add column admitted_to_match boolean not null default true,
  alter column player_number drop not null;

create table mad_world_internal.player_presence (
  lobby_id uuid not null,
  user_id uuid not null,
  tab_id uuid not null,
  view_name text not null check (view_name in ('ready','playing')),
  last_seen_at timestamptz not null default clock_timestamp(),
  primary key (lobby_id,user_id,tab_id),
  foreign key (lobby_id,user_id) references public.mad_world_players(lobby_id,user_id) on delete cascade
);

create or replace function mad_world_internal.active_players(p_lobby_id uuid, p_stage text, p_now timestamptz)
returns setof uuid language sql stable set search_path = pg_catalog
as $$
  select distinct live.user_id
  from mad_world_internal.player_presence live
  join public.mad_world_players p using(lobby_id,user_id)
  where live.lobby_id = p_lobby_id and p.admitted_to_match
    and live.last_seen_at >= p_now - interval '18 seconds'
    and (p_stage = 'waiting' or live.view_name = 'playing')
$$;

create or replace function public.mad_world_set_presence(p_lobby_id uuid, p_tab_id uuid, p_view text)
returns boolean language plpgsql security definer set search_path = pg_catalog
as $$
declare
  v_user uuid := auth.uid();
  v_status text;
begin
  if v_user is null or p_lobby_id is null or p_tab_id is null
     or p_view is null or p_view not in ('ready','playing','left') then return false; end if;

  select l.status into v_status from public.mad_world_lobbies l where l.id = p_lobby_id for share;
  if not found then return false; end if;
  if p_view = 'left' then
    delete from mad_world_internal.player_presence live
    where live.lobby_id = p_lobby_id and live.user_id = v_user and live.tab_id = p_tab_id;
    return true;
  end if;

  if v_status = 'finished' or not exists (
    select 1 from public.mad_world_players p
    where p.lobby_id = p_lobby_id and p.user_id = v_user and p.admitted_to_match
  ) then return false; end if;

  delete from mad_world_internal.player_presence live
  where live.lobby_id = p_lobby_id and live.user_id = v_user
    and live.last_seen_at < clock_timestamp() - interval '18 seconds';

  insert into mad_world_internal.player_presence(lobby_id,user_id,tab_id,view_name,last_seen_at)
  values(p_lobby_id,v_user,p_tab_id,p_view,clock_timestamp())
  on conflict (lobby_id,user_id,tab_id)
  do update set view_name=excluded.view_name,last_seen_at=excluded.last_seen_at;
  return true;
end;
$$;
revoke all on function public.mad_world_set_presence(uuid,uuid,text) from public, anon;
grant execute on function public.mad_world_set_presence(uuid,uuid,text) to authenticated;
revoke all on function mad_world_internal.active_players(uuid,text,timestamptz) from public, anon, authenticated;

create or replace function mad_world_internal.advance_lobby(p_lobby_id uuid)
returns public.mad_world_lobbies
language plpgsql set search_path = pg_catalog
as $$
declare
  v_lobby public.mad_world_lobbies%rowtype;
  v_elapsed numeric;
  v_resolve integer;
  v_round integer;
  v_choice text;
  v_delta integer;
  v_deadline timestamptz;
  v_human_count bigint;
  v_bot_count bigint;
  v_auto_votes integer;
  v_now timestamptz;
  v_capacity integer;
begin
  select l.* into v_lobby from public.mad_world_lobbies l where l.id = p_lobby_id for update;
  if not found or v_lobby.status = 'finished' then return v_lobby; end if;
  v_now := clock_timestamp();
  select count(*) into v_human_count from mad_world_internal.active_players(p_lobby_id,'waiting',v_now);
  select s.capacity into v_capacity from public.mad_world_servers s where s.slug = v_lobby.server_slug;
  v_deadline := coalesce(v_lobby.recruitment_deadline, v_lobby.created_at + interval '30 seconds');
  if v_lobby.status = 'waiting' and (v_deadline <= v_now or v_human_count >= v_capacity) then
    if v_human_count = 0 then
      update public.mad_world_lobbies set status='finished' where id=p_lobby_id returning * into v_lobby;
      delete from mad_world_internal.player_presence live where live.lobby_id=p_lobby_id;
      return v_lobby;
    end if;

    update public.mad_world_players p set admitted_to_match = false, player_number = null
    where p.lobby_id = p_lobby_id
      and not exists (select 1 from mad_world_internal.active_players(p_lobby_id,'waiting',v_now) a(user_id)
                      where a.user_id = p.user_id);
    insert into mad_world_internal.bots(lobby_id, slot, player_number)
    select p_lobby_id, row_number() over (order by available.seat desc), available.seat
    from (
      select seat from generate_series(1, v_capacity) as numbers(seat)
      where not exists (
        select 1 from public.mad_world_players p where p.lobby_id = p_lobby_id and p.player_number = seat
      )
      order by seat desc
      limit greatest(0, 15 - v_human_count)
    ) available;

    update public.mad_world_lobbies
    set status = 'running', started_at = least(v_deadline, v_now), round_number = 0
    where id = p_lobby_id returning * into v_lobby;
  end if;
  select count(*) into v_bot_count from mad_world_internal.bots b where b.lobby_id = p_lobby_id;
  if v_lobby.status='running' and v_lobby.started_at is not null then
    v_elapsed:=extract(epoch from v_now-v_lobby.started_at);
    v_resolve:=least(46,greatest(0,floor((v_elapsed - v_lobby.investment_seconds) / v_lobby.round_seconds)::integer));
    for v_round in (v_lobby.last_settled_round+1)..v_resolve loop
      -- Fill each eligible human's missing ballot at settlement only.
      insert into public.mad_world_votes(lobby_id, user_id, round_number, choice)
      select p_lobby_id, p.user_id, v_round,
        (array['pass','compromise','reject'])[1 + floor(random() * 3)::integer]
      from public.mad_world_players p
      where p.lobby_id = p_lobby_id and p.admitted_to_match
        and p.joined_at < v_lobby.started_at + make_interval(secs => v_lobby.investment_seconds + v_lobby.ballot_seconds + (v_round - 1) * v_lobby.round_seconds)
        and not exists (
          select 1 from public.mad_world_votes v
          where v.lobby_id = p.lobby_id and v.user_id = p.user_id and v.round_number = v_round
        )
      on conflict do nothing;
      get diagnostics v_auto_votes = row_count;

      -- Each bot casts one ballot. Its target and tendency to compromise vary by slot.
      with ballots as (
        select v.choice from public.mad_world_votes v
        where v.lobby_id = p_lobby_id and v.round_number = v_round
        union all
        select case
          when bot.roll < 25 or v_lobby.happiness = bot.target then 'compromise'
          when (v_lobby.happiness < bot.target) = (bot.roll < 90) then 'pass'
          else 'reject'
        end
        from (
          select
            get_byte(decode(md5(p_lobby_id::text || ':' || v_round || ':' || b.slot), 'hex'), 0) % 100 as roll,
            (array[0, 50, 100])[1 + b.slot % 3] as target
          from mad_world_internal.bots b where b.lobby_id = p_lobby_id
        ) bot
      )
      select ballots.choice into v_choice from ballots
      group by ballots.choice order by count(*) desc, random() limit 1;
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
        ), last_result=jsonb_build_object('round',v_round,'choice',v_choice,'happiness_change',greatest(-150,least(150,happiness+v_delta))-happiness,
          'bot_votes',v_bot_count,'auto_votes',v_auto_votes,'market_before',market)
        where id=p_lobby_id returning * into v_lobby;
      v_choice:=null;
    end loop;
    select * into v_lobby from public.mad_world_lobbies where id=p_lobby_id;
    if v_elapsed >= v_lobby.duration_seconds then
      update public.mad_world_lobbies set status='finished' where id=p_lobby_id returning * into v_lobby;
      delete from mad_world_internal.player_presence live where live.lobby_id=p_lobby_id;
    end if;
  end if;
  return v_lobby;
end;
$$;
revoke all on function mad_world_internal.advance_lobby(uuid) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public.mad_world_join_session(p_server_slug text, p_nickname text, p_tab_id uuid)
 RETURNS TABLE(lobby_id uuid, server_slug text, player_count bigint, recruitment_deadline timestamp with time zone)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
declare
  v_user uuid := auth.uid(); v_lobby uuid; v_capacity integer; v_deadline timestamptz; v_occupants bigint; v_game public.mad_world_lobbies%rowtype;
  v_player_number smallint;
  v_nickname text := nullif(trim(p_nickname), '');
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  if p_tab_id is null then raise exception 'Browser session required'; end if;
  if v_nickname = 'Player_01' then v_nickname := null; end if;
  if char_length(v_nickname) > 20 then raise exception 'Nickname must be at most 20 characters'; end if;
  if p_server_slug <> 'genesis' then raise exception 'Only WORLD 01 is currently open'; end if;
  select s.capacity into v_capacity from public.mad_world_servers s where s.slug=p_server_slug for update;
  if v_capacity is null then raise exception 'Unknown server'; end if;
  select l.id into v_lobby from public.mad_world_lobbies l where l.server_slug=p_server_slug and l.status in ('waiting','running') for update;
  if v_lobby is not null then
    v_game := mad_world_internal.advance_lobby(v_lobby);
    if v_game.status = 'finished' then v_lobby := null; end if;
  end if;
  if v_lobby is null then
    insert into public.mad_world_lobbies(server_slug,recruitment_deadline) values(p_server_slug,now()+interval '30 seconds') returning id into v_lobby;
  end if;
  select l.recruitment_deadline into v_deadline from public.mad_world_lobbies l where l.id=v_lobby;
  if v_game.status = 'running' then
    if not exists (
      select 1 from public.mad_world_players p
      where p.lobby_id = v_lobby and p.user_id = v_user and p.admitted_to_match
    ) then raise exception 'Match already in progress'; end if;
    select
      (select count(*) from mad_world_internal.active_players(v_lobby,'running',clock_timestamp())) +
      (select count(*) from mad_world_internal.bots b where b.lobby_id = v_lobby)
    into v_occupants;
    return query select v_lobby, p_server_slug, v_occupants, v_deadline;
    return;
  end if;

  -- Release stale waiting seats while leaving prior roles and accounts intact.
  update public.mad_world_players p set player_number=null
  where p.lobby_id=v_lobby and p.user_id<>v_user and p.player_number is not null
    and not exists (select 1 from mad_world_internal.active_players(v_lobby,'waiting',clock_timestamp()) a(user_id)
                    where a.user_id=p.user_id);

  select p.player_number into v_player_number
  from public.mad_world_players p where p.lobby_id = v_lobby and p.user_id = v_user;
  if v_player_number is null then
    select min(numbers.seat) into v_player_number
    from generate_series(1, v_capacity) as numbers(seat)
    where not exists (
      select 1 from public.mad_world_players p where p.lobby_id = v_lobby and p.player_number = numbers.seat
    ) and not exists (
      select 1 from mad_world_internal.bots b where b.lobby_id = v_lobby and b.player_number = numbers.seat
    );
    if v_player_number is null then raise exception 'Server is full'; end if;
  end if;

  insert into public.mad_world_players(lobby_id, user_id, nickname, player_number)
  values (v_lobby, v_user, coalesce(v_nickname, 'Player_' || lpad(v_player_number::text, 2, '0')), v_player_number)
  on conflict on constraint mad_world_players_pkey
  do update set nickname=excluded.nickname, player_number=excluded.player_number;
  perform public.mad_world_set_presence(v_lobby,p_tab_id,'ready');
  select count(*) into v_occupants from mad_world_internal.active_players(v_lobby,'waiting',clock_timestamp());
  if v_occupants >= v_capacity then
    perform mad_world_internal.advance_lobby(v_lobby);
  end if;
  return query select v_lobby, p_server_slug, v_occupants, v_deadline;
end;
$function$;

revoke all on function public.mad_world_join_session(text,text,uuid) from public, anon;
grant execute on function public.mad_world_join_session(text,text,uuid) to authenticated;

-- Keep already loaded pages compatible with the start lock.
create or replace function public.mad_world_join(p_server_slug text,p_nickname text)
returns table(lobby_id uuid, server_slug text, player_count bigint, recruitment_deadline timestamptz)
language sql set search_path=pg_catalog
as $$
  select * from public.mad_world_join_session(p_server_slug,p_nickname,auth.uid());
$$;

create or replace function public.mad_world_get_roster(p_lobby_id uuid)
returns table(user_id uuid, nickname text, joined_at timestamptz, player_number smallint)
language plpgsql security definer set search_path = pg_catalog
as $$
begin
  if auth.uid() is null then raise exception 'Authentication required'; end if;
  if not exists (
    select 1 from public.mad_world_players p
    where p.lobby_id = p_lobby_id and p.user_id = auth.uid()
  ) then raise exception 'Join the world first'; end if;

  return query
    select roster.user_id, roster.nickname, roster.joined_at, roster.player_number
    from (
      select p.user_id, p.nickname, p.joined_at, p.player_number
      from public.mad_world_players p
      join public.mad_world_lobbies l on l.id=p.lobby_id
      join lateral mad_world_internal.active_players(p_lobby_id,l.status,clock_timestamp()) a(user_id)
        on a.user_id=p.user_id
      where p.lobby_id=p_lobby_id and l.status in ('waiting','running')
      union all
      select null::uuid, 'BOT ' || lpad(b.slot::text, 2, '0'), l.started_at, b.player_number
      from mad_world_internal.bots b
      join public.mad_world_lobbies l on l.id = b.lobby_id
      where b.lobby_id = p_lobby_id
    ) roster
    order by roster.player_number;
end;
$$;

revoke all on function public.mad_world_get_roster(uuid) from public, anon;
grant execute on function public.mad_world_get_roster(uuid) to authenticated;

create or replace function public.mad_world_get_game_state(p_lobby_id uuid)
returns jsonb language plpgsql security definer set search_path = pg_catalog, public
as $$
declare
  v_user uuid:=auth.uid(); v_lobby public.mad_world_lobbies%rowtype; v_elapsed numeric;
  v_cash bigint; v_holdings jsonb; v_vote text; v_count bigint;
  v_deadline timestamptz; v_results jsonb;
  v_human_count bigint; v_bot_count bigint; v_now timestamptz;
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  if not exists(select 1 from public.mad_world_players where lobby_id=p_lobby_id and user_id=v_user) then raise exception 'Join the world first'; end if;
  v_lobby := mad_world_internal.advance_lobby(p_lobby_id);
  v_now := clock_timestamp();
  if v_lobby.status = 'running' and not exists (
    select 1 from public.mad_world_players p
    where p.lobby_id=p_lobby_id and p.user_id=v_user and p.admitted_to_match
  ) then raise exception 'Match already in progress'; end if;
  if v_lobby.status = 'finished' then
    select count(*) into v_human_count from public.mad_world_players p where p.lobby_id=p_lobby_id and p.admitted_to_match and v_lobby.started_at is not null;
  else
    select count(*) into v_human_count from mad_world_internal.active_players(p_lobby_id,v_lobby.status,v_now);
  end if;
  select count(*) into v_bot_count from mad_world_internal.bots b where b.lobby_id=p_lobby_id;
  if v_lobby.status = 'running' then v_elapsed := extract(epoch from v_now-v_lobby.started_at); end if;
  select cash,holdings into v_cash,v_holdings from public.mad_world_players where lobby_id=p_lobby_id and user_id=v_user;
  select choice into v_vote from public.mad_world_votes where lobby_id=p_lobby_id and user_id=v_user and round_number=v_lobby.round_number+1;
  if v_lobby.status='waiting' then v_deadline:=coalesce(v_lobby.recruitment_deadline,v_lobby.created_at+interval '30 seconds');
  elsif v_lobby.status='running' and v_lobby.round_number < 46 then v_deadline:=v_lobby.started_at+make_interval(secs => v_lobby.investment_seconds + v_lobby.round_number * v_lobby.round_seconds + v_lobby.ballot_seconds);
  end if;
  if v_lobby.status='finished' then
    select jsonb_agg(to_jsonb(entry) order by entry.cash + (
      select coalesce(sum(h.shares::numeric * (v_lobby.market ->> h.ticker)::numeric), 0)
      from jsonb_each_text(entry.holdings) h(ticker, shares)
    ) desc, entry.is_bot, entry.player_number) into v_results
    from (
      select p.user_id, p.nickname, p.cash, p.holdings, r.role_id as role, false as is_bot, p.player_number
      from public.mad_world_players p
      left join public.mad_world_private_roles r on r.lobby_id = p.lobby_id and r.user_id = p.user_id
      where p.lobby_id = p_lobby_id and p.admitted_to_match and v_lobby.started_at is not null
      union all
      select null::uuid, 'BOT ' || lpad(b.slot::text, 2, '0'), 1000000::bigint, '{}'::jsonb, null::text, true, b.player_number
      from mad_world_internal.bots b where b.lobby_id = p_lobby_id
    ) entry;
  end if;
  v_count := v_human_count + v_bot_count;
  return jsonb_build_object('id',v_lobby.id,'status',v_lobby.status,'server_now',v_now,'player_count',v_count,'human_count',v_human_count,'bot_count',v_bot_count,'recruitment_deadline',v_lobby.recruitment_deadline,
    'cancelled',v_lobby.status='finished' and v_lobby.started_at is null,'started_at',v_lobby.started_at,'ends_at',case when v_lobby.started_at is not null then v_lobby.started_at+make_interval(secs => v_lobby.duration_seconds) end,
    'vote_deadline',v_deadline,
    'vote_schedule',jsonb_build_object('investment_seconds',v_lobby.investment_seconds,'round_seconds',v_lobby.round_seconds,'ballot_seconds',v_lobby.ballot_seconds,'rounds',46),'round_number',v_lobby.round_number,'happiness',v_lobby.happiness,'market',v_lobby.market,
    'voting_open',coalesce(v_lobby.status='running' and v_lobby.round_number < 46 and v_elapsed >= v_lobby.investment_seconds + v_lobby.round_number * v_lobby.round_seconds
      and v_elapsed < v_lobby.investment_seconds + v_lobby.ballot_seconds + v_lobby.round_number * v_lobby.round_seconds,false),
    'last_result',v_lobby.last_result,'my_vote',v_vote,'cash',v_cash,'holdings',v_holdings,'results',v_results);
end;
$$;


create or replace function public.mad_world_submit_vote(p_lobby_id uuid, p_round integer, p_choice text)
returns void language plpgsql security definer set search_path = pg_catalog
as $$
declare
  v_user uuid := auth.uid();
  v_lobby public.mad_world_lobbies%rowtype;
  v_elapsed numeric;
  v_choice text;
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

  insert into public.mad_world_votes(lobby_id, user_id, round_number, choice)
  values (p_lobby_id, v_user, p_round, p_choice)
  on conflict (lobby_id, user_id, round_number) do nothing;
  if not found then
    select v.choice into v_choice from public.mad_world_votes v
    where v.lobby_id = p_lobby_id and v.user_id = v_user and v.round_number = p_round;
    if v_choice <> p_choice then raise exception 'Vote already submitted'; end if;
  end if;
end;
$$;

create or replace function public.mad_world_trade(p_lobby_id uuid,p_ticker text,p_quantity integer,p_side text)
returns jsonb language plpgsql security definer set search_path = pg_catalog, public
as $$
declare v_user uuid:=auth.uid(); v_lobby public.mad_world_lobbies%rowtype; v_player public.mad_world_players%rowtype;
  v_price bigint; v_owned integer; v_total bigint;
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  if p_ticker is null or p_quantity is null or p_side is null or p_ticker not in ('HUMN','HAPP','CATX','TERRA','DREAM','BANK') or p_quantity not between 1 and 10000 or p_side not in ('buy','sell') then raise exception 'Invalid order'; end if;
  if not exists (select 1 from public.mad_world_players p where p.lobby_id = p_lobby_id and p.user_id = v_user) then
    raise exception 'Join the world first';
  end if;
  v_lobby := mad_world_internal.advance_lobby(p_lobby_id);
  if v_lobby.status = 'running' and not exists (
    select 1 from public.mad_world_players p
    where p.lobby_id=p_lobby_id and p.user_id=v_user and p.admitted_to_match
  ) then raise exception 'Match already in progress'; end if;
  if v_lobby.id is null or v_lobby.status <> 'running' or v_lobby.started_at is null
     or v_lobby.started_at + make_interval(secs => v_lobby.duration_seconds) <= clock_timestamp() then
    raise exception 'Trading is only available during a live match';
  end if;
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


create or replace function public.mad_world_draw_role(p_lobby_id uuid)
returns text language plpgsql security definer set search_path = pg_catalog
as $$
declare
  v_user uuid := auth.uid();
  v_lobby public.mad_world_lobbies%rowtype;
  v_role text;
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  if not exists (select 1 from public.mad_world_players p where p.lobby_id = p_lobby_id and p.user_id = v_user) then
    raise exception 'Join the lobby before drawing a role';
  end if;

  v_lobby := mad_world_internal.advance_lobby(p_lobby_id);
  if v_lobby.status = 'running' and not exists (
    select 1 from public.mad_world_players p
    where p.lobby_id=p_lobby_id and p.user_id=v_user and p.admitted_to_match
  ) then raise exception 'Match already in progress'; end if;
  select r.role_id into v_role from public.mad_world_private_roles r
  where r.lobby_id = p_lobby_id and r.user_id = v_user;
  if found then return v_role; end if;
  if v_lobby.status = 'finished' then raise exception 'This match has ended'; end if;

  select candidate.role into v_role
  from unnest(array['alien','ai_robot','happiness_evangelist','berserker',
    'industrial_spy','balance_advocate','general_investor']) as candidate(role)
  where candidate.role = 'general_investor' or not exists (
    select 1 from public.mad_world_private_roles r where r.lobby_id = p_lobby_id and r.role_id = candidate.role
  )
  order by random() limit 1;

  insert into public.mad_world_private_roles(lobby_id, user_id, role_id) values (p_lobby_id, v_user, v_role);
  return v_role;
end;
$$;

revoke all on function public.mad_world_draw_role(uuid) from public, anon;
grant execute on function public.mad_world_draw_role(uuid) to authenticated;
create or replace function public.mad_world_get_server_status(p_server_slug text)
returns jsonb
language plpgsql security definer set search_path = pg_catalog
as $$
declare
  v_lobby public.mad_world_lobbies%rowtype;
  v_humans bigint;
  v_bots bigint;
  v_deadline timestamptz;
  v_ends_at timestamptz;
begin
  if auth.uid() is null then raise exception 'Authentication required'; end if;

  select l.* into v_lobby from public.mad_world_lobbies l
  where l.server_slug = p_server_slug and l.status in ('waiting', 'running');
  if found then
    v_deadline := coalesce(v_lobby.recruitment_deadline, v_lobby.created_at + interval '30 seconds');
    v_ends_at := coalesce(v_lobby.started_at, v_deadline) + make_interval(secs => v_lobby.duration_seconds);
    if (v_lobby.status = 'waiting' and v_deadline <= now()) or v_ends_at <= now() then
      v_lobby := mad_world_internal.advance_lobby(v_lobby.id);
    end if;
  end if;

  if v_lobby.id is null or v_lobby.status = 'finished' then
    return jsonb_build_object('status','empty','player_count',0,'human_count',0,'bot_count',0,'server_now',now());
  end if;
  select count(*) into v_humans from mad_world_internal.active_players(v_lobby.id,v_lobby.status,clock_timestamp());
  select count(*) into v_bots from mad_world_internal.bots b where b.lobby_id = v_lobby.id;
  return jsonb_build_object(
    'lobby_id',v_lobby.id,'status',v_lobby.status,'player_count',v_humans+v_bots,
    'human_count',v_humans,'bot_count',v_bots,'server_now',now(),
    'recruitment_deadline',v_deadline,
    'can_resume',v_lobby.status = 'running' and exists (
      select 1 from public.mad_world_players p
      where p.lobby_id=v_lobby.id and p.user_id=auth.uid() and p.admitted_to_match
    ),
    'ends_at',v_lobby.started_at + make_interval(secs => v_lobby.duration_seconds)
  );
end;
$$;


notify pgrst, 'reload schema';
