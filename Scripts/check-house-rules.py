#!/usr/bin/env python3
"""Fail a commit or a branch that breaks the repository's code rules.

Line rules look only at lines a change adds, and size rules fail only when a file crosses its limit
or an oversized file grows, so older code is never blocked; it is fixed when touched.

  comment dash          a Swift comment using a dash as punctuation (hyphenated words, MARK
                        separators and DocC list items are fine)
  raw string            Text("..."), Label, Button, navigationTitle, accessibilityLabel or help with
                        a literal outside previews; use L10n
  loading flags         a stored isLoading or hasLoaded; model a DataPhase
  negated platform      #if !os(...); name the platform
  byte streaming        URLSession bytes; download the file instead
  old TCA API           @PresentationState, @BindingState, ViewStore, WithViewStore, IfLetStore, ForEachStore,
                        SwitchStore, NavigationStackStore or EffectTask; use @Presents and @ObservableState
  lock                  an NSLock with no reason on the line; own the state in a Mutex, and say why when a
                        lock has to guard a non-Sendable system object instead
  bare Error            Error written as a type without `any` (`(any Error)?`, `Result<T, any Error>`)
  gcd                   DispatchQueue.main.sync (deadlocks when the caller waits on main), DispatchGroup,
                        DispatchSemaphore or DispatchQueue.global; use async/await (lock and gcd skip the
                        files in Scripts/modern-swift-baseline.json, deliberate uses; the list only shrinks)
  repeated literal      seconds per hour or day, the middle dot separator or a numeric status check
                        written again beside the constant that already names it
  raw right click       .rightClick() in a Mac UI test outside MacUITestCase; go through
                        openContextMenu, which scrolls the row in and reads the panel by its identifier
  bool name             a stored Bool not named as a question (is, has, should, can, did...); a server
                        field keeps its wire name as a CodingKeys raw value
  flag cluster          a change adding mutable Bool state to a type that then owns two or more flags;
                        model the states as one enum (a state machine). A view's flags are its @State;
                        a reducer state, model or class counts its stored vars. Inputs (let, bindings,
                        environment, storage, focus), Codable wire models and the CoreModels and client
                        packages do not count
                        (--base also scans the whole tree: only the types in INDEPENDENT_FLAGS pass)
  view size             a view file over 400 lines, newly or growing
  test size             a test file over 600 lines, newly or growing
  missing preview       a new file declaring a View without a #Preview
  view not agnostic     a feature package view that reads an @Dependency, a leaf view (Row, Cell, Tile,
                        Card, Button, Chip, Badge, Label, Header, Item) that takes a StoreOf, or a
                        Binding(get:set:) beside a store; screens hold the store and pass values and
                        closures down, logic lives in the reducer
  view folder           a new feature package file declaring a View outside a Views folder
                        (both view rules skip the files listed in Scripts/view-rules-baseline.json,
                        code that predates them; the list only shrinks)
  child reducer call   a feature package line where a parent builds a child reducer and calls its method
                        (`FooFeature().load(...)`): send the child an input action and hear back through
                        delegates; files in Scripts/child-calls-baseline.json predate it, the list only shrinks
  existing value        a new constant whose value a shared home already holds (TestUtils, SampleData
                        and SampleName for tests, AppStorageKeys and HTTP names for the app), an opacity the
                        design system names, or a new text that L10n.Common has: look before adding
  test value            a file name, path, address or URL typed in a test that a shared constant holds, or
                        that another test file types too
  test shape            a loop over a fixed list around #expect, or tests that differ only in their values:
                        use @Test(arguments:)
  bare number           an opacity, scale, line limit over 2, size or duration typed in place: name it in
                        Constants or Metrics
  view work             a feature view that starts a Task or keeps a DataPhase in @State
                        (these five live in Scripts/written_rules.py and skip the files and rules named in
                        Scripts/written-rules-exempt.json, each with its reason)
  simulator tests       staged iOS only package code that has not passed Scripts/verify.sh ios-tests as it is
  key material          a private key, App Store Connect key, GitHub token or signing file
  denylisted term       a term listed in .git/info/house-rules-denylist (local only, never committed);
                        a line "!prefix" there exempts paths starting with prefix
  localization drift    strings.tsv or a translation changed but the generated files were not regenerated
  tree rules            Scripts/tree_rules.py: patterns that caused bugs here before (ids that trap, a failed
                        read taken for an empty one, a session or cookie outside its home...), on the whole
                        tree, each with a reason for every exception
  executable            a hook or shell script committed without its executable bit
  package map           a package under Packages/ with no table row in docs/ARCHITECTURE.md, or a row whose
                        package is gone
  test determinism      Scripts/check-test-determinism.py on the staged tests
  comment ratchet       Scripts/check-comments.py: no Swift file gains comment lines over its baseline
  lint                  swiftformat and swiftlint on the staged Swift files
  commit message        "NXTIOS-1234: what changed", a body saying why, no co author or generator lines
  branch name           feature/NXTIOS-1234-short-slug, main or release/*

  python3 Scripts/check-house-rules.py --staged            pre-commit hook: the index only
  python3 Scripts/check-house-rules.py --base origin/main  CI: the branch since its merge base
  python3 Scripts/check-house-rules.py --commit-msg FILE   commit-msg hook

Nothing here edits, formats or stashes the working tree: staged content is read with git show and
checked in temporary copies.
"""
import argparse
import json
import os
import pathlib
import re
import shutil
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parent.parent

MAX_VIEW_LINES = 400
MAX_TEST_LINES = 600
SUBJECT = re.compile(r"^NXTIOS-\d{4}: \S")
BRANCH = re.compile(r"^(feature/NXTIOS-\d{4}-[a-z0-9-]+|main|release/.+)$")
URL = re.compile(r"[a-z]+://\S+")
ARCHITECTURE = "docs/ARCHITECTURE.md"
PACKAGE_ROW = re.compile(r"^\| `(\w+)` \|", re.MULTILINE)
# A dash standing in for a comma or colon: an em or en dash, or a spaced or doubled hyphen.
PUNCTUATION_DASH = re.compile(r"[\u2014\u2013]|\s--?\s|\w--\w")
# A MARK separator or a DocC list item opens with a dash that is markup, not punctuation.
MARKUP_DASH = re.compile(r"^//[/!]?\s*(MARK:\s*-|-\s)")
RAW_STRING = re.compile(r"\b(Text|Label|Button|navigationTitle|accessibilityLabel|help)\(\s*\"[^\"]*[A-Za-z]")
DS_TOKEN_VALUES = r"(2|4|6|8|12|16|18|20|24|32|36|40|44|48|56|64|72|96|192)(\.0)?"
TOKEN_LITERAL = re.compile(
    r":\s*CGFloat\s*=\s*" + DS_TOKEN_VALUES + r"\s*$"
    r"|\b(padding|spacing|cornerRadius|width|height|minWidth|maxWidth|minHeight|maxHeight|lineWidth|radius)"
    r"\s*[:(]\s*(\.\w+\s*,\s*)?" + DS_TOKEN_VALUES + r"\s*[,)]"
)
SYMBOL_LITERAL = re.compile(r"\b(Image\(systemName|systemImage|NSImage\(systemSymbolName):\s*\"")
ICON_CATALOG = "IconKit.swift"
LOADING_FLAG = re.compile(r"\bvar\s+(isLoading|hasLoaded)\w*\b")
BOOL_DECL = re.compile(r"\b(?:let|var)\s+(\w+)\s*:\s*Bool\b")
BOOL_PREFIX = re.compile(
    r"^(is|are|has|had|should|can|could|may|did|does|will|was|were|shows|supports|needs|allows|requires|wants|must|uses)[A-Z]"
)
TYPE_DECL = re.compile(r"^\s*(?:@\w+(?:\([^)]*\))?\s+)*(?:(?:private|fileprivate|internal|public|package|final)\s+)*(struct|class|actor|enum|extension|protocol)\s+(\w+)")
STORED_BOOL = re.compile(
    r"^\s*(?P<wrappers>(?:@\w+(?:\([^)]*\))?\s+)*)(?:(?:private|fileprivate|internal|public|package)(?:\(set\))?\s+)*"
    r"(?P<keyword>var|let)\s+(?P<name>\w+)\s*(?::\s*Bool\??\s*(?:=|$)|=\s*(?:true|false)\s*$)"
)
INPUT_WRAPPERS = re.compile(r"@(Binding|Environment|AppStorage|SceneStorage|FocusState|Shared|Entry|Dependency)\b")
VIEW_LIKE = re.compile(r":[^{]*\b(View|ViewModifier|\w*Style|Layout|Shape|\w*Representable|App|Scene)\b")
WIRE_MODEL = re.compile(r"\b(Codable|Decodable|Encodable)\b")
DATA_PACKAGES = ("Packages/CoreModels/", "Packages/FilesClient/", "Packages/AuthClient/", "Packages/NetworkClient/")
# Types whose flags are independent of each other, so no enum fits. (file name, type): why.
INDEPENDENT_FLAGS = {
    ("FileItemActions.swift", "FileItemActions"): "one capability per menu action",
    ("SelectionActionsMenu.swift", "Availability"): "one capability per menu action",
    ("VLCPlaybackController.swift", "VLCPlaybackController"): "scrubbing happens while playing or paused",
    ("CodeEditorView.swift", "Coordinator"): "a reentrancy guard and a first layout latch",
    ("TrashFeature.swift", "State"): "a server setting and the select mode",
    ("CreateShareLinkFeature.swift", "State"): "form toggles, and an input beside its answer",
}
NEGATED_PLATFORM = re.compile(r"#(if|elseif)\s+!os\(")
ITEM_REBUILD = re.compile(r"\bsupportsThumbnail:\s*\w+\.supportsThumbnail\b")
# Values that already have one home, and the file that is that home.
SHARED_LITERALS = (
    (re.compile(r"(?<![\w.])(86_?400|3_?600)(?![\w.])|\b60 \* 60\b"), "TimeInterval.hour or .day", "TimeInterval+Units.swift"),
    (re.compile(r'"[^"]*(\u00b7|\\u\{00B7\})[^"]*"'), "InspectorMetrics.separator", "UI/Regular/InspectorKit.swift"),
    (re.compile(r"\bstatusCode\s*[=!]=\s*\d{3}\b"), "an HTTPStatus case", "HTTPStatus.swift"),
)
BYTE_STREAM = re.compile(r"URLSession\.bytes|\.bytes\((for|from):")
OLD_TCA = re.compile(
    r"@PresentationState\b|@BindingState\b|\b(WithViewStore|IfLetStore|ForEachStore|SwitchStore|NavigationStackStore|EffectTask)\b|\bViewStore\("
)
BARE_ERROR = re.compile(r"(?<![\w.])(?<!any )Error\b(?![\w.(])")
DECLARES_TYPE = re.compile(r"\b(enum|struct|class|actor|extension|protocol)\b")
NS_LOCK = re.compile(r"\bNSLock\(\)")
GCD = re.compile(r"\bDispatchQueue\.(main\.sync|global)\b|\bDispatch(Group|Semaphore)\b")
RIGHT_CLICK = re.compile(r"\.rightClick\(\)")
MAC_UI_HELPERS = "NextExplorerUITests/MacUITestCase.swift"
VIEW_BASELINE = set(json.loads((ROOT / "Scripts/view-rules-baseline.json").read_text())) if (ROOT / "Scripts/view-rules-baseline.json").exists() else set()
MODERN_BASELINE = set(json.loads((ROOT / "Scripts/modern-swift-baseline.json").read_text())) if (ROOT / "Scripts/modern-swift-baseline.json").exists() else set()
CHILD_BASELINE = set(json.loads((ROOT / "Scripts/child-calls-baseline.json").read_text())) if (ROOT / "Scripts/child-calls-baseline.json").exists() else set()
CHILD_CALL = re.compile(r"\b[A-Z]\w*Feature\(\)\.[a-z]\w*\(")
VIEW_RULE_MESSAGES = ("reads a dependency", "leaf view takes a store", "ad hoc Binding", "outside a Views folder")
FEATURE_SOURCES = re.compile(r"^Packages/(\w+Feature|FilesSupport|FilesSettings|FilesArchiveReader|FilesTextViewer|FilesMediaPlayer|FilesShareLinks|FilesShared|FilesSpotlight|FilesTrash|FilesArchive|FilesServerSettings|FilesTransfers|FilesPreview)/Sources/")
LEAF_VIEW_FILE = re.compile(r"(Row|Cell|Tile|Card|Button|Chip|Badge|Label|Header|Item)s?\w*\.swift$")
STORE_PARAMETER = re.compile(r"\b(let|var)\s+\w+\s*:\s*StoreOf<")
AD_HOC_BINDING = re.compile(r"\bBinding\(\s*get:")
DEPENDENCY_WRAPPER = re.compile(r"@Dependency\(")
VIEW_DECL = re.compile(r"\bstruct\s+\w+(<[^>]*>)?\s*:\s*([\w.]+\s*,\s*)*View\b")
KEY_MATERIAL = re.compile(
    r"-----BEGIN [A-Z ]*PRIVATE KEY-----|\bAuthKey_[A-Z0-9]{10}\b|\bghp_[A-Za-z0-9]{30,}|\bgithub_pat_\w{20,}"
    r"|\b(issuer_?id|key_?id)\b\W{1,4}[0-9a-f]{8}-[0-9a-f]{4}",
    re.IGNORECASE,
)
SIGNING_FILE = re.compile(r"\.(p8|p12|pfx|mobileprovision)$")
TEST_FIXTURE = re.compile(r"/Tests/[^/]+/Fixtures/")
BOT_AUTHOR = "[bot]@"
GENERATOR_LINES = re.compile(r"^\s*(Co-Authored-By:|.*Generated with\b)", re.IGNORECASE | re.MULTILINE)
LOCALIZATION_SOURCES = re.compile(r"^Packages/Localization/(strings\.tsv|translations/)")
GENERATED_L10N = (
    "Packages/Localization/Sources/Localization/Resources/Localizable.xcstrings",
    "Packages/Localization/Sources/Localization/L10n.swift",
)


sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import tree_rules  # noqa: E402
import written_rules  # noqa: E402


def git(*args, check=True):
    result = subprocess.run(["git", "-c", "core.quotePath=false", *args], cwd=ROOT, capture_output=True, text=True)
    if check and result.returncode != 0:
        raise SystemExit(f"git {' '.join(args)} failed: {result.stderr.strip()}")
    return result.stdout


def is_source(path):
    return path.endswith(".swift") and "/Tests/" not in path and not path.startswith("NextExplorerUITests/")


def is_test(path):
    return path.endswith(".swift") and ("/Tests/" in path or path.startswith("NextExplorerUITests/"))


def parse_diff(diff):
    """{path: [(new line number, text)]} of every added line in a unified diff run with -U0."""
    added, path, line = {}, None, 0
    for raw in diff.splitlines():
        if raw.startswith("+++ "):
            path = raw[6:].rstrip("\t") if raw.startswith("+++ b/") else None
            if path is not None:
                added.setdefault(path, [])
        elif raw.startswith("@@"):
            match = re.search(r"\+(\d+)", raw)
            line = int(match.group(1)) if match else 0
        elif raw.startswith("+") and path is not None:
            added[path].append((line, raw[1:]))
            line += 1
    return added


def comment_of(text):
    stripped = text.strip()
    if stripped.startswith(("*", "/*")):
        return stripped
    code = URL.sub("", text)
    index = code.find("//")
    return code[index:] if index >= 0 else None


def first_preview_line(content):
    for number, text in enumerate(content.splitlines(), start=1):
        if text.lstrip().startswith("#Preview"):
            return number
    return None


def split_denylist(entries):
    """Terms, and the path prefixes ("!prefix" lines) the terms do not apply to."""
    terms = [entry.lower() for entry in entries if not entry.startswith("!")]
    return terms, tuple(entry[1:] for entry in entries if entry.startswith("!"))


TOKEN_DEFINITIONS = "Packages/DesignSystem/Sources/DesignSystem/Essentials/"


def is_token_definition(path):
    """The design system files that define the tokens hold their values as literals."""
    return path.startswith(TOKEN_DEFINITIONS)


def check_lines(path, lines, content, denylist):
    findings = []
    preview_from = first_preview_line(content) if content is not None else None
    terms, exempt = split_denylist(denylist)
    for number, text in lines:
        where = f"{path}:{number}"
        if path.endswith(".swift"):
            comment = comment_of(text)
            if comment and PUNCTUATION_DASH.search(MARKUP_DASH.sub("", URL.sub("", comment))):
                findings.append(f"{where}: comment dash: {text.strip()}")
            if NEGATED_PLATFORM.search(text):
                findings.append(f"{where}: negated platform check, name the platform")
        if path.startswith("NextExplorerUITests/") and path != MAC_UI_HELPERS and RIGHT_CLICK.search(code_of(text)):
            findings.append(f"{where}: raw right click, use openContextMenu(on:in:until:)")
        if is_source(path):
            in_preview = preview_from is not None and number >= preview_from
            code = text.split("//", 1)[0]
            if RAW_STRING.search(code) and not in_preview and not path.endswith("Previews.swift"):
                findings.append(f"{where}: raw string, use L10n: {text.strip()}")
            if TOKEN_LITERAL.search(code) and not in_preview and not is_token_definition(path):
                findings.append(f"{where}: literal equal to a DS token, use the token: {text.strip()}")
            if SYMBOL_LITERAL.search(code) and not in_preview and not path.endswith(ICON_CATALOG):
                findings.append(f"{where}: symbol name literal, add it to IconKit: {text.strip()}")
            for pattern, home, owner in SHARED_LITERALS:
                if pattern.search(code) and not in_preview and not path.endswith(owner):
                    findings.append(f"{where}: repeated literal, use {home}: {text.strip()}")
            if ITEM_REBUILD.search(code):
                findings.append(f"{where}: FileItem rebuilt field by field drops fields, use changing(...)")
            if LOADING_FLAG.search(code) and "{" not in code:
                findings.append(f"{where}: stored loading flag, model a DataPhase")
            for name in BOOL_DECL.findall(code):
                if not BOOL_PREFIX.match(name):
                    findings.append(f"{where}: Bool '{name}' should read as a question (is, has, should...)")
            if BYTE_STREAM.search(code):
                findings.append(f"{where}: byte by byte streaming, download instead")
            if OLD_TCA.search(code):
                findings.append(f"{where}: old TCA API, use @Presents and @ObservableState: {text.strip()}")
            if NS_LOCK.search(code) and "//" not in text and path not in MODERN_BASELINE:
                findings.append(f"{where}: NSLock without a reason, own the state in a Mutex: {text.strip()}")
            if BARE_ERROR.search(re.sub(r'"[^"]*"', '""', code)) and not DECLARES_TYPE.search(code):
                findings.append(f"{where}: bare Error, write any Error: {text.strip()}")
            if GCD.search(code) and path not in MODERN_BASELINE:
                findings.append(f"{where}: GCD, use async/await: {text.strip()}")
        if is_source(path) and FEATURE_SOURCES.match(path) and path not in VIEW_BASELINE and content is not None and VIEW_DECL.search(content):
            code = text.split("//", 1)[0]
            if DEPENDENCY_WRAPPER.search(code):
                findings.append(f"{where}: view reads a dependency, move the logic into the reducer: {text.strip()}")
            if STORE_PARAMETER.search(code) and LEAF_VIEW_FILE.search(path):
                findings.append(f"{where}: leaf view takes a store, pass values and closures: {text.strip()}")
            if AD_HOC_BINDING.search(code) and "StoreOf<" in content:
                findings.append(f"{where}: ad hoc Binding beside a store, use $store or @Presents: {text.strip()}")
        if is_source(path) and FEATURE_SOURCES.match(path) and path not in CHILD_BASELINE and CHILD_CALL.search(code_of(text)):
            findings.append(f"{where}: parent calls a child reducer's method, send the child an input action: {text.strip()}")
        if KEY_MATERIAL.search(text):
            findings.append(f"{where}: looks like key material")
        if not path.startswith(exempt):
            lowered = text.lower()
            for term in terms:
                if term in lowered:
                    findings.append(f"{where}: denylisted term")
    return findings + check_flag_clusters(path, lines, content)


def code_of(text):
    """The line without string literals and its trailing comment, so braces in either do not count."""
    return re.sub(r'"(?:[^"\\]|\\.)*"', '""', text).split("//", 1)[0]


def is_owned_flag(match, is_view):
    wrappers = match.group("wrappers")
    if is_view:
        return "@State" in wrappers
    return match.group("keyword") == "var" and not INPUT_WRAPPERS.search(wrappers)


def stored_bools(content):
    """{type name: [(line number, property name)]} of the Bool flags each struct, class or actor owns
    directly in its body: a view's @State, any other type's stored vars. Computed properties and statics
    are left out."""
    found, stack, depth, waiting = {}, [], 0, None
    for number, text in enumerate(content.splitlines(), start=1):
        code = code_of(text)
        declared = TYPE_DECL.match(code) or waiting
        waiting = None
        if stack and depth == stack[-1][1]:
            name, _, is_view = stack[-1]
            match = STORED_BOOL.match(code)
            if match and "static " not in code and is_owned_flag(match, is_view):
                found.setdefault(name, []).append((number, match.group("name")))
        for char in code:
            if char == "{":
                depth += 1
                if declared:
                    kind, name = declared.groups()
                    counted = kind in ("struct", "class", "actor") and not WIRE_MODEL.search(code)
                    stack.append((name if counted else None, depth, bool(VIEW_LIKE.search(code))))
                    declared = None
            elif char == "}":
                if stack and depth == stack[-1][1]:
                    stack.pop()
                depth -= 1
        if declared and "{" not in code:
            waiting = declared
    return {name: bools for name, bools in found.items() if name is not None}


def check_flag_clusters(path, lines, content):
    if content is None or not is_source(path) or path.startswith(DATA_PACKAGES) or "/Playground/" in path:
        return []
    added = {number for number, _ in lines}
    findings = []
    for type_name, bools in stored_bools(content).items():
        if len(bools) < 2 or (path.rsplit("/", 1)[-1], type_name) in INDEPENDENT_FLAGS:
            continue
        names = ", ".join(name for _, name in bools)
        for number, name in bools:
            if number in added:
                findings.append(
                    f"{path}:{number}: {type_name} holds {len(bools)} stored Bools ({names}); "
                    "model the states as one enum (a state machine)"
                )
    return findings


def check_all_flags(sources):
    """Every flag cluster in `sources` ({path: content}), not only changed ones, and every allowance no
    cluster uses any more."""
    findings, used = [], set()
    for path, content in sorted(sources.items()):
        if not is_source(path) or path.startswith(DATA_PACKAGES) or "/Playground/" in path:
            continue
        for type_name, bools in stored_bools(content).items():
            if len(bools) < 2:
                continue
            key = (path.rsplit("/", 1)[-1], type_name)
            if key in INDEPENDENT_FLAGS:
                used.add(key)
            else:
                names = ", ".join(name for _, name in bools)
                findings.append(f"{path}:{bools[1][0]}: {type_name} holds {names}; model the states as one enum")
    findings += [f"{name}: {kind} no longer needs its flag allowance" for name, kind in INDEPENDENT_FLAGS if (name, kind) not in used]
    return findings


def view_rule_findings(path, content):
    """The view rules alone for one file, ignoring the baseline."""
    lines = list(enumerate(content.splitlines(), start=1))
    kept = set(VIEW_BASELINE)
    VIEW_BASELINE.clear()
    try:
        found = check_lines(path, lines, content, []) + check_new_file(path, content)
    finally:
        VIEW_BASELINE.update(kept)
    return [f for f in found if any(key in f for key in VIEW_RULE_MESSAGES)]


def check_view_baseline(sources):
    """Baseline entries whose file is gone or no longer breaks a view rule: the list only shrinks."""
    return [
        f"{path}: no longer needs its view rules allowance"
        for path in sorted(VIEW_BASELINE)
        if path not in sources or not view_rule_findings(path, sources[path])
    ]


def check_child_baseline(sources):
    """Baseline entries whose file is gone or no longer calls a child reducer: the list only shrinks."""
    return [
        f"{path}: no longer needs its child call allowance"
        for path in sorted(CHILD_BASELINE)
        if path not in sources or not any(CHILD_CALL.search(code_of(line)) for line in sources[path].splitlines())
    ]


def check_size(path, old, new):
    if new is None:
        return []
    if is_source(path) and VIEW_DECL.search(new):
        kind, limit = "view", MAX_VIEW_LINES
    elif is_test(path):
        kind, limit = "test", MAX_TEST_LINES
    else:
        return []
    old_count = len(old.splitlines()) if old is not None else 0
    new_count = len(new.splitlines())
    if new_count > limit and (old_count <= limit or new_count > old_count):
        return [f"{path}: {kind} file at {new_count} lines (limit {limit}, was {old_count}); split it"]
    return []


def check_new_file(path, new):
    findings = []
    if is_source(path) and new is not None and VIEW_DECL.search(new) and "#Preview" not in new:
        findings.append(f"{path}: new view file without a #Preview")
    if is_source(path) and FEATURE_SOURCES.match(path) and path not in VIEW_BASELINE and new is not None and VIEW_DECL.search(new) and "/Views/" not in path:
        findings.append(f"{path}: new view file outside a Views folder")
    if SIGNING_FILE.search(path) and not TEST_FIXTURE.search("/" + path):
        findings.append(f"{path}: signing or key file must never be committed")
    return findings


def check_commit_message(message, denylist):
    message = message.split("# ------------------------ >8 ------------------------")[0]
    lines = [line for line in message.splitlines() if not line.startswith("#")]
    while lines and not lines[-1].strip():
        lines.pop()
    findings = []
    if not lines or not SUBJECT.match(lines[0]):
        findings.append("commit subject must read 'NXTIOS-1234: what changed'")
    if not any(line.strip() for line in lines[1:]):
        findings.append("commit message needs a body saying why")
    text = "\n".join(lines)
    if GENERATOR_LINES.search(text):
        findings.append("commit message carries a co author or generator line")
    lowered = text.lower()
    if any(term in lowered for term in split_denylist(denylist)[0]):
        findings.append("commit message carries a denylisted term")
    return findings


def check_branch(name):
    return [] if not name or BRANCH.match(name) else [f"branch '{name}' must read feature/NXTIOS-1234-short-slug"]


def read_denylist():
    path = pathlib.Path(git("rev-parse", "--git-path", "info/house-rules-denylist").strip())
    path = path if path.is_absolute() else ROOT / path
    if not path.exists():
        return []
    return [term.strip() for term in path.read_text().splitlines() if term.strip() and not term.startswith("#")]


def blob(spec):
    result = subprocess.run(["git", "show", spec], cwd=ROOT, capture_output=True)
    return result.stdout.decode("utf-8", "replace") if result.returncode == 0 else None


def materialize(paths, ref, into):
    """Writes the paths as staged (`ref` None) or as in a commit under `into`."""
    if not paths:
        return
    if ref is None:
        subprocess.run(["git", "checkout-index", f"--prefix={into}/", "--", *paths], cwd=ROOT, check=True, capture_output=True)
        return
    archive = subprocess.run(["git", "archive", ref, "--", *paths], cwd=ROOT, check=True, capture_output=True)
    subprocess.run(["tar", "-x", "-C", str(into)], input=archive.stdout, check=True)


def tracked(prefixes, ref):
    """Paths under the prefixes in the index (`ref` None) or in a commit."""
    listing = git("ls-files", "--", *prefixes) if ref is None else git("ls-tree", "-r", "--name-only", ref, "--", *prefixes)
    return [line for line in listing.splitlines() if line]


def check_localization(changed, ref):
    if not any(LOCALIZATION_SOURCES.match(path) for path in changed):
        return []
    spec_of = (lambda path: f":{path}") if ref is None else (lambda path: f"{ref}:{path}")
    with tempfile.TemporaryDirectory() as temp:
        into = pathlib.Path(temp)
        materialize(tracked(["Packages/Localization", "Scripts/gen-l10n.py"], ref), ref, into)
        run = subprocess.run([sys.executable, str(into / "Scripts/gen-l10n.py")], capture_output=True, text=True)
        if run.returncode != 0:
            return [f"gen-l10n.py failed: {(run.stdout + run.stderr).strip()}"]
        stale = [path for path in GENERATED_L10N if (into / path).read_text() != (blob(spec_of(path)) or "")]
    return [f"{path}: out of date, run python3 Scripts/gen-l10n.py and stage it" for path in stale]


def check_package_map(manifests, document):
    packages = {path.split("/")[1] for path in manifests if re.fullmatch(r"Packages/[^/]+/Package\.swift", path)}
    rows = set(PACKAGE_ROW.findall(document))
    return [f"{ARCHITECTURE}: {name} has no row" for name in sorted(packages - rows)] + [
        f"{ARCHITECTURE}: {name} has a row but no package" for name in sorted(rows - packages)
    ]


def check_executable(listing):
    """Shell scripts and hooks without the executable bit in a `git ls-files -s` or `git ls-tree -r` listing:
    git skips such a hook without a word, and CI cannot start such a script."""
    entries = (line.split("\t", 1) for line in listing.splitlines())
    return [
        f"{path}: not executable, run git update-index --chmod=+x"
        for mode, path in entries
        if mode.startswith("100644") and (path.startswith(".githooks/") or (path.startswith("Scripts/") and path.endswith(".sh")))
    ]


def check_determinism(changed):
    if not any(is_test(path) for path in changed):
        return []
    with tempfile.TemporaryDirectory() as temp:
        into = pathlib.Path(temp)
        tests = [path for path in tracked(["Packages", "NextExplorerUITests"], None) if is_test(path) or "/Fixtures/" in path]
        materialize([*tests, "Scripts/check-test-determinism.py"], None, into)
        run = subprocess.run([sys.executable, str(into / "Scripts/check-test-determinism.py")], capture_output=True, text=True)
    return [] if run.returncode == 0 else [(run.stdout + run.stderr).strip()]


def check_comments(changed, ref):
    """The comment ratchet over the tree as staged (`ref` None) or as in a commit."""
    if not any(path.endswith(".swift") or path.startswith("Scripts/comment") for path in changed):
        return []
    with tempfile.TemporaryDirectory() as temp:
        into = pathlib.Path(temp)
        files = tracked(["."], ref)
        if "Scripts/comment-baseline.json" not in files:
            return []
        swift = [path for path in files if path.endswith(".swift")]
        materialize([*swift, "Scripts/check-comments.py", "Scripts/comment-baseline.json"], ref, into)
        own_repo = {key: value for key, value in os.environ.items() if not key.startswith("GIT_")}
        subprocess.run(["git", "init", "-q"], cwd=into, env=own_repo, check=True)
        subprocess.run(["git", "add", "-A"], cwd=into, env=own_repo, check=True)
        run = subprocess.run(
            [sys.executable, str(into / "Scripts/check-comments.py")],
            env=own_repo,
            capture_output=True,
            text=True,
        )
    return [] if run.returncode == 0 else [(run.stdout + run.stderr).strip()]


def check_lint(changed):
    swift = [path for path in changed if path.endswith(".swift") and path not in GENERATED_L10N]
    if not swift:
        return []
    findings = []
    git_dir = subprocess.run(["git", "rev-parse", "--absolute-git-dir"], cwd=ROOT, capture_output=True, text=True).stdout.strip()
    with tempfile.TemporaryDirectory(dir=git_dir) as temp:
        into = pathlib.Path(temp)
        materialize(tracked([".swiftformat", ".swiftlint.yml", ".swiftlint-baseline.json", *swift], None), None, into)
        for command in (["swiftformat", "--lint", *swift], ["swiftlint", "lint", "--quiet", "--strict", "--force-exclude", "--baseline", ".swiftlint-baseline.json", *swift]):
            if shutil.which(command[0]) is None:
                findings.append(f"{command[0]} is not installed")
                continue
            run = subprocess.run(command, cwd=into, capture_output=True, text=True)
            if run.returncode != 0:
                findings.append((run.stdout + run.stderr).strip().replace(str(into) + "/", ""))
    return findings


def changed_files(diff_args):
    """Path to (status, the path it had before). A moved file is a modification of its old self, so a
    folder reshuffle is not a pile of new files."""
    changed = {}
    for line in git("diff", "--name-status", "--find-renames", "-l0", *diff_args).splitlines():
        parts = line.split("\t")
        if len(parts) == 3 and parts[0].startswith("R"):
            changed[parts[2]] = ("M", parts[1])
        elif len(parts) == 2:
            changed[parts[1]] = (parts[0], parts[1])
    return changed


def check_change(diff_args, old_spec, new_spec, denylist):
    findings = []
    statuses = changed_files(diff_args)
    added = parse_diff(git("diff", "-U0", "--no-color", "--find-renames", "-l0", *diff_args))
    for path, (status, was) in sorted(statuses.items()):
        if status == "D":
            continue
        new = blob(new_spec(path))
        old = None if status == "A" else blob(old_spec(was))
        findings += check_lines(path, added.get(path, []), new, denylist)
        findings += check_size(path, old, new)
        if status == "A":
            findings += check_new_file(path, new)
    return findings, [path for path, (status, _) in statuses.items() if status != "D"]


def is_feature_view(path, content):
    return bool(FEATURE_SOURCES.match(path) and VIEW_DECL.search(content))


def check_written(added, contents):
    return written_rules.findings_for(added, contents, is_source, is_feature_view, first_preview_line, is_token_definition)


def needed_for_written(path, changed):
    homes = written_rules.SHARED_HOMES + written_rules.APP_HOMES + (TOKEN_DEFINITIONS,)
    return path in changed or path.startswith(homes) or (path.startswith("Packages/") and is_test(path))


def check_written_change(diff_args, changed, ref):
    """The rules of written_rules.py over the added lines, read from the index (`ref` None) or a commit."""
    added = parse_diff(git("diff", "-U0", "--no-color", "--find-renames", "-l0", *diff_args))
    wanted = [path for path in tracked(["Packages", "NextExplorer"], ref) if needed_for_written(path, changed)]
    with tempfile.TemporaryDirectory() as temp:
        into = pathlib.Path(temp)
        materialize([path for path in wanted if path.endswith((".swift", ".tsv"))], ref, into)
        contents = {path: (into / path).read_text(errors="replace") for path in wanted if (into / path).is_file()}
    return check_written(added, contents)


def check_staged_ios_tests(changed):
    swift = [path for path in changed if path.endswith(".swift")]
    if not swift:
        return []
    listing = [line.split(None, 3) for line in git("ls-files", "-s", "--", *swift).splitlines()]
    return written_rules.check_ios_tests([(path, sha) for _, sha, _, path in listing], lambda path: blob(f":{path}"))


def check_worktree(paths, denylist):
    """The working tree copies of `paths` against HEAD: what the editor hook runs after each save."""
    findings, added = [], {}
    for given in paths:
        file = pathlib.Path(given).resolve()
        if not file.is_file() or ROOT not in file.parents:
            continue
        path = str(file.relative_to(ROOT))
        new = file.read_text(errors="replace")
        old = blob(f"HEAD:{path}")
        if old is None:
            lines = list(enumerate(new.splitlines(), start=1))
        else:
            lines = parse_diff(git("diff", "-U0", "--no-color", "HEAD", "--", path)).get(path, [])
        findings += check_lines(path, lines, new, denylist)
        findings += check_size(path, old, new)
        if old is None:
            findings += check_new_file(path, new)
        added[path] = lines
    listing = git("ls-files", "-co", "--exclude-standard", "--", "Packages").splitlines()
    wanted = {path for path in listing if path.endswith(".swift") and needed_for_written(path, added)} | set(added)
    contents = {path: (ROOT / path).read_text(errors="replace") for path in wanted if (ROOT / path).is_file()}
    shipped = {path: contents.get(path) or (ROOT / path).read_text(errors="replace") for path in added}
    return findings + check_written(added, contents) + tree_rules.findings(shipped, is_whole_tree=False)


def main():
    parser = argparse.ArgumentParser()
    group = parser.add_mutually_exclusive_group(required=True)
    group.add_argument("--staged", action="store_true")
    group.add_argument("--base")
    group.add_argument("--commit-msg", dest="commit_msg")
    group.add_argument("--files", nargs="+")
    args = parser.parse_args()
    denylist = read_denylist()

    if args.files:
        findings = check_worktree(args.files, denylist)
    elif args.commit_msg:
        findings = check_commit_message(pathlib.Path(args.commit_msg).read_text(), denylist)
    elif args.staged:
        findings, changed = check_change(["--cached"], lambda p: f"HEAD:{p}", lambda p: f":{p}", denylist)
        findings += check_branch(git("branch", "--show-current").strip())
        findings += check_written_change(["--cached"], changed, None)
        findings += check_staged_ios_tests(changed)
        findings += tree_rules.findings({path: blob(f":{path}") or "" for path in changed}, is_whole_tree=False)
        findings += check_executable(git("ls-files", "-s"))
        findings += check_localization(changed, None)
        findings += check_determinism(changed)
        findings += check_comments(changed, None)
        findings += check_lint(changed)
    else:
        base = git("merge-base", args.base, "HEAD").strip()
        authors = git("log", "--no-merges", "--format=%ae", f"{base}..HEAD").split()
        if authors and all(BOT_AUTHOR in author for author in authors):
            # The scheduled format job's own pull request: machine edits, checked by lint in its build.
            print("House rules: skipped for a bot pull request")
            return 0
        findings, changed = check_change([f"{base}...HEAD"], lambda p: f"{base}:{p}", lambda p: f"HEAD:{p}", denylist)
        findings += check_localization(changed, "HEAD")
        findings += check_written_change([f"{base}...HEAD"], changed, "HEAD")
        swift = git("ls-files", "*.swift").splitlines()
        sources = {path: blob(f"HEAD:{path}") or "" for path in swift}
        findings += check_all_flags(sources)
        findings += check_view_baseline(sources)
        findings += tree_rules.findings(sources)
        findings += check_executable(git("ls-tree", "-r", "HEAD"))
        findings += check_child_baseline(sources)
        findings += check_comments(changed, "HEAD")
        for sha in git("rev-list", "--no-merges", f"{base}..HEAD").split():
            for finding in check_commit_message(git("log", "-1", "--format=%B", sha), denylist):
                findings.append(f"{sha[:8]}: {finding}")

    if args.staged or args.base:
        findings += check_package_map(tracked(["Packages"], None), blob(f":{ARCHITECTURE}") or "")

    for finding in findings:
        print(finding)
    if findings:
        print(f"House rules: {len(findings)} finding(s)")
        return 1
    print("House rules: clean")
    return 0


if __name__ == "__main__":
    sys.exit(main())
