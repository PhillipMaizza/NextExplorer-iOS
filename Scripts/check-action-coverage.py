#!/usr/bin/env python3
"""Fails when a reducer Action case is never named in its package's tests.

A case counts as covered when a test file in the same package mentions it as `.name` or `\\.name`.
Cases listed in Scripts/action-coverage-baseline.json are tolerated; the list only shrinks:
pass --update-baseline after covering cases to drop them.
"""
import json
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BASELINE = ROOT / "Scripts" / "action-coverage-baseline.json"


def action_cases(text: str) -> list[str]:
    """Top level cases of `enum Action`, found by brace depth so nested enums are skipped."""
    start = re.search(r"enum Action\b[^{]*\{", text)
    if not start:
        return []
    depth, cases, i = 1, [], start.end()
    line_start = i
    while i < len(text) and depth > 0:
        ch = text[i]
        if ch == "{":
            depth += 1
        elif ch == "}":
            depth -= 1
        elif ch == "\n":
            line_start = i + 1
        elif depth == 1 and text.startswith("case ", i) and text[line_start:i].strip() == "":
            declaration = re.sub(r"\([^)]*\)", "", text[i + 5:text.index("\n", i)])
            cases += re.findall(r"(?:^|,)\s*([a-z][A-Za-z0-9_]*)", declaration)
        i += 1
    return cases


def tracked(pattern: str) -> list[Path]:
    out = subprocess.check_output(["git", "ls-files", pattern], cwd=ROOT, text=True)
    return [ROOT / p for p in out.split("\n") if p and (ROOT / p).exists()]


def main() -> int:
    tests: dict[str, str] = {}
    for path in tracked("Packages/*/Tests/*.swift"):
        tests.setdefault(path.relative_to(ROOT).parts[1], "")
        tests[path.relative_to(ROOT).parts[1]] += path.read_text(errors="ignore") + "\n"

    missing = []
    for path in tracked("Packages/*/Sources/*/Reducers/*.swift") + tracked("Packages/*/Sources/*/*/Reducers/*.swift"):
        text = path.read_text(errors="ignore")
        feature = re.search(r"struct (\w+Feature)\b", text)
        if not feature:
            continue
        package = path.relative_to(ROOT).parts[1]
        body = tests.get(package, "")
        for case in action_cases(text):
            if not re.search(r"[.\\]" + case + r"\b", body):
                missing.append(f"{feature.group(1)}.{case}")
    missing = sorted(set(missing))

    known = set(json.loads(BASELINE.read_text())) if BASELINE.exists() else set()
    if "--update-baseline" in sys.argv:
        BASELINE.write_text(json.dumps(sorted(set(missing) & known if BASELINE.exists() else missing), indent=2) + "\n")
        print(f"baseline now {len(set(missing) & known if known else missing)} cases")
        return 0

    new = [m for m in missing if m not in known]
    for m in new:
        print(f"{m}: no test names this action")
    if new:
        print(f"Action coverage: {len(new)} untested action(s)")
        return 1
    print(f"Action coverage: clean ({len(known & set(missing))} baselined)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
