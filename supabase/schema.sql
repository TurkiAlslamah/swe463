-- Laqait - Supabase schema (SWE 463, Group 05)
--
-- How to use: Supabase Dashboard -> SQL Editor -> New query -> paste this
-- whole file -> Run. It is safe to run again: every statement first checks
-- whether the object already exists.
--
-- Phase 3: profiles, reports, and the report-photos Storage bucket.
-- Phase 4: conversations and messages (F4 chat), notifications with the
--          smart-match trigger (F6), and Realtime for the live screens.

-- ---------------------------------------------------------------------------
-- 1) Profiles: one row per user, created automatically on sign-up.
-- ---------------------------------------------------------------------------
create table if not exists public.profiles (
  id         uuid primary key references auth.users (id) on delete cascade,
  name       text not null default '',
  email      text not null,
  created_at timestamptz not null default now()
);

alter table public.profiles enable row level security;

drop policy if exists "Signed-in users can read profiles" on public.profiles;
create policy "Signed-in users can read profiles"
  on public.profiles for select
  to authenticated
  using (true);

drop policy if exists "Users can update their own profile" on public.profiles;
create policy "Users can update their own profile"
  on public.profiles for update
  to authenticated
  using ((select auth.uid()) = id)
  with check ((select auth.uid()) = id);

-- Runs for every new account: allows only @kfupm.edu.sa emails and
-- creates the matching profile row with the name typed on Sign Up.
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if coalesce(lower(new.email), '') not like '%@kfupm.edu.sa' then
    raise exception 'Only @kfupm.edu.sa emails can sign up';
  end if;

  insert into public.profiles (id, name, email)
  values (new.id, coalesce(new.raw_user_meta_data ->> 'name', ''), new.email);

  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute procedure public.handle_new_user();

-- ---------------------------------------------------------------------------
-- 2) Reports (Features F1, F2, F3, F5).
-- ---------------------------------------------------------------------------
create table if not exists public.reports (
  id          uuid primary key default gen_random_uuid(),
  type        text not null check (type in ('lost', 'found')),
  title       text not null check (char_length(title) between 1 and 80),
  description text not null default '',
  category    text not null,
  building_id text not null,
  photo_url   text,
  occurred_at timestamptz not null default now(),
  status      text not null default 'active'
              check (status in ('active', 'recovered')),
  owner_id    uuid not null default auth.uid()
              references auth.users (id) on delete cascade,
  created_at  timestamptz not null default now()
);

create index if not exists reports_occurred_at_idx
  on public.reports (occurred_at desc);

alter table public.reports enable row level security;

drop policy if exists "Signed-in users can read reports" on public.reports;
create policy "Signed-in users can read reports"
  on public.reports for select
  to authenticated
  using (true);

drop policy if exists "Users can post their own reports" on public.reports;
create policy "Users can post their own reports"
  on public.reports for insert
  to authenticated
  with check ((select auth.uid()) = owner_id);

drop policy if exists "Owners can update their reports" on public.reports;
create policy "Owners can update their reports"
  on public.reports for update
  to authenticated
  using ((select auth.uid()) = owner_id)
  with check ((select auth.uid()) = owner_id);

-- ---------------------------------------------------------------------------
-- 3) Storage bucket for report photos (public read, owner-only upload).
--    Each user uploads into a folder named with their user id.
-- ---------------------------------------------------------------------------
insert into storage.buckets (id, name, public)
values ('report-photos', 'report-photos', true)
on conflict (id) do nothing;

drop policy if exists "Users upload photos to their own folder" on storage.objects;
create policy "Users upload photos to their own folder"
  on storage.objects for insert
  to authenticated
  with check (
    bucket_id = 'report-photos'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

drop policy if exists "Anyone can view report photos" on storage.objects;
create policy "Anyone can view report photos"
  on storage.objects for select
  using (bucket_id = 'report-photos');

-- ---------------------------------------------------------------------------
-- 4) Chat (Feature F4): one conversation per report and person asking.
--    user_a started the chat, user_b owns the report.
-- ---------------------------------------------------------------------------
create table if not exists public.conversations (
  id              uuid primary key default gen_random_uuid(),
  report_id       uuid not null references public.reports (id) on delete cascade,
  user_a          uuid not null references auth.users (id) on delete cascade,
  user_b          uuid not null references auth.users (id) on delete cascade,
  last_message    text not null default '',
  last_message_at timestamptz not null default now(),
  created_at      timestamptz not null default now(),
  unique (report_id, user_a),
  check (user_a <> user_b)
);

-- Who wrote last, and when each person last opened the chat (unread counts).
alter table public.conversations add column if not exists last_sender_id uuid;
alter table public.conversations add column if not exists user_a_read_at timestamptz;
alter table public.conversations add column if not exists user_b_read_at timestamptz;

create index if not exists conversations_user_a_idx on public.conversations (user_a);
create index if not exists conversations_user_b_idx on public.conversations (user_b);

alter table public.conversations enable row level security;

drop policy if exists "Members can read their conversations" on public.conversations;
create policy "Members can read their conversations"
  on public.conversations for select
  to authenticated
  using ((select auth.uid()) in (user_a, user_b));

-- There is no insert or update policy: rows are written only by
-- start_conversation() and by the trigger on messages below.

create table if not exists public.messages (
  id              uuid primary key default gen_random_uuid(),
  conversation_id uuid not null references public.conversations (id) on delete cascade,
  sender_id       uuid not null default auth.uid()
                  references auth.users (id) on delete cascade,
  text            text not null check (char_length(btrim(text)) between 1 and 1000),
  sent_at         timestamptz not null default now()
);

create index if not exists messages_conversation_idx
  on public.messages (conversation_id, sent_at);

alter table public.messages enable row level security;

drop policy if exists "Members can read messages" on public.messages;
create policy "Members can read messages"
  on public.messages for select
  to authenticated
  using (exists (
    select 1 from public.conversations c
    where c.id = conversation_id
      and (select auth.uid()) in (c.user_a, c.user_b)
  ));

drop policy if exists "Members can send messages" on public.messages;
create policy "Members can send messages"
  on public.messages for insert
  to authenticated
  with check (
    sender_id = (select auth.uid())
    and exists (
      select 1 from public.conversations c
      where c.id = conversation_id
        and (select auth.uid()) in (c.user_a, c.user_b)
    )
  );

-- Keeps the chat list sorted by the newest message. Sending a message also
-- counts as reading the chat.
create or replace function public.touch_conversation()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.conversations
     set last_message = left(new.text, 200),
         last_message_at = new.sent_at,
         last_sender_id = new.sender_id,
         user_a_read_at = case when user_a = new.sender_id
                               then new.sent_at else user_a_read_at end,
         user_b_read_at = case when user_b = new.sender_id
                               then new.sent_at else user_b_read_at end
   where id = new.conversation_id;
  return new;
end;
$$;

drop trigger if exists on_message_sent on public.messages;
create trigger on_message_sent
  after insert on public.messages
  for each row execute procedure public.touch_conversation();

-- "Message finder" / "Message owner": returns the existing chat about this
-- report, or creates it. The other person is always the report owner.
create or replace function public.start_conversation(p_report_id uuid)
returns public.conversations
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_me    uuid := auth.uid();
  v_owner uuid;
  v_row   public.conversations;
begin
  if v_me is null then
    raise exception 'Sign in first';
  end if;

  select owner_id into v_owner from public.reports where id = p_report_id;
  if v_owner is null then
    raise exception 'Report not found';
  end if;
  if v_owner = v_me then
    raise exception 'This is your own report';
  end if;

  insert into public.conversations (report_id, user_a, user_b)
  values (p_report_id, v_me, v_owner)
  on conflict (report_id, user_a) do nothing;

  select * into v_row
    from public.conversations
   where report_id = p_report_id and user_a = v_me;
  return v_row;
end;
$$;

revoke all on function public.start_conversation(uuid) from public, anon;
grant execute on function public.start_conversation(uuid) to authenticated;

-- Called when a chat is opened: everything in it now counts as read.
create or replace function public.mark_conversation_read(p_conversation_id uuid)
returns void
language sql
security definer
set search_path = ''
as $$
  update public.conversations
     set user_a_read_at = case when user_a = auth.uid() then now() else user_a_read_at end,
         user_b_read_at = case when user_b = auth.uid() then now() else user_b_read_at end
   where id = p_conversation_id
     and auth.uid() in (user_a, user_b);
$$;

revoke all on function public.mark_conversation_read(uuid) from public, anon;
grant execute on function public.mark_conversation_read(uuid) to authenticated;

-- Unread messages per chat for the signed-in user (badge on the Chats tab).
-- Runs with the caller's rights, so the read policies above still apply.
create or replace function public.unread_counts()
returns table (conversation_id uuid, unread integer)
language sql
stable
security invoker
set search_path = ''
as $$
  select c.id, count(m.id)::integer
    from public.conversations c
    join public.messages m on m.conversation_id = c.id
   where m.sender_id <> (select auth.uid())
     and m.sent_at > coalesce(
           case when c.user_a = (select auth.uid()) then c.user_a_read_at
                else c.user_b_read_at end,
           '-infinity'::timestamptz)
   group by c.id;
$$;

revoke all on function public.unread_counts() from public, anon;
grant execute on function public.unread_counts() to authenticated;

-- ---------------------------------------------------------------------------
-- 5) Smart-match notifications (Feature F6).
--    A lost report and a found report match when they are both active,
--    belong to different people, have the same category, happened within
--    14 days of each other, and were in the same building or share a word
--    in the title. The owner of the lost report gets the notification.
-- ---------------------------------------------------------------------------
create table if not exists public.notifications (
  id              uuid primary key default gen_random_uuid(),
  user_id         uuid not null references auth.users (id) on delete cascade,
  lost_report_id  uuid not null references public.reports (id) on delete cascade,
  found_report_id uuid not null references public.reports (id) on delete cascade,
  is_read         boolean not null default false,
  created_at      timestamptz not null default now(),
  unique (lost_report_id, found_report_id)
);

create index if not exists notifications_user_idx
  on public.notifications (user_id, created_at desc);

alter table public.notifications enable row level security;

drop policy if exists "Users read their notifications" on public.notifications;
create policy "Users read their notifications"
  on public.notifications for select
  to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists "Users mark their notifications read" on public.notifications;
create policy "Users mark their notifications read"
  on public.notifications for update
  to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

-- The app may only flip is_read; the trigger below creates the rows.
revoke insert, update, delete on public.notifications from anon, authenticated;
grant update (is_read) on public.notifications to authenticated;

-- True when two titles share a word of 3+ letters, ignoring colours and
-- filler words ("Casio calculator" and "Calculator fx-991" share one).
create or replace function public.titles_share_word(a text, b text)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select exists (
    select 1
      from regexp_split_to_table(lower(a), '[[:space:][:punct:]]+') as wa
      join regexp_split_to_table(lower(b), '[[:space:][:punct:]]+') as wb
        on wa = wb
     where char_length(wa) >= 3
       and wa not in ('the', 'and', 'with', 'for', 'my', 'black', 'white',
                      'blue', 'red', 'green', 'gray', 'grey', 'brown')
  );
$$;

create or replace function public.notify_matches()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.status <> 'active' then
    return new;
  end if;

  insert into public.notifications (user_id, lost_report_id, found_report_id)
  select l.owner_id, l.id, f.id
    from public.reports l
    join public.reports f
      on l.type = 'lost' and f.type = 'found'
   where ((new.type = 'found' and f.id = new.id)
       or (new.type = 'lost' and l.id = new.id))
     and l.status = 'active'
     and f.status = 'active'
     and l.owner_id <> f.owner_id
     and l.category = f.category
     and abs(extract(epoch from f.occurred_at - l.occurred_at)) <= 14 * 86400
     and (l.building_id = f.building_id
          or public.titles_share_word(l.title, f.title))
  on conflict (lost_report_id, found_report_id) do nothing;

  return new;
end;
$$;

drop trigger if exists on_report_posted on public.reports;
create trigger on_report_posted
  after insert on public.reports
  for each row execute procedure public.notify_matches();

-- ---------------------------------------------------------------------------
-- 6) Realtime: the app listens to these tables so new reports, chat
--    messages and match alerts appear without refreshing. Realtime still
--    applies the read policies above to every listener.
-- ---------------------------------------------------------------------------
do $$
declare
  t text;
begin
  if not exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    create publication supabase_realtime;
  end if;
  foreach t in array array['reports', 'conversations', 'messages', 'notifications'] loop
    if not exists (
      select 1 from pg_publication_tables
       where pubname = 'supabase_realtime'
         and schemaname = 'public'
         and tablename = t
    ) then
      execute format('alter publication supabase_realtime add table public.%I', t);
    end if;
  end loop;
end;
$$;
