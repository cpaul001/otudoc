begin;
alter table public.otu_resources add column download_count bigint not null default 0;

create function public.otu_record_download(resource_id bigint) returns bigint
language plpgsql security definer set search_path = '' as $$
declare total bigint;
begin
  update public.otu_resources r set download_count = download_count + 1
    where r.id = resource_id and r.ready and r.deleted_at is null
      and exists (select 1 from public.otu_members m
                  where m.course = r.course and m.student = public.otu_uid())
    returning download_count into total;
  if total is null then raise exception 'Resource unavailable'; end if;
  return total;
end;
$$;
revoke all on function public.otu_record_download(bigint) from public;
grant execute on function public.otu_record_download(bigint) to anon, authenticated;
commit;
