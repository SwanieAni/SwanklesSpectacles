#Requires -Version 5.1
<#
.SYNOPSIS
  Copy ONLY Toolkit-relevant Glasses assets from the git repo into BG3 Data buckets.

.DESCRIPTION
  Larian Toolkit layout (docs.baldursgate3.game - Creating a New Mod):

    Data\Public\<ModFolder>\              resources, RootTemplates, CharacterCreation, Assets, Content
    Data\Generated\Public\<ModFolder>\    generated GR2 / virtual texture outputs
    Data\Mods\<ModFolder>\                meta.lsx + Localization (packed)

  Does NOT dump the git repo. Never copies: tools, Variants, .git, README, quarantine.
  CLOSE THE TOOLKIT BEFORE RUNNING.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File .\Install-GlassesIntoToolkit.ps1 -SourceRepo "C:\path\to\SwanklesSpectacles"

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File .\Install-GlassesIntoToolkit.ps1 -SourceRepo "C:\path\to\SwanklesSpectacles" -Execute -CleanJunk
#>
[CmdletBinding()]
param(
  [Parameter(Mandatory = $true)]
  [string]$SourceRepo,

  [string]$Bg3Data = 'C:\Program Files (x86)\Steam\steamapps\common\Baldurs Gate 3\Data',
  [string]$ModFolder = 'Glasses_6eb0109c-d84a-02a7-a3e2-c5d739822142',
  [string]$DesktopModPath = 'C:\Users\micha\OneDrive\Desktop\Glasses Mod\Glasses_6eb0109c-d84a-02a7-a3e2-c5d739822142',

  [switch]$Execute,
  [switch]$CleanJunk,
  [switch]$AlsoSyncDesktop,
  [switch]$SkipGenerated,
  [switch]$SkipAssets,

  # Bisection flags - used to isolate which category of mod content triggers a Toolkit crash.
  [switch]$SkipRootMeshes,
  [switch]$SkipCharacterCreation,
  [switch]$SkipRootTemplates,
  [switch]$SkipContent,
  [switch]$WipePublicFirst
)

$ErrorActionPreference = 'Stop'

function Assert-Dir {
  param([string]$Path, [string]$Label)
  if (-not (Test-Path -LiteralPath $Path -PathType Container)) {
    throw ("{0} not found: {1}" -f $Label, $Path)
  }
}

function Ensure-Dir {
  param([string]$Path)
  if (-not (Test-Path -LiteralPath $Path -PathType Container)) {
    if ($script:DoWrite) {
      New-Item -ItemType Directory -Force -Path $Path | Out-Null
    }
    Write-Host ("  [mkdir] {0}" -f $Path) -ForegroundColor DarkGray
  }
}

function Copy-FileTo {
  param([string]$Src, [string]$DstDir)
  Ensure-Dir $DstDir
  $dst = Join-Path $DstDir (Split-Path $Src -Leaf)
  if ($script:DoWrite) {
    Copy-Item -LiteralPath $Src -Destination $dst -Force
  }
  $tag = if ($script:DoWrite) { 'copy' } else { 'would-copy' }
  Write-Host ('  [{0}] {1} -> {2}' -f $tag, $Src, $dst)
}

function Copy-Tree {
  param([string]$SrcDir, [string]$DstDir, [string]$Filter = '*')
  Assert-Dir $SrcDir 'Source'
  Ensure-Dir $DstDir
  $files = @(Get-ChildItem -LiteralPath $SrcDir -Recurse -File -Force -Filter $Filter -ErrorAction SilentlyContinue)
  $tag = if ($script:DoWrite) { 'copy-tree' } else { 'would-copy-tree' }
  Write-Host ('  [{0}] {1} files from {2}' -f $tag, $files.Count, $SrcDir)
  foreach ($f in $files) {
    $rel = $f.FullName.Substring($SrcDir.Length).TrimStart('\', '/')
    $dest = Join-Path $DstDir $rel
    $destParent = Split-Path $dest -Parent
    if ($script:DoWrite) {
      if (-not (Test-Path -LiteralPath $destParent)) {
        New-Item -ItemType Directory -Force -Path $destParent | Out-Null
      }
      Copy-Item -LiteralPath $f.FullName -Destination $dest -Force
    }
  }
}

function Remove-JunkUnder {
  param([string]$Root)
  if (-not (Test-Path -LiteralPath $Root)) { return }

  $junkExact = @(
    'tools', 'Variants', '.git', 'README.md', 'README.MD',
    '_quarantine_generated_visuals', '_quarantine_visuals', '_quarantine',
    'Generated_OFF', '.gitignore', '.gitattributes'
  )

  foreach ($name in $junkExact) {
    $p = Join-Path $Root $name
    if (Test-Path -LiteralPath $p) {
      if ($script:DoWrite) {
        Remove-Item -LiteralPath $p -Recurse -Force -ErrorAction SilentlyContinue
      }
      $tag = if ($script:DoWrite) { 'removed' } else { 'would-remove' }
      Write-Host ('  [{0}-junk] {1}' -f $tag, $p) -ForegroundColor Yellow
    }
  }

  $badFiles = @(Get-ChildItem -LiteralPath $Root -Recurse -File -Force -ErrorAction SilentlyContinue |
      Where-Object {
        $_.Extension -in @('.ps1', '.py', '.md', '.csv') -or
        $_.Name -in @('material_assignments.csv', 'visual_resource_guids.csv')
      })
  foreach ($b in $badFiles) {
    if ($script:DoWrite) {
      Remove-Item -LiteralPath $b.FullName -Force -ErrorAction SilentlyContinue
    }
    $tag = if ($script:DoWrite) { 'removed' } else { 'would-remove' }
    Write-Host ('  [{0}-junk-file] {1}' -f $tag, $b.FullName) -ForegroundColor Yellow
  }
}

$script:DoWrite = [bool]$Execute

Assert-Dir $SourceRepo 'SourceRepo'
Assert-Dir $Bg3Data 'Bg3Data'

$publicDst = Join-Path $Bg3Data ("Public\{0}" -f $ModFolder)
$genDst = Join-Path $Bg3Data ("Generated\Public\{0}" -f $ModFolder)
$modsDst = Join-Path $Bg3Data ("Mods\{0}" -f $ModFolder)

Write-Host ''
Write-Host 'Install Glasses assets into Toolkit Data buckets' -ForegroundColor Cyan
if ($script:DoWrite) {
  Write-Host 'Mode: EXECUTE (writes files)'
}
else {
  Write-Host 'Mode: DRY-RUN (no writes) - pass -Execute to apply'
}
Write-Host ("SourceRepo : {0}" -f $SourceRepo)
Write-Host ("Bg3Data    : {0}" -f $Bg3Data)
Write-Host ("ModFolder  : {0}" -f $ModFolder)
Write-Host ("Public     : {0}" -f $publicDst)
Write-Host ("Generated  : {0}" -f $genDst)
Write-Host ("Mods       : {0}" -f $modsDst)
Write-Host ''

if (-not (Test-Path -LiteralPath $publicDst)) {
  Write-Host 'WARNING: Public mod folder missing. Toolkit normally creates this when you create/open the Glasses project.' -ForegroundColor Yellow
  Write-Host ("         Will create on -Execute: {0}" -f $publicDst) -ForegroundColor Yellow
}
if (-not (Test-Path -LiteralPath $genDst)) {
  Write-Host 'WARNING: Generated\Public mod folder missing.' -ForegroundColor Yellow
}

$procs = @(Get-Process -ErrorAction SilentlyContinue | Where-Object {
    $_.ProcessName -match 'bg3|Baldur|Divinity|Editor|Toolkit' -and $_.ProcessName -notmatch 'Cursor|Code|chrome|steam'
  })
if ($procs) {
  Write-Host 'WARNING: Possible Toolkit/editor processes still running:' -ForegroundColor Red
  $procs | Select-Object -First 10 ProcessName, Id | Format-Table -AutoSize
  Write-Host 'Close Toolkit fully before -Execute.' -ForegroundColor Red
}

if ($CleanJunk) {
  Write-Host ''
  Write-Host '=== Clean junk (crash bait) ===' -ForegroundColor Yellow
  foreach ($root in @($publicDst, $genDst, $modsDst, $DesktopModPath)) {
    if (Test-Path -LiteralPath $root) {
      Write-Host ("Scanning: {0}" -f $root)
      Remove-JunkUnder $root
    }
  }
}

Write-Host ''
Write-Host ("=== 1) Data\Public\{0}  (resources / CC / Content / Assets) ===" -f $ModFolder) -ForegroundColor Cyan

if ($WipePublicFirst -and (Test-Path -LiteralPath $publicDst)) {
  if ($script:DoWrite) {
    Remove-Item -LiteralPath $publicDst -Recurse -Force
    Write-Host ("  [wiped] {0}" -f $publicDst) -ForegroundColor Yellow
  }
  else {
    Write-Host ("  [would-wipe] {0}" -f $publicDst) -ForegroundColor Yellow
  }
}

Ensure-Dir $publicDst

if (-not $SkipRootMeshes) {
  $rootFiles = @(Get-ChildItem -LiteralPath $SourceRepo -File -Force -ErrorAction SilentlyContinue | Where-Object {
      ($_.Extension -in @('.GR2', '.gr2', '.xml', '.dds')) -and
      (
        $_.Name -match 'CLT_Glasses_Round' -or
        $_.Name -like 'GlassesRound_*'
      )
    })
  Write-Host ("Root mesh/texture files to Public: {0}" -f $rootFiles.Count)
  foreach ($f in $rootFiles) {
    Copy-FileTo $f.FullName $publicDst
  }
}
else {
  Write-Host 'SKIP root meshes/textures (-SkipRootMeshes)' -ForegroundColor DarkGray
}

if (-not $SkipCharacterCreation) {
  $srcCc = Join-Path $SourceRepo 'CharacterCreation'
  if (Test-Path -LiteralPath $srcCc) {
    Write-Host 'CharacterCreation -> Public\CharacterCreation'
    Copy-Tree $srcCc (Join-Path $publicDst 'CharacterCreation')
  }
  else {
    Write-Host 'SKIP missing repo CharacterCreation' -ForegroundColor Yellow
  }
}
else {
  Write-Host 'SKIP CharacterCreation (-SkipCharacterCreation)' -ForegroundColor DarkGray
}

if (-not $SkipRootTemplates) {
  $srcRt = Join-Path $SourceRepo 'RootTemplates'
  if (Test-Path -LiteralPath $srcRt) {
    Write-Host 'RootTemplates -> Public\RootTemplates'
    Copy-Tree $srcRt (Join-Path $publicDst 'RootTemplates')
  }
  else {
    Write-Host 'SKIP missing repo RootTemplates' -ForegroundColor Yellow
  }
}
else {
  Write-Host 'SKIP RootTemplates (-SkipRootTemplates)' -ForegroundColor DarkGray
}

if (-not $SkipContent) {
  $srcPak = Join-Path $SourceRepo 'Content\[PAK]_Glasses'
  if (Test-Path -LiteralPath $srcPak) {
    Write-Host 'Content\[PAK]_Glasses -> Public\Content\[PAK]_Glasses'
    Copy-Tree $srcPak (Join-Path $publicDst 'Content\[PAK]_Glasses')
  }
  else {
    Write-Host 'SKIP missing repo Content\[PAK]_Glasses' -ForegroundColor Yellow
  }

  $srcPakGen = Join-Path $SourceRepo 'Content\[PAK]_Generated_6eb0109c-d84a-02a7-a3e2-c5d739822142'
  if (Test-Path -LiteralPath $srcPakGen) {
    Write-Host 'Content\[PAK]_Generated_* -> Public\Content\[PAK]_Generated_*'
    Copy-Tree $srcPakGen (Join-Path $publicDst 'Content\[PAK]_Generated_6eb0109c-d84a-02a7-a3e2-c5d739822142')
  }
}
else {
  Write-Host 'SKIP Content\[PAK]_Glasses and [PAK]_Generated_* (-SkipContent)' -ForegroundColor DarkGray
}

if (-not $SkipAssets) {
  $srcAssets = Join-Path $SourceRepo 'Assets'
  if (Test-Path -LiteralPath $srcAssets) {
    Write-Host 'Assets -> Public\Assets'
    Copy-Tree $srcAssets (Join-Path $publicDst 'Assets')
  }
  else {
    Write-Host 'SKIP missing repo Assets' -ForegroundColor Yellow
  }
}
else {
  Write-Host 'SKIP Assets (-SkipAssets)' -ForegroundColor DarkGray
}

if (-not $SkipGenerated) {
  Write-Host ''
  Write-Host ("=== 2) Data\Generated\Public\{0} ===" -f $ModFolder) -ForegroundColor Cyan
  $srcGen = Join-Path $SourceRepo ("Generated\Public\{0}" -f $ModFolder)
  if (Test-Path -LiteralPath $srcGen) {
    Ensure-Dir $genDst
    Copy-Tree $srcGen $genDst
  }
  else {
    Write-Host ("SKIP missing repo Generated\Public\{0}" -f $ModFolder) -ForegroundColor Yellow
  }
}
else {
  Write-Host ''
  Write-Host 'SKIP Generated (-SkipGenerated)' -ForegroundColor DarkGray
}

Write-Host ''
Write-Host ("=== 3) Data\Mods\{0}\Localization ===" -f $ModFolder) -ForegroundColor Cyan
$srcLoca = Join-Path $SourceRepo 'Localization'
if (Test-Path -LiteralPath $srcLoca) {
  if (-not (Test-Path -LiteralPath $modsDst)) {
    Write-Host ("WARNING: Data\Mods\{0} missing - Toolkit should have created this with meta.lsx." -f $ModFolder) -ForegroundColor Yellow
    Write-Host '         Creating Localization only; will NOT invent meta.lsx.' -ForegroundColor Yellow
  }
  $dstLoca = Join-Path $modsDst 'Localization'
  Copy-Tree $srcLoca $dstLoca
}
else {
  Write-Host 'SKIP missing repo Localization' -ForegroundColor Yellow
}

$meta = Join-Path $modsDst 'meta.lsx'
if (Test-Path -LiteralPath $meta) {
  Write-Host ("OK meta.lsx left untouched: {0}" -f $meta) -ForegroundColor Green
}
else {
  Write-Host ("WARNING: No meta.lsx at {0} - open/create the Glasses project in Toolkit first so it generates meta." -f $meta) -ForegroundColor Red
}

if ($AlsoSyncDesktop) {
  Write-Host ''
  Write-Host '=== ALSO syncing Desktop copy (not a Toolkit bucket) ===' -ForegroundColor Yellow
  Ensure-Dir $DesktopModPath
  Copy-Tree $publicDst $DesktopModPath
}
else {
  Write-Host ''
  Write-Host 'Desktop path NOT modified (correct). Pass -AlsoSyncDesktop only if you truly need that mirror.' -ForegroundColor DarkGray
  Write-Host ("Desktop path was: {0}" -f $DesktopModPath)
}

Write-Host ''
Write-Host '=== Intentionally NOT copied (repo-only / crash bait) ===' -ForegroundColor DarkGray
Write-Host '  tools\, Variants\, .git\, README.md, *.ps1, CSV maps, quarantine folders'

Write-Host ''
if ($script:DoWrite) {
  Write-Host 'DONE. Re-open the Glasses project in Toolkit (Steam Data), not BrokenRuneHorns, not a Desktop folder.' -ForegroundColor Green
  Write-Host 'If it still crashes: re-run Check-GlassesToolkitSetup.ps1 and paste the output.' -ForegroundColor Green
}
else {
  Write-Host 'Dry-run complete. If the destinations look right, re-run with -Execute -CleanJunk' -ForegroundColor Cyan
}
