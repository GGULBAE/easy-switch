# Easy Switch user guide

[한국어](USER-GUIDE.ko.md) · [Guide index](README.md)

Easy Switch saves selected sound and keyboard settings as local profiles. Nothing is applied automatically. The normal flow is **Capture → Edit → Review & Apply**.

## Edit settings inside each profile

1. Select or create a profile in **Manage Profiles**. Use **Add Setting** to add only the items this profile should change.
2. Edit values directly. Each row's minus button can exclude the item while retaining its saved value. Save or press `Command-S`; **Revert Changes** restores the saved profile.
3. Existing profiles created with shared settings open in this same editor with their current values. Saving one makes its values independent; other profiles are unaffected. New profiles, captures and duplicates are also independent.
4. Saving a profile does not change the Mac. Use **Review & Apply** and the separate confirmation to apply it.

Older linked settings stay in the file when you open a profile. Keep a pre-upgrade export or backup if you need to return to an app that reads schema 1.


Use the **Manage Profiles**, **Settings**, and **About** tabs at the top of the window. Switching tabs keeps the window size and any unsaved edits. Settings contains launch at login, menu bar appearance and diagnostics.

Under **Settings → Menu Bar**, **Show profile name in the menu bar** is on by default. Turn it off to keep just the icon. Hover over the icon to see the name. This choice persists on this Mac across launches.

In **About**, select the version line under Easy Switch and press ⌘C to copy it. Starting with build 3, it includes the build number and, for beta releases, the beta number.

The sidebar exposes individual actions in three groups: create/duplicate/delete, reorder, and import/export. Export help and its save dialog explain that only saved profiles are exported; unsaved edits are not exported or automatically saved.

## Before you install

There is no supported public download yet. Repository and ordinary CI-generated DMGs are development evidence, not approved end-user releases. The planned public beta will deliberately use the same free, Developer ID-unsigned packaging class, but only the exact DMG and checksum attached to the approved versioned GitHub Release will be supported.

After `v0.1.0` is approved and published, the canonical download will be the project's [GitHub Releases page](https://github.com/GGULBAE/easy-switch/releases). The planned initial public-beta target is:

- Apple Silicon;
- a macOS 14 Sonoma deployment target, after the exact candidate passes the Sonoma lifecycle gate; and
- the Developer ID-unsigned, ad-hoc integrity-signed DMG attached to the published GitHub Release.

The included Intel slice is not an Intel support claim. Physical Intel installation and runtime testing have not passed. There is also no App Store release, in-app updater, or supported Homebrew installation yet.

On 2026-07-20, opt-in read-only tests passed the then-current Display, Audio, Network, Input, ConditionContext, and ApplyLivePreparation group/base paths on Apple Silicon/macOS 26.5.2. That historical run predates the current Keyboard surface and did not itemize its repeat or brightness fields. Current Keyboard capture/apply/rollback evidence is deterministic and mock-only; no live repeat or backlight mutation is verified. Read the [support matrix](../SUPPORT-MATRIX.md) before relying on a capability. This guide must not be read as hardware certification.

Keyboard behavior, accessibility names and values, and non-color state cues are maintained. Comprehensive assistive-technology certification is outside the initial beta scope.

## Install after the official release

1. Open the published GitHub Release and confirm that its notes identify it as the approved unsigned public beta, not an Actions artifact, third-party mirror, discontinued release, or affected release. A public beta may still carry GitHub's **Pre-release** badge.
2. Download the DMG and its published checksum from that same release. Confirm the SHA-256 matches the release record.
3. Open the DMG, drag **Easy Switch** to **Applications**, and eject the DMG.
4. Open the app from **Applications** once. Because the free release is not Developer ID signed or notarized, macOS is expected to block the unidentified developer.
5. Recheck the release URL and SHA-256. Then open **System Settings → Privacy & Security**, choose **Open Anyway**, and confirm. Do not disable Gatekeeper globally, run a quarantine-removal command, or continue when the checksum differs.
6. Look for the Easy Switch icon in the menu bar. The app is menu-bar-only, so it does not normally show a Dock icon or a main window at launch.

**Launch at login is off by default.** Enable it only if wanted in **Settings → App behavior**. The switch controls the requested setting. If macOS registration differs, the registration status and **Refresh Status** action appear directly below the switch; a failed registration also shows **Retry Registration**.

Registration is requested only when you turn the switch on or choose **Retry Registration**. Opening the app or refreshing status does not retry a missing registration, even if the saved preference is ON. Existing enabled registration continues to work. The app does not run `sfltool`; you do not need to grant that diagnostic tool Keychain access to use the app.

## One-minute workflow

1. **Capture:** Open the menu-bar item and choose **Capture Current Settings**. Capture reads the Mac and creates a new reviewable profile; it does not apply a change.
2. **Edit:** Choose **Edit** on the tray card, name the profile, review **Output**, **Input**, and **Keyboard**, then save.
3. **Review & Apply:** Choose **Review** on the tray card. Check every change and omission. Nothing changes until you explicitly choose **Apply Profile** or **Apply Available Settings** in the preview.

There is no timer, condition, or background rule that applies a profile automatically.

## 1. Capture

Open the menu-bar item and choose **Capture Current Settings**. On an empty first run, this is the single main action in the body. When profiles already exist, the single capture button is below the list.

Capture stores only the seven current settings when readable and applicable: output device/volume/mute, input device/volume, key repeat speed, and repeat delay. It does not capture display, network, or keyboard-brightness settings and does not require Location or Input Monitoring access. Older imported values outside this scope remain stored with inclusion off for compatibility and may appear in exported JSON.

## 2. Edit

Use the tray gear or `⌘,` to open **Manage Profiles**. Choose the pencil (**Edit**) beside a tray profile to open it in **Manage Profiles**. The trash icon on the same row opens inline deletion confirmation directly; Cancel/Escape leaves the profile unchanged.

- Give the profile a recognizable name. Click the icon beside the name to see each symbol and its label. A checkmark shows the current choice. Click a row or use the arrow keys and Return to choose. Escape closes the picker without changing the icon. Click **Save Profile** to keep the edit.
- **Settings this profile changes** lists only included items. Choose **Add Setting**, then edit its value. The row’s minus icon (**Remove from Profile**) excludes the item without erasing its saved value. Adding it again reuses that value. Items absent from the list stay unchanged. Existing selections survive recapture; there are no section switches or inclusion checkboxes.
- The available items are output device/volume/mute, input device/volume, and the two keyboard settings. **Keyboard** has exactly **Key repeat speed** and **Repeat delay**, shown as discrete **Slow → Fast** and **Long → Short** sliders instead of raw numbers. The speed slider starts at **Off**, followed by seven enabled steps. Off capture and apply are experimental on macOS 27.2.x. An Off profile keeps the configured delay and skips changing it for that apply. The editor groups sound controls by **Output** and **Input**. The **Output mute** switch turns muting on or off. Unmuting at 0% volume still produces silence. Remove the mute row to leave mute unchanged. Volume displays up to one decimal place. There is no Display, Advanced, or Network section. Only listed items are applied. A new Capture includes readable current repeat values; adding a Keyboard item opts it in. Missing values are never invented. Legacy display values, keyboard brightness, pointer speed, natural scrolling, standard-function-key behavior, old color, and network values remain dormant and are never applied.
- Key repeat speed and repeat delay are experimental because their macOS preference keys are undocumented.
- If a value is invalid, Save scrolls to the owning item before focusing it.
- The editor contains profile settings only. Itemized application results remain available after Apply.
- Save the profile. `⌘S` saves a valid dirty draft.

An unavailable saved target remains visible with a warning when possible. Reconnect the device, choose another available device, or review the available-settings plan before applying. Unsupported saved values stay visible when possible; they are not silently erased. Do not infer support from a value that is absent: unavailable new items are labeled in the Add Setting menu. Included saved items retain their warning and removal action even when unavailable.

If you switch profiles, import, apply, or quit with unsaved changes, the app asks you to save, discard, or cancel. A failed save keeps the draft intact. Capture creates a separate profile and does not silently replace an open draft.

## 3. Review & Apply

Tray keyboard summaries show saved target times, such as **Key repeat 400 ms · Repeat delay 500 ms**, using the same experimental 60Hz conversion as the adapter. They are targets, not measurements of the current Mac. Custom values retain their own rounded times; excluded items are omitted. Hover over a truncated summary to read it in full.

The tray groups **Matches Current Mac** first, using a checkmark and text; multiple profiles may match. Other rows show included-setting summaries and **Review / Review Available Settings**. Pencil/trash icons expose Edit/Delete beside each profile name, with deletion confirmation. The gear opens Manage Profiles and the power button quits the app. The single read-only capture action is labeled below the list. Review opens a state-aware, read-only preview:

- **Ready:** all included applicable settings can be prepared when changes exist.
- **Partial:** some executable settings exist but other items will be omitted, blocked, unsupported, or unavailable.
- A matched profile needs no Apply action. Unavailable profiles retain status text/symbols and disabled review; actionable safety/progress reasons remain visible.

The review is read-only. Start with the summary counts, then scan each compact current → target card. Standard-width previews place the cards in two columns; narrow windows and accessibility text use one column. **Review details** groups omissions, validation issues, and rejected items; open it before applying an available-items plan. A blocking plan opens those details automatically.

A refreshed-plan warning remains visible when relevant. Review content and decision actions form one scroll sequence, but the standard two-change state fits without scrolling; reduced height, large text, or longer plans may require scrolling before the buttons become reachable. Escape cancels, while Return alone does not apply. Hardware verification limits remain documented in the support matrix instead of being repeated inside the preview.

- **Apply Profile** starts a complete plan.
- **Apply Available Settings** applies only the listed executable items. Use it only when every omission is expected.
- If the Mac changes after the review opens, the app applies nothing and presents a refreshed review. Review it again.
- A no-op profile has nothing to change and cannot be applied.

After execution, inspect the itemized result. An item can be succeeded, failed, skipped, unsupported, rolled back, rollback failed, or not verified. A success label requires read-back; if read-back is unavailable or the change still appears necessary, the item is **not verified**.

### Rollback

On a fatal failure, the transaction engine attempts supported completed steps in reverse order. Rollback is capability-specific and can itself fail; it is not a substitute for checking the itemized result and the current macOS settings. If a protected change or rollback behaves unsafely, restore the original value in macOS System Settings when possible and follow the current [SECURITY.md](../../SECURITY.md) instructions. Private vulnerability reporting is currently disabled; request a private channel without putting sensitive details in the initial contact or a public issue.

## Permissions and privacy

Easy Switch is local-only. It has no account, cloud sync, app-owned server, telemetry, analytics, ads, or automatic profile switching.

| Access | Why it may appear | If declined |
| --- | --- | --- |
| Location | Not needed for the current Sound/Keyboard Capture flow | Capture is available regardless of Location status |
| Microphone | Not used; choosing an audio input device does not record audio | No microphone permission should be needed |

Profiles and diagnostics stay under `~/Library/Application Support/Desk Setup Switcher/`. Imports are read from, and exports are written to, locations you select. The app does not store Wi-Fi passwords in profiles or logs; saved-network credentials remain managed by macOS.

See the [privacy policy](../PRIVACY.md) for the full local-data boundary.

## Import and export

Open **Settings → Profiles**. The icons below the profile list are New, Duplicate, Delete, Move Up, Move Down, Import and Export Saved Profiles, from left to right. Hover an icon to read its action name. Import uses the downward arrow; export uses the upward arrow.

### Export

1. Save any draft you want included.
2. Choose **Export Saved Profiles…**.
3. Choose a new local `.json` destination.

Export includes all saved profiles, not the current unsaved draft, and does not overwrite an existing destination. The JSON contains no passwords, but it can contain profile/device labels, SSIDs, network ranges, stable device identifiers, and exact legacy location conditions. Dormant or snapshot-only values can remain with inclusion off. Review and redact the file before sharing.

### Import

1. Choose **Import…** and select one local `.json` profile document.
2. Read the validation result and replacement count.
3. Confirm only if you intend to replace **all** local profiles. The app keeps a last-known-good backup.

Import is replacement, not merge. The app rejects invalid, oversized, unsafe, unsupported-newer-schema, and duplicate-ID documents before committing them. Older schema data may be migrated, but imported legacy conditions remain dormant and do not trigger or block the manual workflow. The format is for app interchange and recovery, not a stable automation API; see [Compatibility and versioning](../COMPATIBILITY.md).

## Diagnostics and support

For a Capture, readiness, storage, or Apply problem:

1. Open **Settings → Open Diagnostics…**.
2. Choose **Refresh** for recent redacted events. **Refresh Readiness** performs a read-only update of current facts.
3. Review the last result, last snapshot, readiness facts, and item-level status.
4. Choose **Clear Events…** to delete only the app's rotated diagnostic event files.

Diagnostics are local and no diagnostic is uploaded automatically. Diagnostic export is not implemented. Although stored events are redacted, the diagnostics screen and profile exports can still show current identifiers or user-selected values. Remove passwords, serial numbers, real SSIDs, exact locations, IP host portions, device UIDs, home paths, and unreviewed screenshots before asking for help.

Use [SUPPORT.md](../../SUPPORT.md) for public support and bug-report routes. For vulnerabilities, unsafe mutations, privacy leaks, exposed secrets, or rollback failures, follow the current [SECURITY.md](../../SECURITY.md) instructions. Its private-reporting prerequisite is not yet enabled, so request a private channel without disclosing details publicly.

## Troubleshooting

| Symptom | What to do |
| --- | --- |
| The app opened but no window appeared | Look for the menu-bar icon. The app is menu-bar-only by design. |
| Display or network settings are missing | Expected: profiles capture and apply only the seven Sound/Keyboard setting kinds. Legacy values are preserved with inclusion off. |
| Keyboard brightness is missing | Expected: keyboard brightness is legacy profile data only and is never captured, edited, or applied. |
| A profile is Partial or Unavailable | Choose **Edit**, inspect warning rows, reconnect the required device/service, or exclude an unavailable setting. If **Apply** is enabled, inspect the preview and proceed only when every omission is intentional. |
| Review shows no operation | The profile already matches the current readable state, or no included setting can be safely applied. Nothing needs to run. |
| Review refreshes instead of applying | The profile, capability, current value, or rollback evidence changed after the first review. This is a safety stop; inspect the new plan. |
| Profile storage shows an error | Use **Retry Loading** for a load failure or **Dismiss Error** after an ordinary failed operation. Do not edit managed files while the app is running. Restore through a reviewed export/import if needed. |
| A protected change is unusable | Choose **Revert Now** before the 15-second timer ends. Then confirm the original state in macOS System Settings and inspect the result. |
| The unsigned official DMG is blocked on first launch | This is expected. Confirm the canonical Release URL and SHA-256, then use **System Settings → Privacy & Security → Open Anyway** once. Never disable Gatekeeper globally or remove quarantine from the command line. |
| macOS reports that the app is damaged or the checksum differs | Stop. Delete the download and report the exact message without private data; do not create a security exception. |
| Launch at login was requested but is not enabled | Open **Settings**, read the status below the launch switch, approve it in macOS Login Items if prompted, then choose **Refresh Status** or **Retry Registration**. |

## Update

The app is now called **Easy Switch**. When updating from an older build named
**Desk Setup Switcher**, quit the older app and move its app bundle out of
Applications before adding **Easy Switch.app**. Your profiles and app preferences
stay in their existing locations.

The app does not check the network for updates. After a public release exists, obtain updates manually from the canonical GitHub Releases page. Never replace an existing app with an ordinary CI artifact or third-party mirror. Each new unsigned version may require the same one-time macOS trust decision. Export saved profiles first when a release note calls out profile migration or recovery risk.

## Uninstall and delete local data

Removing the app does not automatically delete profiles or diagnostics.

1. If enabled, turn off **Settings → Launch Easy Switch at login**. If a mismatch warning remains, choose **Refresh Status** and confirm the app is disabled in macOS Login Items before continuing.
2. From the menu-bar app, choose **Quit Easy Switch**.
3. Move **Easy Switch.app** from **Applications** to the Trash.
4. To delete profiles, backup/quarantine files, and diagnostics, open Finder's **Go → Go to Folder…** and remove `~/Library/Application Support/Desk Setup Switcher/`. Export anything you want to keep first.
5. For a full preference reset, also remove `~/Library/Preferences/dev.ggulae.desk-setup-switcher.plist` while the app is not running.
6. If Location access was granted, optionally disable Easy Switch in **System Settings → Privacy & Security → Location Services**.

Profile JSON files exported to other locations are not tracked or removed by the app; delete those separately if wanted. Empty the Trash only after confirming no exported profile is needed. The current app does not ask for or store Wi-Fi passwords, so removing its files does not remove credentials managed by macOS.
