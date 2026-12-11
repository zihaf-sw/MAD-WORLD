-- Freeze the rules of already-created lobbies and enable tactical rounds in new matches.
alter table public.mad_world_lobbies add column tactics_enabled boolean not null default false;
alter table public.mad_world_lobbies alter column tactics_enabled set default true;
alter table public.mad_world_private_roles
  add column revealed_at timestamptz,
  add column target_ticker text;
update public.mad_world_private_roles set revealed_at=assigned_at;
alter policy mad_world_own_role_read on public.mad_world_private_roles
  using (user_id=(select auth.uid()) and revealed_at is not null);

alter table mad_world_internal.bots
  add column role_id text not null default 'general_investor',
  add column target_ticker text,
  add column cash bigint not null default 1000000 check(cash>=0),
  add column holdings jsonb not null default '{}'::jsonb;

create table mad_world_internal.market_briefs (
  round_number integer primary key,
  ticker text not null,
  pass_basis_points integer not null
);
insert into mad_world_internal.market_briefs values
  (1,'HUMN',480),(2,'HUMN',550),(3,'TERRA',420),(4,'BANK',-450),(5,'TERRA',680),
  (6,'DREAM',430),(7,'CATX',740),(8,'HUMN',-560),(9,'TERRA',-630),(10,'HAPP',620),
  (11,'DREAM',660),(12,'HUMN',-540),(13,'HUMN',410),(14,'BANK',-440),(15,'DREAM',490),
  (16,'BANK',-480),(17,'TERRA',470),(18,'HAPP',460),(19,'HUMN',-690),(20,'BANK',720),
  (21,'TERRA',560),(22,'DREAM',450),(23,'CATX',650),(24,'HUMN',570),(25,'HUMN',720),
  (26,'CATX',610),(27,'BANK',-510),(28,'HAPP',-610),(29,'TERRA',690),(30,'DREAM',-660),
  (31,'HUMN',-520),(32,'DREAM',450),(33,'BANK',500),(34,'TERRA',620),(35,'BANK',-570),
  (36,'TERRA',710),(37,'HUMN',-620),(38,'DREAM',610),(39,'DREAM',670),(40,'BANK',-700),
  (41,'HUMN',-720),(42,'HAPP',650),(43,'CATX',760),(44,'TERRA',730),(45,'BANK',-650),
  (46,'HAPP',820);

create table mad_world_internal.player_round_impact (
  lobby_id uuid primary key references public.mad_world_lobbies(id) on delete cascade,
  round_number integer not null,
  changes jsonb not null
);

create function mad_world_internal.special_roles()
returns text[] language sql immutable set search_path=pg_catalog as $$
  select array['alien','ai_robot','happiness_evangelist','berserker','industrial_spy','balance_advocate']::text[]
$$;

create function mad_world_internal.stock_tickers()
returns text[] language sql immutable set search_path=pg_catalog as $$
  select array['HUMN','HAPP','CATX','TERRA','DREAM','BANK']::text[]
$$;

create function mad_world_internal.market_rate(p_round integer,p_ticker text,p_choice text,p_tactics boolean)
returns numeric language sql stable set search_path=pg_catalog as $$
  select coalesce((
    select b.pass_basis_points * case p_choice when 'pass' then 1 when 'compromise' then .25 else -.65 end / 10000
    from mad_world_internal.market_briefs b
    where p_tactics and b.round_number=p_round and b.ticker=p_ticker
  ), case p_ticker
    when 'HUMN' then case p_choice when 'pass' then .012 when 'reject' then -.008 else .002 end
    when 'HAPP' then case p_choice when 'pass' then .018 when 'reject' then -.012 else .003 end
    when 'CATX' then case p_choice when 'pass' then -.004 when 'reject' then .006 else .001 end
    when 'TERRA' then case p_choice when 'pass' then .009 when 'reject' then -.006 else .002 end
    when 'DREAM' then case p_choice when 'pass' then .004 when 'reject' then -.003 else .001 end
    when 'BANK' then case p_choice when 'pass' then .003 when 'reject' then .008 else .002 end
    else 0 end)
$$;

create function mad_world_internal.deal_player_role(p_lobby uuid,p_user uuid,p_reserve_bot boolean)
returns void language plpgsql set search_path=pg_catalog as $$
declare
  v_available text[];
  v_role text;
  v_target text;
begin
  select array(
    select candidate from unnest(mad_world_internal.special_roles()) candidate
    where not exists (
      select 1 from public.mad_world_private_roles r
      join public.mad_world_players p using(lobby_id,user_id)
      where r.lobby_id=p_lobby and r.role_id=candidate and p.admitted_to_match
    ) and not exists (
      select 1 from mad_world_internal.bots b where b.lobby_id=p_lobby and b.role_id=candidate
    )
  ) into v_available;
  if p_reserve_bot and cardinality(v_available)=1 then v_available := '{}'::text[]; end if;
  v_available := array_append(v_available,'general_investor');
  v_role := v_available[1+floor(random()*cardinality(v_available))::integer];
  if v_role='industrial_spy' then
    v_target := (mad_world_internal.stock_tickers())[1+floor(random()*6)::integer];
  end if;
  insert into public.mad_world_private_roles(lobby_id,user_id,role_id,target_ticker)
    values(p_lobby,p_user,v_role,v_target)
  on conflict(lobby_id,user_id) do nothing;
end;
$$;

create function mad_world_internal.deal_match_roles(p_lobby uuid)
returns void language plpgsql set search_path=pg_catalog as $$
declare
  v_user uuid;
  v_has_bots boolean;
begin
  select exists(select 1 from mad_world_internal.bots b where b.lobby_id=p_lobby) into v_has_bots;
  for v_user in
    select p.user_id from public.mad_world_players p
    where p.lobby_id=p_lobby and p.admitted_to_match and not exists(
      select 1 from public.mad_world_private_roles r where r.lobby_id=p.lobby_id and r.user_id=p.user_id)
    order by random()
  loop
    perform mad_world_internal.deal_player_role(p_lobby,v_user,v_has_bots);
  end loop;

  with available as (
    select candidate as role_id, row_number() over(order by random()) as n
    from unnest(mad_world_internal.special_roles()) candidate
    where not exists(
      select 1 from public.mad_world_private_roles r join public.mad_world_players p using(lobby_id,user_id)
      where r.lobby_id=p_lobby and p.admitted_to_match and r.role_id=candidate)
  ), shuffled as (
    select slot, row_number() over(order by random()) as n
    from mad_world_internal.bots where lobby_id=p_lobby
  )
  update mad_world_internal.bots b
  set role_id=coalesce(a.role_id,'general_investor'),
      target_ticker=case when a.role_id='industrial_spy' then (mad_world_internal.stock_tickers())[1+floor(random()*6)::integer] end
  from shuffled s left join available a using(n)
  where b.lobby_id=p_lobby and b.slot=s.slot;
end;
$$;

create function mad_world_internal.bot_ballots(p_lobby uuid,p_round integer,p_happiness integer,p_tactics boolean)
returns table(choice text,ballot_delay numeric)
language sql stable set search_path=pg_catalog as $$
  select selected.choice, (18 + (get_byte(digest.seed,1) % 68)) / 100.0
  from mad_world_internal.bots b
  cross join lateral (select decode(md5(p_lobby::text||':'||p_round||':'||b.slot),'hex') seed) digest
  cross join lateral (
    select option.choice
    from unnest(array['pass','compromise','reject']) with ordinality option(choice,idx)
    cross join lateral (
      select greatest(-150,least(150,p_happiness+case option.choice when 'pass' then 6 when 'compromise' then 1 else -5 end)) future_happiness
    ) future
    order by case
      when not p_tactics then case
        when option.choice = case when get_byte(digest.seed,0)%100 < 25 or p_happiness=(array[0,50,100])[1+b.slot%3] then 'compromise'
          when (p_happiness < (array[0,50,100])[1+b.slot%3]) = (get_byte(digest.seed,0)%100 < 90) then 'pass'
          else 'reject' end then 1 else 0 end
      else case b.role_id
        when 'alien' then -future.future_happiness
        when 'ai_robot' then -abs(future.future_happiness)
        when 'happiness_evangelist' then -abs(future.future_happiness-100)
        when 'berserker' then future.future_happiness
        when 'balance_advocate' then -abs(future.future_happiness-50)
        when 'industrial_spy' then -100 * mad_world_internal.market_rate(p_round,b.target_ticker,option.choice,true)
        else 100 * mad_world_internal.market_rate(p_round,
          coalesce((select h.ticker from jsonb_object_keys(b.holdings) h(ticker) order by h.ticker limit 1),
            (mad_world_internal.stock_tickers())[1+(b.slot-1)%6]),option.choice,true)
      end + (get_byte(digest.seed,option.idx::integer+2) % 100) / 85.0
    end desc, option.idx
    limit 1
  ) selected
  where b.lobby_id=p_lobby
$$;

create function mad_world_internal.bot_rebalance(p_lobby uuid,p_round integer,p_market jsonb)
returns void language plpgsql set search_path=pg_catalog as $$
declare
  b record;
  v_focus text;
  v_focus_is_opportunity boolean;
  v_ticker text;
  v_funds bigint;
  v_price bigint;
  v_qty bigint;
begin
  select ticker,pass_basis_points>0 into v_focus,v_focus_is_opportunity
  from mad_world_internal.market_briefs where round_number=p_round;
  if not found then return; end if;

  for b in select * from mad_world_internal.bots where lobby_id=p_lobby order by slot loop
    -- Each bot rebalances at the current price using its own preference and the public outlook.
    v_ticker := (mad_world_internal.stock_tickers())[1+(b.slot-1)%6];
    if v_focus_is_opportunity and (b.slot+p_round)%3=0
       and v_focus is distinct from b.target_ticker then v_ticker := v_focus; end if;
    if b.role_id='industrial_spy' and b.target_ticker=v_ticker then
      v_ticker := (mad_world_internal.stock_tickers())[1+b.slot%6];
    end if;
    select b.cash+coalesce(sum(h.shares::bigint * (p_market->>h.ticker)::bigint),0) into v_funds
    from jsonb_each_text(b.holdings) h(ticker,shares);
    v_price := (p_market->>v_ticker)::bigint;
    v_qty := (v_funds * (32 + (b.slot*13)%38)) / (100 * v_price);
    update mad_world_internal.bots bot
    set cash=v_funds-v_qty*v_price, holdings=case when v_qty>0 then jsonb_build_object(v_ticker,v_qty) else '{}'::jsonb end
    where bot.lobby_id=p_lobby and bot.slot=b.slot;
  end loop;
end;
$$;

create function mad_world_internal.portfolio_value(p_cash bigint,p_holdings jsonb,p_market jsonb)
returns bigint language sql immutable set search_path=pg_catalog as $$
  select p_cash+coalesce(sum(h.shares::bigint*(p_market->>h.ticker)::bigint),0)::bigint
  from jsonb_each_text(p_holdings) h(ticker,shares)
$$;

create function mad_world_internal.mission_succeeded(
  p_role text,p_happiness integer,p_assets bigint,p_top_investor bigint,p_target text,p_market jsonb
)
returns boolean language sql immutable set search_path=pg_catalog as $$
  select case p_role
    when 'alien' then p_happiness<0
    when 'ai_robot' then p_happiness=0
    when 'happiness_evangelist' then p_happiness=100
    when 'berserker' then p_happiness>=101
    when 'balance_advocate' then p_happiness=50
    when 'industrial_spy' then coalesce((p_market->>p_target)::numeric <=
      ('{"HUMN":12400,"HAPP":9800,"CATX":17600,"TERRA":22400,"DREAM":8100,"BANK":15300}'::jsonb->>p_target)::numeric*.2,false)
    when 'general_investor' then p_happiness between 1 and 99 and p_assets=p_top_investor
    else null
  end
$$;

revoke all on function mad_world_internal.special_roles(), mad_world_internal.stock_tickers(),
  mad_world_internal.market_rate(integer,text,text,boolean), mad_world_internal.deal_player_role(uuid,uuid,boolean),
  mad_world_internal.deal_match_roles(uuid), mad_world_internal.bot_ballots(uuid,integer,integer,boolean),
  mad_world_internal.bot_rebalance(uuid,integer,jsonb), mad_world_internal.portfolio_value(bigint,jsonb,jsonb),
  mad_world_internal.mission_succeeded(text,integer,bigint,bigint,text,jsonb)
from public, anon, authenticated;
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
  v_tally jsonb;
  v_margin integer;
  v_before jsonb;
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

    if v_lobby.tactics_enabled then
      perform mad_world_internal.deal_match_roles(p_lobby_id);
      perform mad_world_internal.bot_rebalance(p_lobby_id,1,v_lobby.market);
    end if;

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

      -- Live counts and settlement use the same independent bot decisions.
      with ballots as (
        select v.choice from public.mad_world_votes v
        where v.lobby_id=p_lobby_id and v.round_number=v_round
        union all
        select b.choice from mad_world_internal.bot_ballots(p_lobby_id,v_round,v_lobby.happiness,v_lobby.tactics_enabled) b
      ), counts as (
        select option.choice,count(ballots.choice)::integer as votes
        from unnest(array['pass','compromise','reject']) option(choice)
        left join ballots using(choice) group by option.choice
      )
      select jsonb_object_agg(choice,votes), max(votes)-(array_agg(votes order by votes desc))[2]
      into v_tally,v_margin from counts;

      select choice.key into v_choice from jsonb_each_text(v_tally) choice(key,votes)
      order by choice.votes::integer desc,random() limit 1;
      v_delta:=case v_choice when 'pass' then 6 when 'compromise' then 1 else -5 end;
      v_before := v_lobby.market;
      update public.mad_world_lobbies set happiness=greatest(-150,least(150,happiness+v_delta)),
        round_number=v_round,last_settled_round=v_round,
        market=(
          select jsonb_object_agg(q.ticker,greatest(100,round(q.price::numeric*
            (1+mad_world_internal.market_rate(v_round,q.ticker,v_choice,v_lobby.tactics_enabled)))::bigint))
          from jsonb_each_text(v_before) q(ticker,price)
        ),
        last_result=jsonb_build_object('round',v_round,'choice',v_choice,
          'happiness_change',greatest(-150,least(150,happiness+v_delta))-happiness,
          'bot_votes',v_bot_count,'auto_votes',v_auto_votes,'market_before',v_before,'tally',v_tally,'margin',v_margin)
        where id=p_lobby_id returning * into v_lobby;

      if v_lobby.tactics_enabled then
        insert into mad_world_internal.player_round_impact(lobby_id,round_number,changes)
        select p_lobby_id,v_round,coalesce(jsonb_object_agg(p.user_id,
          mad_world_internal.portfolio_value(0,p.holdings,v_lobby.market)-
          mad_world_internal.portfolio_value(0,p.holdings,v_before)),'{}'::jsonb)
        from public.mad_world_players p where p.lobby_id=p_lobby_id and p.admitted_to_match
        on conflict(lobby_id) do update set round_number=excluded.round_number,changes=excluded.changes;
        if v_round<46 then perform mad_world_internal.bot_rebalance(p_lobby_id,v_round+1,v_lobby.market); end if;
      end if;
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

create or replace function public.mad_world_get_game_state(p_lobby_id uuid)
returns jsonb language plpgsql security definer set search_path = pg_catalog, public
as $$
declare
  v_user uuid:=auth.uid(); v_lobby public.mad_world_lobbies%rowtype; v_elapsed numeric;
  v_cash bigint; v_holdings jsonb; v_vote text; v_count bigint;
  v_deadline timestamptz; v_results jsonb;
  v_outlook jsonb; v_impact jsonb;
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
  if v_lobby.tactics_enabled then
    select jsonb_object_agg(b.round_number,jsonb_build_object(
      'ticker',b.ticker,'pass',sign(b.pass_basis_points),'compromise',sign(b.pass_basis_points),'reject',-sign(b.pass_basis_points)
    )) into v_outlook
    from mad_world_internal.market_briefs b
    where b.round_number between v_lobby.round_number+1 and v_lobby.round_number+3;
    select jsonb_build_object('round',i.round_number,'delta',i.changes->v_user::text)
    into v_impact from mad_world_internal.player_round_impact i
    where i.lobby_id=p_lobby_id and i.changes ? v_user::text;
  end if;
  if v_lobby.status='finished' then
    with entries as (
      select p.user_id,p.nickname,r.role_id as role,r.target_ticker,false as is_bot,p.player_number,p.cash,p.holdings,
        mad_world_internal.portfolio_value(p.cash,p.holdings,v_lobby.market) as final_assets
      from public.mad_world_players p
      left join public.mad_world_private_roles r on r.lobby_id=p.lobby_id and r.user_id=p.user_id
      where p.lobby_id=p_lobby_id and p.admitted_to_match and v_lobby.started_at is not null
      union all
      select null::uuid,'BOT '||lpad(b.slot::text,2,'0'),
        case when v_lobby.tactics_enabled then b.role_id end,b.target_ticker,true,b.player_number,b.cash,b.holdings,
        mad_world_internal.portfolio_value(b.cash,b.holdings,v_lobby.market)
      from mad_world_internal.bots b where b.lobby_id=p_lobby_id
    ), ranked as (
      select e.*,rank() over(order by final_assets desc) as asset_rank,
        max(final_assets) filter(where role='general_investor') over() as top_investor
      from entries e
    )
    select jsonb_agg(jsonb_build_object(
      'user_id',r.user_id,'nickname',r.nickname,'role',r.role,'is_bot',r.is_bot,
      'player_number',r.player_number,'cash',r.cash,'holdings',r.holdings,'final_assets',r.final_assets,'asset_rank',r.asset_rank,
      'mission_success',case when r.role='industrial_spy' and r.target_ticker is null then null else mad_world_internal.mission_succeeded(
        r.role,v_lobby.happiness,r.final_assets,r.top_investor,r.target_ticker,v_lobby.market) end
    ) order by r.asset_rank,r.player_number) into v_results from ranked r;
  end if;
  v_count := v_human_count + v_bot_count;
  return jsonb_build_object('id',v_lobby.id,'status',v_lobby.status,'server_now',v_now,'player_count',v_count,'human_count',v_human_count,'bot_count',v_bot_count,'recruitment_deadline',v_lobby.recruitment_deadline,
    'cancelled',v_lobby.status='finished' and v_lobby.started_at is null,'started_at',v_lobby.started_at,'ends_at',case when v_lobby.started_at is not null then v_lobby.started_at+make_interval(secs => v_lobby.duration_seconds) end,
    'vote_deadline',v_deadline,
    'vote_schedule',jsonb_build_object('investment_seconds',v_lobby.investment_seconds,'round_seconds',v_lobby.round_seconds,'ballot_seconds',v_lobby.ballot_seconds,'rounds',46),'round_number',v_lobby.round_number,'happiness',v_lobby.happiness,'market',v_lobby.market,
    'voting_open',coalesce(v_lobby.status='running' and v_lobby.round_number < 46 and v_elapsed >= v_lobby.investment_seconds + v_lobby.round_number * v_lobby.round_seconds
      and v_elapsed < v_lobby.investment_seconds + v_lobby.ballot_seconds + v_lobby.round_number * v_lobby.round_seconds,false),
    'last_result',v_lobby.last_result,'my_vote',v_vote,'cash',v_cash,'holdings',v_holdings,'results',v_results,
    'market_outlooks',v_outlook,'portfolio_impact',v_impact,'tactics_enabled',v_lobby.tactics_enabled);
end;
$$;


create or replace function public.mad_world_draw_role(p_lobby_id uuid)
returns text language plpgsql security definer set search_path=pg_catalog as $$
declare
  v_user uuid := auth.uid();
  v_lobby public.mad_world_lobbies%rowtype;
  v_role text;
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  if not exists(
    select 1 from public.mad_world_players p where p.lobby_id=p_lobby_id and p.user_id=v_user and p.admitted_to_match
  ) then raise exception 'Join the lobby before drawing a role'; end if;

  v_lobby := mad_world_internal.advance_lobby(p_lobby_id);
  if not exists(
    select 1 from public.mad_world_players p where p.lobby_id=p_lobby_id and p.user_id=v_user and p.admitted_to_match
  ) then raise exception 'Match already in progress'; end if;

  select r.role_id into v_role from public.mad_world_private_roles r
  where r.lobby_id=p_lobby_id and r.user_id=v_user;
  if v_lobby.status='finished' then
    if v_role is null then raise exception 'This match has ended'; end if;
    return v_role;
  end if;
  if v_role is null then
    perform mad_world_internal.deal_player_role(p_lobby_id,v_user,v_lobby.tactics_enabled and v_lobby.status='waiting');
  end if;
  update public.mad_world_private_roles r set revealed_at=coalesce(r.revealed_at,clock_timestamp())
  where r.lobby_id=p_lobby_id and r.user_id=v_user returning r.role_id into v_role;
  return v_role;
end;
$$;

-- Publish only totals while the window is open. The read path never settles or writes votes.
create function public.mad_world_get_live_tally(p_lobby_id uuid,p_round integer)
returns jsonb language plpgsql security definer set search_path=pg_catalog as $$
declare
  v_user uuid := auth.uid();
  v_lobby public.mad_world_lobbies%rowtype;
  v_since_open numeric;
  v_tally jsonb;
begin
  if v_user is null or p_round is null or p_round not between 1 and 46 then return null; end if;
  if not exists(
    select 1 from public.mad_world_players p where p.lobby_id=p_lobby_id and p.user_id=v_user and p.admitted_to_match
  ) then return null; end if;

  select * into v_lobby from public.mad_world_lobbies l where l.id=p_lobby_id;
  if not found or not v_lobby.tactics_enabled or v_lobby.status<>'running' or v_lobby.started_at is null
    or v_lobby.last_settled_round<>p_round-1 then return null;
  end if;
  v_since_open:=extract(epoch from clock_timestamp()-v_lobby.started_at)
    -v_lobby.investment_seconds-(p_round-1)*v_lobby.round_seconds;
  if v_since_open<0 or v_since_open>=v_lobby.ballot_seconds then return null; end if;

  with ballots as (
    select v.choice from public.mad_world_votes v where v.lobby_id=p_lobby_id and v.round_number=p_round
    union all
    select b.choice from mad_world_internal.bot_ballots(p_lobby_id,p_round,v_lobby.happiness,true) b
      where b.ballot_delay*v_lobby.ballot_seconds<=v_since_open
  ), counts as (
    select option.choice,count(ballots.choice)::integer as votes
    from unnest(array['pass','compromise','reject']) option(choice)
    left join ballots using(choice) group by option.choice
  )
  select jsonb_object_agg(choice,votes) into v_tally from counts;
  return jsonb_build_object('round',p_round,'counts',v_tally);
end;
$$;
revoke all on function public.mad_world_get_live_tally(uuid,integer) from public,anon;
grant execute on function public.mad_world_get_live_tally(uuid,integer) to authenticated;
notify pgrst, 'reload schema';
