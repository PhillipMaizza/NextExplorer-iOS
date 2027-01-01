"""Rules check-house-rules.py applies to the lines a change adds: shared test values, tests that repeat
each other, bare numbers in sources and work inside views. Every function returns [(line number, message)]."""

import collections
import json
import pathlib
import re
import subprocess

ROOT = pathlib.Path(__file__).resolve().parent.parent
TEST_UTILS = "Packages/TestUtils/Sources/TestUtils/"
EXEMPT_FILE = ROOT / "Scripts/written-rules-exempt.json"

STRING = re.compile(r'(?<!")"((?:[^"\\\n]|\\.)+)"(?!")')
TYPE_NAME = re.compile(r"\b(?:enum|struct|extension)\s+(\w+)")
# File names, paths, addresses and hosts: test data by their shape. Words and ids stay free.
DATA_SHAPE = re.compile(
    r"^/?(?:[\w .-]+/)*[\w .()-]+\.(?:txt|md|pdf|jpe?g|png|gif|heic|webp|svg|mp3|mp4|mov|mkv|zip|rar|docx?|xlsx?|pptx?|csv|json|swift|bin)$"
    r"|^https?://\S+$|^[\w.+-]+@[\w-]+\.\w+$"
)
FUNCTION = re.compile(r"^(\s*)(?:@\w+\s+)*(?:private\s+)?func\s+(\w+)\(")
# Only a list known before the test runs can become arguments; results of the code under test cannot.
LOOP = re.compile(r"^(\s*)for\s+.+\s+in\s+(?:\[.+\]|[\w.]*\.allCases|\(?\d[\d_]*\s*\.\.[.<].+)\s*\{\s*$")
SEEDED = re.compile(r"\bSplitMix64\(|\brng\.")
NUMBER = r"-?\d+(?:\.\d+)?"
BARE_NUMBER = re.compile(
    r"\.opacity\(\s*(?:\w+\s*\?\s*)?0?\.\d+"
    r"|\.(?:scaleEffect|minimumScaleFactor)\(\s*0?\.\d+|\bscale:\s*0?\.\d+"
    r"|\.lineLimit\(\s*(?:[3-9]|\d\d+)"
    r"|\b(?:width|height|minWidth|maxWidth|idealWidth|minHeight|maxHeight|idealHeight):\s*(?:[3-9]|\d\d+)(?:\.\d+)?\s*[,)]"
    r"|\bduration:\s*(?:0?\.\d+|[1-9]\d*)|\.(?:seconds|milliseconds)\(\s*(?:0?\.\d+|[1-9])"
)
NAMED_VALUE = re.compile(r"\b(?:static\s+)?(?:let|var)\s+\w+[^=]*=|\bcase\b.*:")
# Task.detached inside a load is how parsing and decoding leave the main actor, so only a plain Task counts.
VIEW_TASK = re.compile(r"\bTask(?:\([^)]*\))?\s*\{")
PREVIEW_HELPER = re.compile(r"\b(?:func|struct|enum|class|extension|var)\s+\w*[Pp]review")
VIEW_PHASE = re.compile(r"@State\b.*\bDataPhase\b")


def data_literals(text):
    return [value for value in STRING.findall(text.split(" //", 1)[0]) if DATA_SHAPE.match(value) and not value.startswith("public.") and "\\(" not in value]


def exempt():
    """{path: {rule: reason}}: files where a rule does not fit, each with its reason."""
    return json.loads(EXEMPT_FILE.read_text()) if EXEMPT_FILE.exists() else {}


def check_test_values(lines, constants, seen_elsewhere):
    findings = []
    for number, text in lines:
        if STRING_CONSTANT.search(text):
            continue
        for value in data_literals(text):
            if value in constants:
                findings.append((number, f'"{value}" already exists as {constants[value][0][2]}, use it'))
            elif value in seen_elsewhere:
                findings.append((number, f'"{value}" is also in {seen_elsewhere[value]}, name it once in TestUtils'))
    return findings


def blocks(content):
    """(name, first line, body lines) of every function, by its indentation."""
    rows = content.splitlines()
    for index, row in enumerate(rows):
        if found := FUNCTION.match(row):
            end = next((i for i in range(index + 1, len(rows)) if rows[i].startswith(found.group(1) + "}")), index)
            yield found.group(2), index + 1, rows[index : end + 1]


def is_test_function(rows, first):
    above = first - 2
    while above >= 0 and rows[above].strip() and not rows[above].strip().startswith(("}", "//", "#")):
        if "@Test" in rows[above]:
            return True
        above -= 1
    return False


def check_test_shape(content, added):
    """A loop around #expect hides which case failed; twin tests differ only in their literals."""
    findings, rows, twins = [], content.splitlines(), collections.defaultdict(list)
    for name, first, body in blocks(content):
        if not is_test_function(rows, first) or SEEDED.search("\n".join(body)):
            continue
        for offset, row in enumerate(body):
            if found := LOOP.match(row):
                inner = []
                for line in body[offset + 1 :]:
                    if line.startswith(found.group(1) + "}"):
                        break
                    inner.append(line)
                if any("#expect" in line or "#require" in line for line in inner) and first + offset in added:
                    findings.append((first + offset, f"loop around #expect in {name}, use @Test(arguments:)"))
        shape = re.sub(NUMBER, "0", re.sub(r'"(?:[^"\\]|\\.)*"', '""', " ".join(line.strip() for line in body[1:])))
        if len(body) > 3:
            twins[shape].append((name, first, len(body)))
    for group in twins.values():
        if len(group) > 1 and any(line in added for _, first, size in group for line in range(first, first + size)):
            names = ", ".join(name for name, _, _ in group)
            findings.append((group[-1][1], f"tests differ only in their values, merge into arguments: {names}"))
    return findings


def is_in_preview(rows, number):
    """Whether a declaration around the line is a preview helper, by name and indentation."""
    indent = len(rows[number - 1]) - len(rows[number - 1].lstrip())
    for row in reversed(rows[: number - 1]):
        depth = len(row) - len(row.lstrip())
        if row.strip() and depth < indent:
            # The closing line of a signature written over several lines sits at the depth of its first.
            indent = depth + 1 if row.strip().startswith(")") else depth
            if PREVIEW_HELPER.search(row):
                return True
    return False


def check_bare_numbers(content, lines):
    rows = content.splitlines()
    return [
        (number, f"bare number, name it in Constants or Metrics: {text.strip()}")
        for number, text in lines
        if BARE_NUMBER.search(text.split("//", 1)[0])
        and not NAMED_VALUE.search(text)
        and not is_in_preview(rows, number)
    ]


def check_view_work(lines):
    findings = []
    for number, text in lines:
        code = text.split("//", 1)[0]
        if VIEW_TASK.search(code):
            findings.append((number, f"view starts a Task, send an action: {text.strip()}"))
        if VIEW_PHASE.search(code):
            findings.append((number, f"view keeps a load state, keep it in the reducer: {text.strip()}"))
    return findings


STRING_CONSTANT = re.compile(r'\b(?:static\s+)?(?:let|case)\s+(\w+)(?:\s*:\s*String)?\s*=\s*"([^"\\]{3,})"')
# Where a value several files share lives.
SHARED_HOMES = (
    TEST_UTILS,
    "Packages/SampleData/Sources/",
    "Packages/CoreModels/Sources/CoreModels/Support/SampleName.swift",
)


# Names the app itself shares; sample and test names are never an answer for shipped code.
APP_HOMES = (
    "Packages/AppStorageKeys/Sources/",
    "Packages/NetworkClient/Sources/NetworkClient/HTTP.swift",
)
OPACITY_HOME = "Packages/DesignSystem/Sources/DesignSystem/Essentials/"
OPACITY_TOKEN = re.compile(r"static let (opacity\w+)\s*:\s*Double\s*=\s*([\d.]+)")
OPACITY_VALUE = re.compile(r"\b\w*[oO]pacity\w*\s*(?::\s*(?:Double|CGFloat)\s*)?(?:=|\()\s*(0?\.\d+)")


def check_opacities(lines, contents):
    """An opacity the design system already names, written as a number again."""
    tokens = {
        float(value): name
        for path, text in contents.items()
        if path.startswith(OPACITY_HOME)
        for name, value in OPACITY_TOKEN.findall(text)
    }
    return [
        (number, f"opacity {value} already exists as .{tokens[float(value)]}, use it")
        for number, text in lines
        for value in OPACITY_VALUE.findall(text.split("//", 1)[0])
        if float(value) in tokens
    ]


def shared_constants(read, paths):
    """{value: [(path, line number, Type.name)]} of every string constant in a shared home."""
    found = collections.defaultdict(list)
    for path in paths:
        if not path.startswith(SHARED_HOMES + APP_HOMES):
            continue
        owner = ""
        for number, line in enumerate((read(path) or "").splitlines(), start=1):
            if declared := TYPE_NAME.search(line):
                owner = declared.group(1)
            if constant := STRING_CONSTANT.search(line.split(" //", 1)[0]):
                found[constant.group(2)].append((path, number, f"{owner}.{constant.group(1)}"))
    return found


def check_new_values(path, lines, constants):
    """A new constant whose value a shared constant already holds: use that one. Words have several
    meanings, so a plain word counts only when the name says the same thing too."""
    findings = []
    is_shipped = "/Tests/" not in path and not path.startswith(SHARED_HOMES)
    for number, text in lines:
        constant = STRING_CONSTANT.search(text.split(" //", 1)[0])
        if not constant:
            continue
        name, value = constant.groups()
        for where, line, shared in constants.get(value, []):
            if (where, line) == (path, number) or where.startswith(APP_HOMES) != is_shipped:
                continue
            if is_shipped or DATA_SHAPE.match(value) or shared.split(".")[1].lower() == name.lower():
                findings.append((number, f'"{value}" already exists as {shared}, use it instead of adding {name}'))
                break
    return findings


def check_new_strings(lines, tsv):
    """A new text that L10n.Common already has."""
    common = {}
    for row in tsv.splitlines():
        key, _, text = row.partition("\t")
        if key.startswith("common."):
            common.setdefault(text.strip().lower(), key)
    findings = []
    for number, row in lines:
        key, _, text = row.partition("\t")
        same = common.get(text.strip().lower())
        if same and same != key:
            findings.append((number, f'"{text.strip()}" already exists as {same}, use it instead of {key}'))
    return findings


L10N_SOURCE = "Packages/Localization/strings.tsv"
MOCKS = "/UITestSupport"
IOS_ONLY = re.compile(r"^\s*#(?:if|elseif)\b.*\bos\(iOS\)", re.MULTILINE)
IOS_STAMP = "ios-tests-passed"


def findings_for(added, contents, is_source, is_view_file, preview_line, is_token_definition):
    """Every rule here over {path: added lines}; `contents` holds the tests, shared homes and changed files."""
    constants = shared_constants(contents.get, contents)
    tests = {path: text for path, text in contents.items() if path.startswith("Packages/") and "/Tests/" in path}
    holders = collections.defaultdict(set)
    if any(path in tests for path in added):
        for path, text in tests.items():
            for line in text.splitlines():
                if not STRING_CONSTANT.search(line):
                    for value in data_literals(line):
                        holders[value].add(path)
    reasons, findings = exempt(), []
    for path, lines in sorted(added.items()):
        content = contents.get(path)
        if content is None or not lines:
            continue
        found = {}
        if path == L10N_SOURCE:
            found["existing value"] = check_new_strings(lines, content)
        if path.endswith(".swift"):
            found["existing value"] = check_new_values(path, lines, constants)
        if path in tests:
            elsewhere = {value: min(others - {path}).split("/")[-1] for value, others in holders.items() if others - {path}}
            found["test value"] = check_test_values(lines, constants, elsewhere)
            found["test shape"] = check_test_shape(content, {number for number, _ in lines})
        elif is_source(path) and path.endswith(".swift") and MOCKS not in path:
            preview = preview_line(content)
            shipped = [line for line in lines if preview is None or line[0] < preview]
            if not is_token_definition(path):
                found["bare number"] = check_bare_numbers(content, shipped)
                found["existing value"] = found["existing value"] + check_opacities(shipped, contents)
            if is_view_file(path, content):
                found["view work"] = check_view_work(shipped)
        for rule, hits in found.items():
            if rule not in reasons.get(path, {}):
                findings += [f"{path}:{number}: {message}" for number, message in hits]
    return findings


def ios_only_blobs(paths_and_blobs, read):
    """Blob ids of the package files that hold code only an iPhone or iPad build compiles."""
    return {
        blob: path
        for path, blob in paths_and_blobs
        if path.startswith("Packages/") and path.endswith(".swift") and IOS_ONLY.search(read(path) or "")
    }


def stamp_path():
    found = subprocess.run(["git", "rev-parse", "--git-path", IOS_STAMP], cwd=ROOT, capture_output=True, text=True, check=True)
    return ROOT / found.stdout.strip()


def worktree_ios_blobs():
    listing = subprocess.run(
        ["git", "ls-files", "-co", "--exclude-standard", "--", "Packages"], cwd=ROOT, capture_output=True, text=True, check=True
    ).stdout.splitlines()
    paths = [path for path in listing if path.endswith(".swift") and (ROOT / path).is_file()]
    paths = [path for path in paths if IOS_ONLY.search((ROOT / path).read_text(errors="replace"))]
    ids = subprocess.run(
        ["git", "hash-object", "--stdin-paths"], cwd=ROOT, input="\n".join(paths), capture_output=True, text=True, check=True
    ).stdout.split()
    return ids


def check_ios_tests(staged, read):
    """Staged iPhone and iPad code whose exact content never passed the simulator package tests."""
    stamp = stamp_path()
    passed = set(stamp.read_text().split()) if stamp.exists() else set()
    missing = [path for blob, path in ios_only_blobs(staged, read).items() if blob not in passed]
    return [f"{path}: iOS only code not tested as staged, run Scripts/verify.sh ios-tests" for path in sorted(missing)]


if __name__ == "__main__":
    print("\n".join(worktree_ios_blobs()))
