#Requires -Version 5.1
<#
.SYNOPSIS  Builds the local Oracle demo database (container, archive log mode, schema, initial load).
.EXAMPLE   .\scripts\setup-oracle.ps1
#>
[CmdletBinding()]
param(
    [string]$SysPassword = $(if ($env:ORACLE_PASSWORD) { $env:ORACLE_PASSWORD } else { 'DemoSys#2026' }),
    [switch]$SkipInitialLoad
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$env:ORACLE_PASSWORD = $SysPassword
$container = 'oracle-mirror-demo'

function Invoke-Sql([string]$File, [string]$Connect) {
    Write-Host ">> $(Split-Path -Leaf $File)" -ForegroundColor Cyan
    Get-Content -Raw $File | docker exec -i $container sqlplus -s $Connect
    if ($LASTEXITCODE -ne 0) { throw "SQL script failed: $File" }
}

Push-Location $root
try {
    Write-Host 'Starting Oracle Free container...' -ForegroundColor Green
    docker compose up -d
    if ($LASTEXITCODE -ne 0) { throw 'docker compose up failed' }

    Write-Host 'Waiting for the database to become healthy (first start takes a few minutes)...'
    do {
        Start-Sleep -Seconds 10
        $health = docker inspect -f '{{.State.Health.Status}}' $container
        Write-Host "  health: $health"
    } while ($health -ne 'healthy')

    $logMode = ('SELECT log_mode FROM v$database;' | docker exec -i $container sqlplus -s '/ as sysdba' | Out-String)
    if ($logMode -notmatch 'NOARCHIVELOG') {
        Write-Host 'Archive log mode already enabled.'
    } else {
        docker exec $container mkdir -p /opt/oracle/oradata/archive
        Invoke-Sql "$root\sql\01_enable_archivelog.sql" '/ as sysdba'
    }

    $pdb = "sys/$SysPassword@//localhost:1521/FREEPDB1 as sysdba"
    $exists = ("SELECT 'FOUND_'||COUNT(*) FROM all_users WHERE username='DEMO';" | docker exec -i $container sqlplus -s $pdb | Out-String)
    if ($exists -match 'FOUND_1') {
        Write-Host 'Schema already exists; skipping create.'
    } else {
        Invoke-Sql "$root\sql\02_create_schema.sql" $pdb
        if (-not $SkipInitialLoad) { Invoke-Sql "$root\sql\03_initial_load.sql" 'demo/"Demo#2026"@//localhost:1521/FREEPDB1' }
    }

    Write-Host "`nOracle is ready on localhost:1521 (service FREEPDB1)." -ForegroundColor Green
    Write-Host 'Fabric user: fabric_mirror / FabricMirror#2026   Schema owner: demo / Demo#2026'
} finally { Pop-Location }
