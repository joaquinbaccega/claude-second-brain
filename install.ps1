<#
.SYNOPSIS
Install claude-second-brain on Windows.
.DESCRIPTION
Links commands/* and hooks/* into ~\.claude, scripts/ and templates/ into ~\.claude\second-brain,
writes ~\.claude-second-brain\config, creates an example map file, and prints the hooks snippet to
paste into ~\.claude\settings.json. It never edits settings.json.
Anything that already exists is kept unless you answer y to the prompt or pass -Force.
Windows PowerShell 5.1 creates symlinks only when elevated (run as administrator), so a normal run copies
instead and says so; re-run after pulling to refresh the copies.
.EXAMPLE
.\install.ps1 -Vaults D:\vaults -Sync git
#>
param(
  [string]$Vaults,
  [ValidateSet('git', 'off')][string]$Sync = 'off',
  [switch]$Force
)

$Repo = $PSScriptRoot
$UserHome = if ($env:USERPROFILE) { $env:USERPROFILE } else { $HOME }
$C = Join-Path $UserHome '.claude'
$CfgDir = Join-Path $UserHome '.claude-second-brain'
$Cfg = Join-Path $CfgDir 'config'
$Utf8 = New-Object System.Text.UTF8Encoding($false)

function Fail($msg) { [Console]::Error.WriteLine("error: $msg"); exit 1 }

$Sync = $Sync.ToLowerInvariant()  # the hooks compare against the exact string git
if (-not $Vaults) { Fail '-Vaults is required: install.ps1 -Vaults <dir> [-Sync git|off] [-Force]' }
if (-not (Test-Path -LiteralPath $Vaults -PathType Container)) {
  Fail "$Vaults is not a folder: create it first (it holds one folder per vault)"
}
$VaultsAbs = (Resolve-Path -LiteralPath $Vaults).ProviderPath -replace '\\', '/'
if ($VaultsAbs -notmatch '^([A-Za-z]:)?/$') { $VaultsAbs = $VaultsAbs.TrimEnd('/') }  # keep the separator of a drive root

# Check everything before writing anything.
$SyncRepo = ''
if ($Sync -eq 'git') {
  # git prints UTF-8; read it as such so an accented path is not garbled by the OEM code page.
  $oldEnc = [Console]::OutputEncoding
  try { [Console]::OutputEncoding = $Utf8 } catch { }
  $top = & git -C $VaultsAbs rev-parse --show-toplevel 2>$null
  $topStatus = $LASTEXITCODE
  $remotes = $null
  if ($topStatus -eq 0) {
    $SyncRepo = [string]@($top)[0]
    $remotes = & git -C $SyncRepo remote 2>$null
  }
  try { [Console]::OutputEncoding = $oldEnc } catch { }
  if ($topStatus -ne 0 -or -not $SyncRepo) {
    Fail "-Sync git needs $VaultsAbs inside a git repository (git init, then add a remote), or use -Sync off"
  }
  if (-not $remotes) {
    Fail "the git repository at $SyncRepo has no remote: add one (git remote add origin <url>), or use -Sync off"
  }
}
$Map = $VaultsAbs.TrimEnd('/') + '/brains.conf'

function Confirm-Replace($question) {
  if ($Force) { return $true }
  try {
    $ans = Read-Host "$question [y/N]"
    return ($ans -match '^(y|yes)$')
  } catch { return $false }
}

function Get-Entry($path) {  # Get-Item can miss a dangling symlink; listing the parent shows it
  $parent = Split-Path -Parent $path
  if (-not (Test-Path -LiteralPath $parent -PathType Container)) { return $null }
  $leaf = Split-Path -Leaf $path
  Get-ChildItem -LiteralPath $parent -Force -ErrorAction SilentlyContinue | Where-Object { $_.Name -eq $leaf } | Select-Object -First 1
}

function Test-Same($src, $dst) {  # a copy whose content equals the source
  $s = Get-Item -LiteralPath $src
  $d = Get-Entry $dst
  if ($d.LinkType) { return $false }
  if ($s.PSIsContainer -ne $d.PSIsContainer) { return $false }
  if (-not $s.PSIsContainer) {
    return (Get-FileHash -LiteralPath $src).Hash -eq (Get-FileHash -LiteralPath $dst).Hash
  }
  $sf = @(Get-ChildItem -LiteralPath $src -Recurse -File -Force)
  $df = @(Get-ChildItem -LiteralPath $dst -Recurse -File -Force)
  if ($sf.Count -ne $df.Count) { return $false }
  foreach ($f in $sf) {
    $rel = $f.FullName.Substring($s.FullName.Length)
    $other = Join-Path $d.FullName $rel
    if (-not (Test-Path -LiteralPath $other -PathType Leaf)) { return $false }
    if ((Get-FileHash -LiteralPath $f.FullName).Hash -ne (Get-FileHash -LiteralPath $other).Hash) { return $false }
  }
  return $true
}

$script:Copied = $false
$script:Kept = $false
function Link-Item($src, $dst) {
  $d = Get-Entry $dst
  if ($d) {
    if ($d.LinkType -eq 'SymbolicLink' -and (@($d.Target) -contains $src)) { Write-Host "ok      $dst"; return }
    if (Test-Same $src $dst) { Write-Host "ok      $dst (copy, up to date)"; return }
    if (-not (Confirm-Replace "$dst exists. Replace it?")) { Write-Host "kept    $dst"; $script:Kept = $true; return }
    if ($d.LinkType) { $d.Delete() } else { Remove-Item -LiteralPath $dst -Recurse -Force }
  }
  New-Item -ItemType Directory -Force -Path (Split-Path -Parent $dst) | Out-Null
  try {
    New-Item -ItemType SymbolicLink -Path $dst -Target $src -ErrorAction Stop | Out-Null
    Write-Host "linked  $dst"
  } catch {
    Copy-Item -LiteralPath $src -Destination $dst -Recurse -Force
    $script:Copied = $true
    Write-Host "copied  $dst"
  }
}

foreach ($f in Get-ChildItem -LiteralPath (Join-Path $Repo 'commands')) { Link-Item $f.FullName (Join-Path $C "commands\$($f.Name)") }
foreach ($f in Get-ChildItem -LiteralPath (Join-Path $Repo 'hooks')) { Link-Item $f.FullName (Join-Path $C "hooks\$($f.Name)") }
Link-Item (Join-Path $Repo 'scripts') (Join-Path $C 'second-brain\scripts')
Link-Item (Join-Path $Repo 'templates') (Join-Path $C 'second-brain\templates')

# Safe inside the double quotes the hooks eval.
function Esc($s) { [regex]::Replace($s, '(["$`\\])', '\$1') }

$writeConfig = $true
if (Test-Path -LiteralPath $Cfg) {
  if (-not (Confirm-Replace "$Cfg exists. Overwrite it?")) { $writeConfig = $false; $script:Kept = $true; Write-Host "kept    $Cfg" }
}
if ($writeConfig) {
  New-Item -ItemType Directory -Force -Path $CfgDir | Out-Null
  $lines = @(
    '# claude-second-brain settings (read by the hooks and the slash commands)',
    ('VAULTS_DIR="{0}"' -f (Esc $VaultsAbs)),
    ('MAP_FILE="{0}"' -f (Esc $Map)),
    "SYNC=$Sync",
    ('SYNC_REPO="{0}"' -f (Esc $SyncRepo)),
    'NOTES_LANG=es'
  )
  [IO.File]::WriteAllText($Cfg, (($lines -join "`n") + "`n"), $Utf8)
  Write-Host "wrote   $Cfg"
}

if (-not (Test-Path -LiteralPath $Map)) {
  $example = @(
    '# One line per project: ProjectFolderName|VaultName',
    '# The folder name is matched against the folders of the directory Claude Code starts in.',
    '# VaultName is a folder inside the vaults folder that holds an Inicio.md hub note.',
    '# Example:',
    '# my-app|My App'
  )
  [IO.File]::WriteAllText($Map, (($example -join "`n") + "`n"), $Utf8)
  Write-Host "created $Map (add one line per project)"
}

if ($script:Copied) { Write-Host 'note: symlinks are not permitted here, so files were copied. Re-run this installer after pulling updates.' }
if ($script:Kept) { Write-Host 'note: some existing files were kept. Re-run with -Force to replace them.' }
Write-Host ''
Write-Host 'Last step (not done for you): merge this into the "hooks" of ~\.claude\settings.json.'
Write-Host ''
Write-Host ([IO.File]::ReadAllText((Join-Path $Repo 'settings-snippet.json'), $Utf8))
exit 0
