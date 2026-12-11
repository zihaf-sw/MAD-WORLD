create or replace function public.mad_world_get_server_status(p_server_slug text)
returns jsonb language plpgsql security definer set search_path=pg_catalog,public
as $$
declare v_lobby public.mad_world_lobbies%rowtype; v_count bigint;
begin
  if auth.uid() is null then raise exception 'Authentication required'; end if;
  select * into v_lobby from public.mad_world_lobbies where server_slug=p_server_slug and status in ('waiting','running') order by created_at desc limit 1;
  if not found then return jsonb_build_object('status','empty','player_count',0,'recruitment_deadline',null); end if;
  select count(*) into v_count from public.mad_world_players where lobby_id=v_lobby.id;
  return jsonb_build_object('status',v_lobby.status,'player_count',v_count,'recruitment_deadline',v_lobby.recruitment_deadline,'lobby_id',v_lobby.id);
end;
$$;
revoke all on function public.mad_world_get_server_status(text) from public,anon;
grant execute on function public.mad_world_get_server_status(text) to authenticated;
