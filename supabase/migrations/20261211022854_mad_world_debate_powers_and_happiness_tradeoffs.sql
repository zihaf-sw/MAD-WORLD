-- Ability usage and chat stay private to a match, including when also using public server status.
alter table public.mad_world_lobbies
  add column abilities_enabled boolean not null default false,
  add column last_ability_effect jsonb;
alter table public.mad_world_lobbies alter column abilities_enabled set default true;

create table mad_world_internal.ability_uses (
  lobby_id uuid not null,
  user_id uuid not null,
  effect jsonb not null,
  used_at timestamptz not null default clock_timestamp(),
  primary key (lobby_id,user_id),
  foreign key (lobby_id,user_id) references public.mad_world_players(lobby_id,user_id) on delete cascade
);

create function mad_world_internal.ability_status(p_lobby uuid,p_user uuid)
returns jsonb language sql stable set search_path=pg_catalog as $$
  select jsonb_build_object('enabled',l.abilities_enabled,'used',u.used_at is not null,'effect',u.effect)
  from public.mad_world_lobbies l
  left join mad_world_internal.ability_uses u on u.lobby_id=l.id and u.user_id=p_user
  where l.id=p_lobby
$$;
revoke all on function mad_world_internal.ability_status(uuid,uuid) from public,anon,authenticated;

create function public.mad_world_use_ability(p_lobby_id uuid)
returns jsonb language plpgsql security definer set search_path=pg_catalog as $$
declare
  v_user uuid := auth.uid();
  v_lobby public.mad_world_lobbies%rowtype;
  v_role text;
  v_target text;
  v_delta integer;
  v_effect jsonb;
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  if not exists (
    select 1 from public.mad_world_players p where p.lobby_id=p_lobby_id and p.user_id=v_user and p.admitted_to_match
  ) then raise exception 'Join the world first'; end if;
  v_lobby:=mad_world_internal.advance_lobby(p_lobby_id);
  if v_lobby.status<>'running' or v_lobby.started_at is null
    or v_lobby.started_at+make_interval(secs=>v_lobby.duration_seconds)<=clock_timestamp()
  then raise exception 'Abilities are only available during a live match'; end if;
  if not v_lobby.abilities_enabled then raise exception 'Abilities are available next match'; end if;
  if not exists(
    select 1 from public.mad_world_players p where p.lobby_id=p_lobby_id and p.user_id=v_user and p.admitted_to_match
  ) then raise exception 'Match already in progress'; end if;
  if exists(select 1 from mad_world_internal.ability_uses u where u.lobby_id=p_lobby_id and u.user_id=v_user)
  then raise exception 'Ability already used'; end if;

  select r.role_id,r.target_ticker into v_role,v_target from public.mad_world_private_roles r
  where r.lobby_id=p_lobby_id and r.user_id=v_user and r.revealed_at is not null;
  if not found or v_role='general_investor' then raise exception 'No special ability'; end if;

  if v_role='industrial_spy' then
    select jsonb_build_object('kind','intel','ticker',v_target,'round',candidate.n,
      'choice',candidate.choice,'change_percent',round(candidate.rate*100,2))
    into v_effect
    from (
      select n,choice,mad_world_internal.market_rate(n,v_target,choice,v_lobby.tactics_enabled) rate
      from generate_series(v_lobby.last_settled_round+1,46) n
      cross join unnest(array['pass','compromise','reject']) as option(choice)
    ) candidate where candidate.rate<0 order by candidate.n,candidate.rate limit 1;
    if v_effect is null then raise exception 'No upcoming adverse vote to reveal'; end if;
  else
    v_delta:=case v_role
      when 'alien' then -15
      when 'berserker' then 15
      when 'ai_robot' then greatest(-15,least(15,-v_lobby.happiness))
      when 'balance_advocate' then greatest(-15,least(15,50-v_lobby.happiness))
      when 'happiness_evangelist' then greatest(0,least(15,100-v_lobby.happiness))
      else 0 end;
    v_delta:=greatest(-150,least(150,v_lobby.happiness+v_delta))-v_lobby.happiness;
    if v_delta=0 then raise exception 'Ability has no effect right now'; end if;
    update public.mad_world_lobbies l set happiness=l.happiness+v_delta,
      last_ability_effect=jsonb_build_object('delta',v_delta,'at',clock_timestamp()) where l.id=p_lobby_id;
    v_effect:=jsonb_build_object('kind','happiness','delta',v_delta);
  end if;

  insert into mad_world_internal.ability_uses(lobby_id,user_id,effect) values(p_lobby_id,v_user,v_effect);
  return mad_world_internal.ability_status(p_lobby_id,v_user);
end;
$$;
revoke all on function public.mad_world_use_ability(uuid) from public,anon;
grant execute on function public.mad_world_use_ability(uuid) to authenticated;

create table mad_world_internal.match_chat (
  id bigint generated always as identity primary key,
  lobby_id uuid not null references public.mad_world_lobbies(id) on delete cascade,
  user_id uuid,
  nickname text not null,
  bot_round smallint,
  bot_post_index smallint,
  body text,
  vote_hint jsonb,
  sent_at timestamptz not null default clock_timestamp(),
  unique(lobby_id,bot_round,bot_post_index),
  check (
    (bot_round is null and bot_post_index is null and user_id is not null and body is not null and vote_hint is null)
    or (bot_round between 1 and 46 and bot_post_index between 1 and 2 and user_id is null and body is null and vote_hint is not null)
  )
);
create index match_chat_lobby_recent on mad_world_internal.match_chat(lobby_id,id desc);
create index match_chat_user_recent on mad_world_internal.match_chat(lobby_id,user_id,sent_at desc);

create function public.mad_world_send_chat(p_lobby_id uuid,p_text text)
returns void language plpgsql security definer set search_path=pg_catalog as $$
declare
  v_user uuid:=auth.uid();
  v_player public.mad_world_players%rowtype;
  v_lobby public.mad_world_lobbies%rowtype;
  v_text text:=regexp_replace(p_text,'^[[:space:]]+|[[:space:]]+$','','g');
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  if v_text is null or char_length(v_text) not between 1 and 180 then raise exception 'Chat messages must be 1–180 characters'; end if;
  select l.* into v_lobby from public.mad_world_lobbies l where l.id=p_lobby_id for share;
  if not found or v_lobby.status<>'running' or v_lobby.started_at is null
    or v_lobby.started_at+make_interval(secs=>v_lobby.duration_seconds)<=clock_timestamp()
  then raise exception 'Chat is available during the match'; end if;

  select p.* into v_player from public.mad_world_players p
  where p.lobby_id=p_lobby_id and p.user_id=v_user and p.admitted_to_match for update;
  if not found then raise exception 'Join the world first'; end if;
  if exists(select 1 from mad_world_internal.match_chat m where m.lobby_id=p_lobby_id
    and m.user_id=v_user and m.sent_at>clock_timestamp()-interval '1 second')
  then raise exception 'Wait a moment before sending another message'; end if;

  insert into mad_world_internal.match_chat(lobby_id,user_id,nickname,body)
  values(p_lobby_id,v_user,v_player.nickname,v_text);
end;
$$;

-- New matches make legislators choose between policy side effects and their portfolios.
alter table public.mad_world_lobbies add column happiness_tradeoffs boolean not null default false;
alter table public.mad_world_lobbies alter column happiness_tradeoffs set default true;
alter table mad_world_internal.market_briefs add column pass_happiness integer not null default 6;
update mad_world_internal.market_briefs b
set pass_happiness=(array[4,5,3,4,3,-2,-4,2,-3,-7,-6,3,3,2,2,4,-3,4,5,-4,3,-2,3,3,-4,3,3,5,3,3,-3,2,2,-3,2,3,3,-5,3,-5,-5,5,1,4,3,4])[b.round_number];

create function mad_world_internal.law_happiness_delta(p_round integer,p_choice text,p_tradeoffs boolean)
returns integer language sql stable set search_path=pg_catalog as $$
  select coalesce((
    select case p_choice
      when 'pass' then b.pass_happiness
      when 'compromise' then sign(b.pass_happiness)::integer
      else -sign(b.pass_happiness)::integer * greatest(2,abs(b.pass_happiness)-1)
    end
    from mad_world_internal.market_briefs b where p_tradeoffs and b.round_number=p_round
  ), case p_choice when 'pass' then 6 when 'compromise' then 1 else -5 end)
$$;

revoke all on function mad_world_internal.law_happiness_delta(integer,text,boolean) from public,anon,authenticated;

create function mad_world_internal.bot_ballots_by_slot(p_lobby uuid,p_round integer,p_happiness integer,p_tactics boolean)
returns table(slot smallint,choice text,ballot_delay numeric)
language sql stable set search_path=pg_catalog as $$
  select b.slot,selected.choice, (18 + (get_byte(digest.seed,1) % 68)) / 100.0
  from mad_world_internal.bots b
  join public.mad_world_lobbies lobby on lobby.id=b.lobby_id
  cross join lateral (select decode(md5(p_lobby::text||':'||p_round||':'||b.slot),'hex') seed) digest
  cross join lateral (
    select option.choice
    from unnest(array['pass','compromise','reject']) with ordinality option(choice,idx)
    cross join lateral (
      select greatest(-150,least(150,p_happiness+mad_world_internal.law_happiness_delta(p_round,option.choice,lobby.happiness_tradeoffs))) future_happiness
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
          -case when lobby.happiness_tradeoffs then
            case when future.future_happiness not between 1 and 99 then 15 else 0 end
            + greatest(0,abs(future.future_happiness-50)-31)/4.0
          else 0 end
      end + (get_byte(digest.seed,option.idx::integer+2) % 100) / 85.0
    end desc, option.idx
    limit 1
  ) selected
  where b.lobby_id=p_lobby
$$;

create or replace function mad_world_internal.bot_ballots(p_lobby uuid,p_round integer,p_happiness integer,p_tactics boolean)
returns table(choice text,ballot_delay numeric)
language sql stable set search_path=pg_catalog as $$
  select b.choice,b.ballot_delay from mad_world_internal.bot_ballots_by_slot(p_lobby,p_round,p_happiness,p_tactics) b
$$;
revoke all on function mad_world_internal.bot_ballots_by_slot(uuid,integer,integer,boolean) from public,anon,authenticated;

create function public.mad_world_get_chat(p_lobby_id uuid)
returns jsonb language plpgsql security definer set search_path=pg_catalog as $$
declare
  v_user uuid:=auth.uid();
  v_lobby public.mad_world_lobbies%rowtype;
  v_round integer;
  v_elapsed numeric;
  v_messages jsonb;
  v_post integer;
  v_first jsonb;
begin
  if v_user is null or not exists(
    select 1 from public.mad_world_players p where p.lobby_id=p_lobby_id and p.user_id=v_user and p.admitted_to_match
  ) then return '[]'::jsonb; end if;
  select * into v_lobby from public.mad_world_lobbies l where l.id=p_lobby_id;
  if v_lobby.status='running' and v_lobby.started_at is not null and v_lobby.tactics_enabled then
    v_round:=v_lobby.last_settled_round+1;
    v_elapsed:=extract(epoch from clock_timestamp()-v_lobby.started_at)
      -v_lobby.investment_seconds-(v_round-1)*v_lobby.round_seconds;
    if v_round<=46 and v_elapsed>=1.5 and v_elapsed<v_lobby.ballot_seconds then
      for v_post in 1..case when v_elapsed>=greatest(2.5,v_lobby.ballot_seconds*.58) then 2 else 1 end loop
        if exists(select 1 from mad_world_internal.match_chat c
          where c.lobby_id=p_lobby_id and c.bot_round=v_round and c.bot_post_index=v_post) then continue; end if;

        select c.vote_hint into v_first from mad_world_internal.match_chat c
        where c.lobby_id=p_lobby_id and c.bot_round=v_round and c.bot_post_index=1;
        insert into mad_world_internal.match_chat(lobby_id,nickname,bot_round,bot_post_index,vote_hint)
        select p_lobby_id,'BOT '||lpad(plan.slot::text,2,'0'),v_round,v_post,jsonb_build_object(
          'round',v_round,'slot',plan.slot,'choice',plan.choice,'ticker',brief.ticker,
          'direction',sign(mad_world_internal.market_rate(v_round,brief.ticker,plan.choice,true)),
          'angle',case bot.role_id
            when 'alien' then 'cool' when 'ai_robot' then case when v_lobby.happiness<0 then 'raise' when v_lobby.happiness>0 then 'cool' else 'steady' end
            when 'happiness_evangelist' then 'raise' when 'berserker' then 'raise'
            when 'balance_advocate' then 'steady'
            when 'general_investor' then case when v_lobby.happiness>=80 then 'cool'
              when v_lobby.happiness<=18 then 'raise' else 'market' end
            else 'market' end)
        from mad_world_internal.bot_ballots_by_slot(p_lobby_id,v_round,v_lobby.happiness,true) plan
        join mad_world_internal.bots bot on bot.lobby_id=p_lobby_id and bot.slot=plan.slot
        cross join mad_world_internal.market_briefs brief
        where brief.round_number=v_round and plan.slot is distinct from (v_first->>'slot')::integer
        order by (plan.choice is distinct from v_first->>'choice') desc,
          md5(p_lobby_id::text||':chat:'||v_round||':'||plan.slot)
        limit 1
        on conflict(lobby_id,bot_round,bot_post_index) do nothing;
      end loop;
    end if;
  end if;

  select coalesce(jsonb_agg(jsonb_build_object(
    'id',m.id,'nickname',m.nickname,'body',m.body,'bot',m.vote_hint - 'slot','mine',coalesce(m.user_id=v_user,false)
  ) order by m.id),'[]'::jsonb) into v_messages
  from (select * from mad_world_internal.match_chat where lobby_id=p_lobby_id order by id desc limit 60) m;
  return v_messages;
end;
$$;

revoke all on function public.mad_world_send_chat(uuid,text), public.mad_world_get_chat(uuid) from public,anon;
grant execute on function public.mad_world_send_chat(uuid,text), public.mad_world_get_chat(uuid) to authenticated;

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
      'ticker',b.ticker,'pass',sign(b.pass_basis_points),'compromise',sign(b.pass_basis_points),'reject',-sign(b.pass_basis_points),
      'happiness_pass',sign(mad_world_internal.law_happiness_delta(b.round_number,'pass',v_lobby.happiness_tradeoffs)),
      'happiness_compromise',sign(mad_world_internal.law_happiness_delta(b.round_number,'compromise',v_lobby.happiness_tradeoffs)),
      'happiness_reject',sign(mad_world_internal.law_happiness_delta(b.round_number,'reject',v_lobby.happiness_tradeoffs))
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
    'market_outlooks',v_outlook,'portfolio_impact',v_impact,'tactics_enabled',v_lobby.tactics_enabled,
    'ability',mad_world_internal.ability_status(p_lobby_id,v_user),'ability_event',v_lobby.last_ability_effect);
end;
$$;


alter table mad_world_internal.bots add column ability_spent boolean not null default false;

create function mad_world_internal.use_closing_bot_abilities(
  p_lobby uuid,p_happiness integer,p_final_elapsed numeric,p_final_seconds integer
)
returns integer language plpgsql set search_path=pg_catalog as $$
declare
  b record;
  v_happiness integer := p_happiness;
  v_delta integer;
  v_wait integer;
begin
  for b in
    select bot.slot,bot.role_id,
      (4+get_byte(decode(md5(p_lobby::text||':ability:'||bot.slot),'hex'),0)%10) as wait_seconds
    from mad_world_internal.bots bot where bot.lobby_id=p_lobby and not bot.ability_spent
    order by wait_seconds,bot.slot
  loop
    v_wait := least(b.wait_seconds,greatest(1,p_final_seconds-2));
    if p_final_elapsed < v_wait then continue; end if;
    v_delta := case b.role_id
      when 'alien' then case when v_happiness between 0 and 14 then -15 else 0 end
      when 'berserker' then case when v_happiness between 86 and 100 then 15 else 0 end
      when 'ai_robot' then case when abs(v_happiness) between 1 and 15 then -v_happiness else 0 end
      when 'balance_advocate' then case when abs(v_happiness-50) between 1 and 15 then 50-v_happiness else 0 end
      when 'happiness_evangelist' then case when v_happiness between 85 and 99 then 100-v_happiness else 0 end
      else 0 end;
    if v_delta <> 0 then
      update mad_world_internal.bots set ability_spent=true where lobby_id=p_lobby and slot=b.slot;
      v_happiness:=v_happiness+v_delta;
    end if;
  end loop;
  return v_happiness;
end;
$$;
revoke all on function mad_world_internal.use_closing_bot_abilities(uuid,integer,numeric,integer) from public,anon,authenticated;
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
  v_final_start integer;
  v_after_powers integer;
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
      v_delta:=mad_world_internal.law_happiness_delta(v_round,v_choice,v_lobby.happiness_tradeoffs);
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
    v_final_start := v_lobby.investment_seconds + 46*v_lobby.round_seconds;
    if v_lobby.abilities_enabled and v_lobby.tactics_enabled and v_elapsed>=v_final_start then
      v_after_powers:=mad_world_internal.use_closing_bot_abilities(
        p_lobby_id,v_lobby.happiness,v_elapsed-v_final_start,v_lobby.duration_seconds-v_final_start);
      if v_after_powers<>v_lobby.happiness then
        update public.mad_world_lobbies l set happiness=v_after_powers,
          last_ability_effect=jsonb_build_object('delta',v_after_powers-l.happiness,'at',clock_timestamp())
        where l.id=p_lobby_id returning * into v_lobby;
      end if;
    end if;
    if v_elapsed >= v_lobby.duration_seconds then
      update public.mad_world_lobbies set status='finished' where id=p_lobby_id returning * into v_lobby;
      delete from mad_world_internal.player_presence live where live.lobby_id=p_lobby_id;
    end if;
  end if;
  return v_lobby;
end;
$$;
revoke all on function mad_world_internal.advance_lobby(uuid) from public, anon, authenticated;

notify pgrst, 'reload schema';
