# SwanklesSpectacles

Baldur’s Gate 3 character-creation mod: round glasses with dual-lens meshes (separate left/right lenses + nose pad + frame) so frame and lens colors can be mixed independently.

This repo holds the **asset side** of the work (meshes, naming, icon mannequin root templates, slot wiring stubs, material assignment map). A partner with the BG3 Toolkit / modding tools imports these assets and finishes VisualResources, full Character Creation registration, localization, icons, and packaging.

---

## CRITICAL — How to put this into the Toolkit mod folder

**Do NOT drag the entire git repo 1:1 into the Glasses mod Data folder.**  
That dumps `tools/`, `Variants/`, `.git/`, README, scripts, etc. into places Toolkit will try to load and will break / crash the project.

### Do this instead

1. Close Toolkit completely.
2. Open **your existing Glasses mod folder** (the one under BG3 `Data` / Mods that Toolkit opens — NOT BrokenRuneHorns).
3. **Delete junk that should never have been copied in**, if present:
   - `tools`
   - `Variants`
   - `.git`
   - `README.md`
   - `_quarantine_generated_visuals` (if any)
   - `Generated_OFF` (if any)
   - Any random repo-only folders sitting inside the mod
4. Copy **only** these from the repo into the matching places in the Glasses mod:

| From repo | Into Toolkit Glasses mod |
|-----------|---------------------------|
| Root `*.GR2` + `*.xml` (BASE + Dual_BASE) | Mod `Public\Glasses_<uuid>\` (same place existing glasses GR2s live) |
| Root `GlassesRound_*.dds` | Same Public glasses folder (with other textures) |
| `Content\[PAK]_Glasses\*.lsf` | Mod’s Content / resource pack for Glasses (same place other `.lsf` visuals already are) |
| `CharacterCreation\*.lsx` | Mod CharacterCreation folder |
| `RootTemplates\*.lsf` | Mod RootTemplates folder |
| `Localization\English\loca.xml` | Mod Localization\English\ |
| `Assets\` | Mod Assets\ (if your project already uses that layout) |
| `Generated\Public\Glasses_<uuid>\` | Mod `Generated\Public\Glasses_<uuid>\` (only if that path already exists in your project) |

5. **Overwrite** when names match. Do not leave old broken copies next to new ones.
6. Re-open the **Glasses** project in Toolkit (not BrokenRuneHorns).

### Never copy into the live mod
- `tools\`
- `Variants\` (keep in git only until you intentionally import meshes later)
- `.git\`
- `README.md`
- Anything named quarantine / `_OFF`

### BrokenRuneHorns
Glasses files do **not** go in BrokenRuneHorns. If glasses GR2s were dropped in `BrokenRuneHorns\...\Data\`, delete those glasses files from there.

---

## What’s in this repo

| Path | Role |
|------|------|
| `*_CLT_Glasses_Round_BASE.GR2` / `.xml` | Single-lens BASE meshes (legacy / reference) |
| `*_CLT_Glasses_Round_Dual_BASE.GR2` / `.xml` | Dual-lens source meshes (16 body prefixes) |
| `Variants/` | Named Dual GR2/XML copies + CSV maps (`material_assignments.csv`, `visual_resource_guids.csv`) |
| `Generated/Public/Glasses_…/` | Hardlinks of variant GR2s (paths VisualResources expect) |
| `tools/Generate-DualVariants.ps1` | Regenerates `Variants/` mesh copies |
| `tools/Generate-VisualResourcesAndCcav.ps1` | Clones VisualResources, binds materials, writes CCAV + loca |
| `RootTemplates/` | **6** icon-mannequin root templates (not one per color) |
| `CharacterCreation/` | CCAV (BASE + all color variants) + IconSettings |
| `Content/[PAK]_Glasses/` | Visual + material resources (incl. 1,440 color VisualResources) |
| `Assets/` | Materials / textures / shaders |
| `Localization/English/loca.xml` | Minimal loca (expand in Toolkit) |

---

## Body prefixes and race sharing

Dual sources exist for **16** prefixes:

- `HUM_M`, `HUM_F`, `HUM_MS`, `HUM_FS`
- `DWR_M`, `DWR_F` (Dwarf)
- `HFL_M`, `HFL_F` (Halfling)
- `GNO_M`, `GNO_F` (Gnome)
- `GTY_M`, `GTY_F` (Githyanki)
- `HRC_M`, `HRC_F` (Half-Orc)
- `DGB_M`, `DGB_F` (Dragonborn)

**HUM meshes are shared** by Human, Elf, Half-Elf, Drow, and Tiefling. Do **not** create separate ELF/TIF mesh prefixes — point those races’ CC entries at the matching `HUM_*` VisualResource.

---

## Naming system

Pattern (from the Glasses Naming System PDF):

```text
{PREFIX}_CLT_Glasses_Round_{FRAME}_{LENS}
```

Example: `HUM_M_CLT_Glasses_Round_FBLK_LCLR`

### Frames (6) — `F[COLOR]`

| Code | Color |
|------|-------|
| `FBLK` | Black |
| `FCPR` | Copper |
| `FGLD` | Gold |
| `FRGD` | Rosegold |
| `FSIL` | Silver |
| `FWHI` | White |

### Lenses (15) — `L[COLOR]`

| Code | Color |
|------|-------|
| `LCLR` | Clear |
| `LBLK` | Black |
| `LAMB` | Amber |
| `LRED` | Red |
| `LONG` | Orange |
| `LYEL` | Yellow |
| `LGRN` | Green |
| `LLBL` | Light Blue |
| `LDBL` | Dark Blue |
| `LPLE` | Purple |
| `LPNK` | Pink |
| `LGLD` | Gold |
| `LSIL` | Silver |
| `LDBR` | Dual Blue / Red |
| `LDPY` | Dual Pink / Yellow |

**Math:** 6 × 15 = **90** variants per body prefix → **1,440** Dual mesh copies total (plus matching `.xml` companions).

Every named variant is a copy of that prefix’s **Dual** mesh (even solid lens colors), so left/right materials can differ when needed.

---

## Material assignment rules

Mesh slots on Dual GR2s:

1. `FrameRound`
2. `GlassLensL`
3. `GlassLensR`
4. `GlassNosePad`

Colors are **not** baked into the GR2/XML. Bind materials in Toolkit VisualResources using [`Variants/material_assignments.csv`](Variants/material_assignments.csv).

| Lens code | FrameRound | GlassLensL | GlassLensR | GlassNosePad |
|-----------|------------|------------|------------|--------------|
| Mono (`LCLR`…`LSIL`) | matching `GlassesRound_Frame_*` | that lens color | same as L | `GlassesRound_Glass_Clear` |
| `LDBR` | matching frame | Light Blue | Red | Clear |
| `LDPY` | matching frame | Pink | Yellow | Clear |

---

## Character Creation slots

Glasses are **no longer** on the Hair slot.

| Who | `SlotName` | Notes |
|-----|------------|--------|
| All races **except** Dragonborn | `Tail` | Dragonborn tail slot — used for glasses on everyone else |
| Dragonborn | `Horns` | Tiefling horns slot — used for glasses on Dragonborn |

Already applied in:

- `CharacterCreation/CharacterCreationAppearanceVisuals.lsx`
- `CharacterCreation/CharacterCreationIconSettings.lsx`

**Toolkit note:** CCAV rows alone may not show Tail/Horns UI on races that lack those slots in vanilla. You may need a `Races.lsx` (or equivalent) slot unlock so non-Dragonborn see **Tail** and Dragonborn see **Horns**.

---

## Root templates (icon mannequins)

**Do not create a root template per color.** Variants scale via VisualResources + CCAV.

This mod ships **6** icon mannequin root templates (clone of existing LSFs; MapKey UUID, Name, and VisualResource GUID patched):

| Body | RootTemplate GUID | VisualResource (Dual BASE) | Icon slot |
|------|-------------------|----------------------------|-----------|
| HUM_M | `b8561c6c-a099-43fe-a2cc-b0f621d9e76b` | `aec6c4ee-f089-4ea1-b209-50346de0e9b5` | Tail |
| HUM_F | `f4aae5e2-a109-455b-8430-4884054ff8f6` | `577cb80f-e0ca-43dd-b89f-a00a17047f82` | Tail |
| HUM_MS | `477df677-fc3c-47a0-8761-64e937c8e169` | `f4eaab77-126e-49b9-9955-81c35cc97ef1` | Tail |
| HUM_FS | `2b87e2ca-a9f2-4853-8dcf-ceb61844dd96` | `181b47ca-59ed-40f8-9db7-6a76def1eb43` | Tail |
| DGB_M | `356f0417-43a8-41be-b3d6-9d5b78c10a34` | `bddd5640-1421-4ef9-ba85-b80c7f72953c` | Horns |
| DGB_F | `2f4d3d8f-7a4b-48c8-8b68-b4c9d29daa7f` | `8d398fd4-3c0d-4c09-9e5a-743ca569e3db` | Horns |

**Name note:** Strong-body template **Names** are `HUM_MS_CL_…` / `HUM_FS_CL_…` (one character shortened vs `CLT`) so the binary LSF string length stays valid. The **VisualResource GUID** is authoritative and points at the real `HUM_MS` / `HUM_FS` Dual visuals.

Wired in `CharacterCreation/CharacterCreationIconSettings.lsx`.

---

## Regenerating variants

From the repo root (PowerShell):

```powershell
.\tools\Generate-DualVariants.ps1
```

This:

1. Copies each `*_Dual_BASE.GR2` into `Variants/{PREFIX}_CLT_Glasses_Round_{FRAME}_{LENS}.GR2`
2. Writes matching companion `.xml` with updated `source=`
3. Writes `Variants/material_assignments.csv`

Original `*_Dual_BASE` files in the repo root are left untouched.

---

## Dual mesh vs BASE mesh

| | BASE | Dual |
|--|------|------|
| Lens slots | `GlassLens` (one) | `GlassLensL` + `GlassLensR` |
| Nose | `GlassNosePad` | `GlassNosePad` |
| Frame | `FrameRound` | `FrameRound` |
| Use | Older single-tint looks | All 90 named color variants |

---

## VisualResources + CCAV (already generated)

Do **not** hand-import 1,440 models in Toolkit. This repo already has:

1. **1,440 VisualResource `.lsf` files** in `Content/[PAK]_Glasses/` — unique GUID each, cloned from Dual BASE visuals
2. **Materials bound** on each visual from the asset name:
   - `FrameRound` / `GlassLensL` / `GlassLensR` / `GlassNosePad` (nose always Clear; `LDBR`/`LDPY` split L/R)
3. **GR2s hardlinked** into `Generated/Public/Glasses_6eb0109c-d84a-02a7-a3e2-c5d739822142/`
4. **CCAV rows** for every variant × race × body type/shape (`Tail` / `Horns` policy; HUM shared to Elf/Half-Elf/Drow/Tiefling)
5. **90 loca display names** (e.g. `Black Frame / Clear Lenses`)
6. Maps: `Variants/material_assignments.csv`, `Variants/visual_resource_guids.csv`

Regenerate with:

```powershell
.\tools\Generate-DualVariants.ps1 -RepoRoot (Get-Location).Path
.\tools\Generate-VisualResourcesAndCcav.ps1 -RepoRoot (Get-Location).Path
```

(Re-running the visual script creates **new** GUIDs — only do that if intentionally regenerating.)

---

## Toolkit TODO (partner checklist)

Still needed in Toolkit / in-game:

1. **Open the mod in Toolkit** and confirm VisualResources + CCAV load (no manual import of 1,440 meshes).
2. **Unlock CC UI slots** if Tail/Horns don’t appear on intended races (`Races.lsx` or equivalent).
3. **Bake CC icons** using the 6 mannequin root templates / IconSettings.
4. **Cook / package / test** in-game (HUM M/F/MS/FS, DGB M/F, shared races on HUM).
5. Optionally hide/retire old single-lens BASE CCAV entries if colored Dual variants replace them.

### Explicitly not finished here

- Icon atlas baking
- Race slot unlock verification
- In-game testing

---

## Partner handoff summary

1. `git pull` and read this README.
2. Open in Toolkit — visuals, materials, CCAV, and loca names are already in the repo.
3. Unlock Tail/Horns UI if needed → bake icons → cook → test.

Colors are already on **VisualResources + CCAV**. Icons use the **6** root templates. Slots are **Tail** for everyone except Dragonborn (**Horns**).
