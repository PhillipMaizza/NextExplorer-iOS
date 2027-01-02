# Contributing to NextExplorer for iPhone, iPad and Mac

Thanks for taking a look. This guide covers how the project is built and the conventions every change follows. They are not stylistic preferences; they keep the app fast, private and account-safe, and a PR that follows them is far quicker to review.

## Getting set up

1. Install the newest Xcode release, 27 or later (CI takes the latest stable one; the code needs the iOS and macOS 26 SDKs or later).
2. Fork and clone the repo, then open `NextExplorer.xcodeproj`.
3. Swift Package Manager resolves dependencies on first build. No extra tooling.
4. Run `Scripts/install-hooks.sh` once. Every commit then runs `Scripts/check-house-rules.py` on what is staged (comments, localization, view size, previews, secrets, lint, test determinism, commit message and branch name); CI runs the same checks on the whole branch.
5. Build and run the **NextExplorer** scheme on an iOS 18+ simulator or device, or on **My Mac** (macOS 15+). To exercise the app end to end you need a compatible self-hosted server and an account on it.

## Source of truth

The backend contract is authoritative. Never invent an API shape, a limit or a validation rule: mirror what the server actually returns and enforces. Validators on device exist to match the backend, not to guess at one.

## Proposing a change

1. Open an issue first for anything non-trivial, so the direction is agreed before code is written. Bug reports and feature requests use the issue forms, which ask for what a fix needs: steps to reproduce, expected and observed behavior, app, system and server versions, and how the app reaches the server.
2. Branch from `main`. Branches are named `feature/NXTIOS-1234-short-slug` (for example `feature/NXTIOS-0212-grid-spacing`), and commits read `NXTIOS-1234: what changed` with a body saying why. No bare descriptive branch names.
3. Keep the change on the one working branch and open a pull request against `main` when it is ready. Describe what changed and why, and reference the issue.

## Architecture

- Native iOS 18+ and macOS 15+ from one target, SwiftUI, and [The Composable Architecture](https://github.com/pointfreeco/swift-composable-architecture) (`@Reducer`, `@ObservableState`, `TestStore`).
- Follow the existing architecture and preserve dependency direction, both described in [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md). A new package needs a row there. Reuse existing infrastructure and TCA dependencies rather than adding parallel ones. No unrelated refactors in a feature PR.

### State modelling

- Model each screen or data load as a single lifecycle phase: `DataPhase` (`idle` / `loading` / `loaded` / `failed`). Derive `hasLoaded`, `errorMessage` and `shouldLoadOnAppear` from the phase. Do not spread one lifecycle across `isLoading` + `hasLoaded` + `errorMessage` booleans. A single in-flight flag for a mutation (like `isSaving`) is fine; two or more booleans encoding one lifecycle is not. A settings form that loads, saves and can be unavailable uses `SettingsFormPhase` (`isSaving` and `isUnavailable` are read from it), and `loadFailed` / `beginReload` never replace a save or an unavailable page.
- Model errors by meaning (validation, auth, expired session, rate limit, network, server, decoding). Never surface a raw technical error to the user.

### Concurrency

- Keep heavy work off the main actor. Image decode and downsample, large file and JSON reads, Markdown / tree-sitter / regex parsing, and PDF or archive work run via `Task.detached`, never inside a `body`, a `@MainActor .task`, or a `Reduce` closure.
- Stream large transfers. Use `URLSession.download`; never accumulate a response byte by byte with `URLSession.bytes`.
- Cancellation is not failure. In a view `.task`, guard `!Task.isCancelled` before committing any error, fallback or failed state. A cancelled load (tab switch, scroll away) must not flash an error.
- Split cancel IDs so unrelated effects do not cancel each other.

### Offline cache

- Stale-while-revalidate and fallback-only: paint the saved copy, then always refetch and overwrite. Fall back to cache only on an offline error, never on a real server error.
- **Security, non-negotiable:** every cache store is cleared on logout, session expiry and fresh sign-in. A saved list must never leak into the next account. Any new cache store must be wired into all clear sites.

## UI and design system

- Use DesignSystem components and tokens. Prefer a token over a local constant.
- **No magic numbers.** File or view specific constants belong in a `private enum Constants`. Share small constants across split files with a `private typealias Metrics = ...` alias or a per-file `private enum Constants` subset; do not duplicate a full metrics enum.
- Break up large views. A view file past roughly 400 lines is a monolith: extract rows, menus, sheets and section groups into their own standalone `struct`s, which take values and closures while the screen keeps the store (not cross-file extensions, since Swift `private` is file-scoped).
- Each extracted view carries its own `#Preview`s covering every state: loading, loaded, empty, error, no-results.

## Localization

- Every user-facing string goes through `L10n.<key>`. No hard-coded display text.
- The app ships 30 languages. A new key is added to the string catalog for every language, with placeholder validation intact.
- Do not hand-edit the generated catalog. Edit the source and regenerate with the scripts below.

## Deterministic tests

[TESTS.md](TESTS.md) says which tests are worth writing and which are not. Read it before you add, change or remove one.

- Before you write a test, answer the four questions under "Before writing a test" in it. If no realistic bug would make the test fail, do not write it.
- Before you remove or merge a test, name the test that still catches the same bug, or the rule in `TESTS.md` that the test breaks. Never remove or weaken a test because it fails.
- After you write or rewrite a test, put the bug in by hand once, see the test fail, and take the bug out again.

A test gives the same result on every run, on every machine, under any load. CI enforces it with `Scripts/check-test-determinism.py`: any use of a banned pattern fails the build (there is no baseline or allow list).

| Instead of | Use |
|---|---|
| `Date()`, `Date.now`, a literal `Date(timeIntervalSince1970: N)` | `MockDate.date` from `TestUtils` (one fixed instant), plus offsets such as `MockDate.date.addingTimeInterval(600)`. A decode or format test whose expected instant must match fixture text may name an epoch, with a comment |
| `UUID()` | `UUID(0)`, `UUID(1)`, the `.incrementing` dependency, or `TestID.uuid()` / `TestID.name()` for unique names |
| `Task.sleep`, `Thread.sleep`, `clock.sleep`, a mock that sleeps | `AsyncGate` / `suspendUntilCancelled()` from `TestUtils`, opened by the test. Never sleep in a test. Production delays use the injected `continuousClock`, never a real clock: drive a `TestClock` with `await clock.advance(by:)` (or use `ImmediateClock`) |
| polling with a time budget, `XCTWaiter` | `await store.receive(...)`, `await store.finish()`, or await the task |
| `exhaustivity = .off`, `skipReceivedActions()` | assert every state change and receive every action |
| `Int.random`, `shuffled()` | a seeded generator |
| `URLSession.shared` | an injected client |
| `UserDefaults(suiteName:)`, `UserDefaults.standard` | `InMemoryDefaults()` from `TestUtils`. A test never saves real preferences |

Also:

- Tests take milliseconds: nothing waits on real time, and a whole package runs in a few seconds.
- Unique temp folder names and store scopes come from `TestID.name()` / `TestID.uuid()` in `TestUtils`, never `UUID()`.
- Split large tests: keep a test file under about 600 lines, one suite per behavior area, shared fixtures in a support file. CI fails bigger files.
- Constants, not literals: Test data is a constant, never a retyped literal: a value used in 2+ files lives once in `TestUtils` (`TestFolder`, `TestFile`, `TestPath`, `TestKind`, `TestAccount`, `TestUser`, `TestHost`, `TestSession`, `TestStorageKey` ...), a value repeated inside one file is in that file's `private enum Constants`, and where production already has a typed constant or enum (`HTTPMethod`, `HTTPHeaderField`, `MIMEType`, `FileItem.directoryKind`) the test uses that. Only a wire value or decode input that IS the point of the test stays a literal.
- Share test data: names and credentials used by several tests live once in `TestUtils` (`TestFolder`, `TestFile`, `TestAccount`, `TestHost`). Names a preview also shows come from `CoreModels`, not a second copy: file and folder names from `SampleName`, hosts from `SampleServer`, the authenticator secret and recovery code from `SampleSecret` (the `SampleData` package; `TestUtils` builds `TestHost` from it, and cannot import `CoreModels` because `CoreModels` tests import `TestUtils`). No inline JSON in a test (`Data("{...}".utf8)`, raw strings, interpolated payloads): JSON bodies are `.json` files under `Tests/<Target>/Fixtures/`, named by one `FixtureFile` enum per target with an audit test (see `CoreModelsFixture`).
- Expected values are literals, never computed from the code under test.
- Work that must overlap is held and released with explicit gates, never a timing window.
- Each test owns its state: a unique temporary directory or its own `InMemoryDefaults` per test.
- A test that fails only on CI has a race. Fix the race. Do not add a retry or a longer timeout.
- Turn off password AutoFill on the simulator you run UI tests on, as CI does: `xcrun simctl spawn <udid> defaults write com.apple.WebUI AutoFillPasswords -bool NO`. Otherwise iOS offers to save the password after each sign in, in a sheet that takes the next tap (`LoginScreen.signIn` declines it when it does show).
- UI tests in CI rerun a failed test once, on its own (`Scripts/ci-ui-tests.py`). A test that passes only on that rerun is flagged as flaky: fix it like any other failure. CI runs the UI tests nightly on `main` and from "Run workflow" on any branch, not on pull requests: a pull request carries a local run of both suites instead, with `Scripts/run-ui-tests.sh`. For the iPad, run `SIM_NAME="iPad Pro 13-inch (M5)" Scripts/run-ui-tests.sh ios`.
- When you edit a test file, remove its existing uses of the patterns above in the same change.
- UI tests (`NextExplorerUITests`) drive a real app, so they wait on a condition with a timeout (`waitToAppear`, `waitToVanish`, `isFocused(within:)`, `waitUntil(_:on:)` in `UITestCase.swift`). They never sleep for a fixed time: the guard fails `Thread.sleep`, `usleep`, `Task.sleep`, a clock sleep and `asyncAfter` there too.

## Scripts

The helpers under `Scripts/` you are most likely to need. The `Localization` package is generated, so localization changes flow through these, not by editing `Localizable.xcstrings` or `L10n.swift` directly.

- **`gen-l10n.py`** regenerates the `Localization` package from its human-edited source. `Packages/Localization/strings.tsv` (one `key<TAB>English` per line) is the source of truth; the script rewrites `Localizable.xcstrings` and the two-level `L10n.swift` accessors, folds in each `translations/<lang>.tsv`, falls back to English for missing keys, and re-checks placeholder integrity. Run it after any string change: `python3 Scripts/gen-l10n.py`.
- **`machine-translate.py`** fills `translations/<lang>.tsv` for the languages in its `DEFAULT_TARGETS` list, or the ones you name, via deep-translator's keyless MyMemory backend. Format specifiers (`%@`, `%lld`, `%1$@`, ...) are masked before translation and restored after, so none are dropped; per-string failures fall back to English. Its output is always re-validated by `gen-l10n.py`.
- **`sync-package-pins.py`** keeps every local package's `Package.resolved` (and the CI only `PackageTests.xcworkspace`) on the app's dependency versions, so a package's tests run against what ships. Run it after changing dependencies in Xcode; CI runs it with `--check` and fails on drift.
- **`written_rules.py`** holds the rules on values and tests that `check-house-rules.py` applies to added lines: a value that already exists in `TestUtils`, `SampleData`, `SampleName` or `L10n.Common`, bare numbers, work inside views, loops around `#expect` and tests that differ only in their values. Files it does not fit are named with a reason in `written-rules-exempt.json`, which only shrinks. A commit with iOS only package code needs a pass of `Scripts/verify.sh ios-tests` on exactly that code.
- **`verify.sh`** runs the checks in one place: `checks` (every rule script and lint), `mac-tests`, `ios-tests`, `app ios`, `app ipad`, `app mac` and `release`. The iPhone and iPad ones use the simulator ids at the top of the script: put your own there, without committing them.
- **`check-action-coverage.py`** fails when a reducer action is never named in its package's tests, and **`check-critical-translations.py`** when a destructive, sign out or permission string lacks a translation in any language or changes its placeholders. CI runs both on every pull request.
- **`latest-xcode.sh`** prints the newest Xcode release in `/Applications`, betas skipped. `verify.sh`, `run-ui-tests.sh` and fastlane build with it; set `DEVELOPER_DIR` to use another one.
- **`ci-restore-mtimes.py`** sets every tracked file's modification time to its last commit's time. CI runs it after each checkout: Xcode recompiles by modification time, and a fresh checkout's clone time made the cached DerivedData recompile every package.
- **`gen-changelog.py`** builds release notes from the history of `main`: every PR counts once, merged or squashed, and each release is tagged `v<version>`, so PR titles group by the release they shipped in (history before the first tag groups by the `MARKETING_VERSION` it carried). Notes speak to users: a feature clause is listed as written, while clauses about fixes, audits, crashes, performance, tests, CI, tooling, refactors or docs fold into one closing "Bug fixes and improvements" line (a title that opens with a fix, an audit or technical work folds whole, and so does a PR that changes no app source, such as one that only touches tests, CI, tooling or docs, or only moves files), and version numbers are dropped. So **write PR titles as what a user would notice**, one benefit per clause, and put fixes and internal work in their own clauses. `--notes <version>` prints one version's notes (TestFlight "What to Test", GitHub Release with `--links`); with no option it prints the whole changelog as Markdown.

## Naming and style

- Boolean properties read as a question: `is`, `are`, `has`, `can`, `should`, `did`, `will`, `shows`, `supports`, `needs`, `allows` and the like (`BOOL_PREFIX` in `check-house-rules.py` has the full list).
- Match the naming and idiom of the surrounding code.
- Add no comment lines: `Scripts/check-comments.py` counts them and the number only falls. The one exception is the reason beside an `NSLock` or a `DispatchQueue.main.async`. Comments carry no hyphens or em dashes.

## Build and test before you push

- Build and run every change on the QA simulator: **iPhone 18 Pro** with the newest iOS, and **iPad Pro 13-inch (M5)** for iPad layouts. Use them for builds, package tests and any visual QA pass.
- Run every package's tests, on the QA simulator and, for Mac changes, on the Mac, and make sure they pass:
  ```sh
  xcodebuild test -workspace PackageTests.xcworkspace -scheme PackageTests -destination 'platform=iOS Simulator,name=iPhone 18 Pro'
  xcodebuild test -workspace PackageTests.xcworkspace -scheme PackageTests -destination 'platform=macOS'
  ```
  `bundle exec fastlane unit_tests` runs the first. The XCUITest suites run from the **NextExplorer** scheme (`fastlane ui_tests` on iOS; `-only-testing:NextExplorerUITests` with `-destination 'platform=macOS'` on the Mac, where only the `Mac*UITests` suites compile, which drives the real pointer and keyboard). `Scripts/run-ui-tests.sh` runs both for a pull request (`ios` or `mac` for one).
- Lint as CI does (its Build and test job lints every pull request): `swiftformat . --lint` and `swiftlint`, with the versions CI pins (SwiftFormat 0.64.8, SwiftLint 0.65.1, pinned once in `.github/actions/install-lint-tools`, each download checked against its SHA 256, so a version bump updates the hash too) and the repo's `.swiftformat` and `.swiftlint.yml`. Imports are sorted, so a new import goes in its alphabetical slot. Lines stay within 120 columns: a call or declaration that does not fit puts each argument or parameter on its own line, indented one level, so run `swiftformat .` before committing. A scheduled format bot (`.github/workflows/format.yml`) opens a "Format Swift code" pull request for anything that slipped through. `swiftlint` runs with `--baseline .swiftlint-baseline.json`, which is empty: a new violation fails CI. Functions stay within 40 lines, types within 300 and files within 400: split a long reducer into named links that hand the action on, and move computed state and helpers into `Type+Topic.swift` extensions. Never name a piece with a number.
- Confirm strings are localized, there are no magic numbers, and the app builds cleanly for both iOS and the Mac before opening the PR.

## Releasing

Releases go out with [fastlane](https://fastlane.tools), pinned in the `Gemfile` (Ruby version in `.ruby-version`). Run `bundle install` once.

- Create an App Store Connect API key (Users and Access › Integrations, App Manager role) and keep the `.p8` outside the repo, e.g. `~/.appstoreconnect/private_keys/`.
- Put its details in `fastlane/.env` (git ignored): `ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY_PATH`, and optionally `GH_USER` (the `gh` account used for the CI check and the GitHub Release).
- Once per Mac, for the Mac App Store package: an App Manager key can't create its certificate or profile. In Xcode, Settings › Accounts › Manage Certificates › **+** › Mac Installer Distribution; then archive the app for Any Mac and choose Distribute App › Custom › App Store Connect › **Export** (not Upload, which would spend a build number), which creates the Mac App Store profile.

Versions come from git tags. A release ships the next version after the newest `v<version>` tag (patch by default) by passing `MARKETING_VERSION` to the archive, then tags it. To plan a minor or major, set the project's `MARKETING_VERSION` ahead of the newest tag: a release without `bump:` or `version:` then ships that version. The build number is the git commit count, stamped at build time.

iPhone, iPad and Mac are one target and share one version: a release ships both apps from the same commit under one tag.

Lanes (`bundle exec fastlane <lane>`, `ios` is the default platform):

- `unit_tests`: every package's tests on the simulator, same set as CI. Option `device:"iPhone Duo"`.
- `ui_tests`: the XCUITest suite. Options `device:`, `only_testing:"SettingsUITests,SharedUITests"`.
- `beta`: the upcoming version of both apps, uploaded to TestFlight. Nothing goes to review or is tagged. Options `platforms:`, `bump:` and `version:` as below.
- `release_dry_run`: tag check, unit tests, and the Release iPhone/iPad app and Mac package, nothing uploaded. Option `platforms:` as below.
- `release`: from a clean, up to date `main`. Refuses if the version is already tagged; skips the local unit tests when CI's Build and test already passed on that commit; cuts and pushes `release/<version>`; builds and uploads both apps and waits for processing; submits both for review and releases automatically once approved (`manual_release:true` holds it, `phased:true` rolls out over 7 days); tags `v<version>` and publishes a GitHub Release with the notes. Options `bump:` (`patch`, `minor`, `major`) or `version:`. Store text and screenshots stay in App Store Connect. `platforms:ios` or `platforms:mac` ships only that app (the other skips the version). It ends with `submit`.
- `submit`: submits builds that are already uploaded, tags the version, publishes the GitHub Release and commits the next patch's `MARKETING_VERSION` to `main`. Run it alone with `version:` and `build:` to resume a release that stopped after the upload.

Uploads carry the version's `gen-changelog.py` notes as TestFlight's "What to Test" and go to the "External Testers" group (override with `TESTFLIGHT_GROUPS`); the internal group receives every build on its own, and App Store Connect refuses to assign one to it.

To ship hand written notes instead of the generated ones, put one `- ` bullet per user facing change in a file and pass it as `RELEASE_NOTES_FILE`: it becomes What's New, "What to Test" and the GitHub Release text, and the lane refuses it if it is empty or over the App Store's 4000 character limit. For changes on one platform only, put those bullets in `RELEASE_NOTES_FILE_IOS` or `RELEASE_NOTES_FILE_MAC` and keep the ones for both in `RELEASE_NOTES_FILE`: each platform's What's New and "What to Test" lists its own bullets, then the shared ones, and the GitHub Release lists every bullet once.

Mac only lanes (`bundle exec fastlane mac <lane>`):

- `unit_tests`: every package's tests on the Mac.
- `ui_tests`: the Mac XCUITest suites (`Mac*UITests`, on `MacUITestCase`). It drives the real app, so leave the Mac alone while it runs.
- `beta`: the upcoming version as a Mac App Store package, uploaded to TestFlight for macOS.
- `release_dry_run`: Mac unit tests and the Mac App Store package, nothing uploaded.

The Mac app shares the iOS app's App Store record (same bundle ID, a universal purchase, so the tip jar carries over); it first shipped with 1.1.0. Its package is signed with a Mac Installer Distribution certificate; on a new release Mac, create it once as described above.

## Questions

Open an issue or reach out through the [support site](https://phillipmaizza.com/nextexplorer). Happy to help you get oriented.
