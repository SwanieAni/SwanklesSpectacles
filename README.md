# SwanklesSpectacles

Baldur’s Gate 3 character-creation mod: round glasses with dual-lens meshes (separate left/right lenses + nose pad + frame) so frame and lens colors can be mixed independently.

This repo holds the **asset side** of the work (meshes, naming, icon mannequin root templates, slot wiring stubs, material assignment map). A partner with the BG3 Toolkit / modding tools imports these assets and finishes VisualResources, full Character Creation registration, localization, icons, and packaging.

---

## What’s in this repo

| Path | Role |
|------|------|
| `*_CLT_Glasses_Round_BASE.GR2` / `.xml` | Single-lens BASE meshes (legacy / reference) |
| `*_CLT_Glasses_Round_Dual_BASE.GR2` / `.xml` | Dual-lens source meshes (16 body prefixes) |
| `Variants/` | **Generated** named Dual copies (90 colors × 16 bodies) + `material_assignments.csv` |
| `tools/Generate-DualVariants.ps1` | Regenerates `Variants/` |
| `RootTemplates/` | **6** icon-mannequin root templates (not one per color) |
| `CharacterCreation/` | CCAV + IconSettings (slot policy + mannequin wiring) |
| `Content/[PAK]_Glasses/` | Existing visual/material resources |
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

## Toolkit TODO (partner checklist)

Work that **must** be done in BG3 Toolkit / modding tools:

1. **Import** Dual GR2s from `Variants/` (batch import as needed).
2. **Create VisualResources** for each variant; bind materials per `material_assignments.csv`:
   - `FrameRound` → `GlassesRound_Frame_*`
   - `GlassLensL` / `GlassLensR` → `GlassesRound_Glass_*` (incl. Gold/Silver glass mats)
   - `GlassNosePad` → `GlassesRound_Glass_Clear`
3. **Expand CharacterCreationAppearanceVisuals** for every color × race × body type/shape:
   - Keep slot policy: **Tail** (non-Dragonborn), **Horns** (Dragonborn)
   - Reuse `HUM_*` visuals for Elf / Half-Elf / Drow / Tiefling
4. **Unlock CC UI slots** if Tail/Horns don’t appear on intended races (`Races.lsx` or equivalent).
5. **Localization** — display names per frame/lens combo.
6. **Bake CC icons** using the 6 mannequin root templates / IconSettings.
7. **Cook / package / test** in-game:
   - HUM M / F / MS / FS
   - DGB M / F
   - Shared races on HUM meshes
8. Optionally retire or keep old BASE Dual placeholders once colored variants are live.

### Explicitly not finished on the asset machine

- Mass VisualBank generation for all 1,440 colors
- Full CCAV explosion for every color
- Icon atlas baking
- In-game testing (no Toolkit on the asset-authoring machine)

---

## Partner handoff summary

1. Read this README.
2. Pull `Variants/` + CSV + updated `CharacterCreation/` + `RootTemplates/`.
3. Import meshes → bind materials from CSV → register CCAV with **Tail** / **Horns** → loca + icons → test.

Colors scale with **VisualResources + CCAV**. Icons use the **6** root templates. Slots are **Tail** for everyone except Dragonborn (**Horns**).
