# Rebuilds deploy\ as an exact, upload-ready copy of site\ (the contents of Hostinger's public_html).
#   powershell -ExecutionPolicy Bypass -File tools\build-deploy.ps1
# Optional: -Zip also creates deploy.zip for uploading through hPanel's File Manager.

param([switch]$Zip)

$root   = Split-Path -Parent $PSScriptRoot
$site   = Join-Path $root 'site'
$deploy = Join-Path $root 'deploy'

if (Test-Path $deploy) { Remove-Item $deploy -Recurse -Force }
New-Item -ItemType Directory $deploy | Out-Null

# Copy everything (including .htaccess files) except local rate-limit data and any SMTP credentials file.
robocopy $site $deploy /E /XD (Join-Path $site 'includes\ratelimit') /XF smtp-config.php prosolve-smtp.php revup-smtp.php /NFL /NDL /NJH /NJS /NP | Out-Null
if ($LASTEXITCODE -ge 8) { throw "robocopy failed with exit code $LASTEXITCODE" }

$files = Get-ChildItem $deploy -Recurse -File -Force
# Belt and braces: never package anything that looks like a real mailbox password.
$secret = $files | Where-Object { $_.Extension -eq '.php' } | Select-String -Pattern "'password'\s*=>" -List
if ($secret) {
    $found = $secret.Path -join ', '
    Remove-Item $deploy -Recurse -Force
    throw "Refusing to build: a password setting was found in $found (deploy folder removed)"
}
'{0} files, {1:N1} MB copied to {2}' -f $files.Count, (($files | Measure-Object Length -Sum).Sum / 1MB), $deploy

if ($Zip) {
    $zipPath = Join-Path $root 'deploy.zip'
    if (Test-Path $zipPath) { Remove-Item $zipPath -Force }
    # Compress-Archive skips dot-files such as .htaccess, and Windows PowerShell writes backslash
    # paths that Linux hosts mis-extract, so build the zip with forward-slash entry names.
    Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
    $archive = [System.IO.Compression.ZipFile]::Open($zipPath, 'Create')
    try {
        foreach ($f in $files) {
            $entry = $f.FullName.Substring($deploy.Length + 1).Replace('\', '/')
            [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($archive, $f.FullName, $entry) | Out-Null
        }
    } finally { $archive.Dispose() }
    'Created {0}' -f $zipPath
}
