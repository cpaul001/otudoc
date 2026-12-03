begin;
create function public.otu_uid() returns text language sql stable set search_path='' as $$
 select case when auth.jwt()->>'iss'='https://securetoken.google.com/otudocs-f6b57'
 and auth.jwt()->>'aud'='otudocs-f6b57' and lower(auth.jwt()->>'email') like '%@ontariotechu.net'
 then nullif(auth.jwt()->>'sub','') end
$$;
create table public.otu_members (
 course text not null check(course in ('CSCI 3101U','CSCI 2010U','INFR 2820U','CSCI 3070U')),
 student text not null default public.otu_uid(), primary key(student,course)
);
create table public.otu_resources (
 id bigint generated always as identity primary key,
 course text not null, author text not null default public.otu_uid(),
 email text not null default (auth.jwt()->>'email'), object_key text unique not null,
 details jsonb not null, created_at timestamptz not null default now(),
 ready boolean not null default false, deleted_at timestamptz
);
create index otu_course_documents on public.otu_resources(course, created_at desc) where ready and deleted_at is null;
-- Keep a malformed client request from breaking the resource list for the class.
alter table public.otu_resources add constraint document_fields check (
  jsonb_typeof(details)='object'
  and details ?& array['title','type','semester','date','name','size']
  and jsonb_typeof(details->'title')='string' and length(trim(details->>'title')) between 3 and 80
  and jsonb_typeof(details->'type')='string'
  and jsonb_typeof(details->'semester')='string'
  and jsonb_typeof(details->'date')='string' and (details->>'date')::date is not null
  and jsonb_typeof(details->'name')='string' and length(details->>'name') between 1 and 255
  and jsonb_typeof(details->'size')='number' and (details->>'size') ~ '^[0-9]+$'
  and (details->>'size')::bigint between 1 and 10485760
  and (not details ? 'pages' or details->'pages'='null'::jsonb or
       (jsonb_typeof(details->'pages')='number' and (details->>'pages') ~ '^[1-9][0-9]{0,8}$'))
  and (not details ? 'description' or (jsonb_typeof(details->'description')='string' and length(details->>'description')<=300))
);
create table public.otu_saved (
 student text not null default public.otu_uid(),
 resource bigint not null references public.otu_resources on delete cascade,
 primary key(student,resource)
);
alter table public.otu_members enable row level security;
alter table public.otu_resources enable row level security;
alter table public.otu_saved enable row level security;
revoke all on public.otu_members,public.otu_resources,public.otu_saved from public,anon,authenticated;
grant select,delete on public.otu_members,public.otu_saved to anon,authenticated;
grant insert(course) on public.otu_members to anon,authenticated;
grant insert(resource) on public.otu_saved to anon,authenticated;
grant select on public.otu_resources to anon,authenticated;
grant insert(course,details,object_key) on public.otu_resources to anon,authenticated;
create policy membership on public.otu_members for all using(student=public.otu_uid()) with check(student=public.otu_uid());
create policy visible on public.otu_resources for select using(
 deleted_at is null and (ready or author=public.otu_uid()) and exists(select 1 from public.otu_members m where m.course=otu_resources.course));
create policy submit on public.otu_resources for insert with check(
 author=public.otu_uid() and exists(select 1 from public.otu_members m where m.course=otu_resources.course)
 and object_key ~ '^shared/[a-f0-9]{32}\.pdf$' and jsonb_typeof(details)='object');
create policy bookmark on public.otu_saved for all using(student=public.otu_uid() and exists(select 1 from public.otu_resources r where r.id=resource and r.ready))
 with check(student=public.otu_uid() and exists(select 1 from public.otu_resources r where r.id=resource and r.ready));
create policy shared_upload on storage.objects for insert with check(
 bucket_id='course-pdfs' and exists(select 1 from public.otu_resources r where r.object_key=name and r.author=public.otu_uid() and not r.ready));
create policy shared_read on storage.objects for select using(
 bucket_id='course-pdfs' and exists(select 1 from public.otu_resources r where r.object_key=name and r.ready));
-- Change lifecycle fields only through guarded RPCs. Storage rows are removed via the Storage API.
create function public.otu_action(resource_id bigint, action text) returns void
language plpgsql security definer set search_path='' as $$
declare r public.otu_resources; u text := public.otu_uid();
begin
 select * into r from public.otu_resources where id=resource_id for update;
 if u is null or r.author is distinct from u or not exists(select 1 from public.otu_members where student=u and course=r.course) then raise exception 'Unavailable'; end if;
 if action='publish' and r.deleted_at is null and exists(select 1 from storage.objects where bucket_id='course-pdfs' and name=r.object_key) then
 update public.otu_resources set ready=true where id=r.id;
 elsif action='delete' and r.deleted_at is null then update public.otu_resources set deleted_at=clock_timestamp() where id=r.id;
 elsif action='undo' and r.deleted_at > clock_timestamp()-interval '10 seconds' then update public.otu_resources set deleted_at=null where id=r.id;
 else raise exception 'Action unavailable'; end if;
end $$;
revoke all on function public.otu_action(bigint,text) from public;
grant execute on function public.otu_action(bigint,text) to anon,authenticated;
commit;
