Deno.serve(async (request) => {
  const deny = (status: number) => new Response(null, {status, headers: {"Cache-Control": "no-store"}});
  if (request.method !== "POST") return deny(405);
  const bearer = request.headers.get("Authorization");
  if (!bearer?.startsWith("Bearer ")) return deny(401);
  const input = await request.json().catch(() => null);
  if (!Number.isSafeInteger(input?.id) || input.id < 1) return deny(400);

  const base = Deno.env.get("SUPABASE_URL")!;
  const anon = Deno.env.get("SUPABASE_ANON_KEY")!;
  const service = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
  // PostgREST verifies the Firebase token and applies the caller's course membership.
  const lookup = await fetch(base + "/rest/v1/otu_resources?select=object_key&ready=eq.true&id=eq." + input.id, {
    headers: {apikey: anon, Authorization: bearer, "Cache-Control": "no-store"},
  });
  if (!lookup.ok) return deny(lookup.status === 401 ? 401 : 503);
  const [row] = await lookup.json();
  if (!row || !/^shared\/[a-f0-9]{32}\.(?:pdf|jpg|png)$/.test(row.object_key)) return deny(404);

  // The authorized row supplies the entire path. The client only supplies a document ID.
  const file = await fetch(base + "/storage/v1/object/authenticated/course-pdfs/" + row.object_key, {
    headers: {apikey: service, Authorization: "Bearer " + service},
  });
  if (!file.ok) return deny(file.status === 404 ? 404 : 502);
  return new Response(file.body, {headers: {
    "Content-Type": "application/octet-stream", "Cache-Control": "private, no-store",
    "Vary": "Authorization",
  }});
});
