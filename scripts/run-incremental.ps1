#Requires -Version 5.1
<#
.SYNOPSIS  Applies the incremental changes (inserts/updates/deletes) to the local Oracle demo database.
.EXAMPLE   .\scripts\run-incremental.ps1
#>
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Get-Content -Raw "$root\sql\04_incremental_changes.sql" |
    docker exec -i oracle-mirror-demo sqlplus -s 'demo/"Demo#2026"@//localhost:1521/FREEPDB1'
if ($LASTEXITCODE -ne 0) { throw 'Incremental script failed' }
Write-Host 'Changes committed. Watch the mirrored tables in Fabric update.' -ForegroundColor Green
