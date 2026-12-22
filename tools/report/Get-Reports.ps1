# Windows only. Fixed queries, no public endpoint or arbitrary SQL.
[CmdletBinding()]
param(
    [switch]$Setup,
    [switch]$Status,
    [switch]$Diagnostics,
    [ValidatePattern('^PTM?-[0-9]{6,12}$')][string]$ReportId,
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
    $target=Join-Path $directory 'reports-target.json'
    if (Test-Path -LiteralPath $target) {
        $ids=Get-Content -LiteralPath $target -Raw | ConvertFrom-Json
        $account=$ids.account
        $database=$ids.database
    } else {
        $account=(Read-Host 'Cloudflare account ID').Trim()
        $database=(Read-Host 'D1 UUID for patchtools-reports').Trim()
    }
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
$sql="SELECT datum,spiel,version,build,fehler,anzahl FROM meldungen WHERE datum >= date('now', ?) ORDER BY datum DESC, anzahl DESC, spiel, version, build, fehler LIMIT ?"
if ($Diagnostics -or $ReportId) {
    $sql="SELECT id,date(day*86400,'unixepoch') AS datum,CASE client WHEN 'F' THEN 'Forever' ELSE 'Classic Era' END AS spiel,version,build,fault AS fehler,details FROM diagnostics WHERE build<>999999 AND day>=CAST(strftime('%s',date('now',?)) AS INTEGER)/86400 ORDER BY id DESC LIMIT ?"
}
$values=@(("-{0} days" -f ($Days-1)), $Limit)
if ($ReportId) {
    $sql=$sql.Replace(' ORDER BY id DESC',' AND id=? ORDER BY id DESC')
    $values=@($values[0],[long]$ReportId.Split('-')[1],1)
}
$body=@{
    sql=$sql
    params=$values
} | ConvertTo-Json -Compress
try {
    $headers=@{Authorization='Bearer '+$credential.GetNetworkCredential().Password}
    $response=Invoke-RestMethod -Uri $uri -Method Post -Headers $headers -ContentType 'application/json' -Body $body -MaximumRedirection 0 -TimeoutSec 20
} catch {
    throw 'D1 request failed. Check connectivity, IDs, the report schema and token permissions.'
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
if ($Diagnostics -or $ReportId) {
    $response.result[0].results | Select-Object id,@{Name="reportId";Expression={ if (($_.details | ConvertFrom-Json).schema -eq "PT3") { "PT-{0:D6}" -f [long]$_.id } else { "PTM-{0:D6}" -f [long]$_.id } }},datum,spiel,version,build,fehler,@{Name='diagnose';Expression={ $_.details | ConvertFrom-Json }} | Where-Object { !$ReportId -or $_.reportId -eq $ReportId }
} else {
    $response.result[0].results | Select-Object datum,spiel,version,build,fehler,anzahl
}
