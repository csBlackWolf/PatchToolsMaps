# Windows only. One fixed query, no public endpoint or arbitrary SQL.
[CmdletBinding()]
param(
    [switch]$Setup,
    [switch]$Status,
    [ValidateRange(1,30)][int]$Days=30,
    [ValidateRange(1,500)][int]$Limit=50
)
$ErrorActionPreference='Stop'
if ($env:OS -ne 'Windows_NT') { throw 'Windows user encryption is required.' }
$directory=Join-Path $env:LOCALAPPDATA 'PatchTools'
$file=Join-Path $directory 'reports-d1.xml'
if ($Status) {
    if (Test-Path -LiteralPath $file) { 'Configured (local file present)' } else { 'Not configured' }
    return
}
if ($Setup) {
    $account=(Read-Host 'Cloudflare account ID').Trim()
    $database=(Read-Host 'D1 UUID for patchtools-reports').Trim()
    $token=Read-Host 'Cloudflare API token with D1 Read only' -AsSecureString
    if (!$token.Length) { throw 'Empty token' }
    $credential=[pscredential]::new("$account/$database",$token)
} else {
    if (!(Test-Path -LiteralPath $file)) { throw 'Run Get-Reports.ps1 -Setup once in a local Windows terminal.' }
    $credential=Import-Clixml -LiteralPath $file
    $account,$database=$credential.UserName.Split('/')
}
if ($account -notmatch '^[a-f0-9]{32}$' -or $database -notmatch '^[a-f0-9]{8}(-[a-f0-9]{4}){3}-[a-f0-9]{12}$') {
    throw 'Invalid account ID or D1 UUID'
}
$uri="https://api.cloudflare.com/client/v4/accounts/$account/d1/database/$database/query"
$body=@{
    sql="SELECT datum,spiel,version,build,fehler,anzahl FROM meldungen WHERE datum >= date('now', ?) ORDER BY datum DESC, anzahl DESC, spiel, version, build, fehler LIMIT ?"
    params=@(("-{0} days" -f ($Days-1)), $Limit)
} | ConvertTo-Json -Compress
try {
    $headers=@{Authorization='Bearer '+$credential.GetNetworkCredential().Password}
    $response=Invoke-RestMethod -Uri $uri -Method Post -Headers $headers -ContentType 'application/json' -Body $body -MaximumRedirection 0 -TimeoutSec 20
} catch {
    throw 'D1 request failed. Check connectivity, IDs, the meldungen view and token permissions.'
} finally {
    $headers=$null
}
if (!$response.success -or !$response.result[0].success -or $null -eq $response.result[0].results) {
    throw 'D1 did not confirm the report query.'
}
if ($Setup) {
    New-Item -Path $directory -ItemType Directory -Force | Out-Null
    $credential | Export-Clixml -LiteralPath $file
    Write-Host 'D1 access verified and saved for this Windows user.'
}
if (!$response.result[0].results.Count) { Write-Host 'No reports for this period.' }
$response.result[0].results | Select-Object datum,spiel,version,build,fehler,anzahl
