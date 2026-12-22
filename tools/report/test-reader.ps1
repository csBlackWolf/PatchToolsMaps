# Offline test. Never read or replace a real credential.
$ErrorActionPreference='Stop'
$reader=Join-Path $PSScriptRoot 'Get-Reports.ps1'
$old=$env:LOCALAPPDATA
$env:LOCALAPPDATA=Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString())
function Read-Host($Prompt,[switch]$AsSecureString) {
    if ($AsSecureString) { return ConvertTo-SecureString 'synthetic-only' -AsPlainText -Force }
    if ($Prompt -like '*account*') { return ('a'*32) }
    return '00000000-0000-0000-0000-000000000001'
}
function Invoke-RestMethod($Uri,$Method,$Headers,$ContentType,$Body,$MaximumRedirection,$TimeoutSec) {
    $query=$Body | ConvertFrom-Json
    if ($Method -ne 'Post' -or $MaximumRedirection -ne 0 -or $Headers.Authorization -ne 'Bearer synthetic-only' -or
        $Uri -notlike 'https://api.cloudflare.com/client/v4/accounts/*/d1/database/*/query' -or
        ($query.sql -notlike 'SELECT * FROM meldungen WHERE *' -and $query.sql -notlike 'SELECT * FROM diagnostics WHERE *') -or $query.params[0] -ne '-6 days' -or ($query.params[1] -ne 12 -and !($query.sql.Contains("AND id=?") -and $query.params[1] -eq 9 -and $query.params[2] -eq 1))) { throw 'Bad request' }
    return @{success=$true;result=@(@{success=$true;results=$rows})}
}
try {
    $rows=@()
    & $reader -Setup -Days 7 -Limit 12
    $target=Join-Path $env:LOCALAPPDATA 'PatchTools/reports-target.json'
    @{account=('a'*32);database='00000000-0000-0000-0000-000000000001'} | ConvertTo-Json | Set-Content -LiteralPath $target
    & $reader -Setup -Days 7 -Limit 12
    $rows=@(@{datum='2026-01-02';spiel='Era';anzahl=3;unexpected='private'})
    $data=& $reader -Days 7 -Limit 12
    if ($data.anzahl -ne 3 -or $data.unexpected) { throw 'Unexpected report' }
    $rows=@(@{id=9;details='{"checks":{"MUAccepted":{"n":3}}}'})
    $data=& $reader -Diagnostics -Days 7 -Limit 12
    if ($data.diagnose.checks.MUAccepted.n -ne 3 -or $data.details) { throw 'Diagnostic decode failed' }
    $single=& $reader -ReportId PTM-000009 -Days 7
    if ($single.reportId -ne 'PTM-000009') { throw 'Report lookup failed' }
    $rows=@(@{id=9;details='{"schema":"PT3","flags":{"combat":false}}'})
    $suite=& $reader -ReportId PT-000009 -Days 7
    if ($suite.reportId -ne 'PT-000009' -or (& $reader -ReportId PTM-000009 -Days 7)) { throw 'Suite receipt mismatch' }
    'PASS: offline setup, encrypted credential reuse, empty response and report fields'
} finally {
    $folder=Join-Path $env:LOCALAPPDATA 'PatchTools'
    $file=Join-Path $folder 'reports-d1.xml'
    if ($target -and (Test-Path -LiteralPath $target)) { Remove-Item -LiteralPath $target }
    if (Test-Path -LiteralPath $file) { Remove-Item -LiteralPath $file }
    if (Test-Path -LiteralPath $folder) { [IO.Directory]::Delete($folder) }
    if (Test-Path -LiteralPath $env:LOCALAPPDATA) { [IO.Directory]::Delete($env:LOCALAPPDATA) }
    $env:LOCALAPPDATA=$old
}
