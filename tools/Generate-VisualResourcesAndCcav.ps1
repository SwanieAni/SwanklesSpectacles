<#
.SYNOPSIS
  Clone Dual VisualResource LSFs for every named variant, assign materials, wire CCAV, link GR2s.
#>
[CmdletBinding()]
param(
  [string]$RepoRoot = ""
)

$ErrorActionPreference = "Stop"
if (-not $RepoRoot) {
  $scriptDir = if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Parent $MyInvocation.MyCommand.Path }
  $RepoRoot = (Resolve-Path (Join-Path $scriptDir "..")).Path
}

function Find-Bytes([byte[]]$hay, [byte[]]$needle, [int]$start = 0) {
  for ($i = $start; $i -le $hay.Length - $needle.Length; $i++) {
    $ok = $true
    for ($j = 0; $j -lt $needle.Length; $j++) {
      if ($hay[$i + $j] -ne $needle[$j]) { $ok = $false; break }
    }
    if ($ok) { return $i }
  }
  return -1
}

function Replace-AllBytes([byte[]]$data, [string]$oldStr, [string]$newStr) {
  if ($oldStr.Length -ne $newStr.Length) {
    throw "Length mismatch '$oldStr' ($($oldStr.Length)) vs '$newStr' ($($newStr.Length))"
  }
  $oldB = [Text.Encoding]::ASCII.GetBytes($oldStr)
  $newB = [Text.Encoding]::ASCII.GetBytes($newStr)
  $start = 0
  $count = 0
  while (($idx = Find-Bytes $data $oldB $start) -ge 0) {
    for ($i = 0; $i -lt $newB.Length; $i++) { $data[$idx + $i] = $newB[$i] }
    $start = $idx + $newB.Length
    $count++
  }
  if ($count -eq 0) { throw "String not found: $oldStr" }
  return $count
}

function Set-MaterialAfterSlot([byte[]]$data, [string]$slotSuffix, [string]$newGuid) {
  # slotSuffix e.g. ".FrameRound.0" — GUID is null-terminated ASCII after the slot name + NUL
  $slotB = [Text.Encoding]::ASCII.GetBytes($slotSuffix)
  $idx = Find-Bytes $data $slotB
  if ($idx -lt 0) { throw "Slot not found: $slotSuffix" }
  $guidStart = $idx + $slotB.Length
  if ($data[$guidStart] -eq 0) { $guidStart++ }
  $guidBytes = [Text.Encoding]::ASCII.GetBytes($newGuid)
  if ($guidBytes.Length -ne 36) { throw "Bad material guid length" }
  for ($i = 0; $i -lt 36; $i++) { $data[$guidStart + $i] = $guidBytes[$i] }
}

function New-Handle {
  $g = [guid]::NewGuid().ToString("N")
  return "h$($g.Substring(0,8))g$($g.Substring(8,4))g$($g.Substring(12,4))g$($g.Substring(16,4))g$($g.Substring(20))"
}

$pakDir = Join-Path $RepoRoot "Content\[PAK]_Glasses"
$variantsDir = Join-Path $RepoRoot "Variants"
$genDir = Join-Path $RepoRoot "Generated\Public\Glasses_6eb0109c-d84a-02a7-a3e2-c5d739822142"
$ccavPath = Join-Path $RepoRoot "CharacterCreation\CharacterCreationAppearanceVisuals.lsx"
$locaPath = Join-Path $RepoRoot "Localization\English\loca.xml"

New-Item -ItemType Directory -Force -Path $genDir | Out-Null

# Dual BASE visual GUID per prefix
$dualVisuals = [ordered]@{
  "HUM_M"  = "aec6c4ee-f089-4ea1-b209-50346de0e9b5"
  "HUM_F"  = "577cb80f-e0ca-43dd-b89f-a00a17047f82"
  "HUM_MS" = "f4eaab77-126e-49b9-9955-81c35cc97ef1"
  "HUM_FS" = "181b47ca-59ed-40f8-9db7-6a76def1eb43"
  "DWR_M"  = "29f72942-c5a8-458c-b244-45264d338188"
  "DWR_F"  = "7e82208e-30d5-4b26-8dea-0938852afe47"
  "HFL_M"  = "100787d9-0505-4428-8ada-c584006ab524"
  "HFL_F"  = "4c1b2358-8ab3-46b2-8c66-997acf11944a"
  "GNO_M"  = "65cd6634-aef9-43a0-8346-78ec2215b259"
  "GNO_F"  = "378be4d4-149d-4360-b671-3cae134f218c"
  "GTY_M"  = "bc52b63d-4986-4a5e-9bd7-dfd7a7f2b1db"
  "GTY_F"  = "f6c33cd6-d443-4da7-9371-1f46485cff84"
  "HRC_M"  = "c2c01e47-0dee-4fdd-a3b4-d68f3247a95c"
  "HRC_F"  = "4825e7e5-197e-4212-88a4-8ac4ec8c9b67"
  "DGB_M"  = "bddd5640-1421-4ef9-ba85-b80c7f72953c"
  "DGB_F"  = "8d398fd4-3c0d-4c09-9e5a-743ca569e3db"
}

$frameMats = [ordered]@{
  FBLK = "b9eda63f-dc79-e404-5e51-449582d15dc3" # Black
  FCPR = "58ac6766-415a-eeee-0b0d-36ca2531f3ad" # Copper
  FGLD = "98741f5f-9942-f016-2f43-72e1ab054445" # Gold
  FRGD = "30fc4820-ede2-e492-5216-099b460f1e7e" # RoseGold
  FSIL = "6521757b-2c19-5561-a536-c3afdb65a4e5" # Silver
  FWHI = "835ac81a-41e7-6887-4857-ab5f39cc6898" # White
}

$lensMats = [ordered]@{
  LCLR = "7fcc3ca0-3e45-e578-dc88-d70d36ac9bbb"
  LBLK = "6f1b558a-87c8-4030-ed97-033810178ddf"
  LAMB = "00ee12c0-526c-6e97-32ba-e2f400fd5e9d"
  LRED = "6549e947-5009-daf2-30b3-81e063a225a2"
  LONG = "b038496c-fb39-69b5-83b5-10a0bea27edf"
  LYEL = "e231d92a-7f0d-b198-0506-de2a39d51eab"
  LGRN = "c269fc6b-5717-e901-588b-043e4a358edd"
  LLBL = "d15b0e03-9c9f-6950-4e83-10901adb0534"
  LDBL = "7074952f-604e-247c-9fd4-83047cbe7b8a"
  LPLE = "6a36acbf-32df-70b0-c2ad-6b9be8e1bc3f"
  LPNK = "bde7ea3d-bc55-44ed-6270-bc025c2370ca"
  LGLD = "527d2ef9-393d-7049-8c82-cc66aa16a83d"
  LSIL = "1ffdf02d-9c78-678c-1723-fa09e77884d0"
}

$noseClear = "7fcc3ca0-3e45-e578-dc88-d70d36ac9bbb"
$dualLens = @{
  LDBR = @{ L = "d15b0e03-9c9f-6950-4e83-10901adb0534"; R = "6549e947-5009-daf2-30b3-81e063a225a2" } # LightBlue / Red
  LDPY = @{ L = "bde7ea3d-bc55-44ed-6270-bc025c2370ca"; R = "e231d92a-7f0d-b198-0506-de2a39d51eab" } # Pink / Yellow
}

$frameNames = [ordered]@{
  FBLK = "Black"; FCPR = "Copper"; FGLD = "Gold"; FRGD = "Rosegold"; FSIL = "Silver"; FWHI = "White"
}
$lensNames = [ordered]@{
  LCLR = "Clear"; LBLK = "Black"; LAMB = "Amber"; LRED = "Red"; LONG = "Orange"; LYEL = "Yellow"
  LGRN = "Green"; LLBL = "Light Blue"; LDBL = "Dark Blue"; LPLE = "Purple"; LPNK = "Pink"
  LGLD = "Gold"; LSIL = "Silver"; LDBR = "Dual Blue/Red"; LDPY = "Dual Pink/Yellow"
}

$allLensCodes = @($lensMats.Keys) + @($dualLens.Keys)

# Race UUIDs
$R = @{
  Human     = "0eb594cb-8820-4be6-a58d-8be7a1a98fba"
  Elf       = "6c038dcb-7eb5-431d-84f8-cecfaf1c0c5a"
  Drow      = "4f5d1434-5175-4fa9-b7dc-ab24fba37929"
  HalfElf   = "45f4ac10-3c89-4fb2-b37d-f973bb9110c0"
  Tiefling  = "b6dccbed-30f3-424b-a181-c4540cf38197"
  Githyanki = "bdf9b779-002c-4077-b377-8ea7c1faa795"
  Gnome     = "f1b3f884-4029-4f0f-b158-1f9fe0ae5a0d"
  Halfling  = "78cd3bcc-1c43-4a2a-aa80-c34322c16a04"
  Dwarf     = "0ab2874d-cfdc-405e-8a97-d37bfbb23c52"
  Dragonborn= "9c61a74a-20df-4119-89c5-d996956b6c66"
  HalfOrc   = "5c39a726-71c8-4748-ba8d-f768b3c11a91"
}

# Mesh prefix -> list of @{Race; BT; BS; Slot}
$humRaces = @($R.Human, $R.Elf, $R.Drow, $R.HalfElf, $R.Tiefling)
$ccavTargets = [ordered]@{
  HUM_M  = @()
  HUM_F  = @()
  HUM_MS = @()
  HUM_FS = @()
}
foreach ($race in $humRaces) {
  $ccavTargets["HUM_M"]  += @{ Race = $race; BT = 0; BS = 0; Slot = "Tail" }
  $ccavTargets["HUM_F"]  += @{ Race = $race; BT = 1; BS = 0; Slot = "Tail" }
  $ccavTargets["HUM_MS"] += @{ Race = $race; BT = 0; BS = 1; Slot = "Tail" }
  $ccavTargets["HUM_FS"] += @{ Race = $race; BT = 1; BS = 1; Slot = "Tail" }
}
$ccavTargets["DWR_M"] = @(@{ Race = $R.Dwarf; BT = 0; BS = 0; Slot = "Tail" })
$ccavTargets["DWR_F"] = @(@{ Race = $R.Dwarf; BT = 1; BS = 0; Slot = "Tail" })
$ccavTargets["HFL_M"] = @(@{ Race = $R.Halfling; BT = 0; BS = 0; Slot = "Tail" })
$ccavTargets["HFL_F"] = @(@{ Race = $R.Halfling; BT = 1; BS = 0; Slot = "Tail" })
$ccavTargets["GNO_M"] = @(@{ Race = $R.Gnome; BT = 0; BS = 0; Slot = "Tail" })
$ccavTargets["GNO_F"] = @(@{ Race = $R.Gnome; BT = 1; BS = 0; Slot = "Tail" })
$ccavTargets["GTY_M"] = @(@{ Race = $R.Githyanki; BT = 0; BS = 0; Slot = "Tail" })
$ccavTargets["GTY_F"] = @(@{ Race = $R.Githyanki; BT = 1; BS = 0; Slot = "Tail" })
$ccavTargets["HRC_M"] = @(@{ Race = $R.HalfOrc; BT = 0; BS = 0; Slot = "Tail" })
$ccavTargets["HRC_F"] = @(@{ Race = $R.HalfOrc; BT = 1; BS = 0; Slot = "Tail" })
$ccavTargets["DGB_M"] = @(@{ Race = $R.Dragonborn; BT = 0; BS = 0; Slot = "Horns" })
$ccavTargets["DGB_F"] = @(@{ Race = $R.Dragonborn; BT = 1; BS = 0; Slot = "Horns" })

# Display name handles per frame+lens (shared across races/bodies)
$displayHandles = @{}
$locaEntries = New-Object System.Collections.Generic.List[string]
foreach ($fc in $frameMats.Keys) {
  foreach ($lc in $allLensCodes) {
    $key = "${fc}_${lc}"
    $h = New-Handle
    $displayHandles[$key] = $h
    $label = "$($frameNames[$fc]) Frame / $($lensNames[$lc]) Lenses"
    $locaEntries.Add("    <content contentuid=`"$h`" version=`"1`">$label</content>") | Out-Null
  }
}

# Load source Dual LSF bytes once per prefix
$sourceBytes = @{}
foreach ($prefix in $dualVisuals.Keys) {
  $guid = $dualVisuals[$prefix]
  $path = Join-Path $pakDir "$guid.lsf"
  $sourceBytes[$prefix] = [IO.File]::ReadAllBytes((Get-Item -LiteralPath $path).FullName)
}

$mapRows = New-Object System.Collections.Generic.List[object]
$ccavNodes = New-Object System.Collections.Generic.List[string]
$visualCount = 0

Write-Host "Generating VisualResources..."

foreach ($prefix in $dualVisuals.Keys) {
  $oldGuid = $dualVisuals[$prefix]
  $oldName = "${prefix}_CLT_Glasses_Round_Dual_BASE"
  $src = $sourceBytes[$prefix]

  foreach ($fc in $frameMats.Keys) {
    foreach ($lc in $allLensCodes) {
      $newName = "${prefix}_CLT_Glasses_Round_${fc}_${lc}"
      if ($newName.Length -ne $oldName.Length) {
        throw "Length mismatch $oldName vs $newName"
      }

      $newGuid = [guid]::NewGuid().ToString().ToLowerInvariant()
      $data = [byte[]]::new($src.Length)
      [Array]::Copy($src, $data, $src.Length)

      [void](Replace-AllBytes $data $oldGuid $newGuid)
      [void](Replace-AllBytes $data $oldName $newName)

      if ($dualLens.ContainsKey($lc)) {
        $lensL = $dualLens[$lc].L
        $lensR = $dualLens[$lc].R
      } else {
        $lensL = $lensMats[$lc]
        $lensR = $lensMats[$lc]
      }

      # Slot suffixes as they appear after the mesh name was replaced
      Set-MaterialAfterSlot $data "$newName.FrameRound.0" $frameMats[$fc]
      Set-MaterialAfterSlot $data "$newName.GlassLensL.1" $lensL
      Set-MaterialAfterSlot $data "$newName.GlassLensR.2" $lensR
      Set-MaterialAfterSlot $data "$newName.GlassNosePad.3" $noseClear

      $outLsf = Join-Path $pakDir "$newGuid.lsf"
      [IO.File]::WriteAllBytes($outLsf, $data)
      $visualCount++

      # Link GR2 into Generated path
      $srcGr2 = Join-Path $variantsDir "$newName.GR2"
      $dstGr2 = Join-Path $genDir "$newName.GR2"
      if (-not (Test-Path -LiteralPath $srcGr2)) { throw "Missing GR2: $srcGr2" }
      if (Test-Path -LiteralPath $dstGr2) { Remove-Item -LiteralPath $dstGr2 -Force }
      try {
        New-Item -ItemType HardLink -Path $dstGr2 -Target $srcGr2 -Force | Out-Null
      } catch {
        Copy-Item -LiteralPath $srcGr2 -Destination $dstGr2 -Force
      }

      $mapRows.Add([PSCustomObject]@{
        Prefix = $prefix
        FrameCode = $fc
        LensCode = $lc
        AssetName = $newName
        VisualResourceGuid = $newGuid
        FrameMaterial = $frameMats[$fc]
        LensLMaterial = $lensL
        LensRMaterial = $lensR
        NoseMaterial = $noseClear
      }) | Out-Null

      $dispKey = "${fc}_${lc}"
      $handle = $displayHandles[$dispKey]
      foreach ($t in $ccavTargets[$prefix]) {
        $rowUuid = [guid]::NewGuid().ToString().ToLowerInvariant()
        $ccavNodes.Add(@"
                <node id="CharacterCreationAppearanceVisual">
                    <attribute id="BodyShape" type="uint8" value="$($t.BS)"/>
                    <attribute id="BodyType" type="uint8" value="$($t.BT)"/>
                    <attribute id="DisplayName" type="TranslatedString" handle="$handle" version="1"/>
                    <attribute id="RaceUUID" type="guid" value="$($t.Race)"/>
                    <attribute id="SlotName" type="FixedString" value="$($t.Slot)"/>
                    <attribute id="UUID" type="guid" value="$rowUuid"/>
                    <attribute id="VisualResource" type="guid" value="$newGuid"/>
                </node>
"@) | Out-Null
      }
    }
  }
  Write-Host "  $prefix done"
}

Write-Host "Wrote $visualCount VisualResource LSF files"

# Keep existing non-Dual BASE CCAV nodes; drop Dual_BASE visual refs
$dualGuidSet = [System.Collections.Generic.HashSet[string]]::new([string[]]$dualVisuals.Values)
$oldCcav = Get-Content -LiteralPath $ccavPath -Raw
$kept = New-Object System.Collections.Generic.List[string]
foreach ($m in [regex]::Matches($oldCcav, '(?s)<node id="CharacterCreationAppearanceVisual">.*?</node>')) {
  $vis = if ($m.Value -match 'VisualResource.*?value="([^"]+)"') { $Matches[1] } else { "" }
  if ($dualGuidSet.Contains($vis)) { continue } # drop old Dual BASE CCAV stubs
  $kept.Add($m.Value) | Out-Null
}

$utf8 = New-Object System.Text.UTF8Encoding $false
$ccavOut = @"
<?xml version="1.0" encoding="UTF-8"?>
<save>
    <version major="4" minor="8" revision="0" build="500"/>
    <region id="CharacterCreationAppearanceVisuals">
        <node id="root">
            <children>
$($kept -join "`r`n")
$($ccavNodes -join "`r`n")
            </children>
        </node>
    </region>
</save>
"@
[IO.File]::WriteAllText($ccavPath, $ccavOut, $utf8)
Write-Host "CCAV: kept $($kept.Count) BASE rows + $($ccavNodes.Count) variant rows"

# Update loca — keep existing contents, append new handles
$locaRaw = Get-Content -LiteralPath $locaPath -Raw
if ($locaRaw -notmatch '</contentList>') { throw "loca.xml missing contentList end" }
# Remove previously generated glasses handles if re-run (between markers)
if ($locaRaw -match '<!-- GLASSES_VARIANT_NAMES_START -->') {
  $locaRaw = [regex]::Replace($locaRaw, '(?s)<!-- GLASSES_VARIANT_NAMES_START -->.*?<!-- GLASSES_VARIANT_NAMES_END -->\r?\n?', '')
}
$insert = "<!-- GLASSES_VARIANT_NAMES_START -->`r`n$($locaEntries -join "`r`n")`r`n<!-- GLASSES_VARIANT_NAMES_END -->`r`n"
$locaRaw = $locaRaw -replace '</contentList>', ($insert + '</contentList>')
[IO.File]::WriteAllText($locaPath, $locaRaw, $utf8)
Write-Host "Loca: added $($locaEntries.Count) display names"

$mapPath = Join-Path $variantsDir "visual_resource_guids.csv"
$mapRows | Export-Csv -LiteralPath $mapPath -NoTypeInformation -Encoding UTF8
Write-Host "Wrote $mapPath ($($mapRows.Count) rows)"
Write-Host "Done."
