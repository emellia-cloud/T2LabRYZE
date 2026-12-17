// Calls the Anthropic API on behalf of a signed-in Supabase user.
// The API key stays on the server, in a Netlify environment variable.
const json = (obj, status = 200) =>
  new Response(JSON.stringify(obj), { status, headers: { "content-type": "application/json" } });

export default async (req) => {
  if (req.method !== "POST") return json({ error: "POST only" }, 405);

  const { SUPABASE_URL, SUPABASE_ANON_KEY, ANTHROPIC_API_KEY } = process.env;
  if (!SUPABASE_URL || !SUPABASE_ANON_KEY || !ANTHROPIC_API_KEY)
    return json({ error: "Server is missing environment variables" }, 500);

  const token = (req.headers.get("authorization") || "").replace(/^Bearer\s+/i, "");
  if (!token) return json({ error: "Sign in required" }, 401);

  // Who is calling? Ask Supabase to validate the token.
  const ur = await fetch(`${SUPABASE_URL}/auth/v1/user`, {
    headers: { apikey: SUPABASE_ANON_KEY, Authorization: `Bearer ${token}` },
  });
  if (!ur.ok) return json({ error: "Invalid session" }, 401);
  const user = await ur.json();
  const email = String(user.email || "").toLowerCase();
  const domain = (process.env.ALLOWED_EMAIL_DOMAIN || "ryzewith.com").toLowerCase();
  if (!user.email_confirmed_at || !email.endsWith("@" + domain))
    return json({ error: "Not allowed" }, 403);

  let body;
  try { body = await req.json(); } catch { return json({ error: "Bad JSON" }, 400); }
  const { kind, prompt } = body || {};
  if (kind !== "coach" && kind !== "report") return json({ error: "Bad kind" }, 400);
  if (typeof prompt !== "string" || !prompt.trim()) return json({ error: "Missing prompt" }, 400);
  if (prompt.length > (kind === "report" ? 150000 : 12000)) return json({ error: "Prompt too long" }, 413);

  // The team report is for managers only.
  if (kind === "report") {
    const ar = await fetch(`${SUPABASE_URL}/rest/v1/rpc/is_admin`, {
      method: "POST",
      headers: { apikey: SUPABASE_ANON_KEY, Authorization: `Bearer ${token}`, "content-type": "application/json" },
      body: "{}",
    });
    if (!ar.ok || (await ar.json()) !== true) return json({ error: "Managers only" }, 403);
  }

  const model = kind === "report"
    ? process.env.REPORT_MODEL || "claude-sonnet-5-5"
    : process.env.COACH_MODEL || "claude-sonnet-5-5";

  const r = await fetch("https://api.anthropic.com/v1/messages", {
    method: "POST",
    headers: {
      "x-api-key": ANTHROPIC_API_KEY,
      "anthropic-version": "2023-06-01",
      "content-type": "application/json",
    },
    body: JSON.stringify({
      model,
      max_tokens: kind === "report" ? 3500 : 900,
      messages: [{ role: "user", content: prompt }],
    }),
  });
  if (!r.ok) return json({ error: "AI request failed", status: r.status }, 502);
  const out = await r.json();
  const text = (out.content || []).filter((b) => b.type === "text").map((b) => b.text).join("");
  return json({ text });
};
