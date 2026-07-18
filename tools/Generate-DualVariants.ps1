<#
.SYNOPSIS
  Copy each Dual BASE GR2/XML into 90 named frame×lens variants and emit a material assignment CSV.

.EXAMPLE
  .\tools\Generate-DualVariants.ps1
#>
[CmdletBinding()]
param(
  [string]$RepoRoot = "",
  [string]$OutDir = ""
)

$ErrorActionPreference = "Stop"
if (-not $RepoRoot) {
  $scriptDir = if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Parent $MyInvocation.MyCommand.Path }
  $RepoRoot = (Resolve-Path (Join-Path $scriptDir "..")).Path
}
if (-not $OutDir) { $OutDir = Join-Path $RepoRoot "Variants" }

$prefixes = @(
  "HUM_M", "HUM_F", "HUM_MS", "HUM_FS",
  "DWR_M", "DWR_F",
  "HFL_M", "HFL_F",
  "GNO_M", "GNO_F",
  "GTY_M", "GTY_F",
  "HRC_M", "HRC_F",
  "DGB_M", "DGB_F"
)

$frames = [ordered]@{
  FBLK = "GlassesRound_Frame_Black"
  FCPR = "GlassesRound_Frame_Copper"
  FGLD = "GlassesRound_Frame_Gold"
  FRGD = "GlassesRound_Frame_RoseGold"
  FSIL = "GlassesRound_Frame_Silver"
  FWHI = "GlassesRound_Frame_White"
}

$monoLenses = [ordered]@{
  LCLR = "GlassesRound_Glass_Clear"
  LBLK = "GlassesRound_Glass_Black"
  LAMB = "GlassesRound_Glass_Amber"
  LRED = "GlassesRound_Glass_Red"
  LONG = "GlassesRound_Glass_Orange"
  LYEL = "GlassesRound_Glass_Yellow"
  LGRN = "GlassesRound_Glass_Green"
  LLBL = "GlassesRound_Glass_LightBlue"
  LDBL = "GlassesRound_Glass_DarkBlue"
  LPLE = "GlassesRound_Glass_Purple"
  LPNK = "GlassesRound_Glass_Pink"
  LGLD = "GlassesRound_Glass_Gold"
  LSIL = "GlassesRound_Glass_Silver"
}

$dualLenses = [ordered]@{
  LDBR = @{ L = "GlassesRound_Glass_LightBlue"; R = "GlassesRound_Glass_Red" }
  LDPY = @{ L = "GlassesRound_Glass_Pink"; R = "GlassesRound_Glass_Yellow" }
}

$noseClear = "GlassesRound_Glass_Clear"
$allLensCodes = @($monoLenses.Keys) + @($dualLenses.Keys)

New-Item -ItemType Directory -Force -Path $OutDir | Out-Null

$csvRows = New-Object System.Collections.Generic.List[object]
$copied = 0
$missing = @()

foreach ($prefix in $prefixes) {
  $srcBase = "{0}_CLT_Glasses_Round_Dual_BASE" -f $prefix
  $srcGr2 = Join-Path $RepoRoot ($srcBase + ".GR2")
  if (-not (Test-Path -LiteralPath $srcGr2)) {
    $missing += $srcGr2
    continue
  }

  foreach ($frameCode in $frames.Keys) {
    foreach ($lensCode in $allLensCodes) {
      $outName = "{0}_CLT_Glasses_Round_{1}_{2}" -f $prefix, $frameCode, $lensCode
      $outGr2 = Join-Path $OutDir ($outName + ".GR2")
      $outXml = Join-Path $OutDir ($outName + ".xml")

      Copy-Item -LiteralPath $srcGr2 -Destination $outGr2 -Force

      $xmlText = @"
<?xml version="1.0" encoding="utf-8"?>
<Settings source="(`$SOURCE)\$outName.GR2">
  <SceneSettings />
</Settings>
"@
      [IO.File]::WriteAllText($outXml, $xmlText)

      if ($dualLenses.Contains($lensCode)) {
        $lensL = $dualLenses[$lensCode].L
        $lensR = $dualLenses[$lensCode].R
      } else {
        $lensL = $monoLenses[$lensCode]
        $lensR = $monoLenses[$lensCode]
      }

      $csvRows.Add([PSCustomObject]@{
        Prefix           = $prefix
        FrameCode        = $frameCode
        LensCode         = $lensCode
        AssetName        = $outName
        FrameRound       = $frames[$frameCode]
        GlassLensL       = $lensL
        GlassLensR       = $lensR
        GlassNosePad     = $noseClear
        SourceDualMesh   = $srcBase
      }) | Out-Null

      $copied++
    }
  }
}

if ($missing.Count -gt 0) {
  Write-Warning "Missing Dual BASE sources:`n$($missing -join "`n")"
}

$csvPath = Join-Path $OutDir "material_assignments.csv"
$csvRows | Export-Csv -LiteralPath $csvPath -NoTypeInformation -Encoding UTF8

$expected = $prefixes.Count * $frames.Count * $allLensCodes.Count
Write-Host "Copied $copied GR2 variants into $OutDir"
Write-Host "Wrote $csvPath ($($csvRows.Count) rows)"
Write-Host "Expected: $expected ($($prefixes.Count) prefixes x $($frames.Count) frames x $($allLensCodes.Count) lenses)"
