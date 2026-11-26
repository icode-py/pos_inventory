# Loads a backup made by backup_db.ps1 into a NEW, empty database.
#
# One-time setup, in PowerShell (the new database's connection URL):
#   [Environment]::SetEnvironmentVariable("POS_RESTORE_DATABASE_URL", "<paste url>", "User")
# then open a new PowerShell window.
#
# Run:  powershell -ExecutionPolicy Bypass -File scripts\restore_db.ps1            (newest backup)
#       powershell -ExecutionPolicy Bypass -File scripts\restore_db.ps1 <file>.dump

param([string]$File)
$ErrorActionPreference = "Stop"

$target = [Environment]::GetEnvironmentVariable("POS_RESTORE_DATABASE_URL", "User")
if (-not $target) { Write-Error "Set POS_RESTORE_DATABASE_URL first (see the top of this file)." }
$source = [Environment]::GetEnvironmentVariable("POS_BACKUP_DATABASE_URL", "User")
if ($source -and ([uri]$source).Host -eq ([uri]$target).Host) {
    Write-Error "The restore target is the same server as the backup source. Refusing to overwrite it."
}

if (-not $File) {
    $File = Get-ChildItem (Join-Path $env:USERPROFILE "Documents\pos_backups") -Filter "pos-db-*.dump" |
        Sort-Object LastWriteTime -Descending | Select-Object -First 1 -ExpandProperty FullName
}
if (-not $File -or -not (Test-Path $File)) { Write-Error "No backup file found." }

$bin = Get-ChildItem "C:\Program Files\PostgreSQL\*\bin" -Directory |
    Sort-Object { [int]$_.Parent.Name } -Descending | Select-Object -First 1
Write-Host "Restoring $File to $(([uri]$target).Host) ..."
& (Join-Path $bin.FullName "pg_restore.exe") --no-owner --no-privileges --exit-on-error -d $target $File
if ($LASTEXITCODE -ne 0) { Write-Error "pg_restore failed. Nothing is switched over; the old database is untouched." }

# Quick check that the data arrived
$counts = & (Join-Path $bin.FullName "psql.exe") $target -tA -c "select 'stores', count(*) from core_store union all select 'products', count(*) from core_product union all select 'sales', count(*) from core_saletransaction union all select 'customers', count(*) from core_customer"
Write-Host "Restored. Row counts:"; $counts | ForEach-Object { Write-Host "  $_" }
