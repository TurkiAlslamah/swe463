-- Laqait - optional demo data for Supabase (run AFTER schema.sql).
--
-- 1. In the app, sign up two accounts:
--      demo@kfupm.edu.sa  (owns the sample reports below)
--      test@kfupm.edu.sa  (the account the instructor signs in with)
-- 2. Supabase Dashboard -> SQL Editor -> paste this file -> Run.
--    It is safe to run again: rows that already exist are skipped.
--
-- The instructor then sees other people's reports (can save / message them),
-- has one chat and one smart-match alert waiting, and can post their own
-- reports (owner view: Mark as recovered).

-- 1) Reports posted by demo@.
insert into public.reports
  (type, title, description, category, building_id, occurred_at, owner_id)
select v.type, v.title, v.description, v.category, v.building_id,
       now() - v.ago, u.id
from auth.users u
cross join (values
  ('found', 'Black AirPods case',     'Found on a desk in room 120.',      'Electronics', '22',      interval '2 hours'),
  ('found', 'Student ID card',        'Left at the front desk.',           'Cards & IDs', 'library', interval '1 day'),
  ('found', 'Car keys with blue tag', 'Found near the parking gate.',      'Keys',        '59',      interval '2 days'),
  ('found', 'Black wallet',           'Found in the prayer room.',         'Wallets',     '4',       interval '4 days'),
  ('found', 'Casio calculator',       'Found after the exam in room 101.', 'Electronics', '6',       interval '3 hours'),
  ('lost',  'House keys',             'Three keys on a red ring.',         'Keys',        '22',      interval '5 days'),
  ('lost',  'Blue water bottle',      'Lost in the cafeteria.',            'Bottles',     '24',      interval '1 day')
) as v(type, title, description, category, building_id, ago)
where u.email = 'demo@kfupm.edu.sa'
  and not exists (
    select 1 from public.reports r
    where r.owner_id = u.id and r.type = v.type and r.title = v.title
  );

-- 2) A lost report by test@. The match trigger pairs it with demo@'s found
--    "Casio calculator", so test@ gets a smart-match notification (F6).
insert into public.reports
  (type, title, description, category, building_id, occurred_at, owner_id)
select 'lost', 'Casio calculator', 'fx-991 with my name on the back.',
       'Electronics', '6', f.occurred_at - interval '2 hours', t.id
from auth.users t
cross join lateral (
  select r.occurred_at
  from public.reports r
  join auth.users d on d.id = r.owner_id
  where d.email = 'demo@kfupm.edu.sa'
    and r.type = 'found' and r.title = 'Casio calculator'
  order by r.created_at
  limit 1
) f
where t.email = 'test@kfupm.edu.sa'
  and not exists (
    select 1 from public.reports r
    where r.owner_id = t.id and r.type = 'lost' and r.title = 'Casio calculator'
  );

-- 3) A chat between test@ and demo@ about the AirPods case (F4).
insert into public.conversations (report_id, user_a, user_b)
select r.id, t.id, r.owner_id
from auth.users t
cross join lateral (
  select r.id, r.owner_id
  from public.reports r
  join auth.users d on d.id = r.owner_id
  where d.email = 'demo@kfupm.edu.sa'
    and r.type = 'found' and r.title = 'Black AirPods case'
  order by r.created_at
  limit 1
) r
where t.email = 'test@kfupm.edu.sa'
on conflict (report_id, user_a) do nothing;

insert into public.messages (conversation_id, sender_id, text, sent_at)
select c.id,
       case when m.from_owner then c.user_b else c.user_a end,
       m.text,
       now() - m.ago
from public.conversations c
join public.reports r on r.id = c.report_id and r.title = 'Black AirPods case'
join auth.users t on t.id = c.user_a and t.email = 'test@kfupm.edu.sa'
cross join (values
  (false, 'Hi, I think the AirPods case is mine',            interval '50 minutes'),
  (true,  'What colour is the case?',                        interval '45 minutes'),
  (false, 'Black, with a small scratch on the lid',          interval '40 minutes'),
  (true,  'That''s it. I''m in Building 22 until 3 pm',      interval '35 minutes')
) as m(from_owner, text, ago)
where not exists (
  select 1 from public.messages x where x.conversation_id = c.id
)
order by m.ago desc;
