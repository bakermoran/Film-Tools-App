#!/usr/bin/env python3
"""Merges the per-maker transcriptions in docs/dev-data/<section>/ into the app's bundled JSON.

Usage: python3 docs/dev-data/merge.py
Each section folder holds developers.json, dev-times.json, temp-curves.json, agitation.json and/or
processes.json, plus NOTES.md describing where every number came from.
"""
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent
APP = ROOT.parent.parent / "Film Tools"
SECTIONS = ["ilford", "kodak", "foma-adox", "color"]

# A film maker's time/temperature chart applies to its films in other makers' developers too
# (Ilford and Foma say so on their sheets). Kodak publishes times per temperature instead of a chart.
FILM_BRAND_CURVE = {"Ilford": "ilford", "Foma": "foma"}

# Where two sheets give a time for the same combination, the film maker's own sheet wins.
FILM_MAKER_SECTION = {"Ilford": "ilford", "Kodak": "kodak", "Foma": "foma-adox", "Adox": "foma-adox"}


def load(section, name):
    path = ROOT / section / name
    return json.loads(path.read_text()) if path.exists() else []


def dilution_key(d):
    if d == "stock":
        return (0, 0)
    m = re.fullmatch(r"1\+(\d+(?:\.\d+)?)", d)
    return (1, float(m.group(1))) if m else (2, d)


CATALOG = APP / "DevData.xcstrings"
LANGUAGES = ["es", "fr"]


def displayed_strings(out):
    """The JSON text the app shows on screen. IDs, brands, product names, dilutions and URLs stay as they are."""
    strings = set()
    for p in out["processes.json"]:
        strings.update(s["name"] for s in p["steps"])
        strings.update(p.get("tips") or [])
        strings.add(p.get("page"))
    for a in out["agitation.json"]:
        strings.add(a["label"])
    for d in out["developers.json"]:
        strings.add(d.get("notes"))
    for r in out["dev-times.json"]:
        strings.update([r.get("notes"), r.get("page")])
    strings.discard(None)
    return strings


def sync_catalog(out):
    """Keeps DevData.xcstrings to exactly the displayed strings, keeping existing translations."""
    old = json.loads(CATALOG.read_text())["strings"] if CATALOG.exists() else {}
    strings = {key: old.get(key, {"extractionState": "manual"}) for key in sorted(displayed_strings(out))}
    catalog = {"sourceLanguage": "en", "strings": strings, "version": "1.0"}
    CATALOG.write_text(json.dumps(catalog, indent=2, ensure_ascii=False, separators=(",", " : ")) + "\n")
    for lang in LANGUAGES:
        missing = [k for k, v in strings.items() if lang not in v.get("localizations", {})]
        if missing:
            print(f"DevData.xcstrings: {len(missing)} strings need a {lang} translation")


def main():
    developers, recipes, curves, agitation, processes = {}, [], {}, {}, []
    for section in SECTIONS:
        for d in load(section, "developers.json"):
            if d["id"] in developers:
                sys.exit(f"duplicate developer {d['id']} in {section}")
            developers[d["id"]] = d
        for c in load(section, "temp-curves.json"):
            if c["id"] in curves:
                sys.exit(f"duplicate curve {c['id']} in {section}")
            curves[c["id"]] = c
        for a in load(section, "agitation.json"):
            if a["id"] in agitation and agitation[a["id"]] != a:
                sys.exit(f"conflicting agitation {a['id']} in {section}")
            agitation[a["id"]] = a
        recipes += [(section, r) for r in load(section, "dev-times.json")]
        processes += load(section, "processes.json")

    kept, overridden = {}, 0
    for section, r in recipes:
        key = (r["brand"], r["stock"], r["developer"], r["dilution"], float(r["temp_c"]))
        if key in kept:
            maker = FILM_MAKER_SECTION.get(r["brand"])
            if kept[key][0] == maker:
                overridden += 1
                continue
            if section != maker:
                sys.exit(f"duplicate row {key}: {kept[key][1]['source']} and {r['source']}")
            overridden += 1
        kept[key] = (section, r)
    recipes = [r for _, r in kept.values()]

    for r in recipes:
        key = (r["brand"], r["stock"], r["developer"], r["dilution"], float(r["temp_c"]))
        dev = developers.get(r["developer"])
        if dev is None:
            sys.exit(f"{key}: unknown developer")
        if r["dilution"] not in dev["dilutions"]:
            dev["dilutions"].append(r["dilution"])
        curve = FILM_BRAND_CURVE.get(r["brand"])
        if curve and curve in curves and dev.get("temp_curve") != curve and "temp_curve" not in r:
            r["temp_curve"] = curve

    for dev in developers.values():
        dev["dilutions"].sort(key=dilution_key)

    for p in processes:
        reuse = p.get("reuse")
        # Transcribed as "rolls 1–N use this time" (upper bound of each band). The app wants
        # "once this many rolls have already been through", i.e. the previous band's upper bound.
        if reuse and reuse.get("table_bands"):
            bands = sorted(reuse.pop("table_bands"), key=lambda b: b["rolls"])
            reuse["table"] = [{"rolls": prev, "minutes": b["minutes"]}
                              for prev, b in zip([0] + [b["rolls"] for b in bands], bands)]

    recipes.sort(key=lambda r: (r["brand"], r["stock"], r["developer"], dilution_key(r["dilution"]), r["temp_c"]))
    out = {
        "developers.json": sorted(developers.values(), key=lambda d: (d["brand"], d["name"])),
        "dev-times.json": recipes,
        "temp-curves.json": list(curves.values()),
        "agitation.json": list(agitation.values()),
        "processes.json": processes,
    }
    for name, value in out.items():
        (APP / name).write_text(json.dumps(value, indent=2, ensure_ascii=False) + "\n")
    sync_catalog(out)
    films = {(r["brand"], r["stock"]) for r in recipes}
    print(f"{len(recipes)} rows, {len(films)} films, {len(developers)} developers, "
          f"{len(curves)} curves, {len(agitation)} agitation patterns, {len(processes)} processes, "
          f"{overridden} rows dropped in favor of the film maker's sheet")


if __name__ == "__main__":
    main()
