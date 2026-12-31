# Decisions and pivots

How to read this file: it records, in the order they happened and grouped by batch, every place the build differs from `BLUEPRINT.md`, every upgrade, every finding from a device or emulator, and every thing that is still unproven. **Where this file and the blueprint disagree, this file wins.** Append a new section at the end of each batch; never rewrite earlier sections. `HANDOFF.md` holds the current state and what to do next.

Every choice that deviates from, or fills in, the specification is recorded below with its reason.

## Toolchain pins

| Item | Value | Reason |
|---|---|---|
| Flutter | 3.47.6 (stable) | Latest stable at kickoff (2026-10-03). Same version on the owner's phone and in CI |
| Dart | 3.13.5 | Bundled with Flutter 3.47.6 |
| `pubspec.lock` | committed, produced by the `bootstrap` workflow | CI installs with `--enforce-lockfile` once it exists |
| minSdk (Android) | decided after the P2B spike | Depends on the Flutter 3.47 minimum and the chosen player engine |
| iOS deployment target | decided after the P2B spike | Flutter 3.47 raised its own minimum to iOS 15; the player engine may raise it further |

## Process decisions

1. **Build loop.** The build agent writes code in its own environment and pushes batches to `main`. The Flutter SDK cannot be downloaded there, so `flutter pub get`, `flutter analyze`, `tool/guard.sh` and `flutter test` run in GitHub Actions on every push (`check.yml`). This replaces the phone-based loop in spec H1 and H3.
2. **Push-triggered check.** `check.yml` triggers on push to `main`. This overrides spec G3 ("no push trigger") for this one workflow only, at the owner's request. It builds nothing and signs nothing. All build and signing workflows are manual (`workflow_dispatch`).
3. **Reading CI results.** Each run publishes its output to the `ci-logs` branch (`latest.log`) via `tool/ci_publish_log.sh`, because job logs are not downloadable from the agent's environment.
4. **Platform scaffold.** `flutter create` cannot run in the agent's environment, so the manual `bootstrap` workflow generates the `android/` and `ios/` folders and `pubspec.lock` and commits them. Only those folders are copied; `lib/`, `test/` and `pubspec.yaml` stay hand-authored.
5. **Application host.** The app is hosted on `WidgetsApp`, not `MaterialApp`. Flutter 3.47 is splitting Material and Cupertino out of the SDK, with formal deprecation scheduled for the next stable. All visuals already come from the in-repo component library, so nothing depends on them. This refines spec C1.2.
6. **Repository visibility.** Public, as the spec requires. Actions minutes are unlimited on public repositories.
7. **AdMob.** Google's published sample App IDs and sample banner units are used wherever an ID is needed until real units exist, so the app can never crash at launch on a missing or malformed App ID. Real IDs replace them before the first store release.
8. **Lint set.** `flutter_lints` plus five extra rules, with strict-casts, strict-inference and strict-raw-types.
9. **Localization config.** `app/l10n.yaml` is added in batch P6B together with `generate: true` and the first ARB files. It was removed from P0 because Flutter's build runs the localization step whenever the file exists and fails while `generate` is off (found by the first real Android build).

## Player engine (checkpoint CP1)

**Engine: `media_kit` 1.2.6 with `media_kit_video` 2.0.1 and `media_kit_libs_video` 1.0.7, behind `PlayerContract`.** On Android it bundles libmpv from `media-kit/libmpv-android-video-build` release v1.1.7, flavor `default`. On iOS it uses the `ios-universal-video-default` xcframeworks.

**License.** Both default flavors build FFmpeg without GPL (the Android script passes `--disable-gpl`; the Darwin README lists FFmpeg as LGPL-2.1 with GPL and nonfree omitted). The GPL `encodersgpl` flavor is not used and must never be selected. libmpv and FFmpeg are dynamically linked; LGPL notices go on the licenses screen and the build flavor is pinned. `media_kit` itself is MIT.

**Maintenance.** Active (commits through August 2026, libmpv builds updated September 2026). An open issue asks about project status and release plans, so the engine stays behind the contract.

**Device findings (Redmi `25028RN03A`, Android 15 / SDK 35, low-RAM device, debug build, mobile data, 8 streams opened at once):**

| Finding | Result |
|---|---|
| Builds on Flutter 3.47.6 with sqflite, secure storage and shared preferences | yes |
| HTTPS H.264 test video | plays |
| RTSP over TCP, H.265 5 MP (2592x1944) with PCM mu-law audio | plays (live; camera clock matched). Software decoding: hardware HEVC configuration failed on this device. Audio underruns and A/V desync warnings. First frame 15.6 s, then 6.4 s on a second run |
| RTSP over TCP, H.264 720p | plays with hardware decoding (`mediacodec-copy`). First frame 13.1 s on a distant server |
| MJPEG over HTTP (multipart) | **does not work with the stock build**: decode errors on every multipart stream tried |
| Frame access (still image of the playing stream) | yes: `Player.screenshot` returned data for both RTSP streams |
| Stream to file without re-encoding | **no with the stock build**: "Output format not found" |
| Picture-in-picture | **device does not support it** (`lowRam=true`, `pipFeature=false`) |

**Cause of the two failures, confirmed in the build script `buildscripts/flavors/default.sh`:** the default flavor passes `--disable-muxers` and enables no muxer, and it enables the `mjpeg*` demuxers but not `mpjpeg` (the multipart format cameras send over HTTP). It also enables no `udp` protocol, so RTSP over UDP is unavailable in the stock build.

**Decisions.**
1. **MJPEG over HTTP and HTTP snapshots are implemented in Dart** (own HTTP client, multipart parser, Flutter image decoding), not through the player engine. Same behavior on both platforms, no dependency on FFmpeg build flags, and decoded frames are available for later motion detection.
2. **RTSP uses media_kit.** R1 keeps both RTSP transports. TCP works with the stock build. UDP needs a custom libmpv flavor (fork of the Android build scripts, built in CI, LGPL components only) that adds the `udp` protocol; it is built before the R1 end gate. The same custom flavor adds muxers, which R3 (clips) and R4 (recording) require. Nothing is removed from any release.
3. **Picture-in-picture stays in R1 as the owner specified.** The specification gates it on the engine exposing a video surface; media_kit draws into a Flutter texture inside the activity, which picture-in-picture shows, so the surface requirement is met by design. The only available device (Redmi `25028RN03A`: Android 15, low-RAM, no PiP feature) cannot run it, so it cannot be verified on hardware. Plan: build it fully, hide the button at runtime on devices that report no support, and list it as "implemented, not verified on a device" in `QA_MATRIX.md` until a PiP-capable Android phone has run it. Whether to ship it unverified is the owner's decision. (An earlier version of this entry wrongly recorded it as deferred; that was not the owner's call.)
4. **Hardware HEVC.** The 5 MP main stream decodes in software on this device and cannot be shown smoothly. The grid uses substreams by design; fullscreen on a low-end phone may need a lower-resolution stream. Retest with `hwdec=mediacodec-copy` forced and with the camera's substream.
5. **Timings are not conclusive.** The first-frame times were measured with eight parallel connections over mobile data. The target (under 3 s) needs a LAN camera and sequential tests.
6. **Logs are shared.** The player's log callback delivers messages from every player to every tile, so per-tile logs cannot be attributed. The next spike runs one stream at a time.

## Dependencies and licenses

No third-party runtime dependency has been added yet. Each addition is logged here with version, maintenance status and license class.

## Design tokens (batch P1A)

1. **Two light-theme color adjustments.** With the specified values, hint text (`textTertiary`, `#667080`) on input fields (`bgTertiary`) measured 4.34:1 and accent text (`accent`, `#2F6FE0`) on the scaffold measured 4.34:1, both below the 4.5:1 AA threshold the specification requires. Changed to `textTertiary` `#636D7D` (4.54:1 on `bgTertiary`) and `accent` `#2F6CDD` (4.50:1 on `bgPrimary`; `borderFocus` follows the accent). The dark theme needed no change. `token_values_test.dart` enforces these ratios.
2. **No `ThemeExtension`.** `ThemeExtension` belongs to the Material library, which is leaving the SDK (see Process decision 5). Tokens are provided by an `InheritedWidget` (`AppTokens`) and read with `context.tokens`, `context.colors` and `context.type`.
3. **Spacing names.** `xxs`, `xs`, `sm`, `md`, `lg`, `xl`, `xxl`, `xxxl` (the specification's `2xs`, `2xl`, `3xl`), because Dart identifiers cannot start with a digit and the guard flags digits in layout constructors.
4. **Formatters.** `date_formatter.dart` returns an `AgeSpan` (number plus unit) so the widget layer can localize it with plural rules; `intl` is added with the localization batch (P6B).
5. **Token freeze.** Tokens are frozen at the end of this batch (C8.2). Later changes need an entry here.
6. **Lockfile refresh.** The `check` workflow now refreshes `pubspec.lock` when `pubspec.yaml` changed and commits it back, because dependency resolution cannot run in the agent's environment. This replaces `--enforce-lockfile`.

## Icons (batch P1B)

1. **Phosphor fonts bundled, no icon package.** `phosphor_flutter` 2.1.0 (and upstream `main`) fails to compile on Flutter 3.47: it extends `IconData`, now a final class. The package is dropped. The MIT-licensed Bold, Fill and Duotone fonts and their glyph code points from tag `v2.1.0` are bundled as assets (`assets/fonts`), with source checksums in `ICON_MAP.md`. Glyph tables are generated once from upstream and live in `app_icons.dart` as compile-time constants, which release builds need for icon-font tree shaking.
2. **No Tabler.** Phosphor has a suitable glyph for every R1 icon. Tabler is a gap-filler by specification and is not used. A later release that finds a gap adds it with a reason in `ICON_MAP.md`.
3. **Own icon widget.** `AppIcon` is built on the core `Icon` widget and draws the duotone secondary layer itself.
4. **Mirroring.** Every Phosphor glyph is flagged to mirror in right-to-left layouts. `AppIcon` forces left-to-right for all icons except `chevronLeft`, `chevronRight`, `back` and `forward`, so PTZ arrows, zoom and every other icon keep their orientation. `app_icon.dart` is on the guard's list of files allowed to use `TextDirection.ltr`.
5. **R1 names only.** The monitoring and recording icons are added by the batch of the release that needs them.
6. **License.** Phosphor Icons, MIT. The notice is registered through `LicenseRegistry` and appears on the licenses screen.

## Store services (batch P2F)

1. **Packages.** `google_mobile_ads` 9.1.0 (Apache-2.0), `in_app_purchase` 3.x and `in_app_review` 2.x (BSD-3-Clause), `app_tracking_transparency` 2.x (MIT). All sit behind the contracts in `lib/core/contracts` and are imported only from `lib/platform/store`; the logic around each SDK is tested through a small backend interface, so only a thin wrapper touches the real SDK.
2. **Sample AdMob IDs.** Google's published sample app and banner IDs are used everywhere (Android app `~3347511713`, iOS app `~1458002511`, banner `/6300978111` and `/2934735716`, all read from Google's own plugin repository). The app IDs are in `AndroidManifest.xml` and `Info.plist`, because the SDK crashes at launch without one. `StoreConfig.usesTestAds` stays true until real units are created.
3. **Banner size.** The older `getCurrentOrientationAnchoredAdaptiveBannerAdSize` is kept on purpose (marked with an `ignore` and a comment). Its replacement can return banners up to 15% of the screen height, which could exceed the 100 dp slot and clip the ad.
4. **Tracking and local network strings.** `NSUserTrackingUsageDescription` and `NSLocalNetworkUsageDescription` were added to `Info.plist` in English now, because iOS stops the app when it asks for either without the string. They are localized in batches P7E-P7H.
5. **PurchaseContract.** Gained `failures`, a stream of purchases that failed after starting. A cancelled purchase is not a failure and is silent.

## Files, system and transfer services (batch P2G)

1. **Packages.** `share_plus` 13.x (BSD-3-Clause), `file_picker` 12.x (MIT) and `wakelock_plus` 1.x (BSD-3-Clause), each used only from `lib/platform`. Haptics and orientation use Flutter's own platform calls, so they add no dependency. Compile and test results on Flutter 3.47.6 are read from CI.
2. **Device contracts.** `lib/core/contracts/device_contract.dart` adds `HapticsContract`, `ScreenWakeContract` and `OrientationContract`, so providers in `core` can use these services without importing `platform`. This is one file beyond the specification's list.
3. **File transfer.** `ShareService` and `FilePickerService` are the specified files; `FileTransferService` joins them behind the existing `FileTransferContract`. The share sheet anchors at the screen center so it cannot fail on iPad.
4. **File picker accepts any file type.** Some providers label a `.json` file as plain binary, which a JSON-only filter would hide. The import service checks the content instead.
5. **Two error classes added.** `invalidFile` (a chosen file is not a Roehens camera list, is empty, or exceeds 1 MB) and `transferFailed` (share sheet or picker failed; manual retry). Both have message keys for the localization batch.
6. **Import.** Imported cameras never carry credentials. A camera matches a saved one by id or by protocol, host, port and path. The person picks skip, replace or duplicate; replace keeps the saved camera's id, position and credentials. One bad entry does not stop the rest, and invalid entries are counted for the preview. Limits: 1 MB and 200 cameras.
7. **Flags.** `FlagService` fetches only over https, only when a flags URL is configured, and serves the cache or the defaults otherwise. The URL stays unset until the website is hosted (open item for the owner). Re-check: every six hours, and on resume at most once every five minutes.
8. **Rating prompt policy.** Due when: first launch at least 3 days ago; at least 5 viewing sessions (counted once per app start); no error this session and none in the last 24 hours; at least 120 days since the last prompt; at most 3 prompts in total. All numbers are in `Limits`.
9. **Secure storage 11.x.** `share_plus` 13 and `flutter_secure_storage` 9.2.4 could not be resolved together (their Windows-only dependencies disagree on `win32`). The vault package moved to 11.x. Its Android implementation no longer uses `encryptedSharedPreferences` (deprecated upstream); it now keeps its own keystore-backed encryption, which is the default. The app has no released installs, so no stored data needs migrating. The vault tests and the next device build are the check.

## Providers (batch P3A)

1. **Guard: `dart:ui` allowed in `core`.** It is the engine's own library (it defines `Locale`), not a plugin and not `dart:io`. The layer rule still forbids `dart:io` and plugin imports.
2. **`SafeValueNotifier`.** Every provider extends it, so a storage call that finishes after the provider was disposed cannot throw.
3. **Derived providers.** `ThemeProvider` and `LocaleProvider` follow `SettingsProvider`, so settings stay the one source of truth.
4. **Entitlement.** The cached ad-free answer applies at once; the store's answer replaces it, including a downgrade after a refund. If the store cannot be reached the cache stays. Where billing is unsupported the app stays free and the cache is cleared.
5. **Layouts.** The camera order lives in the active layout; cameras the layout does not know are placed last. The current page is session state and is not saved. Default layout: 4 tiles.
6. **Discovery.** A device found by both ONVIF and the sweep is listed once, with the ONVIF details. The `discovery` kill switch and a refused local-network permission each have their own status. Timeout 20 seconds (D9).
7. **Auto-cycle.** Runs only while enabled, the app is in the foreground and Live or Fullscreen is showing. A touch restarts the wait. The layout's interval overrides the global one.
8. **Languages.** `lib/core/constants/languages.dart` lists the 24 launch languages with native names and right-to-left flags.

## Component library 1 (batch P4A)

1. **Size tokens added** for the controls (switch, chip, badge, segmented control, spinner, input border, focus ring, selection handle). Colors, type, spacing, radius and motion are unchanged.
2. **No `setState`.** The guard bans it, so components keep local state (pressed, focused, concealed) in `ValueNotifier`s.
3. **One tap target.** `AppPressable` gives opacity (or tint) feedback, Enter/Space activation, a focus ring and button semantics. A semantic label replaces the child's own text so it is not read twice.
4. **Text fields without Material.** `AppTextField` uses `EditableText` with in-repo selection handles. The cut/copy/paste menu is the system's own (`SystemContextMenu`), which is already in the person's language; where the system cannot show it, no menu appears. Whether paste works on the test phone is a checkpoint A1 question.
5. **The tokens must sit above the navigator.** Selection handles, menus and toasts are drawn in the overlay, so the app shell (P6A) wraps `AppTokens` around the whole navigator through the app's `builder`, not inside a page.
6. **Test font.** The widget-test font draws every character as a full square, so large-text tests use a tall surface.

## Component library 2 (batch P4B)

1. **Direction is read in one place.** `context.isRtl` (in `lib/utils/context_extensions.dart`) is the only code that compares against `TextDirection.rtl`. The guard still bans the constant everywhere else, so nothing can force a direction.
2. **Modal surfaces share one route.** `AppModalRoute` (in `app_page_route.dart`) serves sheets and dialogs: a scrim, dismissal by tapping outside, Escape or the back gesture, 400 ms slide-up for sheets and 200 ms fade for dialogs, and no motion at all when reduced motion is on. A dialog can be made non-dismissible.
3. **Toasts.** One at a time, drawn in the overlay above the bottom bar (or above the keyboard). The action is a pill; the Undo toast uses the 8-second undo window.
4. **Bottom stack.** `AppScaffold` collapses the embed (ad slot) and the bottom bar together under the keyboard and brings them back when it closes. The bottom bar paints the safe-area inset itself, so its fill reaches the screen edge.
5. **Alphabetical lists.** Use `AppLetterHeader.group`: a plain pinned header stacks under the previous letter in Flutter, and the group form makes the next letter push the previous one away.
6. **Slider.** Announces its current value and the next step up and down. Callers can give a spoken label for a value (for example "4 hours"); the default is the percentage.
7. **Text scale caps.** Bottom bar labels stop growing at 130% (`context.clampedTextScaler`), because the bar has a fixed height.

## Viewer widgets (batch P4C)

1. **Tiles take what they show as parameters.** `CameraTile` gets the video view as a widget, the poster as bytes, and every word already translated. Widgets never import `platform/`, so the shell (P5A) builds the video view from the session's handle; a `VideoSurface` for that lives in `platform/player` and is added with the Live screen.
2. **Narrow tiles (under 120).** The status becomes an icon, and the name plate uses small fixed-size type. The status icon keeps its visual size as its tap area, because a 48 px pill cannot fit in a 97 x 55 tile of a 16-up grid; the tile's own tap is the large target. The screen should let a tap on an errored narrow tile open the status sheet.
3. **Grid.** Tiles are 16:9, share the width equally, and the block is centered in the remaining height. Empty slots are not drawn. If the rows do not fit, the grid scrolls.
4. **Fullscreen controls.** Fade after three seconds, return on a tap on the picture, stay on while a screen reader is on, and any touch (including a drag on the PTZ pad) restarts the wait and reports activity to auto-cycle. Escape closes.
5. **PTZ pad.** Dead zone 15 percent, speed rising to full at the edge, values rounded to 0.1 and sent only when they change by 0.05. Lifting the finger sends stop. Arrow keys move at 80 percent while held. Zoom buttons act while held; a screen-reader activation pulses for 0.4 seconds. Arrows are physical and do not mirror in right-to-left layouts.
6. **`LtrText`** (in `ui/components`) is the one widget for technical values that must stay left-to-right.

## Setup and system widgets (batch P4D)

1. **Words come in as parameters.** The connection test panel takes a labels object with functions for stage names, status words and elapsed time, plus the diagnosis and suggestions already translated. Stage details (which may name hosts) are never shown.
2. **Swipe to delete never removes the row itself.** `CameraListRow` asks for the delete and snaps back; the list removes the row when the camera is really gone, so a failed delete leaves it in place, and Undo restores it. The swipe direction follows the reading direction.
3. **Brand picker** groups by first letter with sticky headers (`AppLetterHeader.group`); names that do not start with a cased letter go under `#`, last. The search field is the first item of the list, so it scrolls away.
4. **Ad slot** is built exactly to C8.4: SDK height capped at 100, 8 above and below, a hairline on top, nothing when absent, 200 ms size animation. It receives the SDK's banner as an opaque object and a builder from the platform layer.
5. **Persistence banner** has two forms, a warning with one action and the "update the app" error. It collapses to nothing when storage is healthy.
6. **Error boundary** shows the full-screen fallback only for `ErrorClass.fatal` errors reported by the global handler's `fatalError`. Retry is expected to clear it.
7. **Discovery rows** put the "found by" badge under the address, so it wraps with the text at large sizes instead of overflowing.
8. **Right-to-left test** runs once for each of Arabic, Persian, Urdu and Hebrew and checks the nav bar, bottom bar, segments, rows, grid and the left-to-right fields.

## Extended check and hardening before the first visual build (batch P4E)

1. **Three levels of check.** (a) Every push: format, analyze, guard, tests (`check`). (b) On demand, before a build is handed over: `full_check` repeats those and adds coverage, the license audit, dependency state, the formatting report, the lockfile comparison and `tool/static_audit.py` (a whole-repository audit that needs no Flutter SDK). (c) The APK build itself.
2. **`tool/static_audit.py`** checks: every import resolves; the layer rules; declared versus used packages; asset files exist; no TODO/`setState`/`print`; balanced brackets; secrets and spike-stream hosts anywhere in tracked files; Android permissions against the capability matrix; native channel names match on both sides; workflows are manual (only `check` may run on push) and pin one Flutter version; every library file is reached by a test.
3. **Formatting is automatic.** The `check` workflow runs `dart format` and commits any change back, like the lockfile refresh. A push made by the workflow does not start another run, so the same run checks the formatted tree. Wait for the check to finish before editing, so the next pull includes the format commit.
4. **License audit** (`tool/license_audit.sh`, started early from P8). It reads each resolved package's license file and fails on GPL or AGPL. The MPL text names the GPL family as "secondary licenses", so MPL is recognized first; the first run misread `dbus` (MPL-2.0, Linux-only, never in a phone build) as AGPL. Flutter SDK packages without a license file are listed as BSD.
5. **Android backups are off** (`allowBackup=false` plus `data_extraction_rules.xml`), as the specification requires; the first audit found them still on.
6. **Coverage gaps found and closed:** the key-value store and the credential vault were at 0 percent; five models had no JSON round-trip test; formatters, async helpers, the error handler, the theme builder and the icon license had no tests.
7. **Not covered by automated tests, by design:** `player_session.dart` (needs the native player), `ptz_service.dart` (needs a real ONVIF camera), and the store SDK adapters (need a store account). They are proven on the phone.

## Changes after the first look at the design on a phone (checkpoint A1)

Found by the owner on a Redmi 25028RN03A, and by the first real emulator run:

1. **Copy and paste did not work.** Flutter's system context menu shows nothing on Android (documented: iOS 16 and later only), and a bare `EditableText` does not handle taps or long presses at all. `AppTextField` now has the selection gesture handling, in-repo handles, and its own cut/copy/paste/select-all bar (`AppTextSelectionToolbar`). The words are Flutter's own translated widget strings. The selection controls must be a `TextSelectionHandleControls`, or Flutter ignores the menu builder.
2. **System bars.** The scaffold now applies the theme's bar style: icon colors contrast with the theme (white icons on a light screen were invisible) and both bars are transparent. The app draws edge to edge.
3. **Status colors on dark plates.** The status pill always uses the bright status colors, because it sits on a dark plate or a picture in both themes.
4. **Smallest tiles.** A 16-up phone grid has tiles of about 79 x 44, and the old overlay overflowed. Narrow tiles now show one thin row: status icon and name.
5. **Spacing.** Gap between the brand and the screen title; the count badge on a bottom-bar icon no longer covers it; the busy spinner track follows its own color; a selected toggle over video has a solid accent plate.
6. **Animations off.** With "remove animations" on, the framework's `AnimatedSize` notifies during its own layout (a debug error, a layout glitch in release). `AppAnimatedSize` skips it when the duration is zero. Found by the emulator run, not by any widget test; there are now tests for it.
7. **A new check: `emulator_check`.** A manual workflow that runs `integration_test/` on an Android 34 emulator. It covers what widget tests cannot: the real engine, text input and clipboard.

## Second round after the A1 screenshots (large text and selection handles)

1. **Selection handles.** A bare `EditableText` has `showSelectionHandles` off. `AppTextField` now turns it on from the selection callback by the stock rules (a touch-started selection, enabled, non-empty text). Found by reading the handle's opacity (0.0) in a test, then confirmed in an emulator screenshot.
2. **Large text.** The nav bar (56 high) stops growing at 130 percent. Count badges on icons never scale. Three or more segments stack above 150 percent. `FirstLineIcon` centers an icon on the first line of the text beside it (banner, field error, rows).
3. **Fullscreen video** always gets light system bar icons, whatever the theme.
4. **Seeing the app without a phone.** `emulator_check` now runs `flutter drive`, takes screenshots on the emulator and publishes them to the `ci-logs` branch (`screenshots/`), which the agent can look at. The branch is replaced by the next workflow run, so screenshots are read straight after the emulator run.

## Handoff (end of batch P4E and checkpoint A1, round 2)

1. **Docs.** `BLUEPRINT.md` (the master specification, copied word for word from the owner's v2.0 document, with one wording change in Part F so the credential pattern does not trip the secret scan), `HANDOFF.md` (state, next steps, outstanding items, how to work in this environment) and this file are the three documents a new agent reads first. The static audit now requires them.
2. **The loop moved.** The blueprint's Termux loop (the owner runs `flutter analyze` on the phone) was replaced at the start of the build by an agent sandbox that pushes with the owner's token and reads CI results through the GitHub API. The owner downloads test APKs from Actions artifacts. The gates are unchanged.
3. **Stray file removed.** A compiled Python cache that had been committed under `tool/` was removed from tracking and ignored.
4. **`tool/ci_wait.sh`** waits for a push check or a manual workflow and prints the result. It needs the token in `GH_TOKEN` and never stores it.
5. **State at handoff:** 907 tests, analyze and guard clean, static audit clean; the visual spike APK is `android_debug` run #10 awaiting the owner's look; batch P5A has not been started.

## Primary screens (batch P5A)

Also done first, as the prerequisites HANDOFF section 7 listed.

1. **Localization is real now.** `pubspec.yaml` has `generate: true`, `flutter_localizations` and `intl`; `app/l10n.yaml` points at `lib/l10n/app_en.arb` (the template, 83 strings so far). Flutter 3.32 and later write the generated `app_localizations*.dart` into `lib/l10n/` (no synthetic package). The `check` workflow commits those files back when they change, like the lockfile and formatting. The static audit treats imports of them as resolved. The host passes only `AppLocalizations.delegate` and `GlobalWidgetsLocalizations.delegate`: the generated `localizationsDelegates` list also carries the Material and Cupertino delegates, which are leaving the SDK. Other languages arrive in P6B-P6G.
2. **A guard word.** The guard bans the widget name `Switch`, so no string may start with it ("Use low quality", not "Switch to low quality"). The guard scans generated files too.
3. **`AppScope`** (`lib/app/app_scope.dart`) hands `AppProviders` to every screen. The shell (P6A) puts it, with `AppTokens`, above the navigator.
4. **`VideoSurface`** (`platform/player/video_surface.dart`) turns a session's view handle into a widget: media_kit `Video` for RTSP, an image of the newest JPEG for MJPEG and snapshot cameras. Screens reach it through `AppProviders.videoBuilder`; the backdrop colour comes from the caller (the guard bans raw colours outside the tokens).
5. **`LiveSessions`** (`lib/app/live_sessions.dart`, one file beyond the specification) decides which cameras decode and keeps the player pool in step: the cameras on the Live page within the phone budget (4) or tablet budget (8) on their substream; one camera for fullscreen, substream first and the main stream after the 400 ms settle (D3), or the substream only when low quality is chosen. Leaving the app disposes every player. Before a tile stops decoding its last picture is kept as a poster with its age. Tiles that gave up their decoder refresh a picture every 5 s when the camera is MJPEG or snapshot; RTSP tiles keep the last frame. Screens see only `LiveSession` (state, size, view handle), never the pool. Mute lives here so it survives the substream-to-main switch, which opens a new session (found by a test).
6. **`SnapshotSession`** is new in `platform/player`: HTTP snapshot cameras (A3 "snapshot polling") had no session, and the engine cannot play a still image as a stream. It fetches one JPEG per second and fails into the pool's normal reconnect.
7. **Digital zoom** is plain Dart (`core/services/zoom_math.dart`): 1x to 4x, pan bounded so the edge never shows, pinch around the fingers, buttons in quarter steps. One finger swipes to the next camera only while not zoomed.
8. **Page indicator** (`widgets/page_dots.dart`, new): announced as one value ("Page 2 of 3") with increase and decrease actions; Flutter's semantics assertions require a value when those actions exist (found by the first test run). New size token `AppSizes.pageDot` (8).
9. **Shell and navigation.** `MainShell` hosts Live, Cameras and a Settings builder (P5C supplies the settings screen; the shell takes it as a parameter so no placeholder screen exists). Tabs are kept alive in an `IndexedStack`. Add, find and edit are callbacks, wired to real routes in P6A. The banner ad slot sits above the bar on Live only and gets the keyboard state and width after each frame.
10. **Narrow tiles.** A tap on a tile in error opens the status sheet (message, Retry when retriable, Edit) at every size, as the P4C decision asked.
11. **Fullscreen** applies immersive mode, keep-awake (when the setting is on) and auto-cycle viewing; leaving restores them, stops any PTZ motion, and returns auto-cycle to the grid only when the grid is behind it. PTZ shows only when the `ptz` flag is on; without ONVIF it says so, and a camera that reports no PTZ says that. Snapshot goes to the share sheet (A3) with the flash and haptics. Picture-in-picture appears only on devices that report support and when the `pip` flag is on.
12. **Unused strings** were removed from the template rather than left dead.
13. **Tests.** 960 pass (up from 920): live sessions, Live, Cameras, layout sheet, fullscreen, shell, page dots, labels, zoom math, snapshot session.

**Not yet proven:** none of these screens has been looked at on a screen (Gate 2). The video view, PTZ against a camera, picture-in-picture and the media_kit path with real streams are device checks. The layout sheet's order list uses up/down buttons instead of drag, a choice the owner may veto.

## Camera setup screens (batch P5B)

1. **Form rules are pure Dart** (`core/services/camera_form.dart`, one file beyond the specification): validation by field, building a `Camera` from what was typed, filling the form from a pasted address, from a discovered device or from a brand, and the default-port move when the type changes. The screen only shows them. A typed port or path is never overwritten by a brand or a type change; a brand fills only fields that are empty or still hold the previous brand's value.
2. **Pasted address.** The camera form's first field takes a whole stream address (new cameras only). A paste, or Enter, fills the fields and then clears the box, so a password in the address lives only in the password field and then in secure storage.
3. **Discovery prefill.** An ONVIF answer gives the ONVIF port and turns ONVIF on; a sweep hit on 554 or 8554 gives the RTSP port; any other open port is treated as the camera's web or ONVIF service and RTSP stays at 554.
4. **UDP is not offered yet.** The transport choice shows Automatic and TCP only. The stock player build has no UDP protocol (P2B findings), so a UDP choice would fail silently. UDP returns with the custom player build already planned; nothing else about transport changed.
5. **Navigation by return value.** `openCameraEdit`, `openBrandPicker`, `openDiscovery` and `openImportExport` push the routes. Discovery closes itself and then calls `onPick` or `onManual`, so the caller (P6A's routes, and the Live and Cameras callbacks) decides what opens next. The troubleshooter pill on a failed test appears only when a troubleshooter callback is given (batch PH4 supplies it); no dead button exists before then.
6. **Connection test** runs the real tester with live progress and shows the plain-language diagnosis and suggestions. Unknown suggestion keys are dropped, never shown raw. Any edit of an address field clears the old result.
7. **Import and export** use the existing services. Export shares the credential-free file through the share sheet. Import shows a preview (new or already saved per camera, unreadable entries counted), asks skip, replace or keep both only when a saved camera matches, and reports the outcome. The camera list is reloaded afterwards because the importer writes through the repository.
8. **`AppSectionTitle`** (new, in `app_section.dart`): a section header with no card under it, because an `AppSection` with no rows draws an empty bordered box, which the specification calls a bug. Section headers are upper-cased where the script has case, so tests look for the upper-case text.
9. **Test hooks.** `AppOverrides` gained `connectionTester` and `fileTransfer` (the field is now typed by `FileTransferContract`). `FakeProbes` moved to `test/support`.
10. **Tests.** 990 pass: form rules, camera edit (validation, save with the password in the vault, paste, discovery prefill, edit, connection test and troubleshooter pill, type change), brand picker, discovery (results, nothing found, refused permission), import and export.

**Not yet proven on a device:** the paste heuristic on a real keyboard (a jump of more than eight characters counts as a paste), the soft keyboard types, and how the long form looks at 200 and 310 percent text. The discovery screen has never run against a real network.

## Settings and lifecycle screens (batch P5C)

1. **Screens:** `settings_screen` (the Settings tab), `appearance_screen`, `language_screen`, `upgrade_screen`, `onboarding_screen`, `local_network_rationale_screen`, `about_screen`, `licenses_screen` (list and detail), `fatal_error_screen`, plus `support/feedback.dart`. All text is in `app_en.arb` (277 strings so far).
2. **Owner decisions (Nov 24):** Privacy, Terms and Support-website rows are not in Settings yet, because the website is not hosted and a row that opens nothing is a dead button. They arrive in P7C with the real URLs. Feedback opens a mail to `stmakarios@gmail.com`.
3. **Help row.** `SettingsScreen` takes an optional `onOpenHelp`; the row is drawn only when it is given (PH4 and P6A wire it).
4. **Mail.** `LinkContract` and `LinkService` (url_launcher, mail only; Help and Settings contain no outbound web links). The mail body is cut at 1,800 characters because mail apps truncate long links. Diagnostics are added only after a dialog that says what they hold; the existing diagnostics service already leaves out camera names and addresses (tested). The device model is recorded as "not recorded" because no device-info package is used.
5. **Version and build** on the About screen come from `AppProviders.appVersion` and `buildNumber`, which the bootstrap fills from the package info in P6A. The About screen does not name the store (the guard keeps store names inside the store seam).
6. **Delete all local data** asks first, then clears cameras, passwords, settings, onboarding, the purchase cache and the log. The toast afterwards is shown on an overlay taken before the wait (`AppToast.showOn`), not through a context held across the deletion.
7. **Transport** offers Automatic and TCP only (see P5B decision 4).
8. **Appearance** shows System, Light and Dark as small pictures drawn with each theme's own colors (`ThemePreviewCard`, new size token `themePreviewAspect`).
9. **Language** lists the 24 languages by native name with the system default first. Only English strings exist until P6B-P6G, so choosing another language changes direction and locale but text stays English until then.
10. **Upgrade** is never a gate: reached from Settings only, restore always visible, and loading, unavailable, failed and owned each say so in words. The buy button shows the store's own price.
11. **Onboarding** has three pages (what it does; your network and while it is open; start). The name shows on page 1 only. `onFinished` goes on to the local network explanation, whose `isNeeded(status)` is false where the system does not ask (Android). A refusal turns the screen into the way back to Settings.
12. **Licenses** are read from Flutter's `LicenseRegistry`, grouped by package, sorted, repeats dropped (`LicenseCollector`), shown in the app's own screens. The text is not selectable: Flutter's selectable text lives in the Material library.
13. **Tests:** 1,021 pass. One test needed the real event loop to turn during the delete-all call (futures created in the real zone); that is a property of the test environment, not of the screen.

**Not yet proven on a device:** the mail app hand-off, the store price and purchase flow, the rationale and the system permission prompt (iOS, no device), and how any of these look.

## Help section (batches PH1 to PH4)

1. **Public-IP lookup service (Part B, H1): `api.ipify.org` over HTTPS.** Plain-text answer, no key, no account. Chosen because it needs no sign-up and states no usage limit on its own pages. What I could not confirm: its privacy and logging practice (only secondary write-ups, not its own policy). The request is therefore built to carry nothing: no query, no cookies, no user-agent, no camera or personal data, and the answer is accepted only if it is a single IPv4 or IPv6 address. It runs only when the person presses the button. To disclose in the privacy policy, the Play data-safety form and the Apple privacy label (batch P7D), next to the flags fetch. Swapping the service is one constant (`PublicIpLookup.defaultEndpoint`).
2. **Content model.** `assets/help/help_structure.json` holds ids only (10 articles, 4 wizard paths, a 16-node troubleshooting tree, steps with copyable values, callouts and in-app targets). `assets/help/strings/help_en.json` holds all 118 visible strings under keys derived from the ids (`HelpCatalog.*Key`). `HelpCatalog.parse` rejects the whole structure on any broken reference (edge to a missing node, unknown target, missing article), so no screen meets one. A test requires English to have exactly the keys the structure needs, no more and no fewer; the same test will cover each language in P6B-P6G. A language file or key that is missing shows English (never a key).
3. **No outbound links.** Targets are `add_camera`, `find_cameras`, `diagnostics`, `troubleshooter`, `phone_settings` and `article:<id>`. A test scans the structure and every English string for `http`, `www.` and `mailto:`.
4. **Content written for accuracy, and hedged where it cannot be exact.** Router menu names (TP-Link, ASUS, Netgear, D-Link, Linksys, MikroTik, UniFi) are text only and the article says names change between models and firmware. Relay names appear as text only with no endorsement. The CGNAT range is 100.64.0.0/10. Default ports named: RTSP 554, WireGuard 51820/UDP, OpenVPN 1194/UDP. This is machine-written English: it needs a read by someone who knows routers before release.
5. **Hub.** Four cards plus the list of all articles in two groups. Same Wi-Fi opens the LAN article, Away from home opens the wizard, Troubleshoot and Diagnostics open their screens. The kill switch `helpContent` hides the wizard and diagnostics cards and shows a notice; the wizard and diagnostics screens also refuse to run if opened anyway.
6. **Wizard.** The four paths walk the steps of their article. Every step has "Test this step", which runs the real connection tester for a chosen saved camera with the address and port typed on the screen, so the person can test the way in on mobile data. An invalid address or port is explained before any test runs.
7. **Troubleshooter.** A pure engine (`TroubleshooterEngine`) walks the tree; a test walks every path and proves there are no loops and no dead ends.
8. **Diagnostics.** Five checks, each on its own button and none at start: this phone and gateway, a saved camera (the connection tester), name lookup, host and port (with time), and public address with a plain classification (public, private, shared by the provider, other) and the instruction to compare with the router. Results show technical values in the Mono face, left-to-right.
9. **Loading.** Help content is read when a Help screen first opens (`AppProviders.ensureHelp`), so it adds nothing to start-up. Language tags match the ARB suffixes (`es_419`, `zh_Hans`, `pt_BR`); any English locale reads the English file.
10. **Composition root.** New: `help`, `networkChecks`; test hooks `networkChecks`, `helpLoader`, `flagsSource`. Settings gets its Help row from `SettingsScreen(onOpenHelp: ...)`; the shell wires it in P6A with a `HelpActions` (add camera, find cameras).
11. **Tests:** 1,081 pass: catalog, strings, troubleshooter engine, address parsing and classification, public IP lookup (local server: no query, no user-agent, bad answers, timeouts), diagnostics service, help provider, and every Help screen.

**Not yet proven:** the real public-IP request over the internet, Help on a device, and the English wording by a human who knows routers.

## App shell (batch P6A)

1. **Files:** `lib/app/{app,bootstrap,routes,lifecycle_observer,launch_controller,boot_failure_app}.dart` and the real `lib/main.dart` (it replaces the P0 stub). `launch_controller` and `boot_failure_app` are two files beyond the specification.
2. **Host.** `RoehensApp` is a plain `WidgetsApp` (no Material). Above the navigator, in this order: `AppScope`, then inside the app's builder the text-scale clamp (up to 310 percent), `AppTokens` and the default text style, so menus, toasts and sheets read the tokens too. The theme follows System, Light or Dark; the cross-fade the specification asks for on theme change (200 ms) is **not** done yet. The script-aware line-height factor for non-Latin scripts is not applied yet either: both wait for P6B-P6G, when other languages exist.
3. **First-launch order (D6)** is a small state machine (`LaunchController`): onboarding, then the local network explanation where the system asks and it has not been seen, then the tracking prompt (once, only where it is undecided), then consent and the ads SDK. Ads never start earlier; a test proves consent is not touched during onboarding. A returning person skips straight to Live.
4. **Routes.** `AppRoutes` builds every place: add (with the troubleshooter pill on a failed test), edit, discovery (a tapped camera opens the form filled in; "by hand" opens it empty), Settings (with Help), and Help from the last onboarding page. There are no incoming deep links.
5. **Lifecycle.** Hidden or paused releases every player; resumed brings them back staggered. Inactive (a system dialog or permission prompt) does not. While the picture-in-picture window is open the pause is held and applied when it closes (D15). A system memory-pressure signal leaves one decoder for two minutes, the rest as posters (D3, `LiveSessions.onMemoryPressure`).
6. **Errors.** `main` installs the one global handler (Flutter, platform and zone errors). An unrecoverable error pushes the calm full-screen fallback over the app; Try again clears it. If the app cannot even create its providers, `BootFailureApp` shows Try again alone (it has nothing to report with).
7. **Version and build** come from `package_info_plus`, read in `bootstrap`; the video engine is initialized there. The flags URL is still unset, so no kill-switch request is made yet.
8. **CI.** `sqlite3` 3.7.0 (a test-only dependency through `sqflite_common_ffi`) started failing in CI because the native library it downloads no longer matches the hash that version expects. A `dependency_overrides` entry moves it to 3.9.2. It does not touch the app.
9. **Audit.** `bootstrap.dart` is treated like `main.dart`: start-up code that needs the real platform and is proven by running the app.
10. **Tests:** 1,099 pass. They start the whole app on fakes: first launch, returning person, the explanation, ads order, fatal fallback, lifecycle, memory pressure, boot failure, and navigation across Live, Cameras, Settings, Help, discovery, fullscreen and edit.

**Not yet proven:** everything on a device. This batch produces the first APK of the real app (checkpoint CP2).

## 29 Dec 2026: CP2 feedback, change batch N1-N4, website

- CP2 (first real APK) feedback led to N1-N4. N1 done: Live is home (Sora wordmark, Help/Cameras/Settings icons, second row), bottom bar removed, Cameras/Settings are pushed screens with a back arrow only, video released while covered.
- N2 (to do): Find cameras button on the add form; Same Wi-Fi and Away from home links; pasted address stays visible with password masked; Test connection secondary; "Try a sample" from a data file, hidden when empty.
- N3 (to do): tile long-press menu (Refresh, Fullscreen, Edit, Delete with warning); refresh all (6th icon); occasional hint; Connecting/Paused/Offline; 20 s first-picture timeout; whole picture, tiles fill space; all visible tiles play with a limit setting; banner sizing. First find why 9 MJPEG tiles played: the planner counts each as 1 decoder.
- N4 (to do): drag reorder from a handle (buttons stay); replay introduction in Settings; profile APK mode; Help spacing check.
- Help: the title "Same Wi-Fi" stays; its sub-line is "Set up on your home network". Cards, headers, icons unchanged.
- Samples: no third-party cameras in the app. Owner chose a still test picture on our own site (website/sample/snapshot.jpg).
- Website (part of P7C, brought forward): static Cloudflare Worker from website/ via wrangler.jsonc. No API token needed. Includes privacy, terms, support, config/flags.json.
- After the site URL is known: set the flags URL, add Privacy/Terms/Support rows, wire the sample. Snapshot cameras build http:// only and reject https, so verify plain HTTP on the site or add https support.

## 29 Dec 2026 (later): HTTPS and the moving sample camera
- MJPEG and snapshot cameras accept https:// (Camera.secure, migration m002_camera_secure; R2's event migration becomes m003). Valid certificates only: self-signed trust is not built yet.
- rtsps:// is still rejected. The Android libmpv default flavor enables tls, so it may work; untested, and the RTSP probe has no TLS yet.
- Sample camera: worker/ serves /sample/stream.mjpg (MJPEG, 4 fps, ends after 60 s) and /sample/snapshot.jpg. Free-plan CPU fit must be confirmed on the deployed site. No RTSP sample: Workers cannot serve RTSP.

## N2 done (29 Dec 2026)
Find cameras button and Same Wi-Fi / Away from home chips on the add form; pasted address stays with the password masked; Test connection is secondary; samples and https done earlier. CI: 1108 tests (commit 35c28df). Not seen on a device. Next: rtsps and self-signed certificates, then N3, N4, verification. APK only when the owner asks.

## rtsps and self-signed certificates (29 Dec 2026)
- rtsps:// accepted (port 322). mpv verifies no certificate by default in this build, so the probe does not either; the switch label says identity is not checked. Player behaviour is from the mpv manual, not tested on a phone.
- https with a self-signed certificate: a failed test shows the SHA-256 fingerprint and a Trust button. Stored per camera (certPin, m003; R2 events migration becomes m004), stripped on export and import. MJPEG, snapshot and HTTP probe honour it. ONVIF over https is not covered.

## N3 (29 Dec 2026)
- Why tiles past the limit looked live: snapshot cameras cost no decoder and held MJPEG tiles refresh a still every 5 s (from code; not matched to the screenshots).
- Tile press-and-hold menu, refresh all (row icon), occasional tip, Connecting/Paused words, 20 s first-picture timeout, tiles 16:9 to 4:3 with the whole picture, all visible tiles play by default (Settings can limit), message under memory pressure, surface colour behind the banner (needs a device check).

## N4 (29 Dec 2026)
Drag to reorder from a handle (buttons stay), "Show the introduction again" in Settings, debug/profile choice on android_debug (profile build not yet run). Help lists already have bottom padding; unchanged. Next: verification (emulator tests on the real app, tile menu and timeout tests, emulator_check, full_check).

## 30 Dec 2026: space, banner, heat note
One or two cameras stack at full width on an upright phone (owner approved). The banner view takes the ad size inside a fixed-height slot. Note on layouts of 9+. Tests for find-from-form, grid shapes and drag scrolling.

## 31 Dec 2026
- Homepage picture and app sample use one CC0 photo (Wikimedia Commons, "Aigantighe Art Gallery - 08 - House and driveway"). Homepage motion is CSS with a pause button and makes no Worker request. Owner chose the photo.
- Away from home: the test appears only on steps after which the camera should be reachable; every step says the setup is outside Roehens.

## 31 Dec 2026: test signing, sample rate
android_debug signs with a dedicated test key (secrets TEST_KEYSTORE_*; the upload key is not used), so later test APKs install over each other. Sample stream is 2 fps.
