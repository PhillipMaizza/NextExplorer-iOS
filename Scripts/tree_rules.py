#!/usr/bin/env python3
"""Rules over the whole tree, each one the cheapest check that would have caught a bug this app had.

Every rule is a line pattern with the files it reads, the message a hit prints, and how often a file may
break it, with the reason. One hit more in such a file fails, and so does an allowance that is higher than
needed, so neither can rot. Previews, mocks and generated code are not read. check-house-rules.py --base runs
them on a commit and --files on the working tree; python3 Scripts/tree_rules.py runs them here.
"""
import pathlib
import re
import subprocess
import sys
from dataclasses import dataclass, field

ROOT = pathlib.Path(__file__).resolve().parent.parent

SOURCES = re.compile(r"^(Packages/\w+/Sources/|NextExplorer/|NextExplorerShare/)")
NOT_SHIPPED = re.compile(r"^Packages/(TestUtils|SampleData)/|TestSupport/|/L10n\.swift$|(Previews|PreviewData|\+Preview)\.swift$|/(UITestSupport|Mock)[\w+]*\.swift$")
EFFECTS = re.compile(r"\b(ReducerOf|Effect)<")


@dataclass(frozen=True)
class Rule:
    name: str
    pattern: str
    message: str
    hit: str
    fine: str
    allowed: dict = field(default_factory=dict)
    path: str = ""
    skips: str = r"(?!)"
    reducers_only: bool = False

    def reads(self, path, content):
        return (
            re.search(self.path, path) is not None
            and re.search(self.skips, path) is None
            and (not self.reducers_only or EFFECTS.search(content) is not None)
        )

    def hits(self, content):
        if re.search(self.pattern, content, re.MULTILINE) is None:
            return
        for number, line in enumerate(shipped_lines(content), start=1):
            if re.search(self.pattern, code_of(line)):
                yield number, line.strip()


RULES = (
    Rule(
        "duplicate ids",
        r"\b(uniqueElements|uniqueKeysWithValues):",
        "traps when two elements share an id, which a server or a file on disk can send; use firstWins or uniquing",
        hit="state.items = IdentifiedArray(uniqueElements: page.items)",
        fine="state.items = IdentifiedArrayOf.firstWins(page.items)",
        skips=r"/Views/",
        allowed={
            "FilePermissions.swift": (1, "the scopes are an enum's cases"),
            "LocalizationOverride.swift": (2, "the app's own list of languages"),
            "ShareUploadFeature+State.swift": (1, "keyed by position"),
        },
    ),
    Rule(
        "unreadable is not empty",
        r"\btry\?(?!.*\b(container|decoder)\b).*\?\?\s*(\[\]|\[:\])",
        "a failed read counts as an empty one, so what follows deletes or overwrites what it could not see; let it throw",
        hit="let pins = (try? store.pins()) ?? []",
        fine="let pins = try store.pins()",
        allowed={
            "PendingLogouts.swift": (1, "an unreadable keychain returned before; only a damaged value starts over"),
            "ClientIdentityStore.swift": (2, "origins seen by this process are added; a damaged index starts over"),
            "AccountDefaultsStore.swift": (1, "a damaged preference starts over"),
            "SavedEarlierDisk.swift": (1, "an unreadable file returned nil before; only a damaged one starts over"),
            "LegacyCacheCleanup.swift": (1, "deletes only what it lists"),
            "FilesService+PreviewCacheEviction.swift": (1, "deletes only what it lists"),
            "ProtectedCacheDirectory.swift": (1, "deletes only what it lists"),
            "FileSystemHelpers.swift": (1, "callers delete only what it lists"),
            "OfflineCache.swift": (1, "readers only; every write goes through storedRoots, which throws"),
            "LocalStorageFeature.swift": (2, "a size on a settings page"),
            "ZoneOwners.swift": (1, "names beside the rows, which show without them"),
            "SpotlightFeature.swift": (1, "the wider search still answers"),
            "DestinationPickerFeature+Navigation.swift": (2, "shortcuts beside the folder list, which reports its own failure"),
        },
    ),
    Rule(
        "clock in a reducer",
        r"(?<![\w.])(Date|UUID)\(\)|\bDate\.now\b|:\s*\.now\b",
        "a reducer reads the time and new ids from @Dependency(\\.date) and (\\.uuid), or its tests differ per run",
        hit="state.loadedAt = Date()",
        fine="state.loadedAt = date.now",
        reducers_only=True,
        allowed={"BrowseOperationRevealFeature.swift": (1, "tells two open folders' timers apart, never shown or compared")},
    ),
    Rule(
        "test value from the preview",
        r"testValue\b.*\bpreview",
        "a test that forgot to stub gets sample data and passes; give testValue an empty or unimplemented client",
        hit="static let testValue = previewValue",
        fine="static let testValue = FilesClient()",
    ),
    Rule(
        "network session",
        r"\bURLSession\(|\bURLSessionConfiguration\b|\bURLSession\.shared\b|\bHTTPCookieStorage\.shared\b",
        "sessions and cookies have one home each: a new session skips the client certificate, the cookie rules and the wipe",
        hit="let session = URLSession(configuration: .default)",
        fine="let (data, response) = try await networkClient.send(request)",
        allowed={
            "ReplaceableSession.swift": (4, "the home"),
            "LiveNetwork.swift": (2, "the home"),
            "CookieStorageDependency.swift": (2, "the cookie home"),
            "SessionCookieStore.swift": (1, "the cookie home"),
            "LaunchMigrations.swift": (1, "empties the jar older versions used"),
            "BackgroundUploader.swift": (2, "the background session, which needs its own identifier"),
            "ProgressiveImageLoader.swift": (2, "a delegate per picture, fed by the shared trust handler"),
            "ClientCertificateAssetLoader.swift": (2, "video ranges through the client certificate"),
        },
    ),
    Rule(
        "redirect loses the session",
        r"willPerformHTTPRedirection",
        "redirects are decided in one place, so the cookie and a password never follow to another host",
        hit="willPerformHTTPRedirection response: HTTPURLResponse,",
        fine="didReceive challenge: URLAuthenticationChallenge,",
        allowed={
            "URLSessionAuthDelegate.swift": (1, "the home"),
            "BackgroundUploader.swift": (1, "refuses every redirect of an upload"),
            "ProgressiveImageLoader.swift": (1, "asks the home"),
            "ClientCertificateAssetLoader.swift": (1, "asks the home"),
        },
    ),
    Rule(
        "query by hand",
        r"(?<!percentEncoded)\b(?<!\.percentEncoded)queryItems\s*=",
        "leaves + as it is, which the server reads as a space; build it with FilesService.url(_:items:)",
        hit="components.queryItems = [URLQueryItem(name: path, value: item.path)]",
        fine="let url = try FilesService.url(base, items: [(path, item.path)])",
        allowed={
            "LiveAuth.swift": (1, "base64url values, which hold no +"),
            "SupportSettingsSection.swift": (1, "a mail address, not a request"),
            "ThumbnailContentLoader.swift": (1, "a date and a size, which hold no +"),
        },
    ),
    Rule(
        "server name in a path",
        r"(appending(PathComponent)?\((path: |component: )?|append\((path: |component: ))[a-z]\w*(\.\w+)*\.(name|fileName|filename|title)\b",
        "a name from a server or a manifest can hold ../; wrap it in SafeFileName.component",
        hit="let file = folder.appendingPathComponent(item.name)",
        fine="let file = folder.appendingPathComponent(SafeFileName.component(item.name))",
    ),
    Rule(
        "pasteboard",
        r"\b(UI|NS)Pasteboard\.general\b",
        "copy through PlatformPasteboard, which keeps secrets off other devices and out of clipboard history",
        hit="UIPasteboard.general.string = token",
        fine="PlatformPasteboard.copy(token)",
        allowed={"PlatformPasteboard.swift": (3, "the home"), "MacLocalFileClient.swift": (2, "copies files for Finder")},
    ),
    Rule(
        "keychain sync",
        r"\bkSecAttrAccessible(WhenUnlocked|AfterFirstUnlock|WhenPasscodeSet)\b",
        "lets iCloud copy a live session to other devices; use the ThisDeviceOnly form",
        hit="query[kSecAttrAccessible] = kSecAttrAccessibleWhenUnlocked",
        fine="query[kSecAttrAccessible] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly",
    ),
    Rule(
        "sensory feedback",
        r"\.sensoryFeedback\(",
        "crashes on iPad when its view goes away in the same update; use the haptic modifier",
        hit=".sensoryFeedback(.success, trigger: isSaved)",
        fine=".haptic(.success, trigger: isSaved)",
    ),
    Rule(
        "notification delegate",
        r"func userNotificationCenter\(.*\basync\b",
        "the async form answers off the main thread, where UIKit stops the app; use the completion handler form",
        hit="func userNotificationCenter(_ c: UNUserNotificationCenter, didReceive r: UNNotificationResponse) async {",
        fine="func userNotificationCenter(_ c: UNUserNotificationCenter, didReceive r: R, withCompletionHandler done: D) {",
    ),
    Rule(
        "picture at full size",
        r"\b(UI|NS)Image\((data|contentsOf|contentsOfFile):|\bCGImageSourceCreateImageAtIndex\b",
        "decodes every pixel, which a large or hostile file turns into gigabytes; use ImageDownsampling",
        hit="let image = UIImage(data: data)",
        fine="let image = ImageDownsampling.image(from: data, maxPixelDimension: side)",
        allowed={
            "MacOpenWithModel.swift": (1, "printing needs every pixel"),
            "MacQuickLookPreview.swift": (1, "a fallback for files Quick Look refused"),
        },
    ),
    Rule(
        "fixed text size",
        r"\.system\(size:",
        "does not follow the reader's text size; use a DS text style",
        hit=".font(.system(size: 13))",
        fine=".font(.ds.body)",
        allowed={
            "MacContextMenuItems.swift": (1, "a symbol, sized with the row"),
            "ArchivePeekCard.swift": (1, "a symbol"),
            "VLCPlaybackControls.swift": (2, "symbols"),
            "TextThumbnailView.swift": (1, "text drawn as a picture"),
        },
    ),
    Rule(
        "system red",
        r"\bColor\.red\b|\(\.red\)|\bsystemRed\b",
        "does not match the negative red of the design system beside it",
        hit=".foregroundStyle(.red)",
        fine=".foregroundStyle(Color.negativeText)",
        allowed={
            "OfflinePadTable.swift": (1, "a system swipe button"),
            "UserDetailTabs.swift": (1, "a system swipe button"),
            "RemovableMenuButton.swift": (1, "a system context menu"),
        },
    ),
    Rule(
        "animation by hand",
        r"nimation\(\.(ease|linear|spring|snappy|bouncy|smooth)",
        "ignores Reduce Motion and the UI tests' speed; use a DS motion token",
        hit="withAnimation(.easeOut(duration: 0.2)) {",
        fine="withAnimation(.ds.standard) {",
        allowed={"LoginFlood.swift": (1, "checks Reduce Motion itself")},
    ),
    Rule(
        "page dots",
        r"tabViewStyle\(\.page(\)|\(\)|\(indexDisplayMode: \.(always|automatic))",
        "the system's dots sit on the home indicator, under the bar; hide them and draw our own",
        hit=".tabViewStyle(.page)",
        fine=".tabViewStyle(.page(indexDisplayMode: .never))",
    ),
    Rule(
        "global screen",
        r"\bUIScreen\.main\b|\bUITraitCollection\.current\b",
        "answers for no window in particular, so a phone can get the iPad layout; read the window or the environment",
        hit="let scale = UIScreen.main.scale",
        fine="@Environment(\\.displayScale) private var displayScale",
    ),
)


def code_of(line):
    """The line without its trailing comment; `//` inside a string is kept."""
    is_in_string = False
    for index, char in enumerate(line):
        if char == '"' and line[index - 1:index] != "\\":
            is_in_string = not is_in_string
        elif not is_in_string and line.startswith("//", index):
            return line[:index]
    return line


def shipped_lines(content):
    """Every line before the file's first preview."""
    for line in content.splitlines():
        if line.lstrip().startswith("#Preview"):
            return
        yield line


def is_shipped(path):
    return path.endswith(".swift") and SOURCES.match(path) is not None and NOT_SHIPPED.search(path) is None


def findings(sources, is_whole_tree=True, rules=RULES):
    """One line per hit in `sources` ({path: content}). Over the whole tree also one per allowance nothing
    needs, and one when there was nothing to read: a rule that reads no file always passes."""
    shipped = {path: content for path, content in sources.items() if is_shipped(path)}
    found = ["tree rules: no source file was read"] if is_whole_tree and not shipped else []
    for rule in rules:
        hits = {}
        for path, content in sorted(shipped.items()):
            if rule.reads(path, content):
                name = path.rsplit("/", 1)[-1]
                hits.setdefault(name, []).extend(f"{path}:{number}: {rule.name}: {rule.message}: {line}" for number, line in rule.hits(content))
        for name, lines in hits.items():
            count, _ = rule.allowed.get(name, (0, ""))
            if len(lines) > count:
                found += lines
                if count:
                    found.append(f"{name}: '{rule.name}' allows {count} here, there are {len(lines)}")
        for name, (count, _) in sorted(rule.allowed.items()):
            left = len(hits.get(name, []))
            if left < count and (is_whole_tree or name in hits):
                found.append(f"{name}: '{rule.name}' allows {count} here, only {left} left; lower it")
    return found


def main():
    listing = subprocess.run(["git", "ls-files", "-co", "--exclude-standard", "*.swift"], cwd=ROOT, capture_output=True, text=True, check=True)
    paths = [path for path in listing.stdout.splitlines() if (ROOT / path).is_file()]
    found = findings({path: (ROOT / path).read_text(errors="replace") for path in paths})
    print("\n".join(found) if found else "Tree rules: clean")
    return 1 if found else 0


if __name__ == "__main__":
    sys.exit(main())
