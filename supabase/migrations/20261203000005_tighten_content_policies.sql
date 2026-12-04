-- Unreviewed and rejected questions stay out of direct reads too, like duas.
drop policy daily_questions_read on public.daily_questions;
create policy daily_questions_read on public.daily_questions
  for select to authenticated using (status = 'approved');

-- Only get_daily_content() (security definer) writes these rows; a direct write
-- could pin a rejected question for the couple.
revoke insert, update, delete on public.daily_content from anon, authenticated;

-- `visibility` was never enforced.
drop policy mood_checkins_select on public.mood_checkins;
create policy mood_checkins_select on public.mood_checkins
  for select to authenticated using (
    public.is_couple_member(couple_id)
    and (user_id = auth.uid() or visibility = 'shared'));
