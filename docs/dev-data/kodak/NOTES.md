# Kodak section: notes

Output: 137 dev-time rows (425 film/EI/time entries) for 5 films and 4 developers. There is 1 agitation pattern, and `temp-curves.json` is an empty array.

## Sources opened (all PDFs read page by page in this session)

| Doc | URL | What I took |
|---|---|---|
| F-4017 Tri-X 320 & 400, Oct 2021 | https://kodakprofessional.com/sites/default/files/wysiwyg/film/f4017_trix_320400.pdf | Tri-X 400 small-tank table at 65/68/70/72/75°F (p. 3), small-tank push table for EI 1600 and 3200 (p. 6), the push text "one stop under, normal processing" (p. 5), and the small-tank agitation text (p. 3). |
| F-4017, Dec 2016 (imaging.kodakalaris.com/sites/prod/files/files/products/f4017_trix_320400.pdf) | | Cross-check only. Same numbers as 2021. |
| F-4016 T-Max 100, Jun 2018 | https://imaging.kodakalaris.com/sites/default/files/files/products/f4016_tmax_100.pdf (identical file at kodakprofessional.com/.../f4016_TMax_100.pdf, same MD5) | Small-tank rolls table (p. 3), small-tank push table for EI 200/400 at 68/75°F and EI 800 at 75°F (p. 5), and "EI 200 = normal processing" with T-MAX developer (p. 1). |
| F-4043 T-Max 400, Feb 2016 | https://imaging.kodakalaris.com/sites/default/files/files/products/f4043_tmax_400.pdf | Small-tank rolls table (p. 3), developer EI table with HC-110 (B) = EI 320 (p. 2), "EI 800 = normal processing" for T-MAX, T-MAX RS and XTOL (p. 2), and the small-tank push table for EI 1600 at 68/75°F and EI 3200 at 75°F (p. 5). |
| F-4001 T-Max P3200, Apr 2019 | https://kodakprofessional.com/sites/default/files/wysiwyg/pro/resources/f4001_tmax_3200_0.pdf | Small-tank table at 68/70/72/75/80/85°F for EI 400 to 25,000 (p. 4). |
| J-78 D-76, Dec 2017 | https://business.kodakmoments.com/sites/default/files/wysiwyg/pro/chemistry/j78.pdf | Dilutions (stock, 1:1), 1:1 handling, and small-tank agitation procedure. **No times taken** (see below). |
| J-109 XTOL, Feb 2018 | https://business.kodakmoments.com/sites/default/files/wysiwyg/pro/chemistry/J-109_Feb_2018.pdf | Dilutions (stock, 1:1) and agitation. Times only for Tri-X 320 (120/220) from Table 1, p. 6. Also used to cross-check the other films. |
| J-24 HC-110, Dec 2017 | https://business.kodakmoments.com/sites/default/files/wysiwyg/pro/chemistry/j24.pdf | Dilution letters (from concentrate A 1:15, B 1:31, C 1:19, D 1:39, E 1:47, F 1:79). Times only for Tri-X 320 (320TXP rolls), Dilution B, small tank (p. 4). Also used to cross-check P3200 and T-Max 100. |
| J-86 T-MAX Developers, Dec 2017 | https://business.kodakmoments.com/sites/default/files/wysiwyg/pro/chemistry/j86.pdf | T-MAX mix ratio 1:4 (p. 9). Times only for Tri-X 320 (320TXP) small tank (p. 10). Also used to cross-check P3200 and Tri-X 400. |
| Eastman Double-X 5222/7222, H-1-5222 (2003), mirror at https://125px.com/docs/motionpicture/kodak/5222-Double-X.pdf | | Nothing taken (see gaps). |

Downloaded copies are in `/tmp/devdata/pdfs/kodak/`.

## Which source wins

- **The film datasheets (F-series) are primary.** The developer sheets (J-series) carry tables that mix current and legacy emulsions, and some cells disagree with the current film sheets:
  - **J-78 (D-76):** its times are for older films (TRI-X Pan, the pre-2007 T-MAX 400, the old P3200 TMZ). For example, it gives T-Max 100 at 9 min at 20°C where F-4016 gives 6.5 min, and Tri-X Pan at 8 min where F-4017 gives 6.75 min for 400TX. **I used none of J-78's times.**
  - **J-24 and J-86:** their "T-MAX 400 Professional and PROFESSIONAL T-MAX 400" row differs from F-4043. For example, J-86 gives T-MAX developer at 20°C as 7 min, F-4043 as 6.75. I used F-4043.
  - **J-109:** agrees with the film sheets in almost every overlapping cell. The exceptions:
    - T-Max 100 XTOL stock at 65°F: 8.75 (J-109) vs 8.5 (F-4016).
    - J-109 lists T-Max 100 EI 200 twice, once at the normal time and once at CI 0.62 (8 min at 68°F).
    - P3200 XTOL stock at 80°F, EI 800: 6.5 (J-109) vs 6 (F-4001).

    I kept the F-sheet values.
- **The J-sheets were the only source for Tri-X 320 small-tank times.** I took those 16 rows from them.

## Judgment calls

1. **°C values.** Kodak labels its columns 18/20/21/22/24/27/29°C. Per the brief I converted from °F instead: 18.3, 20, 21.1, 22.2, 23.9, 26.7, 29.4.
2. **The "T-MAX" developer column maps to dilution `1+4`.** F-4016 and F-4043 footnote "recommended standard dilution is 1:4", and J-86 says "Concentrate mix ratio 1:4". The T-Max film sheets also list 1:7 and 1:9 at 75°F only, and F-4001 lists them for P3200 at EI 800, 75°F only. I added these as `1+7` and `1+9`. **These two dilutions are not in the brief's list.** Kodak's footnote says not to go more dilute than listed.
3. **`1+31` = HC-110 Dilution B** in every row.
4. **Exposure indexes the sheets give as normal-time ratings:**
   - **Tri-X 400, EI 800.** F-4017 p. 5 says one stop under can use normal times. I added EI 800 at the normal time for every developer and temperature. J-109 also prints "400/800" for this film.
   - **T-Max 400, EI 800.** F-4043 p. 2 lists EI 800 as "Normal Processing" for T-MAX, T-MAX RS and XTOL, and p. 5 says no extra time is needed for a 1-stop push. I added EI 800 only for `kodak-tmax 1+4`, `kodak-xtol stock` and `kodak-xtol 1+1`, not for D-76 or HC-110. J-109 confirms the XTOL 1:1 EI 800 times at 68 and 75°F.
   - **T-Max 100, EI 200.** The p. 5 push table gives it at 68/75°F for every developer. p. 1 says EI 200 is normal processing with T-MAX developer, so I also added T-MAX 1+4 EI 200 at 70/72°F using the normal times.
5. **T-Max 400 in HC-110 (B) uses EI 320.** F-4043 p. 2 says to rate the film at EI 320 in this developer, so the normal-time entry is `ei: 320`, not 400.
6. **T-Max P3200 `iso` is 3200**, to match the app's `data.json`. Kodak's nominal speed is EI 800, or EI 1000 in T-MAX developers.
7. **P3200 EI 12,500 and 25,000 are included.** Kodak says to test first, and each row's notes say so.
8. **Rows with times under 5 minutes** carry Kodak's uniformity warning in `notes`. This covers most HC-110 (B) Tri-X rows and the P3200 hot-temperature rows.
9. **NR and "—" cells were left out.** A row was dropped entirely if no EI had a time. For example, T-MAX developer at 65°F is NR for both T-Max films.
10. **`temp_curve` is set to `"none"` on all four Kodak developers**, not `"kodak"`, because `temp-curves.json` is empty and I didn't want a dangling ID. Kodak's per-temperature rows cover the 65 to 75°F range, and 68 to 85°F for P3200. Switch it to `"kodak"` if the merge adds a curve.
11. **The agitation pattern `kodak` is 5 s initial, then 5 s every 30 s.** F-4016/4017/4043/4001 say "initial agitation of 5 to 7 inversion cycles in 5 seconds", then repeat at 30-second intervals. J-78 and J-109 spell it out as "Let the tank sit for the remainder of the first 30 seconds… agitate for 5 seconds at 30-second intervals". Each J-sheet gives 2 to 5 cycles depending on tank type. The T-Max films want 5 to 7 initial cycles.

## Temperature curve: none written

Kodak doesn't publish a general time/temperature chart in any of the documents I opened. The film sheets instead give times at each temperature, which became separate rows.

The closest thing is the **"Development-Time Adjustment Factors"** table on F-4016 p. 7 and F-4043 p. 7. It is film-specific and developer-specific, and it combines contrast with temperature, so I didn't turn it into a curve. For reference, the normal-contrast factors are:
- **D-76:** 65°F 1.2, 68°F 1.0, 70°F 0.9, 72°F 0.8, 75°F 0.7.
- **HC-110 (B):** same as D-76.
- **T-MAX / T-MAX RS** (reference 75°F): 68°F 1.2, 72°F 1.1, 75°F 1.0.

## Gaps and what's not included

- **Double-X 5222:** no rows. The only Kodak sheet is the motion-picture H-1-5222 from 2003, which I opened via a 125px.com mirror because the kodak.com URL returned 404. It gives D-76 at 21°C for 6 min (rack-and-tank, 1-minute lift agitation) or 7 min (reel-and-trough), plus D-96 machine times. There are no small-tank or spiral-tank times, so it was skipped under brief rule 5.
- **Tri-X 320, sheet film:** F-4017 only gives tray (continuous), large-tank and rotary times, so none of those were used.
  - The 16 Tri-X 320 rows come from J-24 (HC-110 B), J-86 (T-MAX) and J-109 (XTOL stock and 1:1). They are Kodak's small-tank times for **320TXP in 120/220 rolls, which is discontinued**. Each row's notes say so.
  - There are no D-76 times for 320TXP. J-78 only lists the older "TRI-X Pan Professional".
- **HC-110 dilution H (1+63):** not in J-24 (2017), so there are no H rows. Dilution A (`1+15`) is listed on the developer, but no current film sheet gives small-tank A times. J-24's dilution A rows are all for discontinued films.
- **XTOL 1:2 and 1:3:** not in J-109 (Feb 2018). The 1998 J-109 reportedly had them, but its times would be for 1998 emulsions, so I didn't fetch it.
- **T-MAX RS Developer and Replenisher:** all four film sheets and J-86 give small-tank times for it, but it is not in the brief's developer list, so I left it out. The data is easy to add later as a separate ID if wanted.
- **Not used:** rotary, large-tank, tray, gaseous-burst and rack-and-tank tables (all per the brief), and J-109's 80°F XTOL columns for T-Max 100.

## Rows I'm least sure about

1. **All 16 Tri-X 320 rows.** They are real Kodak small-tank numbers, but for a discontinued roll format. Today's Tri-X 320 is sheet film, and these times won't fit someone tank-developing sheets.
2. **T-Max P3200, HC-110 1+31, 29.4°C, EI 400 = 3.75.** The rendered small-tank table in F-4001 shows only "3/4*". The text layer reads 3¾, and both the identical rotary table on p. 6 and J-24 p. 5 give 3¾.
3. **EI 800 entries.** These cover Tri-X 400 (all developers) and T-Max 400 (T-MAX and XTOL). They come from Kodak's prose and push-table statements, not from a printed time in a table cell.
4. **T-Max 100, T-MAX 1+4, EI 200 at 21.1 and 22.2°C.** Same reason: derived from "EI 200 = normal processing".
5. **T-Max 400 HC-110 rows (EI 320).** The film's `iso` is 400 but the normal time is listed under EI 320. Make sure the app shows this sensibly.
6. **T-MAX `1+7` and `1+9` rows.** These dilutions are outside the brief's list, and there is one temperature each.
