// Deletes the caller's account (App Store 5.1.1(v)). Storage objects are not
// covered by FK cascades, so the cloud backup is removed first; profiles and
// crypto_payment_requests cascade from auth.users.
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { corsHeaders, json } from "../_shared/cors.ts";

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  try {
    const authHeader = req.headers.get("Authorization") ?? "";
    const token = authHeader.replace("Bearer ", "");
    if (!token) return json({ error: "Not authenticated" }, 401);

    const userClient = createClient(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_ANON_KEY")!,
      { global: { headers: { Authorization: authHeader } } },
    );
    const { data: { user }, error: userErr } = await userClient.auth.getUser(token);
    if (userErr || !user) return json({ error: "Not authenticated" }, 401);

    const admin = createClient(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
    );

    const { data: files, error: listErr } = await admin.storage.from("backups").list(user.id);
    if (listErr) return json({ ok: false, error: listErr.message }, 500);
    if (files?.length) {
      const { error: rmErr } = await admin.storage
        .from("backups")
        .remove(files.map((f) => `${user.id}/${f.name}`));
      if (rmErr) return json({ ok: false, error: rmErr.message }, 500);
    }

    const { error: delErr } = await admin.auth.admin.deleteUser(user.id);
    if (delErr) return json({ ok: false, error: delErr.message }, 500);

    return json({ ok: true });
  } catch (e) {
    return json({ ok: false, error: String(e?.message || e) }, 500);
  }
});
