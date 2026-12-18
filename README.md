<p align="center">
  <img src="site/public/brand-mark.svg" width="96" height="96" alt="Easy Switch">
</p>

<h1 align="center">Easy Switch</h1>

<p align="center">
  Switch your Mac settings whenever you need to. Save your settings as profiles and apply them from the menu bar.
</p>

<p align="center">
  필요할 때 Mac 설정을 쉽게 바꾸세요. 자주 쓰는 설정을 프로필로 저장하고 메뉴 막대에서 골라 적용할 수 있어요.
</p>

<p align="center">
  <a href="https://ggulbae.github.io/easy-switch/">Project site</a> ·
  <a href="docs/guides/USER-GUIDE.md">English guide</a> ·
  <a href="docs/guides/USER-GUIDE.ko.md">한국어 가이드</a> ·
  <a href="docs/SUPPORT-MATRIX.md">Support matrix</a>
</p>

> [!IMPORTANT]
> **The free v0.1.0 public beta is in preparation. There is no supported public download yet.** The [v0.0.10 development preview](https://github.com/GGULBAE/easy-switch/releases/tag/v0.0.10) is available for development testing. The beta will be listed on [GitHub Releases](https://github.com/GGULBAE/easy-switch/releases) once the [release checks](docs/DISTRIBUTION.md) pass.

## Switch between home and work

Save your speakers and preferred volume at home. In the office, use a headset microphone and a different key repeat speed. Give each setup its own profile, open it from the menu bar, and review the changes before applying.

<table>
<tr>
  <td width="25%" valign="top"><strong>Choose a profile</strong><br><img src="site/public/gallery/beta-menu-bar.png" alt="Menu bar showing the profile matching the current Mac and other available profiles"></td>
  <td width="38%" valign="top"><strong>Edit settings</strong><br><img src="site/public/gallery/beta-profile-editor.png" alt="Profile editor with output device, volume, and a key repeat speed slider"></td>
  <td width="37%" valign="top"><strong>Review changes</strong><br><img src="site/public/gallery/beta-apply-review.png" alt="Apply preview showing selected output volume and mute changes and their before and after values"></td>
</tr>
</table>

These screenshots show the v0.1.0 beta with example profiles.

The menu bar gear and `⌘,` open **Manage Profiles**. The pencil opens a specific profile. Switch between **Manage Profiles**, **Settings**, and **About** at the top of the same window without losing unsaved edits.

메뉴 막대의 톱니바퀴나 `⌘,`로 **프로필 관리**를 엽니다. 프로필 옆 연필을 누르면 해당 프로필을 바로 편집할 수 있습니다. 창 상단의 **프로필 관리 · 설정 · 정보** 탭을 오가도 저장하지 않은 편집 내용은 유지됩니다.

## One profile, seven setting types

| Sound output | Sound input | Keyboard |
| --- | --- | --- |
| Output device | Input device | Key repeat speed |
| Output volume | Input volume | Repeat delay |
| Output mute | | |

The output mute switch controls muting independently of volume. Off unmutes the device. Removing the mute row leaves the device’s mute state untouched. Volume is shown to one decimal place when needed.

The beta candidate can change only the items you select for the current apply. If a saved audio device is unavailable, choose a connected device for that apply or reconnect the saved one and review again. The latest verified apply in the current app session can be reviewed for undo.

Profiles and backups stay on the Mac. Capture is read-only, and Apply requires explicit confirmation. Keyboard repeat controls are experimental. See the [privacy policy](docs/PRIVACY.md) and [support matrix](docs/SUPPORT-MATRIX.md).

## Local beta candidate

**Settings → Menu Bar → Show profile name in the menu bar** is on by default. Turn it off to keep only the icon. Hover over the icon to check the name.

**설정 → 메뉴 막대 → 메뉴 막대에 프로필 이름 표시**는 기본으로 켜져 있습니다. 끄면 아이콘만 보이고, 마우스를 올리면 이름을 확인할 수 있습니다.

In **Manage Profiles**, click the icon beside the profile name. Each choice shows its icon and name, with a checkmark beside the current choice. Click **Save Profile** to keep the change.

**프로필 관리**에서 프로필 이름 왼쪽의 아이콘을 누르면 그림과 이름이 함께 표시됩니다. 현재 아이콘에는 체크 표시가 있습니다. 새 아이콘을 고른 뒤 **프로필 저장**을 누르세요.

Open **About** to see and copy the version, beta number and build number. The local revision shows **Version 0.1.0 Beta 2 (Build 5)**. The previously published Beta 2 DMG remains build 2.

**정보** 탭에서 버전과 베타 번호, 빌드 번호를 확인하고 복사할 수 있습니다. 이번 로컬 수정본은 **버전 0.1.0 베타 2 (빌드 5)**로 표시됩니다. 기존에 공개한 베타 2 DMG는 빌드 2입니다.

The menu bar panel grows or shrinks with its contents and scrolls within the available screen height. The profile editor groups Sound controls under Output and Input and includes an experimental key repeat Off option. In the apply result window, **Undo Last Apply** is on the left and **Close** is on the right.

The local installation preserved existing profiles and preferences. See the [support matrix](docs/SUPPORT-MATRIX.md) for hardware verification and the [release checks](docs/DISTRIBUTION.md) for public distribution.

## Help and support

- [User guide](docs/guides/USER-GUIDE.md) · [한국어 가이드](docs/guides/USER-GUIDE.ko.md)
- [Get help or report a bug](SUPPORT.md) · [Report a security issue privately](SECURITY.md)
- [Support development on GitHub Sponsors](https://github.com/sponsors/GGULBAE)

## Build from source

Contributors need full Xcode and a Swift 6.1-or-later toolchain.

```sh
git clone https://github.com/GGULBAE/easy-switch.git easy-switch
cd easy-switch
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

Easy Switch is available under the [MIT License](LICENSE). Contributions are welcome—start with [CONTRIBUTING.md](CONTRIBUTING.md) and the [Code of Conduct](CODE_OF_CONDUCT.md).
