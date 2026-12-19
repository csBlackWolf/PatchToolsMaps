# Account-free reports (local prototype)

Run `node tools/report/test.mjs` with Node 26. The tests use in-memory SQLite
and mocked HTTP. No deployment or credentials are included.

The public form in pages/ extracts a single PTM1 line locally. Only the code
and a Turnstile token are sent. The server builds issues from a fixed schema.
A valid code can be fabricated. Treat every issue as unconfirmed.
Update the server version allowlist and test fixture before each addon rollout.

To go live, serve pages/ as static files, provision D1 with schema.sql and
bind it as DB to worker.mjs. Set ORIGIN to the exact HTTPS form origin.
Configure Turnstile for that hostname and put the public sitekey and HTTPS
/report endpoint in index.html. Store TURNSTILE_SECRET and a fine-grained,
repository-scoped GITHUB_TOKEN (csBlackWolf/PatchTools, Issues write) only
as Worker secrets. Test against a staging repository before switching the
addon URL and help text. Do not expose credentials in client files.

D1 reserves at most ten distinct issues per UTC day across all users, keyed
by client, addon version and fault. Even a failed GitHub request consumes its
slot to avoid duplicate writes on ambiguous failures. Old reservations are
purged on subsequent inserts. No raw report, IP or account is stored in D1.
The manual GitHub path remains available if a report cannot be submitted.
