<p align="center">
  <img src="site/public/app-icon.svg" width="112" height="112" alt="Desk Setup Switcher app icon">
</p>

<h1 align="center">Desk Setup Switcher</h1>

<p align="center"><strong>Bring your desk back, deliberately.</strong></p>

<p align="center">
  Move between desks without rebuilding your Mac setup.<br>
  Save sound and keyboard settings as local profiles, preview every proposed change, and apply only when you are ready.
</p>

<p align="center">
  <a href="https://github.com/GGULBAE/desk-setup-switcher/actions/workflows/ci.yml"><img src="https://github.com/GGULBAE/desk-setup-switcher/actions/workflows/ci.yml/badge.svg" alt="CI status"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-2f6feb" alt="MIT License"></a>
  <img src="https://img.shields.io/badge/data-local%20only-1f883d" alt="Data stays local">
</p>

<p align="center">
  <a href="https://ggulbae.github.io/desk-setup-switcher/">Project site</a> ·
  <a href="docs/guides/USER-GUIDE.md">English guide</a> ·
  <a href="docs/guides/USER-GUIDE.ko.md">한국어 가이드</a> ·
  <a href="docs/SUPPORT-MATRIX.md">Support matrix</a>
</p>

Desk Setup Switcher is a macOS menu-bar app for people who use the same Mac at different desks. Capture the setup that works at home, the office, or a studio, then return to it without hunting through System Settings each time.

> [!IMPORTANT]
> **The project site is public, but there is no supported public download yet.** The [GitHub Pages site](https://ggulbae.github.io/desk-setup-switcher/) is an informational holding page, not an app release. The first supported build is planned as a free, Developer ID-unsigned DMG on [GitHub Releases](https://github.com/GGULBAE/desk-setup-switcher/releases) after the [public-beta completion gates](docs/COMPLETION-CRITERIA.md) pass. Local builds and ordinary CI artifacts are unsupported.

## See the whole flow

<table>
  <tr>
    <td width="50%"><img src="site/public/gallery/01-capture.png" alt="Step 1: capture the Display and Sound setup shown in this synthetic pre-Keyboard product snapshot without changing the Mac"></td>
    <td width="50%"><img src="site/public/gallery/02-edit-display.png" alt="Step 2: edit the main display and resolution in a local profile"></td>
  </tr>
  <tr>
    <td width="50%"><img src="site/public/gallery/03-edit-sound.png" alt="Step 3: edit output and input devices, volume, and output mute"></td>
    <td width="50%"><img src="site/public/gallery/04-review.png" alt="Step 4: review two planned sound changes before the separate Apply action"></td>
  </tr>
</table>

<p align="center">
  <a href="site/public/demo/desk-setup-switcher.mp4">Watch the 40-second silent product tour</a> ·
  <a href="site/public/demo/captions.en.vtt">English captions</a> ·
  <a href="site/public/demo/captions.ko.vtt">한국어 자막</a>
</p>

<p align="center"><sub>Historical exact-commit synthetic Display/Sound product data captured before the Keyboard surface was added and before Display was retired from the current profile workflow. No personal device identifiers, live Capture, Apply, or hardware changes.</sub></p>

## One Mac, more than one desk

Changing desks often means repeating the same small decisions: select the right speakers or microphone, reset their levels, and restore keyboard repeat preferences.

Desk Setup Switcher keeps those choices together in a named profile, so every change begins with a clear plan instead of guesswork.

## Why Desk Setup Switcher?

| Product value | What you get |
| --- | --- |
| **Less setup repetition** | Keep the sound and keyboard choices for each desk together in one named profile. |
| **Control before convenience** | See the exact plan, unavailable items, and risks before anything changes. Profiles never switch automatically. |
| **A deliberately narrow scope** | Only the seven visible Sound and Keyboard settings can be captured or applied. |
| **Privacy by architecture** | No account, cloud sync, app-owned server, telemetry, analytics, advertising, or automatic/background profile switching. |

## Capture. Review. Get back to work.

1. **Capture** reads the current Sound and Keyboard values into a local profile. It changes nothing.
2. **Edit** gives the setup a useful name. Use **Add Setting** to choose what to change. Remove an item to exclude it while keeping its saved value.
3. **Review & Apply** shows proposed changes and omissions. Only a separate confirmation starts the change.

Use the review checkboxes to choose what to change this time. The app updates the plan and selected count. Clearing a device also skips the controls tied to it. The saved profile's values and inclusion settings stay the same.

For a verified apply result, **Undo Last Apply** previews what can be restored. The app checks that each setting still matches the state confirmed after Apply. The undo is available for the latest eligible apply in the current app session.

If a saved audio device is unavailable, choose a connected input or output device for that review, or reconnect the saved device and select **Review Again**. The preview recalculates changes and omissions for that device. A changed device plan requires another confirmation.

The requested [v0.0.10 development preview](https://github.com/GGULBAE/desk-setup-switcher/releases/tag/v0.0.10) delivers the DMG and checksum separately from the planned supported v0.1.0 beta. See its notes for unsigned-installation and verification limits. The [delivery dependency preflight](docs/DEPENDENCY-REFRESH-2026-11-13.md) records the pinned security updates and verification.

## One profile, seven setting types

| Sound output | Sound input | Keyboard |
| --- | --- | --- |
| Output device | Input device | Key repeat speed |
| Output volume | Input volume | Repeat delay |
| Output mute |  |  |

That is the complete current product scope. Display settings, keyboard brightness, pointer speed, natural scrolling, standard-function-key behavior, Network settings and automatic switching are not current features. Older profile JSON can retain those values for compatibility, but Capture and Apply keep them dormant.

The [selective-settings UI audit](docs/UI-SELECTIVE-SETTINGS-AUDIT-2026-11-13.md) records the layout changes, screenshots, and mock/hardware verification boundary. Full non-live `make verify` and `git diff --check` pass for the 2026-11-13 working tree, including universal Debug/Release builds, static analysis, and local DMG verification; this does not establish hardware support.

## Designed to earn trust

- Capture is read-only, and Apply always starts with a visible plan and explicit confirmation.
- Only settings listed in the profile are applied. You can change volume while keeping the current device by leaving the device out of the list.
- Save/load, import/export, and recapture preserve explicit exclusions. A first Capture includes readable values; no missing value is invented.
- The app reads current state again immediately before execution. If the plan changed, it applies nothing and returns to review.
- Hidden legacy Display and Keyboard values are normalized out before planning, including in Force mode.
- Results distinguish applied, skipped, failed, rolled-back, rollback-failed, and unverified outcomes.
- Selecting an audio input device does not record audio or require microphone access.

Profiles, backups, and diagnostics stay on the Mac. Exports can contain device labels and stable identifiers, so review them before sharing. See the [privacy policy](docs/PRIVACY.md) for the complete boundary.

## Current beta status

The `0.1.0` beta candidate adds direct profile editing, current-match indicators in the menu bar, and compact App Settings and About sheets. It reads earlier profile schemas and keeps imported linked settings with their profiles. See the [candidate release notes](docs/releases/v0.1.0.md) and [profile format](docs/PROFILE-SCHEMA.md).

- The bilingual project site is approved for public GitHub Pages hosting while its release state remains `holding`; it provides no app download or installation instructions.
- The initial public-beta target is Apple Silicon on macOS 14 Sonoma. Exact release-candidate lifecycle evidence is still required before that becomes a supported public claim.
- Current-source Sound Capture and device discovery have read-only hardware evidence. Keyboard Capture now reads the active HID repeat values; Apply and rollback update and confirm both the saved global preferences and active HID values. A read-only investigation found those layers could disagree in the installed 0.0.9 build, whose preference-only success check did not establish live effect. See the [keyboard runtime fix](docs/KEYBOARD-RUNTIME-APPLY-2026-11-14.md). Apply and rollback have deterministic mock evidence. On 2026-11-15 a user reported that keyboard repeat changes worked after installing the corrected local build; this manual user report does not establish hardware rollback or the supported macOS 14 lifecycle. The Keyboard editor uses macOS-aligned discrete **Slow → Fast** and **Long → Short** axes instead of raw preference numbers. Native key-repeat **Off** is a separate runtime threshold state and is not exposed until it can be captured, persisted, read back, and rolled back safely; the slowest enabled value is never mislabeled as Off. Key repeat speed and repeat delay use experimental undocumented preference keys. Display settings and keyboard brightness are legacy profile data only: their values are preserved for format compatibility but are never captured, edited, or applied.
- The corrected local universal build was reinstalled and launched on 2026-11-14 with both profile files and app-owned preferences byte-identical. See the [installation record](docs/KEYBOARD-RUNTIME-APPLY-2026-11-14.md#user-requested-local-reinstall--2026-11-14). This establishes installation/startup preservation; keyboard Apply and hardware rollback remain unverified.
- A user-authorized 2026-09-15 local Apple Silicon build of the current Keyboard source was reinstalled and launched with both profile files unchanged. This is startup evidence for an `arm64` development bundle, not universal-package, supported-release, or Keyboard hardware evidence; see the [reinstall record](docs/KEYBOARD-REINSTALL-2026-09-15.md).
- The app release remains on hold until the documented lifecycle, external-beta, and release-publication gates pass.

For the evidence behind each statement, see the [support matrix](docs/SUPPORT-MATRIX.md) and [completion ledger](docs/COMPLETION-CRITERIA.md).

## Follow the public beta

- Visit the [project site](https://ggulbae.github.io/desk-setup-switcher/), follow the [repository](https://github.com/GGULBAE/desk-setup-switcher), and check [GitHub Releases](https://github.com/GGULBAE/desk-setup-switcher/releases) for launch updates.
- Read the [distribution guide](docs/DISTRIBUTION.md) before installing an unsigned beta.
- Use [GitHub Issues](https://github.com/GGULBAE/desk-setup-switcher/issues) for non-sensitive feedback and [SECURITY.md](SECURITY.md) for security reports.

## Build from source

Contributors need full Xcode and a Swift 6.1-or-later toolchain.

```sh
git clone https://github.com/GGULBAE/desk-setup-switcher.git
cd desk-setup-switcher
make verify
```

`make verify` is the canonical non-live gate. It does not mutate display, audio, network, mouse, or keyboard settings. See [CONTRIBUTING.md](CONTRIBUTING.md) for the development workflow.

Release-tooling verification runs all 15 original policy/mock suites plus CI gate regressions in up to four isolated processes. Every original suite, assertion, and failure gate is retained; each worker has its own log and temporary directory. Use `DESK_SETUP_RELEASE_TEST_JOBS=1 make test-release-tooling` for serial reproduction, or set an integer from 1 to 8 to bound concurrency. Runner regressions also check failure propagation and interruption cleanup. See the [CI timing and coverage record](docs/CI-RELEASE-TEST-PARALLELISM-2026-11-15.md).

`make verify-ci` runs the complete `make verify` and `make audit-public-release` commands concurrently and succeeds only when both checks and their source anchors pass. CI retains its two required job names and uploads the same package only after this combined gate succeeds. Pull requests verify the merge source while auditing a separate, full-history checkout pinned to the original PR head; the head commit is checked before and after execution. Local use audits the current checkout. The history audit retains every privacy check and tests bounded Git batch transport to prevent pipe-capacity deadlocks. See the [public-history concurrency and approval record](docs/CI-PUBLIC-HISTORY-PARALLELISM-2026-11-15.md).

## Documentation

- **Use the app:** [English guide](docs/guides/USER-GUIDE.md) · [한국어 가이드](docs/guides/USER-GUIDE.ko.md) · [Support](SUPPORT.md)
- **Understand the boundaries:** [Privacy](docs/PRIVACY.md) · [Support matrix](docs/SUPPORT-MATRIX.md) · [Product scope](docs/PRODUCT.md)
- **Build or integrate:** [Profile JSON schema](docs/PROFILE-SCHEMA.md) · [Architecture](docs/ARCHITECTURE.md) · [Adapter contract](docs/ADAPTER-CONTRACT.md)
- **Track publication:** [GitHub Pages policy](docs/GITHUB-PAGES-PUBLICATION.md) · [Distribution gates](docs/DISTRIBUTION.md) · [External-beta report contract](docs/EXTERNAL-BETA-REPORT-TEMPLATE.md) · [Completion ledger](docs/COMPLETION-CRITERIA.md)

## Open source

Desk Setup Switcher is available under the [MIT License](LICENSE). Contributions are welcome—start with [CONTRIBUTING.md](CONTRIBUTING.md) and the [Code of Conduct](CODE_OF_CONDUCT.md).
