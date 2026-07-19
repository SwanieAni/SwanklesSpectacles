#Requires -Version 5.1
<#
.SYNOPSIS
  Back up then remove stale Glasses mod leftovers from the Toolkit's Data buckets before a clean reinstall.

.DESCRIPTION
  This mod's history has two unreconciled builds (old hand-built UUID
  8428b964-a2e4-0317-9ad0-23c23d6f4538, and the current Cursor-built UUID
  6eb0109c-d84a-02a7-a3e2-c5d739822142). Toolkit project folders that were built up
  manually over multiple sessions/pulls can end up with a mix of both, plus
  cross-mod contamination (e.g. glasses GR2s dropped into BrokenRuneHorns).

  This script:
    1. Backs up (zip) then deletes any OLD-UUID Glasses_8428b964-... folders under
       Data\Public, Data\Generated\Public, Data\Mods, Data\Editor\Mods, Data\Projects.
    2. Lists any OTHER Glasses_* folders under those same buckets that are neither the
       old UUID nor the current NewModFolder (e.g. "GlassesTesting") and only removes
       them if -RemoveOtherGlassesFolders is also passed (confirm these are cruft first).
    3. Finds glasses-named files (Glasses_Round / GlassesRound_ / CLT_Glasses) sitting
       inside any BrokenRuneHorns folder and backs up + removes just those files.

  Never touches the current NewModFolder (the mod you actually want to keep).
  Dry-run by default - pass -Execute to actually write/delete anything.
  CLOSE THE TOOLKIT BEFORE RUNNING WITH -Execute.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File .\Cleanup-StaleGlassesData.ps1 -Bg3Data "C:\Program Files (x86)\Steam\steamapps\common\Baldurs Gate 3 Toolkit\Data"

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File .\Cleanup-StaleGlassesData.ps1 -Bg3Data "C:\Program Files (x86)\Steam\steamapps\common\Baldurs Gate 3 Toolkit\Data" -Execute -RemoveOtherGlassesFolders
#>
[CmdletBinding()]
param(
  [Parameter(Mandatory = $true)]
  [string]$Bg3Data,

  [string]$OldModFolder = 'Glasses_8428b964-a2e4-0317-9ad0-23c23d6f4538',
  [string]$NewModFolder = 'Glasses_6eb0109c-d84a-02a7-a3e2-c5d739822142',
  [string]$BackupRoot = (Join-Path $env:USERPROFILE ("Desktop\GlassesCleanupBackup_{0}" -f (Get-Date -Format 'yyyyMMdd_HHmmss'))),

  [switch]$Execute,
  [switch]$RemoveOtherGlassesFolders
)

$ErrorActionPreference = 'Stop'
$script:DoWrite = [bool]$Execute

function Test-Dir {
  param([string]$Path)
  return (Test-Path -LiteralPath $Path -PathType Container)
}

function Backup-ThenRemove {
  param([string]$Path, [string]$Label)
  if (-not (Test-Dir $Path)) {
    Write-Host ("  [skip] {0} not present: {1}" -f $Label, $Path) -ForegroundColor DarkGray
    return
  }
  $backupDst = Join-Path $BackupRoot $Label
  if ($script:DoWrite) {
    New-Item -ItemType Directory -Force -Path (Split-Path $backupDst -Parent) -ErrorAction SilentlyContinue | Out-Null
    Copy-Item -LiteralPath $Path -Destination $backupDst -Recurse -Force
    Remove-Item -LiteralPath $Path -Recurse -Force
    Write-Host ("  [removed] {0}  (backed up -> {1})" -f $Path, $backupDst) -ForegroundColor Yellow
  }
  else {
    Write-Host ("  [would-backup-then-remove] {0}  (-> {1})" -f $Path, $backupDst) -ForegroundColor Yellow
  }
}

Write-Host ''
Write-Host 'Cleanup stale Glasses mod leftovers' -ForegroundColor Cyan
if ($script:DoWrite) {
  Write-Host 'Mode: EXECUTE (backs up then deletes)' -ForegroundColor Red
}
else {
  Write-Host 'Mode: DRY-RUN (no writes) - pass -Execute to apply' -ForegroundColor Cyan
}
Write-Host ("Bg3Data       : {0}" -f $Bg3Data)
Write-Host ("OldModFolder  : {0}  (will be removed)" -f $OldModFolder)
Write-Host ("NewModFolder  : {0}  (protected, never touched)" -f $NewModFolder)
Write-Host ("BackupRoot    : {0}" -f $BackupRoot)
Write-Host ''

if (-not (Test-Dir $Bg3Data)) {
  throw "Bg3Data not found: $Bg3Data"
}

$procs = @(Get-Process -ErrorAction SilentlyContinue | Where-Object {
    $_.ProcessName -match 'bg3|Baldur|Divinity|Editor|Toolkit' -and $_.ProcessName -notmatch 'Cursor|Code|chrome|steam'
  })
if ($procs) {
  Write-Host 'WARNING: Possible Toolkit/editor processes still running:' -ForegroundColor Red
  $procs | Select-Object -First 10 ProcessName, Id | Format-Table -AutoSize
  Write-Host 'Close the Toolkit fully before -Execute.' -ForegroundColor Red
}

$buckets = [ordered]@{
  'Public'          = (Join-Path $Bg3Data 'Public')
  'Generated.Public' = (Join-Path $Bg3Data 'Generated\Public')
  'Mods'            = (Join-Path $Bg3Data 'Mods')
  'Editor.Mods'     = (Join-Path $Bg3Data 'Editor\Mods')
  'Projects'        = (Join-Path $Bg3Data 'Projects')
}

Write-Host '=== 1) Old-UUID Glasses folders ===' -ForegroundColor Cyan
foreach ($bucketName in $buckets.Keys) {
  $bucketRoot = $buckets[$bucketName]
  if (-not (Test-Dir $bucketRoot)) { continue }
  $oldPath = Join-Path $bucketRoot $OldModFolder
  Backup-ThenRemove -Path $oldPath -Label ("{0}_{1}" -f $bucketName, $OldModFolder)
}

Write-Host ''
Write-Host '=== 2) Other stray Glasses_* folders (not old UUID, not current mod) ===' -ForegroundColor Cyan
$strayFound = @()
foreach ($bucketName in $buckets.Keys) {
  $bucketRoot = $buckets[$bucketName]
  if (-not (Test-Dir $bucketRoot)) { continue }
  $strays = @(Get-ChildItem -LiteralPath $bucketRoot -Directory -Force -ErrorAction SilentlyContinue |
      Where-Object { $_.Name -match '^Glasses' -and $_.Name -ne $OldModFolder -and $_.Name -ne $NewModFolder })
  foreach ($s in $strays) {
    $strayFound += $s.FullName
    if ($RemoveOtherGlassesFolders) {
      Backup-ThenRemove -Path $s.FullName -Label ("{0}_{1}" -f $bucketName, $s.Name)
    }
    else {
      Write-Host ("  [found, NOT removed] {0}" -f $s.FullName) -ForegroundColor Yellow
    }
  }
}
if ($strayFound.Count -eq 0) {
  Write-Host '  none found' -ForegroundColor DarkGray
}
elseif (-not $RemoveOtherGlassesFolders) {
  Write-Host ''
  Write-Host ("  {0} stray folder(s) found above. Confirm these are leftover test attempts, then re-run with -RemoveOtherGlassesFolders -Execute to remove them." -f $strayFound.Count) -ForegroundColor Yellow
}

Write-Host ''
Write-Host '=== 3) Glasses files contaminating BrokenRuneHorns ===' -ForegroundColor Cyan
$hornFolders = @(Get-ChildItem -LiteralPath $Bg3Data -Directory -Recurse -Force -ErrorAction SilentlyContinue |
    Where-Object { $_.Name -match 'BrokenRune|Horns' })
if ($hornFolders.Count -eq 0) {
  Write-Host '  no BrokenRuneHorns-named folders found' -ForegroundColor DarkGray
}
else {
  $anyHit = $false
  foreach ($hf in $hornFolders) {
    $glassHits = @(Get-ChildItem -LiteralPath $hf.FullName -Recurse -File -Force -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -match 'Glasses_Round|GlassesRound_|CLT_Glasses' })
    foreach ($g in $glassHits) {
      $anyHit = $true
      $backupDst = Join-Path $BackupRoot ("BrokenRuneHorns_contamination\{0}" -f $g.Name)
      if ($script:DoWrite) {
        New-Item -ItemType Directory -Force -Path (Split-Path $backupDst -Parent) -ErrorAction SilentlyContinue | Out-Null
        Copy-Item -LiteralPath $g.FullName -Destination $backupDst -Force
        Remove-Item -LiteralPath $g.FullName -Force
        Write-Host ("  [removed] {0}  (backed up -> {1})" -f $g.FullName, $backupDst) -ForegroundColor Yellow
      }
      else {
        Write-Host ("  [would-backup-then-remove] {0}" -f $g.FullName) -ForegroundColor Yellow
      }
    }
  }
  if (-not $anyHit) {
    Write-Host '  no glasses-named files found inside BrokenRuneHorns folder(s)' -ForegroundColor DarkGray
  }
}

Write-Host ''
if ($script:DoWrite) {
  Write-Host 'DONE. Backups saved under:' -ForegroundColor Green
  Write-Host ("  {0}" -f $BackupRoot) -ForegroundColor Green
  Write-Host 'Next: re-run Install-GlassesIntoToolkit.ps1 -Execute -CleanJunk, then Check-GlassesToolkitSetup.ps1 to verify.' -ForegroundColor Green
}
else {
  Write-Host 'Dry-run complete. If this looks right, re-run with -Execute (add -RemoveOtherGlassesFolders once confirmed).' -ForegroundColor Cyan
}
