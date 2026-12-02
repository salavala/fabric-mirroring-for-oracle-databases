# Removes the Oracle demo container and its data volume.
Set-Location (Split-Path -Parent $PSScriptRoot)
docker compose down -v
