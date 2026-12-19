# PatchToolsMaps private reports

https://reports.taskwolf.de/ runs on the patchtools-reports Cloudflare Worker.
The same-named D1 database is bound as DB. TURNSTILE_SECRET is an encrypted
Worker secret. Only the public site key belongs in pages/index.html.

Run node test.mjs and node build.mjs here with Node 26. Deploy the contents
of bundle.txt as a module Worker. Before a new addon release, update the
accepted versions in worker.mjs and test both clients. Keep previous versions
as appropriate. Never put credentials or the raw report in a URL.

The form clears its input before loading Turnstile. Only a fixed PTM1 code
and the challenge token are submitted. Codes can be forged. Treat reports
as unconfirmed. No GitHub writes or email forwarding are configured.

Use SELECT * FROM meldungen LIMIT 50 in the D1 console. The private view
excludes synthetic build 999999. Counts are submissions, not distinct users.
The Worker caps daily groups at 500 and hits per group at 9999. The next valid
submission removes groups aged 30 UTC days or more. No scheduled deletion.
The manual GitHub link is public and separate from private reporting.
