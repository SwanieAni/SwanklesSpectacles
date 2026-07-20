#Requires -Version 5.1
<#
.SYNOPSIS
  Diagnose Glasses mod layout against what the BG3 Toolkit actually expects.

.DESCRIPTION
  Official Larian Toolkit layout (docs.baldursgate3.game - Creating a New Mod):

    <BG3>\Data\Projects\<ModFolder>          project browser entry
    <BG3>\Data\Editor\Mods\<ModFolder>       editor-only data
    <BG3>\Data\Mods\<ModFolder>              packed: loca / UI / scripts / meta
    <BG3>\Data\Public\<ModFolder>            packed: resources, RootTemplates, CCAV, Assets, Content
    <BG3>\Data\Generated\Public\<ModFolder>  packed: generated meshes / virtual textures / DDS

  Audits those buckets + the Desktop path. Flags junk that crashes Toolkit
  when a full git repo was dumped into Data.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File .\Check-GlassesToolkitSetup.ps1

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File .\Check-GlassesToolkitSetup.ps1 -OutFile "$env:USERPROFILE\Desktop\glasses-check.txt"
#>
[CmdletBinding()]
param(
  [string]$Bg3Data = 'C:\Program Files (x86)\Steam\steamapps\common\Baldurs Gate 3\Data',
  [string]$ModFolder = 'Glasses_6eb0109c-d84a-02a7-a3e2-c5d739822142',
  [string]$DesktopModPath = 'C:\Users\micha\OneDrive\Desktop\Glasses Mod\Glasses_6eb0109c-d84a-02a7-a3e2-c5d739822142',
  [string]$SourceRepo = '',
  [string]$OutFile = ''
)

$ErrorActionPreference = 'Continue'
$script:Findings = New-Object System.Collections.Generic.List[object]
$script:Lines = New-Object System.Collections.Generic.List[string]

function Write-Report {
  param([string]$Text)
  $script:Lines.Add($Text) | Out-Null
  Write-Host $Text
}

function Add-Finding {
  param(
    [ValidateSet('OK', 'INFO', 'WARN', 'ERROR')][string]$Severity,
    [string]$Area,
    [string]$Message
  )
  $script:Findings.Add([pscustomobject]@{
      Severity = $Severity
      Area     = $Area
      Message  = $Message
    }) | Out-Null
  $color = switch ($Severity) {
    'OK' { 'Green' }
    'INFO' { 'Cyan' }
    'WARN' { 'Yellow' }
    'ERROR' { 'Red' }
  }
  $line = '[{0}] {1}: {2}' -f $Severity, $Area, $Message
  Write-Host $line -ForegroundColor $color
  $script:Lines.Add($line) | Out-Null
}

function Test-Dir {
  param([string]$Path)
  return (Test-Path -LiteralPath $Path -PathType Container)
}

function Get-FileCount {
  param([string]$Path, [string]$Filter = '*')
  if (-not (Test-Dir $Path)) { return -1 }
  return @(Get-ChildItem -LiteralPath $Path -Recurse -File -Force -Filter $Filter -ErrorAction SilentlyContinue).Count
}

function Get-TopNames {
  param([string]$Path, [int]$Take = 40)
  if (-not (Test-Dir $Path)) { return @() }
  return @(Get-ChildItem -LiteralPath $Path -Force -ErrorAction SilentlyContinue |
      Select-Object -First $Take -ExpandProperty Name)
}

function Get-DirSummary {
  param([string]$Path)
  if (-not (Test-Dir $Path)) { return $null }
  $files = @(Get-ChildItem -LiteralPath $Path -Recurse -File -Force -ErrorAction SilentlyContinue)
  $dirs = @(Get-ChildItem -LiteralPath $Path -Directory -Force -ErrorAction SilentlyContinue)
  $ext = $files | Group-Object Extension | Sort-Object Count -Descending |
    Select-Object -First 12 @{ n = 'Ext'; e = { if ($_.Name) { $_.Name } else { '(none)' } } }, Count
  return [pscustomobject]@{
    Exists     = $true
    FileCount  = $files.Count
    TopDirs    = @($dirs | Select-Object -ExpandProperty Name)
    TopFiles   = @(Get-ChildItem -LiteralPath $Path -File -Force -ErrorAction SilentlyContinue |
        Select-Object -First 25 -ExpandProperty Name)
    Extensions = $ext
    Bytes      = ($files | Measure-Object Length -Sum).Sum
  }
}

function Find-Junk {
  param([string]$Path, [string]$Area)
  if (-not (Test-Dir $Path)) { return }

  $junkNames = @(
    'tools', 'Variants', '.git', 'README.md', 'README.MD',
    '_quarantine_generated_visuals', '_quarantine_visuals', '_quarantine',
    'Generated_OFF', '.gitignore', '.gitattributes', 'LICENSE', 'LICENSE.md'
  )

  foreach ($j in $junkNames) {
    $hit = Join-Path $Path $j
    if (Test-Path -LiteralPath $hit) {
      Add-Finding ERROR $Area ("Junk that must NOT be in Toolkit Data: {0}  ({1})" -f $j, $hit)
    }
  }

  $bad = @(Get-ChildItem -LiteralPath $Path -Recurse -File -Force -ErrorAction SilentlyContinue |
      Where-Object {
        $_.Extension -in @('.ps1', '.py', '.md', '.csv') -or
        $_.Name -match '^(Generate-|Bisect-|Check-|Install-)' -or
        $_.Name -eq 'material_assignments.csv' -or
        $_.Name -eq 'visual_resource_guids.csv'
      } | Select-Object -First 30)

  foreach ($b in $bad) {
    Add-Finding ERROR $Area ("Repo/tool file inside Toolkit Data: {0}" -f $b.FullName)
  }

  foreach ($marker in @('.git', 'Variants', 'tools')) {
    $nested = @(Get-ChildItem -LiteralPath $Path -Recurse -Directory -Force -Filter $marker -ErrorAction SilentlyContinue |
        Select-Object -First 5)
    foreach ($n in $nested) {
      Add-Finding ERROR $Area ("Nested junk folder: {0}" -f $n.FullName)
    }
  }
}

function Show-Summary {
  param([string]$Title, $Summary)
  Write-Report ''
  Write-Report ("==== {0} ====" -f $Title)
  if (-not $Summary -or -not $Summary.Exists) {
    Write-Report '  (missing)'
    return
  }
  Write-Report ('  Files: {0:N0}   Bytes: {1:N0}' -f $Summary.FileCount, $Summary.Bytes)
  if ($Summary.TopDirs.Count) {
    Write-Report ('  Top dirs: {0}' -f ($Summary.TopDirs -join ', '))
  }
  if ($Summary.TopFiles.Count) {
    Write-Report ('  Top files: {0}' -f ($Summary.TopFiles -join ', '))
  }
  if ($Summary.Extensions) {
    $extLine = ($Summary.Extensions | ForEach-Object { '{0}={1}' -f $_.Ext, $_.Count }) -join '  '
    Write-Report ("  Extensions: {0}" -f $extLine)
  }
}

Write-Report 'Glasses Toolkit setup check'
Write-Report ('When: {0}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'))
Write-Report ('User: {0}\{1}' -f $env:USERDOMAIN, $env:USERNAME)
Write-Report ('Bg3Data: {0}' -f $Bg3Data)
Write-Report ('ModFolder: {0}' -f $ModFolder)
Write-Report ('DesktopModPath: {0}' -f $DesktopModPath)
Write-Report ''

if (-not (Test-Dir $Bg3Data)) {
  Add-Finding ERROR 'Bg3Data' ("Data folder not found. Toolkit path is wrong: {0}" -f $Bg3Data)
  Write-Report 'STOP: fix -Bg3Data and re-run.'
  if ($OutFile) { $script:Lines | Set-Content -LiteralPath $OutFile -Encoding UTF8 }
  exit 2
}
Add-Finding OK 'Bg3Data' ("Exists: {0}" -f $Bg3Data)

$dataKids = Get-TopNames $Bg3Data 80
Write-Report ('Data top-level: {0}' -f ($dataKids -join ', '))

foreach ($required in @('Public', 'Generated', 'Mods', 'Projects', 'Editor')) {
  $p = Join-Path $Bg3Data $required
  if (Test-Dir $p) {
    Add-Finding OK 'ToolkitBuckets' ("Present: Data\{0}" -f $required)
  }
  else {
    $sev = if ($required -in @('Public', 'Generated', 'Mods')) { 'ERROR' } else { 'WARN' }
    Add-Finding $sev 'ToolkitBuckets' ("Missing Data\{0} (Toolkit expects this under the game Data path)" -f $required)
  }
}

$paths = [ordered]@{
  Projects        = (Join-Path $Bg3Data "Projects\$ModFolder")
  EditorMods      = (Join-Path $Bg3Data "Editor\Mods\$ModFolder")
  Mods            = (Join-Path $Bg3Data "Mods\$ModFolder")
  Public          = (Join-Path $Bg3Data "Public\$ModFolder")
  GeneratedPublic = (Join-Path $Bg3Data "Generated\Public\$ModFolder")
  DesktopCopy     = $DesktopModPath
}

$summaries = @{}
foreach ($key in $paths.Keys) {
  $summaries[$key] = Get-DirSummary $paths[$key]
  Show-Summary $key $summaries[$key]
  if ($key -eq 'DesktopCopy') { continue }

  if (-not (Test-Dir $paths[$key])) {
    $sev = if ($key -in @('Public', 'GeneratedPublic', 'Mods')) { 'ERROR' } else { 'WARN' }
    Add-Finding $sev $key ("Missing: {0}" -f $paths[$key])
  }
  else {
    Add-Finding OK $key ("Exists ({0} files)" -f $summaries[$key].FileCount)
    Find-Junk -Path $paths[$key] -Area $key
  }
}

$public = $paths['Public']
if (Test-Dir $public) {
  foreach ($d in @('CharacterCreation', 'RootTemplates', 'Content', 'Assets')) {
    $p = Join-Path $public $d
    if (Test-Dir $p) {
      $n = Get-FileCount $p
      Add-Finding OK 'PublicLayout' ("Public\{0} present ({1} files)" -f $d, $n)
    }
    else {
      Add-Finding WARN 'PublicLayout' ("Public\{0} missing - Toolkit CC / resources usually live here" -f $d)
    }
  }

  $content = Join-Path $public 'Content'
  if (Test-Dir $content) {
    $pakDirs = @(Get-ChildItem -LiteralPath $content -Directory -Force -ErrorAction SilentlyContinue)
    Write-Report ('  Content children: {0}' -f (($pakDirs | ForEach-Object { $_.Name }) -join ', '))
    $glassesPak = Join-Path $content '[PAK]_Glasses'
    if (Test-Dir $glassesPak) {
      $lsf = Get-FileCount $glassesPak '*.lsf'
      Add-Finding OK 'Content' ("Content\[PAK]_Glasses has {0} .lsf files" -f $lsf)
      if ($lsf -lt 100) {
        Add-Finding WARN 'Content' ("Very few VisualResource .lsf files ({0}) - dual color set is ~1400+" -f $lsf)
      }
    }
    else {
      Add-Finding WARN 'Content' 'No Content\[PAK]_Glasses - Resource Manager package may be named differently'
      foreach ($pd in $pakDirs) {
        $c = Get-FileCount $pd.FullName
        Write-Report ('    {0}: {1} files' -f $pd.Name, $c)
      }
    }
  }

  $cc = Join-Path $public 'CharacterCreation'
  if (Test-Dir $cc) {
    $ccFiles = @(Get-ChildItem -LiteralPath $cc -File -Force -ErrorAction SilentlyContinue)
    Write-Report ('  CharacterCreation files: {0}' -f (($ccFiles | ForEach-Object { $_.Name }) -join ', '))
    foreach ($need in @('CharacterCreationAppearanceVisuals.lsx', 'CharacterCreationIconSettings.lsx')) {
      if (Test-Path -LiteralPath (Join-Path $cc $need)) {
        Add-Finding OK 'CharacterCreation' ("Has {0}" -f $need)
      }
      else {
        Add-Finding ERROR 'CharacterCreation' ("Missing {0}" -f $need)
      }
    }
  }

  $rt = Join-Path $public 'RootTemplates'
  if (Test-Dir $rt) {
    $rtCount = Get-FileCount $rt '*.lsf'
    Add-Finding OK 'RootTemplates' ("{0} .lsf under Public\RootTemplates" -f $rtCount)
  }

  $gr2 = @(Get-ChildItem -LiteralPath $public -File -Filter '*.GR2' -Force -ErrorAction SilentlyContinue).Count
  $dds = @(Get-ChildItem -LiteralPath $public -File -Filter '*.dds' -Force -ErrorAction SilentlyContinue).Count
  $xml = @(Get-ChildItem -LiteralPath $public -File -Filter '*.xml' -Force -ErrorAction SilentlyContinue).Count
  Write-Report ("  Public root meshes/textures: GR2={0}  xml={1}  dds={2}" -f $gr2, $xml, $dds)
  if ($gr2 -eq 0) {
    Add-Finding WARN 'PublicMeshes' ("No .GR2 at Public\{0} root (BASE/Dual meshes often live here)" -f $ModFolder)
  }
  else {
    Add-Finding OK 'PublicMeshes' ("{0} .GR2 at Public root" -f $gr2)
  }
}

$gen = $paths['GeneratedPublic']
if (Test-Dir $gen) {
  $genGr2 = Get-FileCount $gen '*.GR2'
  Add-Finding INFO 'Generated' ("{0} .GR2 under Generated\Public\{1}" -f $genGr2, $ModFolder)
  if ($genGr2 -eq 0) {
    Add-Finding WARN 'Generated' 'Generated Public folder exists but has 0 GR2 - variant VisualResources may point at missing sources'
  }
  Find-Junk -Path $gen -Area 'GeneratedPublic'
}

$mods = $paths['Mods']
if (Test-Dir $mods) {
  $meta = Join-Path $mods 'meta.lsx'
  if (Test-Path -LiteralPath $meta) {
    Add-Finding OK 'Mods' 'meta.lsx present'
    try {
      [xml]$metaXml = Get-Content -LiteralPath $meta -Raw -Encoding UTF8
      $attrs = @{}
      foreach ($a in $metaXml.SelectNodes('//attribute')) {
        $attrs[$a.id] = $a.value
      }
      foreach ($k in @('Name', 'Folder', 'UUID', 'Version64', 'Author')) {
        if ($attrs.ContainsKey($k)) {
          Write-Report ('  meta.{0} = {1}' -f $k, $attrs[$k])
        }
      }
      if ($attrs.ContainsKey('Folder') -and $attrs['Folder'] -ne $ModFolder) {
        $msg = "meta.lsx Folder='{0}' does NOT match Public folder name '{1}' - Toolkit/game will mis-resolve paths" -f $attrs['Folder'], $ModFolder
        Add-Finding ERROR 'Mods' $msg
      }
      if ($attrs.ContainsKey('UUID') -and $ModFolder -notmatch [regex]::Escape($attrs['UUID'])) {
        Add-Finding WARN 'Mods' ("meta UUID {0} not reflected in folder name {1}" -f $attrs['UUID'], $ModFolder)
      }
    }
    catch {
      Add-Finding ERROR 'Mods' ("meta.lsx could not be parsed as XML: {0}" -f $_.Exception.Message)
    }
  }
  else {
    Add-Finding ERROR 'Mods' ("Missing meta.lsx at {0} - Toolkit mod is incomplete" -f $meta)
  }

  $loca = Join-Path $mods 'Localization'
  if (Test-Dir $loca) {
    $locaFiles = Get-FileCount $loca
    Add-Finding OK 'Mods' ("Localization present ({0} files)" -f $locaFiles)
  }
  else {
    Add-Finding WARN 'Mods' ("No Localization under Data\Mods\{0} (loca usually lives here for Toolkit packs)" -f $ModFolder)
  }
}

$proj = $paths['Projects']
if (Test-Dir $proj) {
  $thumb = Join-Path $proj 'thumbnail.png'
  if (Test-Path -LiteralPath $thumb) {
    Add-Finding OK 'Projects' 'thumbnail.png present'
  }
  else {
    Add-Finding INFO 'Projects' 'No thumbnail.png (optional)'
  }
  Write-Report ('  Projects children: {0}' -f ((Get-TopNames $proj 30) -join ', '))
}

Write-Report ''
Write-Report '==== Desktop path (NOT a Toolkit Data bucket) ===='
if (-not (Test-Dir $DesktopModPath)) {
  Add-Finding WARN 'DesktopCopy' ("Path missing: {0}" -f $DesktopModPath)
}
else {
  Add-Finding WARN 'DesktopCopy' 'Exists outside BG3\Data - Toolkit does NOT use this as Public/Mods/Generated. If Toolkit opens the Steam Data project, this Desktop copy is a duplicate/trap.'
  Show-Summary 'DesktopCopy' $summaries['DesktopCopy']
  Find-Junk -Path $DesktopModPath -Area 'DesktopCopy'

  $parent = Split-Path $DesktopModPath -Parent
  Write-Report ('  Parent folder: {0}' -f $parent)
  Write-Report ('  Parent children: {0}' -f ((Get-TopNames $parent 40) -join ', '))

  foreach ($marker in @('.git', 'tools', 'Variants', 'README.md')) {
    $p1 = Join-Path $DesktopModPath $marker
    $p2 = Join-Path $parent $marker
    if (Test-Path -LiteralPath $p1) {
      Add-Finding ERROR 'DesktopCopy' ("Looks like git/repo junk inside Desktop mod folder: {0}" -f $marker)
    }
    if (Test-Path -LiteralPath $p2) {
      Add-Finding ERROR 'DesktopCopy' ("Looks like git/repo junk in Desktop parent: {0}" -f $marker)
    }
  }
}

Write-Report ''
Write-Report '==== Cross-mod contamination scan ===='
foreach ($bucket in @('Public', 'Generated\Public', 'Mods')) {
  $root = Join-Path $Bg3Data $bucket
  if (-not (Test-Dir $root)) { continue }
  $others = @(Get-ChildItem -LiteralPath $root -Directory -Force -ErrorAction SilentlyContinue |
      Where-Object { $_.Name -ne $ModFolder })
  foreach ($o in $others) {
    $glassHits = @(Get-ChildItem -LiteralPath $o.FullName -Recurse -File -Force -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -match 'Glasses_Round|GlassesRound_|CLT_Glasses' } |
        Select-Object -First 15)
    if ($glassHits.Count -gt 0) {
      Add-Finding ERROR 'Contamination' ("Glasses assets found under OTHER mod '{0}' ({1}). Example: {2}" -f $o.Name, $bucket, $glassHits[0].FullName)
      foreach ($h in ($glassHits | Select-Object -First 5)) {
        Write-Report ("    {0}" -f $h.FullName)
      }
    }
  }
}

$hornHits = @(Get-ChildItem -LiteralPath $Bg3Data -Directory -Recurse -Force -ErrorAction SilentlyContinue |
    Where-Object { $_.Name -match 'BrokenRune|Horns' } | Select-Object -First 20)
if ($hornHits.Count) {
  Write-Report 'Related folders named BrokenRune/Horns:'
  foreach ($h in $hornHits) { Write-Report ("  {0}" -f $h.FullName) }
}

if ($SourceRepo -and (Test-Dir $SourceRepo)) {
  Write-Report ''
  Write-Report '==== Source repo comparison ===='
  Write-Report ("SourceRepo: {0}" -f $SourceRepo)
  $repoPak = Join-Path $SourceRepo 'Content\[PAK]_Glasses'
  $repoGen = Join-Path $SourceRepo ("Generated\Public\{0}" -f $ModFolder)
  $repoAssets = Join-Path $SourceRepo 'Assets'
  $repoCcav = Join-Path $SourceRepo 'CharacterCreation\CharacterCreationAppearanceVisuals.lsx'
  Write-Report ('  repo root GR2: {0}' -f @(Get-ChildItem -LiteralPath $SourceRepo -File -Filter '*.GR2' -ErrorAction SilentlyContinue).Count)
  if (Test-Path -LiteralPath $repoPak) {
    Write-Report ('  repo PAK_Glasses: {0}' -f @(Get-ChildItem -LiteralPath $repoPak -File -ErrorAction SilentlyContinue).Count)
  }
  else {
    Write-Report '  repo PAK_Glasses: missing'
  }
  if (Test-Dir $repoGen) {
    Write-Report ('  repo GeneratedGR2: {0}' -f @(Get-ChildItem -LiteralPath $repoGen -File -Filter '*.GR2' -ErrorAction SilentlyContinue).Count)
  }
  else {
    Write-Report '  repo GeneratedGR2: missing'
  }
  if (Test-Dir $repoAssets) {
    Write-Report ('  repo Assets: {0}' -f (Get-FileCount $repoAssets))
  }
  else {
    Write-Report '  repo Assets: missing'
  }
  Write-Report ('  repo CCAV present: {0}' -f (Test-Path -LiteralPath $repoCcav))
}
else {
  Add-Finding INFO 'SourceRepo' 'Not provided / missing - re-run with -SourceRepo path to compare expected file counts'
}

if ($SourceRepo -and (Test-Dir $SourceRepo)) {
  Write-Report ''
  Write-Report '==== Orphan-file detection (Toolkit bucket vs. git repo) ===='
  Write-Report 'Flags files sitting in a Toolkit Data bucket whose exact relative path has no match anywhere in the current git repo - a strong signal of stale content left over from a prior mod iteration (old UUID, old branch, cross-mod contamination, etc).'

  $gitCmd = Get-Command git -ErrorAction SilentlyContinue
  if (-not $gitCmd) {
    Add-Finding INFO 'Orphans' 'git.exe not found on PATH - skipping orphan-file comparison'
  }
  elseif (-not (Test-Dir (Join-Path $SourceRepo '.git'))) {
    Add-Finding INFO 'Orphans' ("SourceRepo {0} is not a git checkout (.git missing) - skipping orphan-file comparison" -f $SourceRepo)
  }
  else {
    $repoFilesRaw = & git -C $SourceRepo ls-tree -r --name-only HEAD 2>$null
    if ($LASTEXITCODE -ne 0 -or -not $repoFilesRaw) {
      Add-Finding WARN 'Orphans' 'git ls-tree failed - skipping orphan-file comparison'
    }
    else {
      $repoFileSet = New-Object System.Collections.Generic.HashSet[string] ([StringComparer]::OrdinalIgnoreCase)
      foreach ($rf in $repoFilesRaw) {
        [void]$repoFileSet.Add(($rf -replace '/', '\'))
      }

      # Files the Toolkit itself owns (never come from the repo) - not orphans even though absent from repoFileSet.
      $toolkitOwned = New-Object System.Collections.Generic.HashSet[string] ([StringComparer]::OrdinalIgnoreCase)
      [void]$toolkitOwned.Add('meta.lsx')
      [void]$toolkitOwned.Add('thumbnail.png')

      # Already reported clearly by Find-Junk - skip here to avoid duplicate/confusing noise.
      $junkNamesLower = @('tools', 'variants', '.git', 'readme.md', '_quarantine_generated_visuals',
        '_quarantine_visuals', '_quarantine', 'generated_off', '.gitignore', '.gitattributes',
        'license', 'license.md')

      function Find-OrphanFiles {
        param([string]$BucketRoot, [string]$BucketLabel, [string]$RepoPrefix = '')
        if (-not (Test-Dir $BucketRoot)) { return }
        $files = @(Get-ChildItem -LiteralPath $BucketRoot -Recurse -File -Force -ErrorAction SilentlyContinue)
        $orphanCount = 0
        $examples = @()
        foreach ($f in $files) {
          $rel = $f.FullName.Substring($BucketRoot.Length).TrimStart('\', '/')
          if ($toolkitOwned.Contains($f.Name)) { continue }
          $topSegment = ($rel -split '\\')[0].ToLowerInvariant()
          if ($junkNamesLower -contains $topSegment) { continue }
          if ($f.Extension -in @('.ps1', '.py', '.md', '.csv')) { continue }
          $repoRel = $RepoPrefix + $rel
          if (-not $repoFileSet.Contains($repoRel)) {
            $orphanCount++
            if ($examples.Count -lt 10) { $examples += $rel }
          }
        }
        if ($orphanCount -gt 0) {
          Add-Finding WARN 'Orphans' ("{0}: {1} file(s) with no matching path in the current git repo (stale/leftover content)" -f $BucketLabel, $orphanCount)
          foreach ($ex in $examples) {
            Write-Report ("    orphan: {0}" -f $ex)
          }
          if ($orphanCount -gt $examples.Count) {
            Write-Report ("    ... and {0} more" -f ($orphanCount - $examples.Count))
          }
        }
        else {
          Add-Finding OK 'Orphans' ("{0}: 0 orphan files - every file matches the current repo" -f $BucketLabel)
        }
      }

      Find-OrphanFiles -BucketRoot $paths['Public'] -BucketLabel 'Public'
      Find-OrphanFiles -BucketRoot $paths['GeneratedPublic'] -BucketLabel 'GeneratedPublic' -RepoPrefix ("Generated\Public\{0}\" -f $ModFolder)
      $modsLoca = Join-Path $paths['Mods'] 'Localization'
      Find-OrphanFiles -BucketRoot $modsLoca -BucketLabel 'Mods\Localization' -RepoPrefix 'Localization\'
    }
  }
}
else {
  Add-Finding INFO 'Orphans' 'Skipping orphan-file detection - requires -SourceRepo pointed at a git checkout'
}

$cfgCandidates = @(
  (Join-Path $env:LOCALAPPDATA 'Larian Studios\Baldurs Gate 3 Toolkit'),
  (Join-Path $env:LOCALAPPDATA "Larian Studios\Baldur's Gate 3 Toolkit"),
  (Join-Path $env:LOCALAPPDATA 'Larian Studios\Glasses'),
  (Join-Path $env:LOCALAPPDATA 'Larian Studios')
)
Write-Report ''
Write-Report '==== Toolkit AppData (Source Asset Data Path clues) ===='
foreach ($c in $cfgCandidates) {
  if (-not (Test-Dir $c)) { continue }
  Write-Report ("  Found: {0}" -f $c)
  $configs = @(Get-ChildItem -LiteralPath $c -Recurse -File -Filter 'Config.xml' -Force -ErrorAction SilentlyContinue |
      Select-Object -First 5)
  foreach ($cfg in $configs) {
    Write-Report ("    Config: {0}" -f $cfg.FullName)
    try {
      $raw = Get-Content -LiteralPath $cfg.FullName -Raw -ErrorAction Stop
      if ($raw -match 'SourceAsset|AssetData|DataPath|Source.?Path') {
        Add-Finding INFO 'ToolkitConfig' 'Config mentions asset/data path - paste this Config.xml if Toolkit still crashes'
      }
      $pathLines = $raw -split "`r?`n" | Where-Object { $_ -match 'Path|Data\\|Source' } | Select-Object -First 20
      foreach ($pl in $pathLines) {
        Write-Report ("      {0}" -f $pl)
      }
    }
    catch {
      Write-Report ("      (could not read config: {0})" -f $_.Exception.Message)
    }
  }
}

Write-Report ''
Write-Report '==== SUMMARY ===='
$counts = $script:Findings | Group-Object Severity | Sort-Object Name
foreach ($g in $counts) {
  Write-Report ('  {0}: {1}' -f $g.Name, $g.Count)
}

Write-Report ''
Write-Report 'Paste this whole output back (or the -OutFile).'
Write-Report 'Do NOT open Toolkit until junk ERRORS are cleaned and install script is run.'

if ($OutFile) {
  $dir = Split-Path -Parent $OutFile
  if ($dir -and -not (Test-Dir $dir)) {
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
  }
  $script:Lines | Set-Content -LiteralPath $OutFile -Encoding UTF8
  Write-Host ("Wrote report: {0}" -f $OutFile) -ForegroundColor Green
}

$errCount = @($script:Findings | Where-Object { $_.Severity -eq 'ERROR' }).Count
exit [Math]::Min($errCount, 10)
