-- Preserve the cadence of existing matches. The longer schedule applies to new lobbies.
alter table public.mad_world_lobbies
  add column duration_seconds integer not null default 300,
  add column investment_seconds integer not null default 10,
  add column round_seconds integer not null default 6,
  add column ballot_seconds integer not null default 5,
  add constraint mad_world_valid_timing check (
    investment_seconds > 0 and ballot_seconds > 0 and ballot_seconds < round_seconds
    and duration_seconds > investment_seconds + 46 * round_seconds
  );
alter table public.mad_world_lobbies
  alter column duration_seconds set default 600,
  alter column investment_seconds set default 30,
  alter column round_seconds set default 12,
  alter column ballot_seconds set default 10;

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
  select count(*) into v_human_count from public.mad_world_players p where p.lobby_id = p_lobby_id;
  select s.capacity into v_capacity from public.mad_world_servers s where s.slug = v_lobby.server_slug;
  v_now := clock_timestamp();
  v_deadline := coalesce(v_lobby.recruitment_deadline, v_lobby.created_at + interval '30 seconds');
  if v_lobby.status = 'waiting' and v_human_count > 0
     and (v_deadline <= v_now or v_human_count >= v_capacity) then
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
      where p.lobby_id = p_lobby_id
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
    end if;
  end if;
  return v_lobby;
end;
$$;
revoke all on function mad_world_internal.advance_lobby(uuid) from public, anon, authenticated;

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
  select count(*) into v_human_count from public.mad_world_players p where p.lobby_id = p_lobby_id;
  select count(*) into v_bot_count from mad_world_internal.bots b where b.lobby_id = p_lobby_id;
  v_now := clock_timestamp();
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
      where p.lobby_id = p_lobby_id
      union all
      select null::uuid, 'BOT ' || lpad(b.slot::text, 2, '0'), 1000000::bigint, '{}'::jsonb, null::text, true, b.player_number
      from mad_world_internal.bots b where b.lobby_id = p_lobby_id
    ) entry;
  end if;
  v_count := v_human_count + v_bot_count;
  return jsonb_build_object('id',v_lobby.id,'status',v_lobby.status,'server_now',v_now,'player_count',v_count,'human_count',v_human_count,'bot_count',v_bot_count,'recruitment_deadline',v_lobby.recruitment_deadline,
    'started_at',v_lobby.started_at,'ends_at',case when v_lobby.started_at is not null then v_lobby.started_at+make_interval(secs => v_lobby.duration_seconds) end,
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
  select count(*) into v_humans from public.mad_world_players p where p.lobby_id = v_lobby.id;
  select count(*) into v_bots from mad_world_internal.bots b where b.lobby_id = v_lobby.id;
  return jsonb_build_object(
    'lobby_id',v_lobby.id,'status',v_lobby.status,'player_count',v_humans+v_bots,
    'human_count',v_humans,'bot_count',v_bots,'server_now',now(),
    'recruitment_deadline',v_deadline,
    'ends_at',v_lobby.started_at + make_interval(secs => v_lobby.duration_seconds)
  );
end;
$$;

