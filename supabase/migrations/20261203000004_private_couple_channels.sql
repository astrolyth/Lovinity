-- The typing (chat:<couple>) and tasbih (tasbih:<couple>) channels were public:
-- anyone who knew the couple id could join. The app now opens them as private
-- channels, which Realtime authorizes against these policies.
create or replace function public.can_use_couple_topic(p_topic text)
returns boolean
language sql stable
set search_path = public
as $$
  select case
    when p_topic ~ '^(chat|tasbih):[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$'
    then public.is_couple_member(split_part(p_topic, ':', 2)::uuid)
    else false
  end;
$$;
revoke execute on function public.can_use_couple_topic(text) from public, anon;
grant execute on function public.can_use_couple_topic(text) to authenticated;

do $$
begin
  -- Absent only on a bare Postgres without the Realtime service.
  if to_regclass('realtime.messages') is null then
    raise warning 'realtime.messages missing: typing and tasbih channels will not connect';
    return;
  end if;
  execute 'create policy couple_channels_receive on realtime.messages
    for select to authenticated
    using (public.can_use_couple_topic(realtime.topic()))';
  execute 'create policy couple_channels_send on realtime.messages
    for insert to authenticated
    with check (public.can_use_couple_topic(realtime.topic()))';
end $$;
