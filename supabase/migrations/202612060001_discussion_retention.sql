begin;

create extension if not exists pg_cron;
create index if not exists otu_messages_created_at on public.otu_messages(created_at);
create index if not exists otu_messages_course_id on public.otu_messages(course, id desc);

select cron.schedule(
  'otu-expire-discussion-messages',
  '0 4 * * *',
  $$delete from public.otu_messages where created_at < now() - interval '20 days'$$
);

commit;
