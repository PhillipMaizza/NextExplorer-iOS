#!/usr/bin/env python3
"""Fails when a reducer Action case is never named in its package's tests, or when a case that carries a
Result has no test for its failure: an answer that went wrong and nobody handled is the most common bug
this app has had.

A case counts as covered when a test file in the same package mentions it as `.name` or `\\.name`.
A failure counts as covered when a test names it: `\\.name.failure`, or `.name(.failure(...))` with any
label or id before the failure. Listed there as `Feature.name.failure` are labelled cases whose tests assert
the failed state but receive the answer by its name alone, which a key path cannot tell apart.
An answer from the server also needs a shared rule (ChangeLaw, ReloadLaw or StaleAnswerLaw): `SomeLaw<Feature>(\\.name`,
or `SomeLaw<Parent>(\\.child.name` when the parent drives it. One that no rule fits is listed in
Scripts/law-exempt.json with the reason; an entry that is covered or gone fails until it is removed.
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
LAW_EXEMPT = ROOT / "Scripts" / "law-exempt.json"
CHILD = r"\bcase (\w+)\((?:PresentationAction<)?(\w+)\.Action\b"
LAW = r"\b(?:Change|Reload|StaleAnswer)Law<(\w+)(?:<\w+>)?>\(\s*\\\.(?:\w+\.)*?(?:(\w+)\.)?(\w+)\b(?!\.)"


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


def fallible_cases(text: str) -> list[str]:
    """The action cases whose payload is or holds a Result."""
    return [
        case for case in action_cases(text)
        if re.search(r"^\s*case " + case + r"\((?:[^()]|\([^()]*\))*\bResult<", text, re.M)
    ]


def names_failure(case: str, tests: str) -> bool:
    return re.search(r"\b" + case + r"\b(?:\.failure\b|\([^{};]*?\.failure\b)", tests) is not None


def answering_cases(text: str) -> list[str]:
    """The fallible cases, and those named after a failure that carry its message."""
    failed = [
        case for case in action_cases(text)
        if case.endswith("Failed") and re.search(r"^\s*case " + case + r"\(", text, re.M)
    ]
    return fallible_cases(text) + failed


def children(text: str) -> dict[str, set[str]]:
    """The features each child action name leads to."""
    found: dict[str, set[str]] = {}
    for name, feature in re.findall(CHILD, text):
        found.setdefault(name, set()).add(feature)
    return found


def has_law(feature: str, case: str, tests: str, parts: dict[str, set[str]]) -> bool:
    return any(
        answer == case and (feature in parts.get(child, ()) if child else owner == feature)
        for owner, child, answer in re.findall(LAW, tests)
    )


def law_findings(lawless: set[str], exempt: dict[str, str]) -> list[str]:
    return (
        [f"{name}: no shared rule covers this answer, add a ChangeLaw, ReloadLaw or StaleAnswerLaw case" for name in sorted(lawless - set(exempt))]
        + [f"{name}: covered or gone, remove it from law-exempt.json" for name in sorted(set(exempt) - lawless)]
        + [f"{name}: law-exempt.json gives no reason" for name, reason in sorted(exempt.items()) if not reason.strip()]
    )


def tracked(pattern: str) -> list[Path]:
    out = subprocess.check_output(["git", "ls-files", pattern], cwd=ROOT, text=True)
    return [ROOT / p for p in out.split("\n") if p and (ROOT / p).exists()]


def main() -> int:
    tests: dict[str, str] = {}
    for path in tracked("Packages/*/Tests/*.swift"):
        tests.setdefault(path.relative_to(ROOT).parts[1], "")
        tests[path.relative_to(ROOT).parts[1]] += path.read_text(errors="ignore") + "\n"

    everywhere = list(tests.values())
    parts = children("\n".join(
        path.read_text(errors="ignore") for path in tracked("Packages/*/Sources/*/Reducers/*.swift")
    ))
    missing = []
    lawless = set()
    for path in tracked("Packages/*/Sources/*/Reducers/*.swift"):
        text = path.read_text(errors="ignore")
        feature = re.search(r"struct (\w+Feature)\b", text)
        if not feature:
            continue
        package = path.relative_to(ROOT).parts[1]
        body = tests.get(package, "")
        for case in action_cases(text):
            if not re.search(r"[.\\]" + case + r"\b", body):
                missing.append(f"{feature.group(1)}.{case}")
        for case in answering_cases(text):
            if not has_law(feature.group(1), case, body, parts):
                lawless.add(f"{feature.group(1)}.{case}")
        for case in fallible_cases(text):
            if not names_failure(case, body or "\n".join(everywhere)):
                missing.append(f"{feature.group(1)}.{case}.failure")
    missing = sorted(set(missing))

    known = set(json.loads(BASELINE.read_text())) if BASELINE.exists() else set()
    if "--update-baseline" in sys.argv:
        kept = sorted(set(missing) & known if BASELINE.exists() else missing)
        BASELINE.write_text(json.dumps(kept, indent=2) + "\n")
        print(f"baseline now {len(kept)} cases")
        return 0

    laws = law_findings(lawless, json.loads(LAW_EXEMPT.read_text()))
    for finding in laws:
        print(finding)
    new = [m for m in missing if m not in known]
    for m in new:
        print(f"{m}: no test names this {'failure' if m.endswith('.failure') else 'action'}")
    if new:
        print(f"Action coverage: {len(new)} untested action(s)")
    if new or laws:
        return 1
    print(f"Action coverage: clean ({len(known & set(missing))} baselined)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
