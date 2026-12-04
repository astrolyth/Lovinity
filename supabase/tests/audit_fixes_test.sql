-- Plain psql assertion script for 20261203000002..5.
-- Run with:
--   PGPASSWORD=postgres psql -h 127.0.0.1 -p 54322 -U postgres -d postgres \
--     -v ON_ERROR_STOP=1 -f supabase/tests/audit_fixes_test.sql

begin;

insert into auth.users (id) values
  ('77777777-3000-0000-0000-00000000000a'),
  ('77777777-3000-0000-0000-00000000000b'),
  ('77777777-3000-0000-0000-00000000000c');
insert into public.couples (id, member_a, member_b) values
  ('77777777-3000-0000-0000-0000000000c1',
   '77777777-3000-0000-0000-00000000000a', '77777777-3000-0000-0000-00000000000b');
insert into public.daily_questions (id, question, category, language, status, source) values
  ('77777777-3000-0000-0000-0000000000d1', 'Reveal Q1', 'playful', 'en', 'approved', 'seed'),
  ('77777777-3000-0000-0000-0000000000d2', 'Reveal Q2', 'playful', 'en', 'pending', 'generated');

set local role authenticated;

-- A answers and records a private mood.
set local request.jwt.claim.sub = '77777777-3000-0000-0000-00000000000a';
insert into public.question_answers (couple_id, author_id, question_id, answer) values
  ('77777777-3000-0000-0000-0000000000c1', '77777777-3000-0000-0000-00000000000a',
   '77777777-3000-0000-0000-0000000000d1', 'from A');
insert into public.mood_checkins (user_id, couple_id, mood, visibility) values
  ('77777777-3000-0000-0000-00000000000a', '77777777-3000-0000-0000-0000000000c1', 2, 'private');

-- 1. B sees that A answered, but not what, until B answers.
set local request.jwt.claim.sub = '77777777-3000-0000-0000-00000000000b';
do $$
declare n int;
begin
  if exists (select 1 from public.question_answers) then
    raise exception 'FAIL: B read A''s answer before answering';
  end if;
  if (select count(*) from public.question_answer_marks) <> 1 then
    raise exception 'FAIL: B cannot see that A answered';
  end if;
  insert into public.question_answers (couple_id, author_id, question_id, answer) values
    ('77777777-3000-0000-0000-0000000000c1', '77777777-3000-0000-0000-00000000000b',
     '77777777-3000-0000-0000-0000000000d1', 'from B')
    on conflict (couple_id, question_id, author_id) do nothing;
  if (select count(*) from public.question_answers) <> 2 then
    raise exception 'FAIL: answers did not reveal after B answered';
  end if;
  update public.question_answers set answer = 'changed';
  get diagnostics n = row_count;
  if n <> 0 then raise exception 'FAIL: an answer was rewritten'; end if;
  delete from public.question_answers;
  get diagnostics n = row_count;
  if n <> 0 then raise exception 'FAIL: an answer was deleted'; end if;
  raise notice 'PASS: answers reveal only after answering, and are final';
end $$;

-- 2. Content policies.
do $$
begin
  if exists (select 1 from public.daily_questions where status <> 'approved') then
    raise exception 'FAIL: unapproved questions are readable';
  end if;
  if exists (select 1 from public.mood_checkins) then
    raise exception 'FAIL: spouse read a private mood';
  end if;
  begin
    insert into public.daily_content (couple_id, date)
      values ('77777777-3000-0000-0000-0000000000c1', current_date);
    raise exception 'FAIL: member wrote daily_content directly';
  exception when insufficient_privilege then null;
  end;
  perform public.get_daily_content();
  raise notice 'PASS: content policies hold and get_daily_content still works';
end $$;

-- 3. Push tokens: capped to the newest 10, junk rejected.
do $$
begin
  for i in 1..15 loop
    perform public.register_push_token('dummy-token-0000000000-' || i, 'ios');
  end loop;
  if (select count(*) from public.device_push_tokens) <> 10
     or not exists (select 1 from public.device_push_tokens where token like '%-15')
     or exists (select 1 from public.device_push_tokens where token like '%-5') then
    raise exception 'FAIL: token cap did not keep the newest 10';
  end if;
  begin
    perform public.register_push_token('not a token', 'ios');
    raise exception 'FAIL: junk token accepted';
  exception when raise_exception then
    if sqlerrm <> 'invalid_token' then raise; end if;
  end;
  raise notice 'PASS: push tokens are capped and checked';
end $$;

-- 4. Channel topics, and an outsider sees nothing.
do $$
begin
  if not public.can_use_couple_topic('chat:77777777-3000-0000-0000-0000000000c1') then
    raise exception 'FAIL: member refused their own channel';
  end if;
  if public.can_use_couple_topic('chat:nonsense')
     or public.can_use_couple_topic('other:77777777-3000-0000-0000-0000000000c1') then
    raise exception 'FAIL: malformed topic accepted';
  end if;
end $$;
set local request.jwt.claim.sub = '77777777-3000-0000-0000-00000000000c';
do $$
begin
  if public.can_use_couple_topic('tasbih:77777777-3000-0000-0000-0000000000c1')
     or exists (select 1 from public.question_answers)
     or exists (select 1 from public.question_answer_marks) then
    raise exception 'FAIL: outsider reached the couple';
  end if;
  raise notice 'PASS: channels and answers are couple-only';
end $$;

reset role;
rollback;
