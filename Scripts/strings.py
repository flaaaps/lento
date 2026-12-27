#!/usr/bin/env python3
"""Compares the strings the compiler found with the String Catalogs.

  Scripts/strings.py          report missing, unused and untranslated keys (exit code 1 if there are any)
  Scripts/strings.py --keys   print the keys the code uses

Needs a finished build in ./build.
"""
import json, pathlib, re, sys

root = pathlib.Path(__file__).resolve().parent.parent
used = {}
for file in root.glob("build/Build/Intermediates.noindex/Lento.build/*/Lento.build/Objects-normal/*/*.stringsdata"):
    data = json.loads(file.read_text())
    if not pathlib.Path(data.get("source", "")).exists():
        continue
    for table, entries in data.get("tables", {}).items():
        for entry in entries:
            used.setdefault(table, {}).setdefault(entry["key"], entry.get("comment", ""))

if "--keys" in sys.argv:
    print(json.dumps({t: sorted(k) for t, k in used.items()}, ensure_ascii=False, indent=0))
    sys.exit()

problems = []
SPEC = re.compile(r"%(?:\d+\$)?(?:lld|ld|d|@|lf|f|arg)")
for table in used:
    path = root / f"App/Resources/{table}.xcstrings"
    catalog = json.loads(path.read_text())["strings"] if path.exists() else {}
    for key in used[table]:
        if not key.strip():
            continue
        entry = catalog.get(key)
        if entry is None:
            problems.append(f"{table}: missing: {key}")
            continue
        german = json.dumps(entry.get("localizations", {}).get("de", {}), ensure_ascii=False)
        if '"value' not in german:
            problems.append(f"{table}: no German: {key}")
        elif not re.search("variations|stringSet", german) and len(SPEC.findall(german)) != len(SPEC.findall(key)):
            problems.append(f"{table}: placeholders differ: {key}")
    problems += [f"{table}: unused: {key}" for key in catalog if key not in used[table] and not catalog[key].get("extractionState") == "manual"]
print("\n".join(problems) or f"{sum(map(len, used.values()))} strings, all translated")
sys.exit(bool(problems))
