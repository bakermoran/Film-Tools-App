# Foma + Adox/Rodinal: transcription notes

134 dev-time rows, 7 developers defined, 1 temperature curve (`foma`), 3 agitation patterns (`foma`, `adox`, `adox-fx39`). No stand-development rows (see below).

## Two schema extensions (please read before merging)

1. **`minutes_max` in `times` entries.** Foma publishes most times as ranges ("7 – 8"). I did not want to pick a midpoint, because that would be my own interpolation. So `minutes` holds the lower published value and `minutes_max` the upper one. Foma's catalogue (p. 5) says: "The lower value in the range corresponds to the lower gradient, the upper value ... is valid if higher gradient is desired." If the app can't show a range yet, using `minutes` (the lower bound) matches Foma's normal-contrast reading. Adox CHS 100 II (Adonal, both dilutions) and Silvermax (Atomal stock) also give ranges and use the same convention. Every range row also says so in its `notes`.
2. **`duration_seconds: null` in the `adox` agitation.** Adox/Agfa describe it as "the first minute continuously, then every half minute 1 tilt". They give no duration in seconds, so I left it null rather than invent one. The label says "one tilt". The app needs to treat null as a single inversion, or the lead can choose a number.

## Sources opened

All PDFs are saved in `/tmp/devdata/pdfs/foma-adox/`.

| URL | What it is | What I took |
|---|---|---|
| https://www.foma.cz/en/fomapan-100 | Fomapan 100 Classic datasheet, FOMA 05/22. The URL serves the PDF directly. | p. 1 development table at 20 °C and 30 °C; agitation text |
| https://www.foma.cz/en/fomapan-200 | Fomapan 200 Creative datasheet, FOMA 05/22 | p. 1 table at 20 °C and 30 °C |
| https://www.foma.cz/en/fomapan-400 | Fomapan 400 Action datasheet, FOMA 04/23 | p. 1 table at 20 °C and 30 °C |
| https://www.foma.cz/en/fomaortho | FOMA Ortho 400 datasheet, FOMA 01/25 | p. 1 table at 20 °C and 30 °C |
| https://www.foma.cz/en/retropan320 | Retropan 320 soft datasheet, FOMA 09/19 | p. 1 table (Microphen, HC-110 B at EI 320 and EI 640) |
| https://www.foma.cz/en/film | "Developers for black-and-white negative films" leaflet, FOMA 04/23. This is what the Fomadon R09/Excel/LQN product pages link as "Technical data sheet". | Ortho 400 in R09 1+25 (5–6). Used to cross-check everything else. |
| https://www.foma.cz/en/catalogue_bw_photo_materials_and_developing_information | FOMA Products Catalogue, 32 pp., "FOMA 2020" | p. 5 (PDF p. 8): Foma developer table (LQN 1+14, R09 1+25 / 1+100, Retropan R09) and the temperature-correction table. p. 6 (PDF p. 9): other makers' developers (T-Max 1+4, HC-110 1+31, ID-11 1+1 / 1+3, Microphen 1+1 / 1+3, Perceptol 1+1 / 1+3). |
| https://www.fotoimpex.com/shop/images/products/media/56415_4_PDF-Datenblatt.pdf | The adox.de Rodinal/Adonal page (https://www.adox.de/adox-film-developer/rodinal-adonal/) links this as "Datasheet Rodinal". It is the a&o imaging (Agfa-licensed) RODINAL leaflet, about 2006 (print code "1106"). Identical file at fotoimpex.de/…/37805_1_Rodinal-Datenblatt.pdf. | p. 2 Diagram 1 (1+25 and 1+50, gamma 0.65, small tank); agitation text from p. 1 |
| https://www.fotoimpex.com/shop/images/products/media/44450_5_PDF-Datasheet.pdf | ADOX CHS 100 II Technical Information, dated 11 July 2024 | p. 2 developing-times table and agitation |
| https://www.fotoimpex.de/shop/images/products/media/42205_4_PDF-Datenblatt.pdf | ADOX SILVERMAX datasheet (German), dated 22 Feb 2019, linked from adox.de's Silvermax page | p. 2 Entwicklungszeiten table and agitation |
| https://www.adox.de/adox-chemie/adox-filmentwickler/rodinal-adonal/ and the EN page above | Adox product pages (HTML) | Adonal facts for developers.json (identical to Rodinal; dilutions 1+25 to 1+200, or to 1+500 on the EN page; at least 5 ml concentrate per film) |

## Gaps and things I could not open

- **Rodinal 1+100 stand development: skipped.** I found no manufacturer or manufacturer-adjacent document with a stand time. The adox.de German page only says very high dilutions up to 1+200 are "also called stand development", with no times. The adox.de "Developing times for Rodinal" button links to the Massive Dev Chart, which is excluded. Everything else was forum posts. So there is no `stand` agitation entry and no `community` rows.
- **Archived adox.de/RODINAL.pdf**: adox.de returns 404 and web.archive.org was "temporarily offline", so I couldn't check it. The Fotoimpex-hosted leaflet that adox.de links today is what I used.
- **English Adonal "PDF-Datasheet"** (fotoimpex 37805_4_PDF-Datenblatt.pdf) downloads truncated (511,000 bytes, no EOF) and won't open. I didn't use it.
- **Fomadon R09 1+20 and 1+40**: no Foma document gives times for these dilutions. Foma uses 1+25, 1+50 and 1+100.
- **Fomadon Excel 1+1**: Foma gives stock only, so the developer lists `["stock"]`.
- **Fomadon LQN**: Foma also lists 1+14, which isn't in the brief's dilution list. I added it.
- **Fomadon R09 1+100**: not in the brief's list for foma-fomadon-r09. Added from the catalogue.
- **HC-110 1+39 (dil. D) and 1+47 (dil. E)** for CHS 100 II: 1+39 isn't in the brief's kodak-hc110 list. 1+47 isn't either (Ilford's HC uses it, Kodak's list doesn't). Used as given.
- **Skipped developers with no brief id**: Fomadon P, Fomadon LQR, Foma Universal, Retro Special Developer, Tetenal (Emofin, Ultrafin), Ilford Ilfosol S (not Ilfosol 3), Spur NHC, Rollei Supergrain, Moersch, and "ADOX ADX I+II" (CHS sheet, 1+24, 7:00 @ ISO 125). I couldn't tell which product ADX is.
- **Adox developers added with new ids** (cheap because the rows were already on the CHS 100 II and Silvermax sheets): `adox-atomal`, `adox-fx-39`, `adox-silvermax-developer`. I did **not** open their own datasheets, so they only have CHS 100 II and Silvermax rows. They have `temp_curve: none`.
- **Silvermax sheet rows skipped**: "ADONAL/Rodinal 20 °C 1+25 **Min.**" has no time, probably a typo for another dilution. "Kodak HC 110 … 7" has no dilution.
- **Rodinal leaflet films skipped** (discontinued, or the old name may not match today's emulsion): Agfapan APX 100/400, Rollei Retro 100/400, Rollei Pan 25, Rollei Ortho 25, Rollei IR 400, Rollei R3, Fuji Neopan 400/1600 Prof., Kodak Plus-X, Kodak Recording 2475.
- **Rodinal leaflet blanks**: HP5+ and Delta 3200 have no 1+50 time, so only 1+25 rows exist for them.
- **Adonal 30 °C / other temperatures**: none published.

## Judgment calls

- **Fomadon R09 1+50 conflict.** The film datasheets give 8–9 (100), 9–10 (200), 11–12 (400). The 04/23 developer leaflet and the 2020 catalogue give single values 9 / 10 / 12, marked "medium contrast gamma 0.65". I used the film datasheets, since the brief asks for the film sheets and they're per-film. The single value is the top of each range, and every affected row's notes give it. Ortho 400 (10–12) agrees across both documents.
- **Where values overlap, the film datasheet wins over the catalogue.** I compared every combination that appears in both. Apart from R09 1+50, they all agree.
- **30 °C rows**: each film datasheet has a 30 °C column of single values, for the same spiral-tank agitation. I added them as separate `temp_c: 30` rows. They lie outside the `foma` temperature curve (16–26 °C). Use the published 30 °C value directly; don't extrapolate the curve.
- **"Ilford ID 11 / Kodak D76 – stock"** is one line on Foma sheets and "Kodak D76 / Ilford ID 11 Stamm" is one line on the Silvermax sheet. I made two rows from each line (ilford-id11 and kodak-d76) with identical times.
- **"Kodak Xtol"** on the Foma sheets has no dilution. I used stock: the Fomapan curve pages label it "Kodak Xtol – stock", and Ortho 400 follows the same table. The catalogue's "Kodak X-tol" has the same values.
- **Agitation overrides**: rows from Foma sheets that use Kodak or Ilford developers have `"agitation": "foma"`, since Foma's times assume its own agitation. CHS 100 II and Silvermax rows with Kodak or Ilford developers have `"agitation": "adox"` (Agfa agitation, which the sheets specify). The exceptions are the CHS HC-110 rows, which use `"kodak"` because the sheet says "Kodak-Kipp (alle 30s für 5 Sek)". I haven't seen how the Kodak section defines `kodak`. CHS FX-39 rows use `adox-fx39` (30 s continuous, then 10 s per minute, from the sheet's remark). Silvermax's FX-39 row uses the sheet-wide Agfa agitation.
- **Foma temperature curve**: taken from the catalogue table (16/18/20/22/24/26 °C → 1.45/1.2/1.0/0.85/0.75/0.6), which Foma says is "valid for FOMA – as well as for other manufacturer's developers". It's a printed table, not a graph. It only has even-degree points; I didn't interpolate the odd degrees. The curve is attached to the foma-* developers only. Rows that use Kodak or Ilford developers on Foma film will pick up those developers' own curves, unless the app adds a per-row curve override.
- **Adonal `temp_curve: none`**: the Rodinal leaflet's Diagram 2 plots time against temperature only for Agfa APX 100/400. Those films are discontinued, and the plot doesn't match the leaflet's own table (e.g. APX 400 at 1+50, 20 °C is 30 min on the graph but 20 min in Diagram 1). So it isn't a general curve.
- **Agitation `adox`**: the CHS 100 II sheet, Silvermax sheet and Rodinal leaflet all say first minute continuous, then a tilt every 30 s. Note that the adox.de German Adonal page describes the "Agfa Kipprhythmus" differently: "10 Sekunden kippen, 50 Sekunden stand". I used the datasheets.
- **ISO for T-Max P3200 and Delta 3200** set to 3200. The leaflet gives no EI, only one time per film.
- **Stock names for films not in the brief's list**: `Foma|Ortho 400` (Foma calls it "FOMA Ortho 400") and `Foma|Retropan 320 Soft`.
- **CHS 100 II**: Adox says to reduce times by about 10% for sheet film. The rows are for 35mm/120, and each row's note says so.
- **Silvermax developer on CHS 100 II** has two EIs: ISO 100 at 8:30 (beta 0.65) and ISO 125 at 10:00 (beta 0.70). Both are in one row's `times`.

## Rows I'm least sure about

1. **Kodak Tri-X 400 and T-Max 400 in Adonal**: the leaflet (about 2006) says only "Kodak Tri-X". It predates Kodak's 2007 reformulations of Tri-X 400 and T-Max 400 (TMY-2), so its times may not suit current film.
2. **All Fomadon R09 1+50 Fomapan rows**: Foma's own documents disagree by up to 1 min (see above).
3. **Rows with ranges**: the app's handling of `minutes_max` decides what the user sees.
4. **Adonal rows in general**: they come from the Agfa-era Rodinal leaflet that Adox links, not an Adox-authored table. Adox's own newer times exist only for CHS 100 II and Silvermax.
5. **Catalogue-only rows** (LQN 1+14, R09 1+25 / 1+100, ID-11, Microphen and Perceptol dilutions, T-Max 1+4, HC-110 1+31 for Fomapan 400): they come from a 2020 catalogue. The film datasheets are newer, 2022–23, and don't repeat these rows.
6. **Retropan 320 Soft R09 rows**: these come only from the 2020 catalogue. The 2019 Retropan datasheet doesn't list R09.
7. **Silvermax Atomal stock 8–10**: it's a wide range on a 2019 sheet, and "Atomal" is now sold as Atomal 49.
