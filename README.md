# Tier 2 Practice Lab: Supabase + Netlify

## Layout
- `public/index.html`  the page (Supabase auth and database, no Claude-only services)
- `public/config.js`   your Supabase URL and anon key
- `netlify/functions/coach.mjs`  server-side call to the Anthropic API (coaching and team report)
- `supabase/schema.sql`  tables and row-level security
- `netlify.toml`

## 1. Supabase
1. Create a project at supabase.com.
2. SQL Editor: open `supabase/schema.sql`, change `@ryzewith.com` in `is_team_email()` if your domain differs, then run it.
3. Add managers (they see the team report and can edit scenarios):
   `insert into public.admins (email) values ('april@ryzewith.com');`
4. Authentication > URL Configuration: set Site URL to your Netlify URL (after step 2 below) and add it under Redirect URLs. Magic-link emails will not work until this is set.
5. Project Settings > API: copy the Project URL and the `anon` public key into `public/config.js`.
   Supabase's built-in email sender is rate limited, so for a team of 30+ set up custom SMTP (Authentication > SMTP).

## 2. Netlify
1. Put this folder in a Git repo and import it at app.netlify.com (or run `netlify deploy --prod`).
2. Site settings > Environment variables:
   - `SUPABASE_URL`  same Project URL
   - `SUPABASE_ANON_KEY`  same anon key
   - `ANTHROPIC_API_KEY`  from console.anthropic.com (keep this one secret)
   - optional: `ALLOWED_EMAIL_DOMAIN` (default `ryzewith.com`), `COACH_MODEL`, `REPORT_MODEL` (default `claude-sonnet-5-5`)
3. Redeploy after setting variables.

## Notes
- Anyone with a company email can sign in, but row-level security means agents only ever read or write their own response. Only rows in `admins` see everyone's.
- Coaching waits on three AI calls at once. If you see timeouts, raise the function timeout in Netlify (Site settings > Functions).
- Responses from the Claude-hosted version are not migrated automatically; agents would resubmit.
