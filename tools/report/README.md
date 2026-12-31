# PatchTools private reports

From terrain.44 the optional Maps snapshot lists up to 20 steps oldest first.
ageDs and hiddenDs are tenths of a second before the latest captured fault.
A null hiddenDs means no observed close or an open map. States in order cover
EditMode anchor dirty, tracker Update, ShouldShowMawBuffs, currentScale,
currentScrollX and currentScrollY. S secure, M Maps, O other, U unavailable.
These are sampled ownership observations, not proof of the original write.

PT3 accepts a core snapshot with optional Bags and Maps sections. The form and Worker share a field allowlist. Keep it aligned with SuiteReport.lua. Use Get-Reports.ps1 -ReportId PT-000123 for suite reports. Legacy PTM1 and PTM2 submissions keep PTM- IDs.

https://reports.taskwolf.de/ runs on the patchtools-reports Cloudflare Worker.
The same-named D1 database is bound as DB. TURNSTILE_SECRET is an encrypted
Worker secret. Only the public site key belongs in pages/index.html.

Run node test.mjs and node build.mjs here with Node 26. Deploy the contents
of bundle.txt as a module Worker. Before a new addon release, update the
accepted versions in worker.mjs and test both clients. Keep previous versions
as appropriate. Never put credentials or the raw report in a URL.

The form clears its input before loading Turnstile. PTM1 sends a fault code. Either format can include an optional alias.
PTM2 requires an explicit selection and sends the preview with a challenge
token. The Worker validates every line again and stores typed diagnostics
in D1 without free text. Update the shared parser when changing MapTrace,
transport route IDs or the version. Run schema.sql once for new databases.
The Worker creates the diagnostics table on the first verified submission.
The table holds up to 500 submissions per UTC day (including code-only submissions) and uses the same expiry as
the daily counters. Repeated snapshots may include overlapping samples. Codes can be forged. Treat reports
as unconfirmed. No GitHub writes or email forwarding are configured.

Use SELECT * FROM meldungen LIMIT 50 in the D1 console. The private view
excludes synthetic build 999999. Counts are submissions, not distinct users.
The Worker caps daily groups at 500 and hits per group at 9999. The next valid
submission removes groups aged 30 UTC days or more. No scheduled deletion.
The manual GitHub link is public and separate from private reporting.

## Windows read access

Run `./tools/report/Get-Reports.ps1 -Setup` from the PatchToolsMaps checkout
in a private local PowerShell terminal. Enter the Cloudflare account ID, UUID
of the patchtools-reports D1 database and a dedicated D1 Read token scoped to
the correct account. The token can read other databases in that account if its
permissions cover them. The script uses only fixed read queries.
The optional local file %LOCALAPPDATA%/PatchTools/reports-target.json supplies account and database IDs (keys account and database) to skip those two prompts. Never store a token in that file.
After a successful query the credential is stored with Windows user encryption
at %LOCALAPPDATA%/PatchTools/reports-d1.xml. Other processes running as this
Windows user can use it. Revoke the token in Cloudflare to remove API access.

Use `./tools/report/Get-Reports.ps1 -Status` for local configuration status.
Use `./tools/report/Get-Reports.ps1 -Days 7 -Limit 50` for the latest groups.
Run `./tools/report/test-reader.ps1` for an offline test with synthetic data.
Never paste tokens into chat, command arguments, or the repository.

Use ./tools/report/Get-Reports.ps1 -Diagnostics -Days 7 -Limit 50 for individual
snapshots. Inspect .diagnose.checks.MUReceived, .MUAccepted, .MUCountdown,
.MUPosition, and .diagnose.clocks for timer use. See .diagnose.security and
.diagnose.metrics for taint indicators and .diagnose.routes for travel times
in seconds. The data cannot establish causality or unique player counts.

Each accepted submission returns a PTM- ID based on the AUTOINCREMENT
diagnostics row. The ID is a reference, never a public access credential.
Use ./tools/report/Get-Reports.ps1 -ReportId PTM-000001 to look it up.
An alias, if provided, is an unverified label in diagnose.alias. Never use
it for authentication or include it in public tickets. Share only the ID.

Maps terrain.49 adds optional maps.tram and maps.transfers arrays, up to eight entries each. Ds means tenths of a second. A dash in the export means missing data. No player identities, timestamps or positions are included in these rows.

Tram destination 1 is Stormwind and 2 is Ironforge. rideDs measures departure to arrival. dwellDs requires observing the next departure continuously. errorDs is actual minus predicted arrival, using the clock available at departure. offsetDs estimates train 2 phase minus train 1 modulo the nominal cycle at arrival using the other train's clock (peer, peerAge in seconds, peerAcross indicates a known intervening transfer). Compare offsets circularly. transfers counts observed transfer events. driftDs compares arrivals on the same track at the same station within 30 minutes across a transfer, modulo the cycle.

For ships and zeppelins, gapDs is elapsed time between consecutive personal crossings on the same route straddling a single detected transfer, at most 120 seconds. driftDs is the signed delay relative to nominal route progress. worldChanged indicates different world IDs at the crossings, not a confirmed loading screen. A transfer event does not identify a layer. Reports can overlap and are not unique player counts.
