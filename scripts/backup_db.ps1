# Backs up the live database to this computer (a second copy, besides the nightly GitHub one).
#
# One-time setup, in PowerShell (the URL is Render's *External* Database URL):
#   [Environment]::SetEnvironmentVariable("POS_BACKUP_DATABASE_URL", "<paste url>", "User")
# then open a new PowerShell window.
#
# Run:      powershell -ExecutionPolicy Bypass -File scripts\backup_db.ps1
# Restore:  pg_restore --no-owner --no-privileges --clean --if-exists -d "<target url>" <file>.dump

$ErrorActionPreference = "Stop"
$url = [Environment]::GetEnvironmentVariable("POS_BACKUP_DATABASE_URL", "User")
if (-not $url) { Write-Error "Set POS_BACKUP_DATABASE_URL first (see the top of this file)." }

$pgDump = Get-ChildItem "C:\Program Files\PostgreSQL\*\bin\pg_dump.exe" |
    Sort-Object { [int]$_.Directory.Parent.Name } -Descending | Select-Object -First 1
if (-not $pgDump) { Write-Error "pg_dump not found. Install PostgreSQL client tools." }

$dir = Join-Path $env:USERPROFILE "Documents\pos_backups"
New-Item -ItemType Directory -Force $dir | Out-Null
$file = Join-Path $dir ("pos-db-{0}.dump" -f (Get-Date -Format "yyyy-MM-dd_HHmm"))

& $pgDump.FullName $url --format=custom --no-owner --no-privileges -f $file
if ($LASTEXITCODE -ne 0) { Remove-Item $file -ErrorAction SilentlyContinue; Write-Error "pg_dump failed." }
if ((Get-Item $file).Length -lt 10000) { Write-Error "Backup is suspiciously small: $file" }

# Keep the newest 14 backups
Get-ChildItem $dir -Filter "pos-db-*.dump" | Sort-Object LastWriteTime -Descending |
    Select-Object -Skip 14 | Remove-Item
Write-Host "Saved $file ($([math]::Round((Get-Item $file).Length / 1MB, 2)) MB)"
