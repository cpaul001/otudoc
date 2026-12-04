-- Cloud course chat. Depends on public.otu_uid() and public.otu_members
-- from 202612020001_course_sharing.sql.
begin;

create table public.otu_messages (
  id bigint generated always as identity primary key,
  course text not null,
  author text not null default public.otu_uid(),
  email text not null default (auth.jwt()->>'email'),
  body text not null check (length(trim(body)) between 1 and 500),
  created_at timestamptz not null default now()
);
create index otu_messages_course on public.otu_messages(course, created_at);

create table public.otu_message_reports (
  message bigint not null references public.otu_messages on delete cascade,
  reporter text not null default public.otu_uid(),
  created_at timestamptz not null default now(),
  primary key (message, reporter)
);

alter table public.otu_messages enable row level security;
alter table public.otu_message_reports enable row level security;

revoke all on public.otu_messages, public.otu_message_reports from public, anon, authenticated;
grant select, delete on public.otu_messages to anon, authenticated;
grant insert(course, body) on public.otu_messages to anon, authenticated;
grant select, insert(message) on public.otu_message_reports to anon, authenticated;

-- Members of a course can read and post in its chat.
create policy read_chat on public.otu_messages for select using (
  exists (select 1 from public.otu_members m where m.course = otu_messages.course));
create policy send_chat on public.otu_messages for insert with check (
  author = public.otu_uid()
  and exists (select 1 from public.otu_members m where m.course = otu_messages.course));
-- Authors can delete only their own messages.
create policy delete_own_chat on public.otu_messages for delete using (author = public.otu_uid());

-- Reports: members can report; each reporter sees only their own reports.
create policy read_own_reports on public.otu_message_reports for select using (reporter = public.otu_uid());
create policy report_chat on public.otu_message_reports for insert with check (
  reporter = public.otu_uid()
  and exists (select 1 from public.otu_messages x where x.id = message));

-- Live updates for the chat screen.
alter publication supabase_realtime add table public.otu_messages;

commit;