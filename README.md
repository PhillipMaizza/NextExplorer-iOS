<div align="center">

<img src="Screenshots/icon.png" width="120" alt="NextExplorer app icon" />

# NextExplorer

**Every file, right where you left it.**

A fast, private, native file browser for iPhone, iPad and Mac, for your own self-hosted server.
Browse, preview, edit, search and share. Your files stay between your devices and the server you choose.

<br/>

![Platform](https://img.shields.io/badge/platform-iPhone%20%7C%20iPad%20%7C%20Mac-blue)
![iOS](https://img.shields.io/badge/iOS-18%2B-black?logo=apple)
![macOS](https://img.shields.io/badge/macOS-15%2B-black?logo=apple)
![Swift](https://img.shields.io/badge/Swift-6-orange?logo=swift&logoColor=white)
![Architecture](https://img.shields.io/badge/architecture-SwiftUI%20%2B%20TCA-purple)
![Languages](https://img.shields.io/badge/localized-30%20languages-green)
![Accessibility](https://img.shields.io/badge/a11y-VoiceOver%20%2B%20Dynamic%20Type-teal)
![Tracking](https://img.shields.io/badge/tracking-none-brightgreen)
![License](https://img.shields.io/badge/license-MIT-lightgrey)

<br/>

<a href="https://apps.apple.com/app/id6811976306">
  <img src="https://img.shields.io/badge/Download_on_the-App_Store-000000?style=for-the-badge&logo=apple&logoColor=white" alt="Download on the App Store" height="48" />
</a>

</div>


<div align="center">

### Your server, your rules.

NextExplorer is a *client*. You supply the address of your own compatible file server and sign in with your own credentials.
No NextExplorer account, no middleman, no tracking. Your files, credentials and activity stay between your device and that server, and nowhere else.

</div>

## Snapshots

Straight from the app. The pictures follow your GitHub theme, light or dark.

### Mac

A real Mac app: a sidebar, sortable Finder style tables, an inspector, peek with Space, drag and drop, menus, shortcuts and multiple windows.

<table>
  <tr>
    <td align="center" colspan="2">
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="Screenshots/mac-browse-dark.webp" />
        <img src="Screenshots/mac-browse-light.webp" width="820" alt="Browsing a server on the Mac: sidebar, folders and files in a sortable table" />
      </picture>
      <br/><sub><b>Browse</b></sub>
    </td>
  </tr>
  <tr>
    <td align="center">
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="Screenshots/mac-search-dark.webp" />
        <img src="Screenshots/mac-search-light.webp" width="400" alt="Search results matching file names and file contents, with the matching line" />
      </picture>
      <br/><sub><b>Search names and contents</b></sub>
    </td>
    <td align="center">
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="Screenshots/mac-shared-dark.webp" />
        <img src="Screenshots/mac-shared-light.webp" width="400" alt="Share links with the people they are shared with, expiry dates and download counts" />
      </picture>
      <br/><sub><b>Shared</b></sub>
    </td>
  </tr>
  <tr>
    <td align="center">
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="Screenshots/mac-favorites-dark.webp" />
        <img src="Screenshots/mac-favorites-light.webp" width="400" alt="Favorite folders and files" />
      </picture>
      <br/><sub><b>Favorites</b></sub>
    </td>
    <td align="center">
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="Screenshots/mac-offline-dark.webp" />
        <img src="Screenshots/mac-offline-light.webp" width="400" alt="Files kept on this Mac to open without a connection" />
      </picture>
      <br/><sub><b>Offline</b></sub>
    </td>
  </tr>
</table>

### iPhone and iPad

<table>
  <tr>
    <td align="center">
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="Screenshots/iphone-browse-dark.webp" />
        <img src="Screenshots/iphone-browse-light.webp" width="160" alt="Browsing folders and files with type filters" />
      </picture>
      <br/><sub><b>Browse</b></sub>
    </td>
    <td align="center">
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="Screenshots/iphone-favorites-dark.webp" />
        <img src="Screenshots/iphone-favorites-light.webp" width="160" alt="Favorite folders and files" />
      </picture>
      <br/><sub><b>Favorites</b></sub>
    </td>
    <td align="center">
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="Screenshots/iphone-shared-dark.webp" />
        <img src="Screenshots/iphone-shared-light.webp" width="160" alt="Shared by me and with me, filtered by person" />
      </picture>
      <br/><sub><b>Shared</b></sub>
    </td>
    <td align="center">
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="Screenshots/iphone-offline-dark.webp" />
        <img src="Screenshots/iphone-offline-light.webp" width="160" alt="The Offline tab explaining how to keep files on the device" />
      </picture>
      <br/><sub><b>Offline</b></sub>
    </td>
    <td align="center">
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="Screenshots/iphone-settings-dark.webp" />
        <img src="Screenshots/iphone-settings-light.webp" width="160" alt="Settings with accounts, security and server options" />
      </picture>
      <br/><sub><b>Settings</b></sub>
    </td>
  </tr>
</table>


## Features

### Files

- **Browse and preview.** Folders, documents, photos, video, audio, code and archives in one library, with rich previews and a swipeable media gallery. MKV, AVI, WebM, FLAC and other formats play through a built in VLC based player, at the playback speed you choose.
- **Readable previews.** Markdown renders, JSON, XML and plist files are laid out readably, and text previews show line numbers.
- **Edit in place.** Edit text and code files with syntax highlighting, and documents, spreadsheets and presentations in ONLYOFFICE straight from the app when your server offers it.
- **Archives.** Open zip and rar archives without downloading them, including password protected zips, open any file inside, and Extract Here on the server.
- **File versions.** Browse a file's history, preview and download an older version, restore it or copy it to a new file.
- **Organize.** Move To and Copy To with a folder picker that can create folders and says why a folder can't take the items, rename, duplicate, and Move to Trash that can be undone. The Trash lists what was deleted and restores it.
- **Find it fast.** Search by name or full text across every folder, with the matching line, and filter by kind.
- **Your own order.** Each folder remembers its sort, in sync with the web app, with a default sort for the rest. Pick a folder to open at launch, per account.

### Sharing and transfers

- **Share links.** View only, Can download, Can edit or custom permissions, with passwords and expiry dates, plus direct links for single files. See what you shared and what others shared with you, filtered by person.
- **Favorites.** Star the folders and files you reach for; a favorite follows its folder when it is renamed or moved.
- **Uploads and downloads.** One transfers panel with live progress, retry and cancel, and notifications when they finish. A transfer that waits for you says what it needs: a sign in, a setting or a certificate. Upload photos and videos from the camera, or send files to NextExplorer from any app's share sheet.
- **Works offline.** Keep chosen files and folders on the device to open with no connection; folders pick up new files each time the app syncs. Recent folders stay readable when the connection drops and refresh when you are back.

### Accounts and security

- **Sign in your way.** Username and password with two factor codes, or single sign on and passkeys through your own identity provider.
- **Several accounts.** Sign in to more than one server, or more than one account on the same server, and switch between them, even from the lock screen. Each account keeps its own session, files and caches. Admin accounts are marked.
- **Require Sign In.** Lock the app per account, at launch or after time away, and unlock with your password or single sign on.
- **Client certificates.** For servers behind a proxy that asks for one, import a certificate per server.
- **Account security.** Change your password, turn two factor authentication on or off with a QR code and recovery codes, and create, rename and revoke API tokens for your scripts.

### For admins

- **Server settings.** The settings the web app offers are here too: users, uploads (chunked, with automatic fallback), FFmpeg paths, the search index, folder sizes, the activity log, the trash, file versions, thumbnails, branding and folder access rules. Each page shows when the server has the feature switched off, and none of it appears for accounts that aren't admins.

### Everywhere

- **Everyone's app.** 30 languages (English and hand written Spanish, Italian and Portuguese; the other 26 are machine translated, and every destructive, sign out and sharing permission string is checked in all of them by a script), with full right to left support for Arabic and Hebrew, complete VoiceOver and Dynamic Type support, and colours that follow Increase Contrast.
- **iPhone and iPad.** A universal layout with a sidebar on larger screens.
- **A real Mac app.** Sortable tables, peek with Space, one inspector for details, versions and permissions, drag and drop with Finder and between windows, menus, keyboard shortcuts, mouse back and forward buttons, tabs and windows that stay in sync, and downloads saved anywhere you choose.


## Privacy and security

- **Only your server.** The app talks to the server you point it at and nothing else. No analytics, no third party trackers, no telemetry.
- **Credentials stay on the device.** Session cookies and certificates live in the Keychain, only on this device and never synced. Copied API tokens, two factor keys and recovery codes stay off Universal Clipboard and expire from the clipboard after two minutes.
- **Encrypted by default.** HTTPS with the system's certificate checks. A server with its own certificate is trusted only after you compare its fingerprint, and you can check that certificate again in the settings. Plain HTTP is available for servers on your own network, and the sign in screen warns that it isn't encrypted.
- **Nothing leaks between accounts.** Cached copies belong to one account and are cleared on sign out, session expiry and fresh sign in.
- **Untrusted files stay contained.** HTML previews run with JavaScript off and can't load anything remote, archive entries can't escape their folder, and file names from the server can't write outside the app's own folders.

See the [Privacy Policy](https://phillipmaizza.com/nextexplorer/privacy) and [Terms of Use](https://phillipmaizza.com/nextexplorer/terms) for the full text.


<details>
<summary><h2>Under the hood</h2></summary>

<br/>

Native iOS 18+ and macOS 15+, SwiftUI, and [The Composable Architecture](https://github.com/pointfreeco/swift-composable-architecture). One multiplatform target for iPhone, iPad and Mac, no storyboards driving the app, no third party analytics. The app is split into focused Swift packages under `Packages/`:

| Package | Responsibility |
|---|---|
| `AppFeature` | App root, tab and window composition, session lifecycle, app lock |
| `AuthFeature` / `AuthClient` | Sign in, single sign on, passkeys, two factor, sessions |
| `ClientCertificateFeature` | Importing and managing client certificates per server |
| `FilesFeature` / `FilesClient` | Browse, preview, editing, search, favorites, sharing, versions, archives, transfers, offline copies, admin settings |
| `FolderPickerFeature` | The folder picker behind Move To, Copy To and uploads |
| `ShareExtensionFeature` / `ShareUploads` | The share extension and background uploads |
| `NetworkClient` | HTTP layer, ETag revalidation, client certificate handshakes, connectivity |
| `CoreModels` | Shared domain models and the rules that validate them |
| `SampleData` | The sample hosts and secrets that previews and tests share, re-exported by `CoreModels` |
| `DesignSystem` | Colours, typography and reusable components for iOS and the Mac |
| `Localization` | 30 language string catalog and live in app language switch |
| `Keychain` / `AppStorageKeys` | Credential storage and device preferences |
| `TestUtils` | Deterministic clocks, dates, ids and fixtures for the test suites |

Some choices worth calling out:

- **Phase driven state.** Each screen load is one `DataPhase` (`idle` / `loading` / `loaded` / `failed`), not a scatter of loading and error booleans. A server settings form that also saves and may be unavailable has its own `SettingsFormPhase`.
- **Heavy work stays off the main thread.** Image decode, large reads, parsing and archive work run detached. Downloads stream instead of buffering into memory.
- **Cancellation is not failure.** A tab switch or scroll away cancels a load cleanly, without flashing an error.
- **Offline cache is fallback only and account safe.** Stale while revalidate on disk, wiped on every sign out, session expiry and fresh sign in, so one account's data never leaks into the next.
- **Tested without luck.** Swift Testing and `TestStore` suites with no real clocks, dates or random values, seeded property tests for every validator, and XCUITest suites for iPhone and Mac against a mocked server.

</details>

<details>
<summary><h2>Building from source</h2></summary>

<br/>

1. Install the newest Xcode release, 27 or later (CI takes the latest stable one; the code needs the iOS and macOS 26 SDKs or later).
2. Clone the repo:
   ```sh
   git clone git@github.com:PhillipMaizza/NextExplorer-iOS.git
   cd NextExplorer-iOS
   ```
3. Open `NextExplorer.xcodeproj`, pick the **NextExplorer** scheme and an iOS 18+ simulator or device, or **My Mac** (macOS 15+), then Run.

Swift Package Manager resolves every dependency on first build; nothing to install by hand. Every package's tests run through the `PackageTests` scheme of `PackageTests.xcworkspace` (on a simulator or on the Mac), or `bundle exec fastlane unit_tests`; the XCUITest suites run from the app scheme. See [`CONTRIBUTING.md`](CONTRIBUTING.md) for the exact commands.

To try it against real data you need a compatible self-hosted server and an account on it.

</details>

## Contributing

Contributions are welcome. See [`CONTRIBUTING.md`](CONTRIBUTING.md) for the branch and PR conventions, the architecture rules (constants, concurrency, state modelling, localization and cache safety) and the deterministic test rules (no `Date()`, `UUID()` or `Task.sleep` in tests) that every change follows.

## Support

Questions, a bug, or a feature idea? Open an issue on this repo, or reach out through the [support site](https://phillipmaizza.com/nextexplorer). Replies usually land within a couple of days.

## License

Released under the [MIT License](LICENSE). Copyright © 2026 Phillip Maizza.
