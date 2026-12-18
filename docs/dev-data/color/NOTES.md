# Color processes: notes

Output: `processes.json` has 17 processes and `agitation.json` has 14 patterns. Both pass `python3 -m json.tool`.

The 17 processes:
- 1 Kodak Flexicolor C-41 (small tank)
- 7 CineStill Cs41, one per published temperature
- 1 Bellini C41
- 7 CineStill Cs6, one per published temperature (D6 1+1)
- 1 Kodak E-6 (small tank)

## Sources opened and what came from each

- **https://125px.com/docs/chemicals/kodak/cis211-2010_08.pdf** (KODAK CIS-211, "Using KODAK FLEXICOLOR Chemicals in a Small Tank", Aug 2010; third-party mirror)
  - p. 2: small-tank cycle (Developer 3:15 at 37.8 C; Bleach 6:30; Wash 1:30; Fixer 6:30; Wash 3:15; Final Rinse 1:30; 24-41 C) and the agitation for each step.
  - p. 3: Portra 800 push (EI 1600 3:45, EI 3200 4:15), "do not reuse the developer", bleach/fix/rinse capacity, storage.
  - Source for `c41-kodak-flexicolor` and the `c41-kodak*` agitation patterns.
- **https://business.kodakmoments.com/sites/default/files/wysiwyg/pro/chemistry/z131.pdf** (KODAK Z-131, 03/2003; byte-identical to the 125px copy)
  - Read as a cross-check only. Its sink-line cycle uses the same developer time and temperature.
  - It adds a Portra 400UC EI 800 push (3:45) on pp. 2-9, 3-5 and 3-7. This is mentioned in notes but not added to `applies_to`.
  - Z-131 has no dedicated small-tank table, so CIS-211 was used.
- **https://cdn.shopify.com/s/files/1/0339/5113/files/CS41_pint-qt-gal_Instructions_Complete.pdf?17109640844553486778** (CineStill Cs41 liquid, Rev 5/16)
  - pp. 3-4: steps, push/pull and variable-temperature chart, agitation for each temperature group, reuse %, capacity chart.
  - Source cited for all `c41-cinestill-cs41-*` entries, because its page numbers are clear.
- **Current CineStill Cs41 sheets (2026, V9-26):**
  - https://cdn.shopify.com/s/files/1/0339/5113/files/2026_Cs41_Liquid_Instruction_V9-26_Web.pdf?v=1790797446
  - https://cdn.shopify.com/s/files/1/0339/5113/files/2026_Cs41_Powder_Instruction_V9-26_Web.pdf?v=1790797470
  - Both confirm the same times, agitation and reuse %. They add 1% for a 2 L powder mix and the "up to 24 rolls" headline.
- **https://cdn.shopify.com/s/files/1/0339/5113/files/Cs6_Instruction_2023.pdf?v=1749492805** (CineStill Cs6, Rev 6/23)
  - Step table, D6 push/pull and variable-temperature chart, agitation groups, capacities, D9 times.
  - Source for the `e6-cinestill-cs6-*` entries.
- **https://www.freestylephoto.com/static/pdf/product_pdf/cinestill/CS6_instructions.pdf** (Cs6 Rev 1/20)
  - Same chart values. It is the source of the "push not recommended with DynamicChrome (D9)" remark.
- **https://www.bellinifoto.it/wp-content/uploads/2019/07/C41_scheda-tecnica.pdf** (Bellini KITC41/1 data sheet; `C41-3-PAGINE.pdf` is byte-identical)
  - p. 1: pre-heat, developer with a cumulative-film time table, bleach/fixer/stabilizer, agitation, capacity 16 rolls.
  - Source for `c41-bellini`.
- **https://125px.com/docs/chemicals/kodak/j83-2005_11.pdf** (KODAK J-83, Process E-6, Nov 2005; third-party mirror)
  - p. 9: small-tank cycle and agitation.
  - p. 13: push/pull first-developer time changes.
  - p. 6: one-gallon developer capacity and +30 s table.
  - p. 5: Single-Use kit not to be reused in a small tank.
  - Source for `e6-kodak`.
- **Tetenal Colortec C-41 sheets:**
  - https://www.macodirect.de/media/pdf/ba/22/db/TCC11K_datenblatt_d.pdf (Rapid kit)
  - https://www.fotoimpex.de/shop/images/products/media/60405_4_PDF-Datenblatt.pdf (1 L / 2.5 L kit)
  - Both opened. Neither was used; see below.

## Not found, not opened, or excluded

- **Tetenal Colortec C-41: excluded.**
  - Both Tetenal sheets give only *rotary* cycles: 38 C, an alternative at 30 C, and a 45 C rapid one-shot. Brief rule 5 excludes rotary times, so no Tetenal entry was written.
  - The sheets also say push is +30 s of colour developer per stop at 38 C, and that developer time rises with cumulative films (3:15 / 3:30 / 3:45 / 4:00 for 1-4 / 5-8 / 9-12 / 13-16 films per litre). These are rotary numbers too.
- **Fuji Hunt C-41 and Bellini E-6:** not searched for; time ran out.
- **Kodak Z-119 (E-6):** not opened. J-83 has its own small-tank table and was used in its place. Z-119 is at https://125px.com/docs/techpubs/kodak/z119-8.pdf if a cross-check is wanted.
- **Failed downloads:**
  - digitaltruth.com PDFs (CineStill and Tetenal) returned a Cloudflare challenge page, not a PDF.
  - dupli.co.uk "kodak-c41-kit-instructions.pdf" returned HTML.
- **Downloaded but not read:** the Kodak E-6 Single-Use kit sheet (bonavolta.ch), CIS-211 2005, and the older CineStill powder sheet.
- **Kodak C-41 push:** only Portra 800 (and 400UC in Z-131) is published. There is no general push table, and no pull.
- **Bellini C41:** no push/pull times published, so `push` is null.
- **Cs6 first-developer reuse:** single use. The other two baths are reusable to completion, and no time increase is published, so `reuse` is null.

## Judgment calls

- **Extra fields beyond the brief's schema.** I added these where the source needed them:
  - Step fields: `temp_min_c` / `temp_max_c` (ranges), `minutes_max` (ranges like 6-10 min), `minutes_min`, `minimum: true` (">6 min"), `optional: true`, and `notes`.
  - Push: `applies_to` (Kodak push applies to Portra 800 only).
  - Process: `capacity`.
  - Agitation: `inversions` (CineStill gives an inversion count but no duration) and `continuous: true` (Bellini's "continuous mix").
- **`temp_c` placement.** `temp_c` is set only where the source gives a single target temperature. Ranges go in min/max.
  - CineStill temperatures are converted from F as the brief says: 102F = 38.9, 104F = 40.0, 85F = 29.4, 80F = 26.7. The sheet's own C labels differ slightly (39, 40, 29.5, 27).
  - Process ids use the sheet's C labels (e.g. `-29-5c`, `-39c`).
- **CineStill blix agitation.** The blix step always uses the 95-104F pattern, because the sheet says "same as developer" in the standard table. The lower-temperature agitation groups apply to the developer column of the chart only.
- **Cs41 `max_rolls` = 24.** This comes from the "up to 24 rolls" headline on the 2026 sheets. The capacity chart without reuse says 8 rolls of 135-36/120 per litre. `reuse.percent_per_roll` is 2 (1 L / quart); the 4% (500 ml), 1% (2 L) and 0.5% (gallon) rates are in notes.
- **Cs6 push uses the 1+1 dilution.**
  - At 1+1 the chart only reaches +2. Push +3 exists only as stock D6, so it is omitted from `times` and explained in notes.
  - Stock-dilution equivalents are in notes.
- **Kodak E-6 push minutes = 6:00 + Kodak's published change** (+2, +5, +10, -2, -3 min). This is applying the table, not interpolating. Kodak calls these general guidelines.
- **Kodak E-6 reuse table** uses the one-gallon individual-chemical capacity row for 135-36 (1-22 rolls normal, 23-33 rolls +30 s, discard after 33 per 3.8 L). It does not apply to the Single-Use kit.
- **Bellini reuse table.** The 1-4 / 5-8 / 9-12 / 13-16 film rows are read as cumulative films through 1 L of developer, consistent with the 16-roll kit capacity. In the reuse table, `rolls` is the upper bound of each band.
- **Washes.**
  - Kodak C-41 and CineStill washes have no agitation pattern; the method is in step notes.
  - Kodak E-6 washes use the "initial and subsequent agitation" pattern, as the J-83 table states.
- **Optional steps.**
  - CineStill Cs41 pre-soak is listed in the step table as "Optional Pre-Soak", so it is a step with `optional: true`.
  - The Cs6 pre-soak appears only in the processing notes, so it is not a step.
  - Cs41 Stabilizer is `optional: true` (optional in the powder kit).

## Rows I am least sure about

- **Agitation durations.**
  - `c41-cinestill*` and `e6-cinestill-mid/-low` have `duration_seconds: null`, because CineStill gives only an inversion count.
  - `e6-kodak` has null too ("quickly turn over 2-3 times").
  - `e6-cinestill` uses initial 15 s, read from "continuous, or 15 s every 30 s".
  - The app needs a default for null durations.
- **Cs41 `max_rolls` 24 vs the capacity chart's 8 rolls per litre.** See above.
- **Page numbers.** Cs41 cites the Rev 5/16 sheet pp. 3-4 (the 2026 sheets are 2 pages and were not cited by page). Cs6 cites "1-2" for the 2-page 2023 sheet, without pinning the chart to one page.
- **Third-party mirrors.** Kodak CIS-211 and J-83 are copies on 125px.com, not kodak.com originals.
- **Cs6 at 72F / 75F.** The Color & Reversal bath's published range starts at 80F, so those entries pair a low-temperature first developer with a color bath that should still run at 80F or above.
- **Kodak E-6 second wash.** The J-83 small-tank table says "3 or 4 short washes over 6 minutes" for a 4:00 step, which looks like a typo in the source. The 4:00 time was kept.
