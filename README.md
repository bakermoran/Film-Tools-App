# Film tools

![Film Tools app banner](docs/images/banner.png)

I've created this to solve a few problems I have when shooting film. It will be on the app store, but here is a free version if you want to build it yourself locally.

## Reciprocity failure calculator

<img src="docs/images/reciprocity.png" alt="Reciprocity tab with a corrected exposure time" width="250">

In low light, film gets less sensitive the longer it's exposed. At night, an exposure that matches your light meter reading comes out underexposed. This is [reciprocity failure](<https://en.wikipedia.org/wiki/Reciprocity_(photography)?useskin=vector>).

Film manufacturers publish a reciprocity factor for each stock, which converts a meter reading into the exposure time you need. Factors can vary between stocks, so the app is a film database as much as a calculator. This makes it easy to do the calculation, and set a timer on the fly.

### Example

[Ilford](https://www.ilfordphoto.com/wp/wp-content/uploads/2024/05/Reciprocity-Failure-Compensation-v2.pdf) lists the factor for HP5+ as `1.31`, so a 10 second meter reading needs about a `20 second` exposure. Delta 400 has a factor of `1.41`, which gives `26 seconds`, about a third of a stop more.

```
Exposed_time = Metered_time ^ factor
```

Kodak and Fujifilm publish tables instead of a single factor (e.g. Tri-X: metered 1 s → 2 s, 10 s → 50 s, 100 s → 1200 s). For those films, we interpolate between published points on a log-log scale.

### Features

- Pick a film from the built-in database (searchable by name or ISO), or add your own with either a factor or a table.
- Enter the metered time however you like: `30`, `1/2`, `2m30s`, `4:00`.
- See the corrected time, the extra stops, and a quick reference table for common times.
- Add filters on your lens (ND, black & white contrast, color correction, polarizer, or any number of stops). It applies them to the metered time before correcting it, ex: a 10-stop ND turns 1/30 into 34 seconds.
- Start a countdown timer for the corrected exposure. It keeps the screen awake, shows a Live Activity on the lock screen and in the Dynamic Island, and sends a notification when time is up.
- Ask Siri or use Shortcuts: "Reciprocity for HP5+ in Film Tools", then say the metered time. The shortcut returns the corrected time in seconds.

### Film data

Built-in films live in [`data.json`](<Film Tools/data.json>). Each entry has either a power-law `factor` or a `table`:

```json
{ "brand": "Ilford", "stock": "HP5+", "iso": 400, "type": "bw", "factor": 1.31, "starts_at": 1 }
{ "brand": "Kodak", "stock": "Tri-X 400", "iso": 400, "type": "bw",
  "table": [{ "metered": 0.1, "corrected": 0.1 }, { "metered": 1, "corrected": 2 }] }
```

- `starts_at`: the metered time in seconds at or below which no correction is applied (default 1).
- `table`: start with the longest time that needs no correction (same value on both sides), then the manufacturer's rows.
- Optional: `iso`, `type` (`bw`, `color`, `slide`), `notes`, `source` (datasheet URL).
- `estimate: true`: the manufacturer publishes no long-exposure data, so the numbers are a best guess borrowed from a similar film. `notes` must say what the guess is based on. The app labels these films and warns on every result.

Films you add are saved separately on the device, in `custom-films.json`.

#### References

- [Ilford](https://www.ilfordphoto.com/wp/wp-content/uploads/2024/05/Reciprocity-Failure-Compensation-v2.pdf)
- [Kodak](https://125px.com/docs/techpubs/kodak/e31-2002_07.pdf)

## Shooting with flash

<img src="docs/images/flash.png" alt="Flash tab in fill flash mode" width="250">

With manual flash, the burst of light is far shorter than the shutter speed, so exposure comes down to two things: how far the light travels to the subject, and how wide the aperture is. Flash manufacturers rate their flashes with a [guide number](https://en.wikipedia.org/wiki/Guide_number) (GN) that ties the two together.

The guide number on the spec sheet is for full power at a rated ISO (usually 100) and one zoom setting. Light falls off with the square of distance, so doubling the ISO or the flash power multiplies the guide number by √2 rather than 2. The app does that math and gives you the distance, aperture, or power setting to use.

### Examples

A flash with a guide number of `36` (meters, at ISO 100) on full power lights a subject `4.5 m` away at f/8. Load ISO 400 film and the guide number becomes `72`, which reaches `9 m` at f/8. Drop to 1/4 power and it's back to `4.5 m`.

```
Guide_number = Distance × f_number
```

In daylight, the sun sets the exposure and the flash fills in the shadows. The app uses the [Sunny 16 rule](https://en.wikipedia.org/wiki/Sunny_16_rule) to find the daylight aperture at your sync speed, then works out the flash power that puts the flash a set number of stops under the daylight. A fill of about `−1⅔` stops lightens shadows without the flash being obvious.

### Features

- Enter your flash's guide number in meters or feet, and the ISO it's rated at.
- Manual mode: solve for subject distance, aperture, or flash power from the other two. A reference table shows the result at every power level.
- Power settings snap to the steps your flash has (third or whole stops) down to its lowest power, which you set anywhere from 1/16 to 1/256.
- When a shot needs more than full power or less than the lowest setting, the app says so and tells you how far to move.
- Fill flash mode: pick how strong the fill should be (0 to −2 stops) and get the power for each lighting condition, from bright sun to open shade, or from your own meter reading.
- In fill mode the shutter stays at sync speed unless that would need an aperture wider than f/2.8. Apertures past f/22 are flagged, since most lenses stop there (use an ND filter instead).

#### References

- [Guide number](https://en.wikipedia.org/wiki/Guide_number)
- [Sunny 16 rule](https://en.wikipedia.org/wiki/Sunny_16_rule)

## Developing film

<img src="docs/images/develop.png" alt="Develop tab with a black and white development time" width="250">

Black and white development time depends on the film, the developer, how much it's diluted, the speed you shot the film at, and the temperature. Film and developer makers publish tables of tested times at 20 °C (68 °F) for box speed, plus a few push and pull speeds, and a chart for adjusting to other temperatures. The Develop tab looks those up, fills the gaps it safely can, and runs the timer.

### Examples

Ilford lists HP5+ in Ilfotec HC 1+31 at 20 °C for EI 400 and EI 800. Pick EI 800 and the app uses Ilford's time as is. At 22 °C it scales that time by Ilford's time/temperature chart.

Shoot at an EI between two published ones and the app interpolates on a log scale, since each extra stop multiplies the time rather than adding to it:

```
log(time) is linear in stops, where stops = log2(EI / box_speed)
```

Up to one stop past the last published EI, the app extends the last step in the table and labels the result an estimate. Further out, it says there's no published data rather than guess.

### Features

- Pick a film, developer, dilution, EI and temperature (°C or °F) and get the time, how it was worked out, the agitation, and a link to the data sheet page it came from.
- Kodak publishes times at each temperature instead of a chart. The app interpolates between them and won't go outside their range.
- Color: C-41 and E-6 kits and standard processes, with push and pull times and the extra time reused chemistry needs. Count the rolls through each kit and the app adjusts the developer time until the kit is used up.
- A step timer for developer, stop, fix, wash and wetting agent. You can edit the steps after the developer to match your chemistry. It cues each agitation with a haptic and a sound, keeps the screen awake, shows a Live Activity on the lock screen and in the Dynamic Island, and sends a notification when a step ends while the phone is locked. Each step waits for a tap to start, because pouring takes a different amount of time with each tank. Turn on auto-advance to skip the tap.
- Add your own recipes and developers, and a personal ± adjustment for any recipe ("HP5+ in HC always needs 10% more").

### Developing data

All bundled data comes from manufacturer data sheets, not crowd-sourced charts. Each row links to its source and page. A wrong development time ruins a roll, so missing combinations stay missing.

- [`developers.json`](<Film Tools/developers.json>): each developer's dilutions, time/temperature chart and default agitation.
- [`dev-times.json`](<Film Tools/dev-times.json>): one row per film, developer, dilution and temperature, with every EI the sheet publishes.

```json
{ "brand": "Ilford", "stock": "HP5+", "iso": 400, "developer": "ilford-ilfotec-hc", "dilution": "1+31",
  "temp_c": 20, "times": [{ "ei": 400, "minutes": 6.5 }], "source": "https://...", "page": "p. 3" }
```

- [`temp-curves.json`](<Film Tools/temp-curves.json>): time/temperature charts as multipliers of the 20 °C time.
- [`agitation.json`](<Film Tools/agitation.json>) and [`processes.json`](<Film Tools/processes.json>): agitation patterns and color process steps.

The per-maker transcriptions and notes on every judgment call are in [`docs/dev-data`](docs/dev-data). Edit those, then run `python3 docs/dev-data/merge.py` to rebuild the bundled files. Recipes and developers you add are saved on the device in `custom-dev-times.json` and `custom-developers.json`.

#### References

- [Ilford technical data sheets](https://www.ilfordphoto.com/technical-information)
- [Kodak Professional film data sheets](https://www.kodakprofessional.com)
- [Foma catalogue and developing information](https://www.foma.cz/en/catalogue_bw_photo_materials_and_developing_information)
- [CineStill Cs41](https://cinestillfilm.com) and [Kodak Flexicolor small-tank](https://125px.com/docs/chemicals/kodak/cis211-2010_08.pdf) instructions
