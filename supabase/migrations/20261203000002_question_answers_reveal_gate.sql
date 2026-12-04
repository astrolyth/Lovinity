-- "Answer to reveal" was only a widget flag: either spouse could read the
-- other's answer before giving their own. Enforce it here, as learning_progress
-- and love_map_truths already do, and make answers final.

create or replace function public.has_answered_question(p_couple_id uuid, p_question_id uuid)
returns boolean
language sql stable security definer
set search_path = public
as $$
  select exists (
    select 1 from public.question_answers
     where couple_id = p_couple_id and question_id = p_question_id
       and author_id = auth.uid());
$$;
revoke execute on function public.has_answered_question(uuid, uuid) from public, anon;
grant execute on function public.has_answered_question(uuid, uuid) to authenticated;

drop policy question_answers_select on public.question_answers;
create policy question_answers_select on public.question_answers
  for select to authenticated using (
    public.is_couple_member(couple_id)
    and (author_id = auth.uid()
         or public.has_answered_question(couple_id, question_id)));

-- No update or delete: a placeholder must not unlock the reveal and then be
-- rewritten. Account deletion still cascades.
drop policy question_answers_update on public.question_answers;
drop policy question_answers_delete on public.question_answers;

-- Who has answered what, without the text: drives the "answer to reveal" state
-- and the "your partner answered" notification, which can no longer see the row.
create table public.question_answer_marks (
  id          uuid primary key references public.question_answers(id) on delete cascade,
  couple_id   uuid not null references public.couples(id) on delete cascade,
  question_id uuid not null references public.daily_questions(id) on delete cascade,
  author_id   uuid not null references public.users(id) on delete cascade
);
create index question_answer_marks_couple_idx on public.question_answer_marks(couple_id);
alter table public.question_answer_marks enable row level security;
create policy question_answer_marks_select on public.question_answer_marks
  for select to authenticated using (public.is_couple_member(couple_id));
revoke all on public.question_answer_marks from anon, authenticated;
grant select on public.question_answer_marks to authenticated;

create or replace function public.mark_question_answered()
returns trigger
language plpgsql security definer
set search_path = public
as $$
begin
  insert into public.question_answer_marks (id, couple_id, question_id, author_id)
  values (new.id, new.couple_id, new.question_id, new.author_id);
  return new;
end;
$$;
revoke execute on function public.mark_question_answered() from public, anon, authenticated;
create trigger question_answers_mark
  after insert on public.question_answers
  for each row execute function public.mark_question_answered();

insert into public.question_answer_marks (id, couple_id, question_id, author_id)
select id, couple_id, question_id, author_id from public.question_answers;

do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    alter publication supabase_realtime add table public.question_answer_marks;
  end if;
end $$;
