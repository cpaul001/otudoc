begin;
create extension if not exists http with schema extensions;
create extension if not exists pg_cron;
create schema if not exists otu_internal;
revoke all on schema otu_internal from public;
grant usage on schema otu_internal to anon;
-- A Storage bulk delete can finish an already expired deletion. It cannot read a PDF.
create function otu_internal.expired_pdf(key text) returns boolean
language sql stable security definer set search_path='' as $$
 select storage.allow_only_operation('storage.object.delete_many')
 and exists(select 1 from public.otu_resources where object_key=key and
 (deleted_at <= now()-interval '10 seconds' or (not ready and created_at < now()-interval '1 day')))
$$;
revoke all on function otu_internal.expired_pdf(text) from public;
grant execute on function otu_internal.expired_pdf(text) to anon;
create policy cleanup_find on storage.objects for select to anon
 using(bucket_id='course-pdfs' and otu_internal.expired_pdf(name));
create policy cleanup_delete on storage.objects for delete to anon
 using(bucket_id='course-pdfs' and otu_internal.expired_pdf(name));
-- All preview/download requests pass through the membership-checked PDF function.
drop policy shared_read on storage.objects;
create function public.otu_cleanup() returns void language plpgsql security definer set search_path='' as $$
declare r record; response extensions.http_response;
begin
 for r in select id,object_key from public.otu_resources
 where deleted_at <= now()-interval '10 seconds' or (not ready and created_at < now()-interval '1 day')
 order by id limit 25 for update skip locked loop
   if exists(select 1 from storage.objects where bucket_id='course-pdfs' and name=r.object_key) then
     select * into response from extensions.http((
       'DELETE','https://dkqmwrdsanqnkbmkomhf.supabase.co/storage/v1/object/course-pdfs',
       array[extensions.http_header('apikey','sb_publishable_ozMAZG7HjGU1vOVrHl_JzA_wv-8PcGo')],
       'application/json',json_build_object('prefixes',array[r.object_key])::text)::extensions.http_request);
     if response.status not between 200 and 299 then
       raise warning 'Storage cleanup of resource % returned %',r.id,response.status;
       continue;
     end if;
   end if;
   if not exists(select 1 from storage.objects where bucket_id='course-pdfs' and name=r.object_key) then
     delete from public.otu_resources where id=r.id;
   end if;
 end loop;
end $$;
revoke all on function public.otu_cleanup() from public,anon,authenticated;
select cron.schedule('otudoc-pdf-cleanup','* * * * *','select public.otu_cleanup()');
commit;
