#!/usr/bin/env python3
"""Hold the destructive, sign out and permission strings (`Packages/Localization/critical-keys.txt`)
to a stricter standard than the rest of the catalog, in every language: a translation must exist,
differ from the English, and keep exactly the English format specifiers. A critical string that
silently falls back to English reads as a different action to someone who does not read English, and
a dropped `%@` or `%lld` changes what a confirmation names.

    python3 Scripts/check-critical-translations.py [--report]

`--report` prints, per language, how many critical strings pass instead of failing on the first problem.
"""
import collections
import pathlib
import re
import sys

PKG = pathlib.Path(__file__).resolve().parent.parent / "Packages" / "Localization"
SPECIFIER = re.compile(r"%(?:\d+\$)?(?:l{1,2}|h{1,2})?[@dfsiuxXcC]")
# Words that are the same in English and in that language, so an unchanged translation is correct.
SAME_AS_ENGLISH = {}


def load(path):
    entries = {}
    for raw in path.read_text().splitlines():
        if raw.strip() and not raw.lstrip().startswith("#"):
            key, _, value = raw.partition("\t")
            entries[key.strip()] = value
    return entries


def problems(english, translations, critical):
    found = []
    for language, table in sorted(translations.items()):
        for key in critical:
            source, text = english[key], table.get(key)
            if not text:
                found.append((language, key, "missing, reads as English"))
            elif text == source and key not in SAME_AS_ENGLISH.get(language, ()):
                found.append((language, key, "identical to the English"))
            elif collections.Counter(SPECIFIER.findall(text)) != collections.Counter(SPECIFIER.findall(source)):
                found.append((language, key, "format specifiers differ from the English"))
    return found


def main(argv):
    english = load(PKG / "strings.tsv")
    critical = [line.strip() for line in (PKG / "critical-keys.txt").read_text().splitlines()
                if line.strip() and not line.startswith("#")]
    unknown = [key for key in critical if key not in english]
    if unknown:
        print("critical-keys.txt names keys that strings.tsv does not have:", ", ".join(unknown))
        return 1
    translations = {path.stem: load(path) for path in (PKG / "translations").glob("*.tsv")}
    found = problems(english, translations, critical)
    if "--report" in argv:
        failing = collections.Counter(language for language, _, _ in found)
        for language in sorted(translations):
            print(f"{language:6} {len(critical) - failing[language]}/{len(critical)} critical strings pass")
    for language, key, why in found:
        print(f"{language}: {key}: {why}")
    if found:
        return 1
    print(f"Critical translations: clean ({len(critical)} strings, {len(translations)} languages)")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
