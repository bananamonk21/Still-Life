import { createClient } from "npm:@supabase/supabase-js@2";
import { timingSafeEqual } from "node:crypto";

const bytes = new TextEncoder();
const keyFormat = /^[a-f0-9]{64}$/;
const modeFormat = /^(Gentle|Normal|Hard)_(one|pair)_(solo|duo)_(123|213)$/;
const idFormat = /^[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}$/i;

Deno.serve(async (req) => {
  if (req.method !== "POST") return new Response("POST only", { status: 405 });

  // Only the game server should know this key.
  const key = Deno.env.get("STILL_LIFE_KEY") ?? "";
  const sent = req.headers.get("x-still-life-key") ?? "";
  if (!keyFormat.test(key)) return new Response("Key setup required", { status: 503 });
  if (!keyFormat.test(sent) || !timingSafeEqual(bytes.encode(sent), bytes.encode(key))) {
    return new Response("Unauthorized", { status: 401 });
  }

  const row = await req.json().catch(() => null);
  if (
    !row || typeof row.event_id !== "string" || !idFormat.test(row.event_id) ||
    !Number.isInteger(row.round_no) || row.round_no < 1 || row.round_no > 2147483647 ||
    !["Caught", "Escaped"].includes(row.result) ||
    !Number.isInteger(row.scanned) || row.scanned < 0 || row.scanned > 3 ||
    (row.result === "Escaped") !== (row.scanned === 3) ||
    !Number.isFinite(row.seconds) || row.seconds < 0 || row.seconds >= 100000000 ||
    typeof row.mode !== "string" || !modeFormat.test(row.mode) ||
    !["live", "studio"].includes(row.source)
  ) return new Response("Invalid round", { status: 400 });

  try {
    const keys = JSON.parse(Deno.env.get("SUPABASE_SECRET_KEYS") || "{}");
    const dbKey = keys.default || Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    const url = Deno.env.get("SUPABASE_URL");
    if (!url || !dbKey) return new Response("Check database configuration", { status: 503 });

    const db = createClient(url, dbKey, { auth: { persistSession: false } });
    // Only these seven fields can enter the table.
    const { event_id, round_no, result, scanned, seconds, mode, source } = row;
    const { error } = await db.from("still_life_runs").insert({
      event_id, round_no, result, scanned, seconds, mode, source,
    });
    if (error?.code === "23505") return new Response("Already recorded", { status: 200 });
    if (error) {
      console.error("Round insert failed", error.code);
      return new Response("Database error", { status: 500 });
    }
    return new Response("Recorded", { status: 201 });
  } catch {
    return new Response("Check database configuration", { status: 503 });
  }
});
