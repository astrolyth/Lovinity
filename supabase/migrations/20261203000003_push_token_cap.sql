-- Each push makes one FCM call per stored token, so an account with unlimited
-- junk tokens could turn one message into ~1000 calls. Keep the newest 10.
create or replace function public.register_push_token(
  p_token    text,
  p_platform text
)
returns void
language plpgsql volatile security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then raise exception 'not_authenticated'; end if;
  if p_token is null or p_token !~ '^\S+$' or length(p_token) > 2048 then
    raise exception 'invalid_token';
  end if;

  -- clock_timestamp, not now(): registrations in one transaction need an order.
  insert into public.device_push_tokens (user_id, token, platform, updated_at)
  values (v_uid, p_token, p_platform, clock_timestamp())
  on conflict (token) do update
    set user_id    = excluded.user_id,
        platform   = excluded.platform,
        updated_at = excluded.updated_at;

  delete from public.device_push_tokens
   where user_id = v_uid
     and token not in (
       select token from public.device_push_tokens
        where user_id = v_uid order by updated_at desc limit 10);
end;
$$;

-- push-dispatch reads and prunes tokens as service_role, which has no table
-- access on projects without the legacy default privileges.
grant select, delete on public.device_push_tokens to service_role;
