# Roadmap

## 0.1.0 Beta 3 — 2026-12-18

Build 6 brings version identification, the labeled icon picker and menu bar name preferences into one development prerelease. The gear and `⌘,` open Manage Profiles. Keep the supported release and its hardware checks separate.

## Menu bar profile names — 2026-12-18

Build 5 shows profile names by default and remembers the switch on this Mac. The gear always opens Manage Profiles. Verify the status item width change with the installed app before release.

## Profile icon selection — 2026-12-18

Build 4 uses the icon beside the name as the single entry point. The picker shows each symbol with its name and marks the current choice. Check keyboard focus and VoiceOver in the installed app before release.

## Build identification — 2026-12-18

Use a new build number for each distributed revision. Set the optional beta number before packaging and remove it for stable builds. Check the About label against the intended release before publishing. The existing Beta 2 download remains build 2.

## Settings navigation and profile values — 2026-12-18

Use one persistent window with Manage Profiles, Settings and About tabs. Keep diagnostics available from Settings. The gear opens Manage Profiles and the pencil opens the selected profile. Show mute explicitly and retain fractional volume precision across the editor, menu bar and review. Check keyboard focus on the installed build before release.

## Local development baseline — 2026-12-10

Use the behavior from the installed 0.1.0 build 2 as the local development baseline, including selected changes for one apply, audio device recovery, experimental repeat Off, popover resizing and the updated undo footer. The public beta gates remain open in the [distribution checklist](DISTRIBUTION.md).

## Easy Switch branding — 2026-12-04

Use Easy Switch in the app, its build products, and the bilingual README and
landing page. The update keeps the existing bundle identifier, settings
domain, and local profile directory so it can open data from earlier builds.

## Menu bar panel height — 2026-12-04

Fit the attached popover to its header and scroll content after layout. An open panel can grow and shrink as profiles, status messages, or inline confirmations change. Keep the same width, menu bar anchor, and scroll and focus requests. Cap the height to the available screen space.

## Profile editor and repeat Off

The candidate editor groups Output and Input and preserves item-level selection. The repeat-speed slider adds an Off profile value. macOS 27.2.x capture and apply use the observed active threshold convention. Native read-only observation, simulated transitions and coupled undo are separate from hardware write verification.

## v0.1.0 beta candidate — 2026-12-03

Prepare the unsigned free beta with direct per-profile editing, a current-match menu bar list, and access to app settings and information. Keep compatibility with schema-2 profiles from earlier development builds and migrate schemas 0 and 1. Use the [distribution checklist](DISTRIBUTION.md) for the exact artifact and Apple Silicon/Sonoma lifecycle before public release.

## Audio device selection in apply review

An unavailable saved input or output can now open an apply review even without an executable operation. The user can choose a connected temporary device, reconnect and review again, or reopen the profile from a partial audio result. Confirmation rechecks the device and its plan. Keep temporary choices in the review request and reuse the stored profile for the next review.

## One-time selection in apply review

Applicable changes start selected. Checkboxes recalculate the plan and count for this review, with a reason for device-dependent controls omitted when a device change is unchecked. An empty selection cannot apply, and a changed preflight requires fresh confirmation. Cancellation or a new review starts from the saved configuration. Mock tests exercise the scoped planner, result read-back, persistence and export. Installed interaction and hardware remain separate checks.

## Last apply undo

In the result window, **Undo Last Apply** is at the bottom left and **Close** is on the right. The footer shows actions only.

The result window offers a read-only undo review for the most recent eligible apply in the app session. It restores only confirmed changes with a known prior value. It rechecks the current device or preference state, groups device switches with their dependent controls, and reports the outcome of each item. The undo record is consumed by the next apply or by executing the restore.

Primary display selection has a separate prerequisite. The first supported configuration calls for two extended displays and an Apple Silicon Sonoma hardware test of temporary application, confirmation, and restoration. The current Mac reports one active display on macOS 27.2.1, so the prerequisite is open.

## Parallel public-history audit with unchanged approvals — 2026-11-15

Run complete app verification and the full public-history audit concurrently inside the existing macOS app job. Preserve both required job names, all original checks, permissions/triggers/timeouts, PR exact-head full-history auditing, and the artifact upload gate. Pin and recheck both source commits before allowing success; keep the PR audit checkout isolated under `.build`. Add real-process source, failure, interruption, and approval regressions, and compare exact-source full CI with the preceding 38m44s run. See the [implementation and verification record](CI-PUBLIC-HISTORY-PARALLELISM-2026-11-15.md).

The first hosted run timed out while the audit batch pipes waited, after complete app verification passed. Preserve all checks and the 60-minute gate while changing only the two Git batch readers to drain one response per request. Add four deterministic real-Git transport assertions alongside the unchanged 42 audit fixtures, then repeat full verification and exact-source CI.

Corrected full local app/audit verification, README/public-surface checks, and dependency advisory checks passed; exact-source hosted CI is still required before completion.

## Preserve coverage while shortening CI — 2026-11-15

Run the existing 15 independent release policy/mock suites through a bounded process pool (default four, configurable 1–8). Keep every assertion, the original 270 shell checks, all app/build/package/public-history/site gates, and native popover isolation. Fourteen suite files remain byte-identical; three fresh-observation fixtures in the collector suite now refresh issuance/expiry metadata consistently so longer execution cannot invalidate otherwise fresh test data. The production 900-second issuance-capture limit remains unchanged. Add real-process regressions for bounded overlap, serial/parallel failure equivalence, isolated output/TMPDIR, spawn failure, signals, and child cleanup. Measure the exact-source CI against the preceding roughly 59-minute run. See the [scope, coverage inventory, and timing record](CI-RELEASE-TEST-PARALLELISM-2026-11-15.md).

## Keyboard repeat development update — 2026-11-15

Deliver the existing runtime-repeat correction as **v0.0.10/build 2**, a new development prerelease containing only the universal DMG and checksum. The app behavior is the same correction installed locally from `bc994f8`; no new settings or automatic switching are added. The user reported that keyboard changes now work after reinstalling the corrected build. Record that as a manual user report, distinct from agent-run hardware tests, rollback, and the supported Sonoma lifecycle. Existing v0.0.9 assets and tags remain intact. Exact-source CI, privacy/history and public-copy audits, package inspection, and public download comparison gate delivery. See [release notes](releases/0.0.10.md).

## Keyboard repeat runtime application — 2026-11-14

Correct the preference-only success path: Capture reads active HID repeat timing, and explicit Apply writes and confirms both CFPreferences and public IOHID runtime parameters. Session-only rollback records preserve the saved key (including its absence) independently from the exact active nanoseconds. A saved value already matching the profile cannot suppress a required runtime change. Unreadable runtime values and legacy snapshots without paired rollback evidence omit that control without guessing. Native Off and retired fields remain excluded. See the [implementation and verification record](KEYBOARD-RUNTIME-APPLY-2026-11-14.md). The full non-live `make verify`, 387 Swift tests, native popover, opt-in read-only Input snapshot, and `git diff --check` passed; no live mutation or public release is claimed. The subsequent local reinstall is recorded below.

The user-requested 2026-11-14 local reinstall subsequently launched the corrected universal app from `/Applications`; both profile files and app-owned preferences remained byte-identical. The signed DMG/installed executable digest is `0d9e6b65…`; the earlier `62bd0748…` evidence is the unsigned package-build digest. The [fix record](KEYBOARD-RUNTIME-APPLY-2026-11-14.md#user-requested-local-reinstall--2026-11-14) distinguishes them. Hardware Apply/rollback, public asset replacement, and push were not performed.

## Selective settings and consistent editor — 2026-11-13

The editor has three equal-width sections: **Sound Output**, **Sound Input**, and **Keyboard**. Each section has an On/Off switch; each field has an inclusion checkbox. Off sections retain their values and collapse to a short “not applied” state. Turning a section on selects its populated values, after which individual fields may be excluded. A single vertical editor scroll area, aligned field/control columns, a large-text vertical fallback, and a readable native segmented Settings picker replace uneven control widths and clipped tab names. Display remains excluded from Capture, editing, and Apply.

Explicit leaf flags now survive normalization, save/load, import/export, and recapture. A first Capture selects readable supported values; recapturing an existing populated draft refreshes values while preserving all seven inclusion flags, including an all-off profile. With device switching off, selected volume/mute controls target the current default device. An all-off profile produces no operations in either apply mode.

Verification status: the 2026-11-13 working tree passes full non-live `make verify` and `git diff --check`, including native popover, both-architecture Debug/Release builds, static analysis, and local DMG verification. Mock/offscreen evidence does not establish hardware behavior. No live device mutation, installation, or deployment is part of this change. Earlier dated inclusion-control and flat-layout notes describe their historical builds and are superseded by this section.


## Display retirement and flatter profile editor — 2026-09-17

Reduce the current profile allowlist from nine to seven kinds: **Sound** keeps output device, output volume, output mute, input device, and input volume; **Keyboard** keeps key repeat speed and repeat delay. Display data remains schema-compatible for import/export, but normalization forces every Display inclusion flag off, the visible-setting registry does not project it, and the normal live factory registers only Audio and Input adapters, so Capture and Apply cannot snapshot, plan, write, verify, or roll back Display. Remove Display from the editor, remove the redundant Sound heading and Output/Input container boxes, retain the Output/Input headings, and place the mute switch at the trailing edge. No live setting mutation is part of this milestone.

Deterministic verification must cover the seven-kind registry, dormant legacy Display round-trip, zero Display adapter invocation in normal and force modes, Audio/Input-only live construction, the flat vertical layout, localization/public copy, and `git diff --check`. The pre-existing lower-level Display adapter remains compatibility/regression code and does not form part of the current profile workflow.

The Keyboard-brightness milestone below remains exact historical evidence for the superseded nine-setting build.

## Keyboard brightness retirement and unified editor — 2026-09-17

Reduce the current profile allowlist from ten to nine kinds by making keyboard brightness schema-compatible dormant data: preserve its legacy JSON value, force inclusion off at every normalization boundary, and remove its live snapshot, permission, capture, visible-registry, plan, Apply, verification, rollback, and UI paths. Keyboard now exposes exactly **Key repeat speed** and **Repeat delay**. Replace the profile editor's internal rail/segmented navigation with one vertically scrolling **Display**, **Sound**, and **Keyboard** page, and raise the initial Settings height to 700 points while preserving its resizable 680×480 minimum. Deterministic tests must prove that legacy brightness values round-trip but never become operations and that only the nine editable kinds cross Capture and Apply boundaries. No live setting mutation is part of this milestone.

Commit `ce58e61` records the implementation. Exact-commit fallback verification passed 373 Swift Testing cases in 41 suites with two opt-in live skips, the isolated native-popover XCTest, SwiftPM Release with warnings as errors, and every public-surface variant. The user-authorized [local reinstall](KEYBOARD-BRIGHTNESS-RETIREMENT-REINSTALL-2026-09-17.md) launched that exact source from `/Applications`, preserved both profile files byte-for-byte, and showed zero visible app-owned windows after startup. The unaccepted Xcode license still blocks canonical `make verify` and the universal package path; no Capture, Apply, permission request, or live setting mutation was run.

This milestone is superseded by the seven-setting Display-retirement milestone above. The 2026-09-15 milestone below remains exact historical evidence for the superseded three-control build.

## Historical Keyboard profile settings — 2026-09-15

Expand the current profile surface from seven Display/Sound settings to ten settings across **Display**, **Sound**, and **Keyboard**. Keyboard exposes exactly **Key repeat speed**, **Repeat delay**, and **Keyboard brightness** for read-only Capture, direct editing, explicit preview, Apply, immediate read-back, and rollback. The editor presents the enabled native repeat steps as discrete **Slow → Fast** and **Long → Short** axes and brightness as **Dim → Bright**, without exposing raw preference numbers. Native repeat **Off** is a distinct runtime threshold state; this milestone does not expose it or mislabel the slowest enabled value because the current CFPreferences contract cannot safely capture, persist, read back, and roll it back. Key repeat speed and repeat delay remain experimental because they use undocumented preference keys. Keyboard brightness is experimental on macOS 15 or later and participates only when Input Monitoring access has already been granted and public CoreHID discovers exactly one compatible backlight element from a built-in HID device that is both readable and writable. Background snapshots check Input Monitoring status without requesting it; unsupported hardware, denial, and ambiguous discovery are nonfatal and do not block Display or Sound. Pointer speed, natural scrolling, and standard-function-key behavior remain dormant compatibility data and never enter the current Apply path. Deterministic mock and public-copy verification are required for this milestone; no live keyboard mutation or hardware verification is claimed.

Commit `95e2c63` records the implementation and deterministic evidence. Exact staged-source verification passed 378 Swift Testing cases and 202 XCTest cases with five explicit opt-in skips and zero failures, SwiftPM Release with warnings as errors, and every public-surface variant. The user-authorized [local reinstall and blank-window follow-up](KEYBOARD-REINSTALL-2026-09-15.md) launched that staged source from `/Applications` on Apple Silicon, preserved both profile files byte-for-byte, and reported zero visible app-owned windows after startup. Because the installed Xcode license is not accepted, this was an `arm64` SwiftPM development bundle rather than the canonical verified universal DMG; integrated `make verify`, distribution, installed Settings interaction, and Keyboard hardware gates remain open.

This milestone superseded the seven-setting current-scope descriptions in the 2026-09-07 through 2026-09-12 records. It is itself superseded by the nine-setting 2026-09-17 milestone above. Those dated records remain evidence for the source state and verification boundary they describe rather than statements of the current product.

## Public GitHub Pages holding site — 2026-09-12

Publish only the bilingual informational holding page at <https://ggulbae.github.io/easy-switch/>. Keep `site/release-publication.json` in `holding` with a null release URL, so no download or install instructions can appear. The dedicated Next.js static export fixes the approved `github.io` origin and `/desk-setup-switcher` base path, writes `site/out`, and rejects non-holding release state. Source commit `fed2b05` passed both jobs in CI run `34700713290` and was rebuilt from a detached exact-commit worktree; generated commit `3da2b91` was published to the dedicated `gh-pages` branch. GitHub-managed Pages run `34702502028` succeeded; Pages reports the build complete with HTTPS enforced, deployed HTML/assets returned `200`, a clean browser loaded the page, and authenticated read-back confirmed the repository Homepage. No `master` push deploys automatically, and no project or Cloudflare secret is used. The owner-only Sites preview remains separate and `noindex`. GitHub's dynamic Pages workflow must still be explicitly incorporated into the exact-workflow remote release-controls policy before any app Release can pass that later gate.

## Current launch gallery and demo — 2026-09-12

Historical scope note: these exact pixels and transcripts predate Keyboard and show only the then-current Display/Sound workflow. They remain truthful source-bound media, not visual evidence for the current seven-setting Sound/Keyboard product.

Replace the stale three-screen media lineage with exact-source Capture, Edit Display, Edit Sound, and Review evidence from commit `4ecdf48`. Build four reusable `1270×760` launch cards and a silent, bilingual-captioned 40-second tour; expose them in the GitHub README and public bilingual holding site with explicit playback, a readable transcript, and no autoplay. Keep the product boundary local-only and manual: no Apply success simulation, public download, Release, directory submission, Threads campaign, or hardware mutation. Deterministic double-build hashes, strict source/public manifests, media/privacy checks, the public-surface gate, full non-live `make verify`, and `git diff --check` pass locally.

## GitHub discovery surface refresh — 2026-09-12

Align the remote repository description, discovery topics, custom social preview, and exact Pages Homepage with the current seven-setting Display/Sound product and manual-only workflow. The deterministic `1280×640` preview uses the still-current synthetic Capture screen rather than the stale legacy editor. The approved holding page now passes deployed clean-link checks; Discussions stays disabled, and no public Release, directory listing, or community post is approved. The researched promotion sequence in [launch copy](LAUNCH-COPY.md) deliberately defers Threads and broad acquisition until a runnable public build exists; signing and notarization precede high-volume installation channels. `make verify-public-surface` and the full non-live `make verify` pass locally.

## Public surface scope alignment — 2026-09-11

Make the GitHub first impression and bilingual site describe one current product: seven Display/Sound settings, local profiles, preview-first explicit Apply, and no automatic switching. Remove stale current-facing Network, ColorSync, editable-refresh, and inclusion-toggle claims; keep the public release in `holding`; and render only the still-current synthetic Capture screen until the older Edit/Review/demo/social assets are refreshed. Improve site contrast, skip navigation, language-switch semantics, language metadata, touch targets, and mobile navigation without adding tracking or publishing the site publicly. The registered owner-only Sites preview is a separate `noindex` path bound to one exact project and origin; it cannot enable download copy or satisfy a public-release gate. `make verify-public-surface`, the full non-live `make verify`, and `git diff --check` pass locally. Remote GitHub metadata, public publication, and social-preview replacement remain separate maintainer-approved actions.

## Tray activation and first-click focus — 2026-09-11

For every accepted menu-bar open generation, request foreground activation before showing the existing app-owned `.applicationDefined` popover, then ask only its attached content window to become key. If activation completes later, repeat the key request only for the still-current generation and cancel the observation on close. Preserve the accessory-app lifecycle, popover ownership, dismissal behavior, and non-live test isolation. Focused deterministic coverage and the full local `make verify` gate pass; a user-authorized installed check from another foreground app is still required before claiming first-click active appearance or keyboard focus. See [scope and verification](TRAY-ACTIVATION-2026-09-11.md).

## Site dependency advisory follow-up — 2026-09-10

Refresh the pinned site dependency graph after the networked CI audit began reporting new Next.js and Sharp advisories. Keep the existing Cloudflare/Vinext architecture and deployment boundary, require zero registry advisories, and rerun all local published/holding/current site states plus the repository gate. See [scope and verification](SITE-DEPENDENCY-REFRESH-2026-09-10.md).

## Tray current-profile clarity and App Settings cleanup — 2026-09-10

Emphasize a currently matching profile with a tinted card, border, filled checkmark, and localized text; add an Apply icon; and stop rendering the separate bottom Apply result card. Remove the permanent login technical-details disclosure, refresh status when App Settings opens, and show status refresh/retry only when the requested and effective states need attention. Keep Apply/rollback and `SMAppService` mutation semantics unchanged. Commit `f1af22a` was pushed; its exact-source package was reinstalled and launched with profile files and the existing login preference preserved. See [scope, verification, and installation evidence](TRAY-CURRENT-PROFILE-2026-09-10.md).

## Cross-version CI evidence — 2026-09-08

Keep public-history approval bound to reviewed blob/path/category tuples, with changed-content and copied-path rejection tests. Measure actual synthetic SwiftUI bounds for tray actions, sidebar labels, and grouped sound fields while preserving label-relative pixel checks and clipping/spacing requirements. Debug-only, opt-in evidence hooks do not change release UI or call system adapters. See [scope and verification](CI-COMPATIBILITY-2026-09-08.md); remote macOS 15 results remain distinct from local evidence.

## Site dependency security refresh — 2026-09-08

Refresh pinned Vinext/RSC tooling and vulnerable transitive packages while preserving app behavior, site content, privacy checks, and publication gates. Verify both holding and published builds against the new chunk layout, including absence of the bundled build-time image parser from deployable code. See [scope, limitations, and verification](SITE-DEPENDENCY-REFRESH-2026-09-08.md); local verification and remote CI remain separate evidence, and no deployment is implied.

## Output mute restored — 2026-09-08

Show a **소리 끔 / Output mute** value switch inside Output, alongside its device and volume. Restore readable mute capture, registered-value normalization, summary, and explicit apply/rollback through the existing Core Audio adapter. Leave Input unchanged and do not restore per-setting inclusion controls or retired options. Unsupported/unreadable mute shows a warning without inventing a value. See [scope and verification](OUTPUT-MUTE-2026-09-08.md).

## Registered profile values — 2026-09-08

Remove per-setting inclusion copy and switches. All registered values in the supported kinds participate across capture, edit/save, import, and preflight; missing values stay absent and retired settings stay dormant. Keep device-specific availability, explicit Apply Preview/confirmation, and rollback. See [scope and verification](REGISTERED-PROFILE-VALUES-2026-09-08.md).

## Compact tray profile actions — 2026-09-08

Use one **Apply / Edit / trash** row on each profile card, with no one-item trash menu. Passive matched/unavailable copy becomes a reserved blank caption line. Keep status symbols/text, all mutation locks, read-only normal/available-items preview routing, and inline deletion confirmation. See [scope and verification](TRAY-ACTIONS-2026-09-08.md); no new feature scope or hardware mutation is implied.

## Profile spacing, fitted tray, and explicit login requests — 2026-09-08

Remove duplicate Display/Sound headings and explanations without removing section navigation, validation targets, or Output/Input grouping. Add sidebar-action and form-bottom breathing room. Fit one-to-three-profile trays from a detached measurement of the same content at the real width before opening, then freeze the viewport until close. Saved ON preferences are observed at startup; missing registration waits for explicit ON/Retry. Default-off/legacy opt-out cleanup remains intact, and no `sfltool` command is added. Verification and limitations are tracked in [the follow-up record](SPACING-LOGIN-2026-09-08.md).

## Original six-setting scope (2026-09-07; output mute added 2026-09-08)

The original profile contract was main display, resolution, output device/volume, and input device/volume. The 2026-09-08 follow-up adds output mute. Display/Sound retain stable width-driven navigation; every option is direct, with no Network or Advanced section. Capture queries only the two relevant adapters and never gates on Location permission. Saved refresh rates are ignored; resolution changes preserve the current rate or are skipped. Legacy retired setting kinds remain round-trip compatible but are never applied, even in Force. The 2026-09-08 registered-values policy supersedes per-setting exclusion for the six supported kinds. See [minimal profile scope](MINIMAL-PROFILE-SCOPE-2026-09-07.md). Older milestones below describe historical adapter primitives, not additional current profile options.

The canonical non-live `make verify` gate and 19-fixture offscreen matrix passed. The app was reinstalled and launched from `/Applications`; both profile files passed the value-preservation audit after retired-field normalization. Installed keyboard/VoiceOver and hardware mutation remain unverified.

Sound now groups device and volume controls inside **Output** and **Input** cards, preserving target-device capability checks. Independent inclusion was subsequently removed by the 2026-09-08 registered-values policy. This presentation-only follow-up does not change the six-setting capture/apply contract. Its full `make verify` retry, 19-fixture offscreen matrix, and local reinstall/startup passed; both profile files remained byte-identical. See [grouped Sound evidence](AUDIO-SECTIONS-2026-09-07.md).


The roadmap is evidence-based. “Implemented” means source exists; “verified” names the evidence boundary; “done” additionally requires current documentation and the commit or push evidence required by that milestone's explicit contract. Dates are intentionally omitted because safety gates determine sequence.

## M0 — Repository and product contract (done)

- Product, technical, architecture, privacy, support, completion, governance, contribution, security, distribution, and asset-provenance documentation
- Development toolchain baseline

Evidence: committed as `aaea058` (`docs: define production app requirements`) and pushed to `origin/master`.

## M1 — Safe core and runnable shell (pushed and CI verified)

- Deterministically generated checked-in Xcode app project and Swift Package core/system/app targets with a macOS 14.0 deployment target
- Menu-bar SwiftUI shell, Settings, login-item state/control, English/Korean resources
- Versioned profiles, semantic limits, CRUD/order, atomic permission-restricted storage, backup/quarantine, import/export
- Adapter/capability/readiness contracts, conditions, stable identity, planning, rollback, and diagnostics
- Pre-execution recapture and execution-equivalence checks that return changed operations or rollback payloads to preview

Evidence: initial Actions run `29154880831` for `0d8f510` exposed the Swift 6.1 actor-isolation issue. Repair commit `4e45328` is pushed, and [run `29155207923`](https://github.com/GGULBAE/easy-switch/actions/runs/29155207923) passed on 2026-07-11 under macOS 15/Xcode 16.4/Swift 6.1.2 with full `make verify` and unsigned-package upload green.

## M2 — Read-only discovery and profile editing (implemented; mixed hardware verification)

- Display/audio/network/input discovery and isolated snapshot coordinator
- USB/hardware, network, and authorized-recent-location readiness facts
- Profile editing plus condition persistence/evaluation and permission-aware location support; condition editing UI was later retired while stored and imported values remain supported

Evidence: mocks pass. On 2026-07-20, `DESK_SETUP_LIVE_READ_TESTS=1 make test` passed all 506 then-current app cases on one Apple M5 Mac running macOS 26.5.2. Display, Audio, Network, Input, ConditionContext, and ApplyLivePreparation group/base paths ran read-only. The display gate verified that an online session display sleeping with zero active Core Graphics displays is a nonfatal empty fact set, while active states retained count, identity, mode, and snapshot assertions. The dated run did not itemize actual ColorSync-profile, input-volume, or exact service-IPv4 field presence/read on that host; those item-level claims and every apply/rollback path remain mock-only. A historical fresh install created one schema-v1 Ready profile from a read-only snapshot with all four groups. External display, Ethernet, explicit denied/granted permutations, Sonoma runtime, live mutation, and physical Intel remain absent.

## M3 — Controlled application (mock verified; no live mutation evidence)

- Audio default/volume/mute, Wi-Fi power/saved association, and experimental input operations
- Network association preflight that requires target saved access and restorable current state; powered-on unreadable SSID is treated as ambiguous
- Core Graphics high-risk apply that starts app-only, promotes to session-only only after confirmation, and restores on timeout/revert/confirmation failure
- Fresh pre-execution plan/rollback validation, fatal reverse rollback, and conservative rollback of a failing operation that may have partially changed state
- Normal/force preview and itemized outcomes

Evidence: injected/mock success and fault tests pass. The fresh snapshot profile had a zero-operation plan and both Apply and Force Apply were disabled. **No live display, audio, network, mouse, or keyboard mutation and no live Keychain write has been run.**

## M4 — UX and release hardening (implemented; full local gate verified)

[UI-REFINEMENT-GOAL.md](UI-REFINEMENT-GOAL.md) records this completed baseline. Its menu, disclosure, and condition decisions are superseded where noted by the active [apply-reliability follow-up](APPLY-RELIABILITY-UX-GOAL.md).

Historical M4 behavior implemented and verified without live flags (later replacements are listed in M4.1):

- App-lifetime saved/draft state with dirty detection, save/discard/cancel replacement protection, external-refresh preservation, authoritative metadata merge, fixed save/revert status, `⌘S`, ordinary-quit protection, and read-only capture into the draft
- Friendly included-value summaries and operation previews with technical details disclosed separately, preserved imported symbols, and deterministic localization at the UI boundary
- Compact top-right Capture plus icon-only Settings/Quit, a typed capture outcome, rejection of unusable snapshots, atomic profile creation/selection, and brief success-only feedback
- One primary Apply action and direct Edit per profile, with ellipsis, availability-review, available-items, and manual-refresh controls absent; disabled-reason text and symbols, bounded scrolling, all-disabled state, and automatic menu-open readiness refresh remain
- Group and option toggles that immediately expand concrete display/audio/network/input value editors, preserve disabled values, and identify unsupported display or administrative-network fields without relying on color
- Condition editing removed while persisted/imported conditions remain preserved, evaluated, and regression tested
- Separate app-desired and macOS login-item state, mismatch-only guidance, About links, text diagnostic severity, accessibility announcements, and display safety keyboard/value metadata
- English/Korean catalog parity, duplicate-key, placeholder, and static-key validation

Evidence: the historical header/editor follow-up passed full local `make verify` with 215 default tests: 112 XCTest with five skips plus 103 Swift Testing cases with one skip. The 56 presentation-specific cases were 29 draft XCTest cases and 27 presentation/condition Swift Testing cases. Universal builds, Analyze, DMG/checksum, mount, resources, architectures, and ad-hoc signature classification passed; local DMG SHA-256 was `45772d20e6d7655c41ed4ff5d0261257b98f1361f4cf8cc38ebf837720d5820b`. UI-hardening commit `5f0cabc` and [run `29181900967`](https://github.com/GGULBAE/easy-switch/actions/runs/29181900967) remain historical remote CI/artifact evidence and predate the apply-reliability follow-up. No live flag, screenshot capture, TCC action, Keychain write, or setting mutation was used.

Historical evidence retained from the 2026-07-11 baseline:

- Fresh `/Applications` launch as a background-only/menu-bar-only app; Korean popover and Settings rendering
- One accessibility-label inspection
- Default-on login-item registration, enabled status, UI opt-out, re-enable, and final disabled cleanup

Remaining optional/manual evidence after the implementation milestone:

- Perform a current-tree non-mutating English/Korean layout and keyboard walkthrough with synthetic data if a safe evidence path is available
- Manually verify approval-required and failure/retry login-item states plus actual login-at-boot after a reboot
- Complete the full English/Korean walkthrough
- Run keyboard-only, focused-control AX, contrast, text-size, destructive-action, and permission-denial audits. Full VoiceOver certification is excluded and unclaimed
- Manually verify import/export replacement/no-overwrite and diagnostics clearing
- Decide whether diagnostic export belongs in 0.1.0

## M4.1 — Apply reliability and safer editing (locally verified; no push/CI requested)

The active contract is [APPLY-RELIABILITY-UX-GOAL.md](APPLY-RELIABILITY-UX-GOAL.md). The current source and deterministic synthetic tests implement:

- One state-aware primary row action: normal Apply for complete executable plans and Apply Available for partial plans with executable operations, with zero-operation, lock, display-confirmation, refresh, and per-profile preparation reasons
- An idempotent applicability normalizer at capture/decode/store/import/planning boundaries that preserves but excludes display rotation/active state and administrative IPv4/DNS/proxy values, and excludes groups with no applicable leaf
- Dormant, round-trip-compatible legacy conditions that no longer invisibly block current manual readiness, preview, or execution
- Dirty-draft resolution before Apply, followed by the existing fresh-profile/snapshot stale-plan defense
- Value-free complete/partial/failure capture summaries and immediate compact/itemized apply results
- Post-apply read-only replanning that reclassifies a succeeded-but-still-required operation as not verified, plus immediate input-preference read-back
- Inclusion/disclosure separation, typed controls, read-only snapshot-only fields, and field-specific pre-save validation with localized non-color/accessibility metadata

Historical evidence: integrated non-live `make verify` passed on 2026-07-14 with lint/localization policy, 290 default cases (124 XCTest with five opt-in skips plus 166 Swift Testing with one opt-in skip), zero failures, Swift Debug/Release, universal Xcode Debug/Release, Analyze, DMG/checksum, mounted resources/architectures, and ad-hoc signature classification. The verified universal DMG SHA-256 was `417ffbb20b6a77b9037f42d5acb998574460374675e746715474e17f9f772615`. No live setting mutation, hardware rollback, TCC action, full VoiceOver run, UI automation, Developer ID signing/notarization, release, push, or new CI run was performed for this follow-up.

## M4.2 — Historical `MenuBarExtra` synthetic UI audit (locally verified; superseded by M4.3)

- DEBUG-only English/Korean audit fixtures cover menu overview, editor, validation, denied-permission presentation, diagnostics, minimum layout, and simulated large text
- The audit model uses a temporary store and injected empty adapters while blocking capture, apply, profile persistence, readiness, login-item, diagnostic, and Core Location request paths
- Settings switches at a fixed 760-point breakpoint between horizontal and vertical `AnyLayout` arrangements; the former draggable split divider is intentionally no longer part of the UX
- Category and option titles receive explicit width priority, while each Include label/switch is a compact fixed-width control, preventing `Form` alignment from vertically compressing Audio rows in Korean
- Profile rows expose one combined accessibility description instead of duplicate name/state elements
- Runtime localization tests load English and Korean bundles deterministically and assert exact formatted output
- Each menu profile now has a directly visible, named Delete control with inline confirmation that remains inside the MenuBarExtra. The viewport follows measured card content up to a scrolling cap rather than estimating from profile count, keeping both confirmation actions visible without retaining an oversized empty tray; Cancel/`Esc` and dirty-draft discard handling remain covered
- Capture now requests Location only after an explicit Capture action and privacy explanation, routes denied access to macOS System Settings or an explicit Wi-Fi-free path, and reports only applicable settings plus actionable permission gaps. Permission actions first request the persistent app System tab, then invoke delayed TCC or macOS System Settings UI so MenuBarExtra focus loss has a visible handoff. Snapshot-only, unreadable, and unsupported evidence no longer creates user-facing partial-capture noise, and the always-unsupported service-order query is absent
- The profile editor replaces dense `Form` alignment with wider cards and a narrower fixed sidebar, while Settings reduces four primary tabs to Profiles/System/About and exposes diagnostics as an on-demand troubleshooting sheet

Evidence: the [manual UI audit](MANUAL-UI-AUDIT-2026-07-14.md) records 16 PNGs and 16 nonempty read-only AX logs. The four recorded additions cover complete bilingual inline deletion/capture feedback and regular/minimum editor feedback layouts. Deterministic tests cover delete state/height, the responsive breakpoint, owned-window resizability/geometry, permission ordering, and synthetic system-access suppression. The [installed deletion/resize log](evidence/manual-ui-audit-2026-07-15/18-installed-delete-resize.txt) proves Esc/Cancel/Confirm, tray persistence, 980→680→980 selected/draft/disclosure/focus preservation, package replacement, and full store rollback. The earlier [permission-handoff log](evidence/manual-ui-audit-2026-07-14/13-installed-permission-handoff.txt) proves the status item, Capture explanation, and stable app System window. macOS resolved Location as already allowed, so the exact permission-result-card action and denied/granted TCC matrix remain pending.

Full keyboard-only traversal, focused-control AX observation, real macOS text-size, TCC, login approval/retry/reboot, Keychain, Gatekeeper, physical Intel, import/export, and mutation/rollback evidence remain pending. VoiceOver was unrun at that milestone; full VoiceOver certification is now excluded and unclaimed rather than tracked as pending work.

## M4.3 — Tray Surface Architecture v2 (locally verified; installed interaction pending)

- Production tray ownership is `NSStatusItem` + `.applicationDefined` `NSPopover` + `NSHostingController`; `MenuBarExtra(.window)` and measured SwiftUI height feedback are removed.
- Geometry is computed once per open generation for 0/1/compact/overflow profile states, clamped to the active screen, and held stable while banners, deletion, text size, or async results change. One internal scroll view owns overflow.
- `TrayAction` assigns every control exactly one `stayOpen`, persistent-destination handoff, or terminate disposition. The router coalesces identical in-flight actions, waits for visible/key destinations, leaves failure/cancel reachable, and rejects stale-generation close requests.
- Deletion/focus intent, capture/permission tasks, dirty decisions, previews, safety confirmation, and results are app-lifetime state. Settings and workflow windows are strongly retained and do not depend on popover view lifetime.
- English/Korean strings, icon accessibility labels/help, non-color state text, keyboard shortcuts, and deterministic deletion focus transitions are covered by source/tests.

Evidence: non-live `make verify` passed 326 default cases (130 XCTest + 196 Swift Testing, six opt-in skips), Swift Debug/Release, universal Xcode Debug/Release, Analyze, and mounted DMG verification. SHA-256 is `2e5248175e8c68810bd17abf52da30356ff9ccee7cd167d97ac3b815e3b04127`. The [Tray Surface v2 audit](TRAY-SURFACE-AUDIT-2026-07-15.md) records 12 detached-host PNGs and 12 read-only metadata files. It proves contained SwiftUI layout, localization, simulated large text, one high-contrast appearance, and privacy review; the detached host cannot prove actual popover chrome, arrow, anchor, material, ghost-frame absence, native dismissal timing, first responder, or full VoiceOver tree. The v2 package was not installed or launched, and earlier `MenuBarExtra` installed evidence is not reused.

Remaining at that milestone: user-driven installed status-item/popover interaction, complete keyboard/focused-control AX and real accessibility-setting walkthroughs, TCC, login approval/retry/reboot, Gatekeeper, physical Intel, import/export, Keychain, and every hardware mutation/rollback procedure. Full VoiceOver certification is now excluded and unclaimed.

## M5 — Packaging and CI (P2 local package verified; historical CI green)

- The 2026-07-11 post-fix full `make verify` locally passed lint, 158 tests (83 XCTest + 75 Swift Testing), universal builds, Analyze, packaging, checksum, and mounted-image inspection
- Versioned DMG contains universal app, `/Applications` link, resources, and a verified ad-hoc integrity signature
- Local post-fix DMG SHA-256 is `246af7c21ac9f1ffd4c6f7523f857737f148e4354a948b0e4d9a2123bb5d827f`
- CI artifact ID `8249295840` verified CI-generated DMG SHA-256 `d3894d8e7efdd775c5983c63051ec4181d33e039a40b83163a39a24c898be6b5`; the DMGs are not byte-for-byte reproducible
- The artifact is correctly classified as no Developer ID and not notarized
- CI passed for repair commit `4e45328`. The repository now plans one manual-only unsigned release-preparation workflow that creates a draft prerelease from an existing annotated tag after verification; no workflow publishes automatically and no path has produced public-beta distribution evidence
- The historical header/editor follow-up `make verify` produced and verified a universal local DMG with SHA-256 `45772d20e6d7655c41ed4ff5d0261257b98f1361f4cf8cc38ebf837720d5820b`
- UI-hardening commit `5f0cabc` passed [Actions run `29181900967`](https://github.com/GGULBAE/easy-switch/actions/runs/29181900967); unsigned artifact ID `8256718472` verified CI DMG SHA-256 `f3d82b033e8e375c9063a9b72cbd174d94a03f0cdd4414961895db3b3dcfc3f4`
- The 2026-07-14 apply-reliability `make verify` produced and mounted its then-current universal package with SHA-256 `417ffbb20b6a77b9037f42d5acb998574460374675e746715474e17f9f772615`; this is historical package evidence
- The stable permission-handoff follow-up `make verify` produced and mounted its then-current universal package, verified `x86_64 arm64`, resources, checksum, and ad-hoc/no-Developer-ID signature status; SHA-256 is `150d1e0bb620fba52c2ec2a6a78345b5b74f44ca10c9d5375178f6ab16ea370d`. The installed-interaction package SHA-256 `df674b37e2a2fe9a94d37435313265069e27f6130ae05ad02b8ae822ac00e8b6`, pre-stable-handoff capture SHA-256 `ed52b253159e6abc8fe35e606aed56cc269693a53b76986dae20a04ffb2bd4fc`, pre-live-test-adjustment capture SHA-256 `8760d68754f3bc1eebca37319bd0d2bfc29b6b3d90832532e0a64cd072506a9b`, preceding tray/editor SHA-256 `f3d24ae95709d0db9de13ba6032eb63a1d19a5be89af15aa68244da9019afbde`, and layout-correction SHA-256 `ae940ce1cffb969f309b8ffa8f6ffcd0637fd0845ee21bf24fa59129ea530ef7` are historical
- The measured-height tray/responsive-settings follow-up `make verify` produced and mounted historical universal package SHA-256 `8bf4d547fae0df3cbe999db84e7be169b33d495b3993cf7c37f46ba37d6ea71d`; its executable matched the then-installed app byte-for-byte. The pre-correction package SHA-256 `8422b042b793bf0845ac56e2dcbd9808075a0467226d79ee65408440736648d8`, stable permission-handoff, and earlier checksums above are historical.
- Tray Surface v2 supersedes that package. Its non-live gate produced and mounted universal SHA-256 `2e5248175e8c68810bd17abf52da30356ff9ccee7cd167d97ac3b815e3b04127`; installation, launch, push, and CI were not performed.
- The 2026-07-17 native UI structural follow-up's integrated gate passed 446 checks (144 XCTest + 301 Swift Testing across 38 suites + one separately executed native `NSPopover` regression) and produced a mounted universal package with SHA-256 `82b05e6a3b1b20978c85c4d82d0976237a731c76c07bcd7d1729a84e3e0b6f21`. That package was reinstalled to `/Applications` for the separately authorized non-mutating UI geometry follow-up; it is now preceding evidence.
- The P2 UI refinement final local gate passed 461 checks: 144 XCTest, 316 Swift Testing across 39 suites, and one isolated native popover regression. Its universal no-Developer-ID DMG SHA-256 is `342d804d8bbff51209af4bccefb405ee76499050c1e640a011d41e2f78792031`; the reinstalled ad-hoc-signed `/Applications` executable SHA-256 is `fb35352fb6a9588c0c50269975ccd3d7b73e52010de10de132bf45d60236f719`. The app launched on Apple Silicon, the installed executable contained `x86_64 arm64`, the x86_64 slice was not run, and profile primary/backup/defaults remained unchanged. Preceding hashes must not be reused. Push and CI were not requested by the local P2 goal.

Remaining:

- Perform an exact downloaded/quarantined install on a clean user account or Mac; the expected unsigned flow must verify SHA-256, observe the first-launch block, and succeed through one documented **Open Anyway** decision without disabling Gatekeeper
- Complete remaining non-mutating manual workflows, accessibility audit, and login approval/retry/reboot cases
- Publish a tag only after green CI and a current evidence ledger

## M4.4 — Tray reopen and profile-detail refinement (historical; superseded by M4.5)

- Reset zero-origin AppKit viewport geometry for every tray generation; after `NSPopover.show`, attach one generation-scoped top-scroll request directly to the first content block so the first open cannot miss it and no anchor-only stack row adds blank spacing. A deterministic 20-cycle regression preserves the fixed viewport and one-scroll architecture.
- Keep Settings/Profile Edit and other workflow destinations app-lifetime persistent, frontmost-before-tray-close, exactly-once, and recoverable after repeated red-close cycles. While at least one destination is visible, the process and windows participate in the ordinary macOS app/window cycle; the final explicit close restores tray-only accessory policy.
- Remove the profile editor's current-settings draft refresh button and helper copy. Tray Capture remains the explicit current-state entry point and creates a new reviewable profile.
- Replace Quit's power glyph with localized `xmark` semantics and derive a variable-length status-item symbol/name only from fresh enabled-profile matching or applying state.
- Reduce the profile surface to alias/symbol/enabled plus Display, Audio, and Network while preserving and excluding hidden legacy data.
- Add public Core Audio input-volume snapshot/apply/rollback coverage and portable Ethernet/Wi-Fi service IPv4 identity/read capability. Color-mode and IPv4 writes remain explicitly disabled where public rollback-safe support is unavailable.
- Record synthetic Display/Audio/Network evidence and the [refinement audit](TRAY-SETTINGS-REFINEMENT-AUDIT-2026-07-15.md). No installed app, live mutation, TCC change, Keychain write, push, or publication is part of this milestone.
- Integrated non-live `make verify` passes 339 cases (132 XCTest + 207 Swift Testing, six opt-in skips), all build/Analyze stages, and universal mounted-DMG verification. Current local SHA-256 is `567917f169e90799db177d0a5f22a8b13115cb30ed63f7e766fc4bb992ab35e3`.

## M4.5 — Tray/settings end-to-end contract (implemented locally)

- Make first attachment deterministic: 368-point width, 260/260/316/560-point height tiers for 0/1/2/3+ profiles, symmetric 16-point root padding, generation-guarded post-show attachment, one first-layout completion, and one final viewport synchronization without sleeps.
- Remove profile activation as a product concept. Legacy false values normalize to active applicability and no longer hide a row or block apply.
- Remove group/option disclosure and every disabled/read-only/future placeholder from the default editor. Keep the visible surface flat, always expanded, and limited to complete Display/Audio/Network vertical slices.
- Establish `VisibleSettingRegistry` as the nine-kind capture→edit→validate→plan→apply→verify→rollback invariant, with typed runtime catalogs and unsupported/ambiguous controls absent.
- Add portable public ColorSync ICC profile selection with ID + ICC SHA-256 persistence, current-catalog resolution, exact read-back, and prior-mapping rollback after display topology.
- Complete default input/output and settable input/output-volume Core Audio slices, with device switching before device-scoped volume and unsupported controls omitted.
- Add authorized per-service DHCP/manual IPv4 apply with exact serialized rollback data, public SystemConfiguration lock/commit/apply/unlock orchestration, dynamic-store completion, exact read-back, network-last apply, and network-first protected rollback.
- Generalize the 15-second safety window to protected display/network operations; window close, timeout, Revert, confirmation failure, and termination restore temporary state.
- Record deterministic vertical-slice, rollback-order, first-attach, twenty-reopen, dynamic completion/timeout, localization, and synthetic evidence. The [end-to-end audit](TRAY-SETTINGS-END-TO-END-AUDIT-2026-07-16.md) distinguishes mock/offscreen proof from installed/native/hardware gaps.
- Integrated non-live `make verify` passes 366 cases (134 XCTest + 232 Swift Testing, five opt-in skips), all build/Analyze stages, and universal mounted-DMG verification. Current local SHA-256 is `76bc6d9f1187ea30f68be16ee81ee4a334d877a4e26c2497f35a9ffc781678b3`.

No live display/audio/network mutation, install, push, tag, signing/notarization, or publication is part of M4.5.

## M4.6 — installed empty-state and apply-handoff follow-up

- Ignore the actual `NSPopover` container's asymmetric horizontal safe area at the SwiftUI root and keep one symmetric 16-point content inset. Replace the tall native unavailable-content view with a compact explicit empty state.
- Rename the tray's state-aware action to Review/Review Available, explain that the preview has not changed settings, and keep Apply Profile as the only mutation confirmation.
- Return a changed execution preflight to a visibly marked refreshed review without invoking adapters; expose rejected confirmation guards instead of silently returning.
- Add an asymmetric-safe-area raster regression, stable/changed execution-preflight adapter tests, and an opt-in adjacent read-only live-preparation check.
- Integrated non-live `make verify` passes 370 default cases (134 XCTest with five skips + 236 Swift Testing with two disabled opt-in cases), all build/Analyze stages, and universal mounted-DMG verification. SHA-256 is `e2927513543903b794bea08628064b29c12604e18706bef169c20b3e89760bcd`.
- The verified package replaced `/Applications/Desk Setup Switcher.app` and passed identity, version, `x86_64 arm64`, and signature checks. It was not launched after replacement, and no live setting mutation ran.

Evidence: [installed empty/apply follow-up](INSTALLED-EMPTY-APPLY-FOLLOWUP-2026-07-16.md).

## M4.7 — canonical execution-plan comparison

- Reproduce the repeated refreshed-review loop with the explicitly gated read-only selected-profile preparation check. Adjacent plans had equal visible values but different Core Audio JSON byte ordering.
- Encode new Core Audio operation and rollback commands with sorted keys and canonicalize JSON object ordering in the core execution-equivalence comparison.
- Preserve fail-closed behavior for changed JSON values, changed rollback evidence, and non-JSON operation bytes.
- Prevent the opt-in live regression from rendering preparation operands on failure; its diagnostic comment contains only modes, groups, counts, and equality booleans.
- Integrated non-live `make verify` passes 371 default cases (134 XCTest with five skips + 237 Swift Testing with two disabled opt-in cases), all build/Analyze stages, and universal mounted-DMG verification. SHA-256 is `62a2999a6d235f163753e7cccccf34b3b64605405635ca562a621c2e4bb48662`.
- A separate read-only adjacent preparation passed normal and available-items modes in 0.148 seconds. The verified package replaced `/Applications/Desk Setup Switcher.app` without automatic launch or setting mutation.

## M4.8 — tray, Settings, and workflow UI stability follow-up

- Freeze the variable-width status-item anchor for each open popover generation: cached readiness remains usable during refresh, duplicate presentations are ignored, and the latest title/width is applied after close. Nonempty localized titles use AppKit's native variable width with wrapping disabled so they remain horizontal.
- Center App Information's four external links by their intrinsic two-column content width, align every symbol/text start, and retain the single-column accessibility-text order. A default-text 900×568 attached/offscreen raster regression checks the visible link bounds against the canvas center.
- Keep empty idle tray content outside scrolling, make Capture icon-only with explicit accessibility copy, keep the header on one line, give every open generation a new top-anchored scroll identity, and remove animated focus scrolling.
- Use one horizontal Settings workspace from the 680-point minimum upward instead of flipping the whole sidebar/editor anatomy at 760 points. Keep footer and save/revert action bars at stable heights.
- Keep the runtime editor catalog stable while refresh is in flight, adopt at most the first completed read-only refresh in each presentation, suppress identical editor publications, replace lazy editor layout with deterministic layout, make invalid-save validation feedback reachable, and reset scroll only on profile identity or a hidden-window reopen.
- Reset every refreshed apply preview to its top explanatory notice, keep notices and changes in one scroll region above a fixed footer, make workflow child screens fill one persistent canvas, bound protected-change summaries with internal scrolling, and use monospaced countdown digits.
- Record the [UI stability audit](UI-STABILITY-AUDIT-2026-07-16.md), including the three installed references, before/after synthetic evidence, default and minimum-large-text preview evidence, accessibility limits, and manual 20-open/resize/profile-switch checks.
- Integrated non-live `make verify` passes 375 default cases (134 XCTest with five skips + 241 Swift Testing with two disabled opt-in cases), all build/Analyze stages, and universal mounted-DMG verification. SHA-256 is `516b968718aeb3c1c247e1a2deca7a28d45820d119f31ea992d4b475071f3638`; the verified package replaced `/Applications/Desk Setup Switcher.app` without launch or setting mutation.

No live display/audio/network mutation, UI automation, TCC action, Keychain write, push, tag, notarization, or publication is part of M4.8.

## M4.9 — settings lifecycle and UI declutter refactor

- Remove routine and duplicated copy from Settings, login status, previews, and result counts while retaining every error, omission, not-verified, rollback, permission, progress, and accessibility state.
- Delete the unused app-layer condition editor and obsolete private helpers while keeping condition schema/import/storage/evaluator compatibility in Core.
- Prove editor load/edit/save/fresh-reload/apply/read-back as one deterministic injected lifecycle with no live adapter.
- Reject zero-operation plans in every mode and collapse semantically duplicate adapter issues before presentation.
- Make Audio capability target-device scoped and turn changed-but-unavailable Audio, ColorSync, and service-IPv4 values into explicit omissions. Preserve already-satisfied values as omission-free no-ops and keep color-only planning independent from unused topology rollback.
- Promote Core Audio output mute from dormant compatibility data to a visible, independently includable capture/editor value. Project only writable per-device controls and retain mock-only apply/read-back/rollback evidence until an explicit hardware procedure is run.
- Keep previously included unavailable targets repairable with a warning and Include-off control without exposing never-included unsupported controls.
- Stage profile bytes and private permissions before atomic replacement; cover pre-commit failure and backup recovery ordering with temporary-directory tests.
- Record the source/test/evidence boundary in [SETTINGS-LIFECYCLE-REFACTOR-2026-07-16.md](SETTINGS-LIFECYCLE-REFACTOR-2026-07-16.md).
- Integrated non-live `make verify` passes 401 default cases (144 XCTest with five opt-in skips + 257 Swift Testing with two default-disabled opt-in cases), all build/Analyze stages, and universal mounted-DMG verification. SHA-256 is `f3aa610026179161208dec2cb2ef6185768843becd8e0e56bccc9f8abab37f2b`; the package was not installed or launched.

No installed-app launch, live hardware mutation, TCC action, Keychain write, UI automation, push, tag, notarization, or publication is part of M4.9.

## M4.10 — native UI structural reliability follow-up

- Replace duplicate/dynamic horizontal safe-area ignores with one public AppKit parent boundary that preserves the native popover's top/bottom chrome exclusion while filtering left/right to zero before SwiftUI's first attached proposal.
- Preserve AppKit ownership of the attached popover wrapper's nonzero origin and synchronize only the hosted SwiftUI child to local bounds; prove the boundary with an isolated genuine `NSPopover.show(...)` regression.
- Prove native `T3/L11/B5/R2` becomes hosted `T3/L0/B5/R0`, the content occupies `x16…352/y21…297`, the filtered asymmetric raster matches a zero-inset baseline, and an intentionally unfiltered control moves.
- Give persistent Settings/workflow presentation a bounded non-key deadline, independently cancellable coalesced consumers, balanced activation accounting, red-close detach-before-cancel, and stale-completion identity checks. Cover same-MainActor-turn close→reopen directly.
- Replace fixed workflow columns and horizontal-only footers with measured grid/stack content and adaptive actions at the 520×360 minimum and simulated accessibility text. Preserve full profile-specific accessibility labels while selecting safe keyboard and heading/status accessibility focus targets.
- Record the current [UI/UX simplification and installed-app audit](UI-UX-SIMPLIFICATION-INSTALLED-AUDIT-2026-07-17.md), including the final attached-wrapper root cause, installed screenshots/geometry, persistent-window clamps, async-generation ownership, package/safety evidence, and manual-accessibility boundary. Retain the [native UI structural reliability audit](UI-STRUCTURAL-RELIABILITY-AUDIT-2026-07-17.md) as preceding selective-safe-area, window-liveness, responsive-layout, and synthetic evidence.
- The final integrated gate passes 446 checks: 144 XCTest cases, 301 Swift Testing cases across 38 suites, and one separately executed native `NSPopover` regression. All build/Analyze/package/mount stages pass for `x86_64 arm64`; DMG SHA-256 is `82b05e6a3b1b20978c85c4d82d0976237a731c76c07bcd7d1729a84e3e0b6f21`.
- A separately authorized follow-up reinstalls the package to `/Applications` and verifies executable SHA-256 `40876bd671dd4286fa4684192097f6dbd702df899bccf8efb588b244c3d27305`. Twenty measured popover opens have exact center delta `0`; Settings clamps `500×300` to `680×480` and retains `900×568` across ten normal opens; workflow clamps `500×300` to `520×392`, initially frames at `620×532` with `620×500` content, and closes with Escape.

The installed follow-up invoked no Apply, Capture, TCC, login-item, or system-setting mutation. Focused-control AX observation, push, CI, tag, notarization, and publication remain outside the completed evidence. VoiceOver was not run; full VoiceOver certification is excluded and unclaimed.

## M4.11 — bounded P2 UI refinement (completed locally)

- Make the pristine empty/idle tray's one Capture affordance a labelled body-level primary CTA while retaining one compact header action for nonempty and non-idle states.
- Keep **New Profile** as the direct management action and group Duplicate/Delete, Move Up/Down, and Import/**Export Saved Profiles…** behind one secondary menu. State directly that dirty unsaved changes are excluded, and export only `ProfileStore`'s persisted document.
- Replace ambiguous Included controls with **Apply with profile**, explicit Included/Not included text, non-color symbols, and setting-specific accessibility label/value/help.
- Replace relevant SwiftUI disclosures with an app-owned button disclosure that exposes localized Expanded/Collapsed value and next-action hint, owns expansion state at the screen, and removes collapsed children from the tree. Installed Return expands and Space collapses with AX value, hint, and child presence updated. VoiceOver was not run, was explicitly removed from P2 completion scope by the user on 2026-07-18, was restored disabled, and is not claimed. Full-app accessibility remains a separate nonblocking follow-up.
- Replace Advanced Diagnostics' former 700-point minimum with a 520×360 minimum and 640×460 ideal contained by Settings' 680×480 minimum. Add Korean accessibility-text fixtures for direct About, protected safety, long result, and long workflow error at 520×360, plus diagnostics and Settings/About at 680×480.
- Route every Settings/`⌘,` command synchronously to Profiles, including visible, close→reopen, and stale out-of-order presentation cases.
- Promote generic profile storage failures into a heading/icon/card with one context-valid Retry Loading or Dismiss Error action while keeping editor-owned errors single and nonduplicated.
- Record source, synthetic, installed, and accessibility boundaries in [P2-UI-REFINEMENT-AUDIT-2026-07-17.md](P2-UI-REFINEMENT-AUDIT-2026-07-17.md). The final integrated count is 461; the reviewed evidence contains 39 fixtures and 79 artifacts; DMG SHA-256 is `342d804d8bbff51209af4bccefb405ee76499050c1e640a011d41e2f78792031`; the reinstalled executable SHA-256 is `fb35352fb6a9588c0c50269975ccd3d7b73e52010de10de132bf45d60236f719`.

The P2 pass does not include profile-store path hardening, Apply/Capture execution, TCC, login approval/retry/reboot, Gatekeeper, physical Intel, diagnostics clearing, import/export interaction, or ColorSync/Core Audio/Ethernet/Wi‑Fi IPv4 mutation. Complete keyboard traversal and focused-control AX observation remain separate nonblocking manual evidence; full-app VoiceOver certification is excluded and unclaimed.

Release publication, push, Gatekeeper, physical Intel, required TCC testing, signing/notarization, and any live mutation-and-rollback procedure remain separate and require their own authorization boundaries in [SUPPORT-MATRIX.md](SUPPORT-MATRIX.md). Full VoiceOver certification is excluded and unclaimed, not a deferred release task.

## M4.12 — fixed-width accessibility and visual polish (implemented; local verification passed)

- Reflow the 368-point tray header into a title row plus a dedicated action row at accessibility text sizes, and stack profile-card actions at every accessibility Dynamic Type size.
- Put recoverable destination, deletion, and operation failures first in the tray scroll with context-correct headings, then use one top anchor and Dismiss focus path so the complete error card stays visible. A pending deletion regains safe Cancel focus only after the error is dismissed.
- Flatten profile option rows with smaller inset/radius and quieter normal boundaries, then strengthen their background, border, and warning boundary under Increase Contrast.
- Replace the split inclusion caption/state with one localized, non-color **When applying · Included/Not included** label beside the existing symbol and switch. Accessibility-sized summaries have unlimited lines and no fixed control width. Route Profile, Name, Icon, imported-symbol, Revert, and Save copy explicitly through the app localization boundary.
- Give Apply Preview, result, protected safety, error, permission, and dirty-draft workflow roots one 20-point content-inset token without changing the established Apply Preview scroll order, action reachability, Escape behavior, or non-default Apply action.
- Make static localization-key validation recursive across nested Settings, Tray, and Workflow sources and add exact English/Korean translations for the five previously uncovered nested-surface messages.
- Record the working-tree decisions and evidence boundary in [UI-POLISH-AUDIT-2026-08-13.md](UI-POLISH-AUDIT-2026-08-13.md). Focused selections pass: 19 tray/profile policy tests, nine runtime-localization tests, 19 workflow action tests, five responsive-layout tests, and four current attached/offscreen matrix tests. The expanded matrix includes `12c-partial-ko-accessibility3` and `25-audio-ko-accessibility5`; raster checks keep the handoff card inside the tray viewport and require opaque tray and Apply Preview PNGs, with follow-up selected captures for focused review.

The final integrated non-live `make verify` and current `git diff --check` pass: 194 XCTest cases, 331 Swift Testing cases across 39 suites, one isolated native popover regression, release tooling, builds, Analyze, package, and mounted universal-DMG verification completed successfully. The local unsigned development DMG SHA-256 is `1b1b2d5c0bf0b3dcfe7155ecae94648ffde693f8fffa7c1f427cd2e83b02f96e`; it was not installed, uploaded, or published. Behavior-focused commit `015e6bb` records the M4.12 implementation and evidence. No installed-app, real accessibility-setting, Capture/Apply, TCC/login, Keychain, CI, or hardware-mutation evidence is claimed by M4.12.

## M4.13 — one-step-at-a-time profile editor (implemented; local verification passed)

- Replace the equal-weight Display/Audio/Network stack with one stable numbered step rail and one selected editor. Use the same three steps in a segmented selector only at minimum width or accessibility text sizes.
- Lead with screen arrangement, sound output/volume, or one connection. Move resolution/refresh/ColorSync, audio input/mute, and DHCP/manual IP details behind a localized **Advanced settings** disclosure without deleting or excluding hidden values.
- Route invalid fields to their owning step and automatically open Advanced before focus transfer.
- Keep network connection choice as transient view state. Toggling the selected connection must preserve every other included connection, with deterministic regression coverage.
- Cover English/Korean, light/dark, common/Advanced, validation, minimum, large-text, and accessibility states in the expanded 18-fixture offscreen matrix. Finish with the canonical non-live gate and a behavior-focused commit; do not claim installed interaction or hardware mutation.

The final integrated non-live `make verify` and current `git diff --check` pass: 194 XCTest cases, 332 Swift Testing cases across 39 suites, one isolated native popover regression, the complete release-tooling policy/mock suite, Swift and universal Xcode Debug/Release builds, Analyze, package, checksum, and mounted universal-DMG verification completed successfully. The local unsigned development DMG SHA-256 is `81b16cdd9f2a0e56c8849fdc028fa2208b1dfac8a62e0c69ed59866be728b58d`; it was not uploaded or published. Behavior-focused commit `a9a5578` records the implementation and evidence. Installed interaction, VoiceOver, Capture/Apply, TCC/login, Keychain, CI, and hardware mutation remain outside this synthetic/local evidence boundary.

A separately authorized reinstall copied the verified mounted package to `/Applications`, confirmed the installed executable at SHA-256 `f6accf8edc908a426f0082bcba1b11807f7f1bf8f862033ecd56c7e6c8d7cdcc` with `x86_64 arm64` and a valid ad-hoc signature, and launched that installed path. Profile primary and backup hashes remained unchanged and the previous app remains recoverable from a build-local backup. This proves replacement and launch only; the profile editor was not interactively exercised and no system-setting mutation ran.

## Profile editing and App Settings clarification — 2026-09-07

The first implementation flattened Advanced controls, but that exceeded the requested scope. The [profile UI correction](PROFILE-UI-CORRECTION-2026-09-07.md) restores Display/Sound basic cards and Advanced disclosures, retains Network's connection/IPv4 cards, and makes rail selection independent of content width. Color profiles are excluded from capture/edit/apply; legacy values remain dormant. Last application history is removed from profile editing. Network uses one transient connection selector and exposes DHCP/manual fields for that connection; validation selects the service that owns the invalid field without changing other included services.

The former System tab is now **App Settings**: app behavior, Wi-Fi capture access, and an on-demand **Open Diagnostics…** action. The permanent login-registration disclosure is removed; status refresh and retry remain visible beside the launch toggle only when the requested and effective states need attention.

Current implementation and verification are tracked in [the correction evidence](PROFILE-UI-CORRECTION-2026-09-07.md); the [initial follow-up](PROFILE-APP-SETTINGS-2026-09-07.md) remains historical. Hardware verification remains pending.

The earlier, separately authorized 2026-09-07 reinstall copied the verified signed app from the read-only DMG to `/Applications` and launched that installed path. Installed executable SHA-256 is `2969f417716fbd4021f84585f9926ac3557b6be52333f84c99905db104c9da89`; profile primary/backup hashes were unchanged and the previous app remains in a build-local recovery directory. This is replacement/launch evidence only, not an interactive editor or hardware-mutation result.

## M4.14 — tray and apply-preview density refinement (implemented; local verification passed)

- Give exactly three standard profile cards a 480-point tray viewport instead of the 560-point overflow maximum; retain the existing 0/1/2 and 4+ height contracts and screen clamping.
- Put Apply Preview's change/skip/review counts and compact before → after operation cards before secondary information.
- Group omissions, validation issues, and rejections into one localized **Review details** disclosure. Expand it automatically whenever the plan cannot execute, while keeping the refreshed-plan warning, protected-change timer, and final decision notice visible when relevant.
- Start the workflow window at 620×440, anchor short-state actions to the bottom, and preserve the same one-scroll ordering, 520×360 minimum, Escape cancel shortcut, and non-default Apply action for overflow and accessibility text.
- Cover the reported Korean dark-mode state with a three-profile tray fixture and a two-change/two-skip/two-warning preview fixture. Record strict same-viewport source/implementation comparisons in a build-local QA report without tracking the user's unrelated root `design-qa.md`.
- Finish the canonical non-live gate and a behavior-focused commit before checking the completion item. A later reinstall may prove package replacement and launch only; it must not invoke Capture, Apply, permissions, login-item changes, or system-setting mutation.

The integrated non-live `make verify` passes 194 XCTest cases, 333 Swift Testing cases across 39 suites, one isolated native popover regression, and 4,820 release-tooling assertions. Lint/localization policy, Swift Debug/Release, universal Xcode Debug/Release, Analyze, package, checksum, and mounted `arm64+x86_64` verification all pass. The local unsigned development DMG SHA-256 is `6a77ad1f830f30faa620a1e6f29ab1f9fb035c43ad43b9e6426ddcc58b355cff`. Its pre-sign build executable SHA-256 is `6b1b6feda3b886de30b5cbd2cc78117682c4d5e14d0d0932b53bb1bd0e5da260`, while the final ad-hoc-signed mounted executable SHA-256 is `6d67115a107fb35d098b6d8640cadb025a1e60d716235f5ae618b82614411d0a`. Behavior-focused commit `30b50b1` records the implementation and evidence.

A separately authorized reinstall moved the preceding app into the recoverable build-local backup `.build/reinstall-density.pPcc2H`, copied the verified mounted package to `/Applications`, detached the DMG, and launched only the installed path. The mounted and installed executables match at SHA-256 `6d67115a107fb35d098b6d8640cadb025a1e60d716235f5ae618b82614411d0a`; bundle identity, version `0.0.9`, `x86_64 arm64`, and the ad-hoc signature pass read-only checks. Profile primary and backup hashes remained unchanged. No app control, permission, login item, Keychain item, or system setting was changed.

## M6 — Free open-source public beta release (unsigned GitHub path selected; execution/publication pending)

The first public beta remains bounded to the simple **Capture → Edit → Review & Apply** product flow. It does not add accounts, cloud services, telemetry, automatic profile switching, arbitrary shell execution, UI automation, private APIs, or a new plugin/SDK surface.

Current distribution decision: `v0.1.0` will use a Developer ID-unsigned,
non-notarized DMG on GitHub Releases. App Store and paid Apple Developer Program
membership are not release gates. The app retains its free ad-hoc integrity
signature; users verify the canonical URL and SHA-256 before making one explicit
**Open Anyway** decision. The previously implemented Developer ID/notarization
policies remain historical, non-gating tooling unless a later decision explicitly
reactivates them.

Baseline completed locally:

- Harden profile storage and import against traversal, symlinks, non-regular files, wrong ownership, oversized inputs, source replacement, inherited extended ACLs, and tested file-identity/TOCTOU races. Descriptor-bound reads and identity-bound quarantine/permission repair preserve fail-closed behavior without turning unrelated permission denial into an application-wide failure. Managed directories/files and staging remove and absence-verify extended ACLs before enforcing `0700`/`0600`. Managed staging, commit, guarded rollback, cleanup, and sync remain on one verified parent-directory descriptor; missing targets use exclusive rename and existing targets use atomic swap. Export reuses the synchronized staging path in no-overwrite mode. Its selected-parent policy accepts current-user-owned non-shared-write or sticky directories and sticky root-owned compatibility directories such as macOS `/tmp`, while rejecting other owners, non-sticky shared-write directories, and any ALLOW ACL; deny-only ACLs remain compatible. Deterministic ACL, parent-path, regular/symlink/staging leaf replacement, export destination-race/special-entry/maximum-leaf/pre/post-commit cases, and both replacement rollback tests preserve displaced objects. Documented residuals are Darwin's lack of inode-conditional rename/unlink against a noncooperative same-UID process, possible staging residue after abrupt interruption or detected hostile replacement, and best-effort parent-directory durability—not a cooperative direct-to-final write or path-redirection fallback.
- Make launch at login explicitly opt-in. Reset the unverifiable pre-release automatic-registration state, remove stale registration, and preserve subsequent user choices with a versioned consent marker.
- Add a full-history public-release audit for credential patterns, concrete personal home paths, current-tree placeholders, historical PNG/JPEG/ICNS metadata, and commit/tag author, committer, and tagger email metadata; configure the unpushed local CI definition to run it from a full-history checkout. Already-public legacy identity metadata remains in immutable history without exposing its values in audit output or the exact-SHA exception file, while new published commits and annotated tags require GitHub noreply identities.
- Freeze the public-beta compatibility boundary in policy documentation: bundle and Keychain identities, SemVer/build/schema behavior, macOS 14.0 deployment target, planned initial Apple Silicon target, minimum-OS runtime evidence gate, and internal/unstable Swift library products.
- Add support, governance, compatibility, security, privacy, contribution, and distribution guidance. The current manual unsigned workflow accepts one existing annotated tag and exact commit, runs the complete app/history/public-surface gates, retains the exact DMG/checksum pair, and creates a **draft prerelease** only. It has no Apple credentials or publication command. The older signed-candidate workflows and scripts remain non-gating historical engineering evidence.
- Fail closed on missing/non-integral profile schema versions, nil included ColorSync values, and snapshot capability-group mismatches without blocking unrelated snapshot groups. Preserve only the explicit schema 0→1 migration.
- Remove runtime coordinate collection/cache and its Settings refresh surface. Location authorization now exists only to read the current Wi-Fi SSID during an explicit Capture; imported location conditions remain dormant schema data.
- Keep the final Apply decision honest without complicating the flow: Apply Preview keeps explicit read-only and protected-change guidance but does not repeat the repository's hardware-verification status inside the dialog. Planned changes use two columns at standard width and one column in narrow/accessibility layouts. Decision actions follow the review content in one overflow-capable scroll sequence, Escape remains the cancel shortcut, and Apply is not a default Return-key action.
- Complete the source-level productization polish: preserve full readiness/action copy at 368 points, keep populated IPv4 fields visibly labelled, move profile deletion into the secondary menu, consolidate stable Apply warnings into one Safety summary, compare dirty-draft profile identities in labelled rows, expose safe destination retry, localize Korean beta/breadcrumb/validation copy consistently, and center sparse About/error content without weakening scroll or keyboard behavior. Deterministic unit and synthetic offscreen evidence do not close installed-accessibility, hardware, TCC, or distribution gates.
- Prepare the user-facing public surface locally: rewritten README, English/Korean user guides, profile-schema and adapter-contract references, launch copy, bilingual static site, and public media regenerated from exact committed application source `bc3ec58e2f1f13e3c47be3e879fed957564012cd`. The Capture/Edit/Review screenshots, silent bilingual-captioned demo, deterministic social preview, eight-file public manifest, 11-file source/AX manifest, and asset provenance are synchronized and locally verified; superseded unmanifested evidence was removed and the verifier now rejects unexpected source-evidence files.
- Verify the site's privacy boundary locally: no project analytics, client tracking, project-set cookies, account, database, object storage, service binding, or download; disclose hosting-provider aggregate operations and the two pinned tab-scoped vinext router guards instead of claiming that no provider processing exists.
- Keep the holding site and its provenance-reviewed media in a dedicated CI gate: exact Node version, lockfile-only install with lifecycle scripts disabled, dependency-advisory audit, site build/lint/rendered-output tests, and complete public/source asset verification. The job is prepared locally and remains unpushed/unproven on the effective default branch.
- Keep the site renderer's launch switch data-only: closed-schema tracked metadata permits only `holding` with no release URL or `published` with the exact canonical `v0.1.0` GitHub Release URL. The immutable Release notes are self-contained and reject branch-lifecycle document links. The broader launch uses a locally pre-reviewed, unpushed public-copy finalization patch only after the Release is visibly public; it synchronizes both publication records, README, the English/Korean guide index and guides, PRIVACY, SUPPORT-MATRIX, SECURITY, SUPPORT, and required status records without component-code changes. Its review tree and protected-merge tree must match, and the exact two CI jobs must pass on both the review head and final `master` SHA before deployment. A deterministic closed-schema gate exercises valid holding/published fixtures and rejects stale, negated, one-language, wrong/mixed/general/direct-asset URL, unsafe CTA, or disabled-private-reporting copy across nine public surfaces. The tracked state remains `holding` and nothing was deployed.
- Pass integrated non-live `make verify` on 2026-07-22 with 5,298 deterministic checks/assertions against the current `v0.0.9`/build-1 source: 516 app checks (192 XCTest, 323 default Swift Testing cases across 39 suites, and one isolated native popover case in a 40th Swift Testing suite) plus 4,782 release-tooling assertions (374 base release-policy, 8 Mach-O compatibility-verifier, 659 remote-controls v1 policy/normalizer, 210 remote-controls v2 lifecycle-policy, 86 remote-controls v3 lifecycle-policy, 71 remote-controls v2 collector, 17 remote-controls v3 collector, 407 publication-approval policy, 1,386 external-beta/inventory/lineage/template policy, 132 collector-wrapper mock, 19 release-evidence history, 57 draft-reconciler mock, 261 artifact-restoration mock, 557 approved-publication mock, 306 legacy-workflow-containment mock, and 232 shell/workflow guard assertions). The regenerated `artifacts/Desk-Setup-Switcher-0.0.9-unsigned.dmg` has SHA-256 `2a743a6df6c14ad4b2ae3b1fc4ecc5bdeb7527089165d3ed7e6db32c1d5cf0c4`; it remains local development evidence, was not uploaded or published, and the DMG is not byte-for-byte reproducible. The exact `arm64+x86_64` set and per-slice macOS 14.0 `LC_BUILD_VERSION` fail closed and are byte-bound to the executable SHA-256 after signing and after final-DMG mounting. The 39-assertion public-release audit fixture suite and complete-history/current-asset production scan passed on 2026-07-22 after the current source and media commits. The release assertions do not prove a real inventory review, external tester result, credentialed signing/notarization, protected-remote, or publication run.
- Pass the local site build/lint/rendered-HTML tests, pinned dependency audit, public-asset checksum/metadata/video/caption checks, complete-history public-release audit, and integrated diff checks. No site, tag, release, or promotional post was published.
- Add an itemized [release evidence template](RELEASE-EVIDENCE-TEMPLATE.md), [external beta report](EXTERNAL-BETA-REPORT-TEMPLATE.md), curated English/Korean [`v0.1.0` notes](releases/v0.1.0.md), and immutable [incident/patch runbook](RELEASE-INCIDENT-RUNBOOK.md). The templates define required proof, while the notes contain copy only; neither makes a pending gate pass.
- Record the exact [remote release controls audit](REMOTE-RELEASE-CONTROLS-AUDIT-2026-07-18.md): the effective unsigned `v0.1.0` publication path, absent branch/tag/environment protections, empty repository secret/variable name lists, disabled immutable/private-reporting controls, pending one-maintainer reviewer-policy decision, stale repository metadata, and the approval-bound containment → feature branch → PR → read-back sequence. No credential value was inspected and no remote state was changed.
- Recheck that boundary with authenticated read-only GitHub queries on 2026-07-20, 2026-07-21, and 2026-07-22. At the 2026-07-22 13:48 KST observation, remote `master` was `1489b7fcb41ffa7e55a43ed65e6befc538838140`; the audited local release-control source `de4f805cfadf5fdfd1266d07286d27192794ca33` was its descendant by 39 commits. Remote workflows were only CI plus active historical Release workflow `311269012`; `master` was unprotected (`protected:false`, branch-protection 404), with zero rulesets, environments, repository Actions secret/variable names, `v*` tags, Releases, and Release-workflow runs. Immutable Releases, private reporting, and SHA pinning were disabled; Actions were unrestricted; Homepage/topics/Pages/`needs-triage` were absent, Discussions was disabled, and the description was stale. Public/MIT/Issues, the read-only workflow token, secret scanning, push protection, Dependabot security updates, and existing successful remote-master CI were enabled. This was blocker evidence, not a passing final-pre-tag gate, and it changed no remote state.
- Add a local fail-closed legacy-workflow containment helper. Its GET-only plan makes two full anchored observations and writes an external owner-only receipt; a separately approved apply revalidates that exact receipt, performs two fresh observations, permits at most one fixed bodyless disable PUT, requires 204/empty plus two stable post-observations, and writes a separate success receipt. Already-disabled is a zero-PUT success; any post-PUT uncertainty is exit 75 with no automatic retry and the helper contains no enable/tag/Release/push path. GitHub CLI 2.95-compatible paginated projection and strict JSON-line canonicalization pass 306 local assertions. On 2026-07-22, private uncommitted `legacy-workflow-containment-plan-de4f805-20260722.json` was created under a mode-0700 parent as a mode-0600 file, bound exact local HEAD `de4f805cfadf5fdfd1266d07286d27192794ca33`/four tool blobs plus active/zero-tag/zero-Release state, and passed a separate `validate-plan` invocation using the same checked-in validator at digest `bb53444e29871dd077d975128f0d41299d484d694429939a5e9f7daa11e0d4e6`. Apply accepts it only from a clean checkout of that bound HEAD; a later HEAD must create a new plan. No apply, PUT, push, tag, dispatch, or other remote mutation occurred; the receipt is planning evidence, not containment.
- Extend the fail-closed remote-controls verifier into a three-phase v3 lifecycle with strict synthetic fixtures and a read-only GitHub collector. It binds the exact legacy, signed-candidate, CI, and publication workflow identities/blobs plus the complete active-workflow inventory; both required CI checks, check runs, and jobs from one successful check suite and pinned workflow run; effective `master` and split release-tag rules; two protected environments; actor identities; separated credential-name scopes; Actions/security controls; and fresh phase-specific manual-record digests. `predecessor-pre-tag` requires zero version tags and Releases; `final-pre-tag` requires only the exact direct annotated predecessor tag and zero Releases; `pre-publication` requires both exact direct annotated-tag objects and one exact final draft prerelease. Every release-critical remote observation is collected twice and must normalize identically. The authoritative policy remains `configured:false` until its complete repository/workflow/operator/reviewer/publisher/approval identity is reviewed, and the unavailable API facts remain separate Settings/manual gates.
- Make signed-draft preparation recoverable without rebuilding: preserve the exact nine assets from both `v0.0.9`/build-1 and `v0.1.0`/build-2 in distinct immutable attempt-1 origin-run artifacts, then use a separate draft dispatch bound only to the final origin run, artifact ID, and archive digest. Verify each raw archive, exact files, signed candidate, and attestations; reject conflicting metadata/assets; and permit only additive upload of missing byte-identical final assets before full redownload verification. Neither origin build is ever rerun, the predecessor creates no Release, and no clobber, Release edit/delete/publication, or tag mutation is allowed.
- Add an approval-bound publication workflow and closed-schema policy that restore both exact attempt-1 candidates, prove the linear P→P1→F→F1 first-parent evidence histories and tag-bound digests, revalidate both approval-commit CI jobs plus both tags and the exact final draft/nine assets/attestations, actor and token ownership, remote-controls/manual evidence, canonical chronology, and immutable-release state immediately before one exact-ID PATCH. The predecessor is fully reverified from its tag's own code in a private detached worktree. After the transition it verifies the public prerelease and re-downloads all nine final assets. Any publication-side signal, cancellation, host loss, incomplete log, or ordinary failure after a PATCH attempt is explicitly incident-only. The policy and publisher assertions are local/mock evidence; no remote publication occurred.
- Replace the opaque beta gate with descriptor-bound `external-beta/v3` reports and `external-beta-set/v2`, an actual-byte `candidate-inventory/v1`, and `predecessor-lineage/v3`. The contracts bind the retained protected `v0.0.9`/build-1 origin to the current `v0.1.0`/build-2 origin and require that exact upgrade in all three reports; each report also binds Finder copies at exact `/Applications/Desk Setup Switcher.app`, DMG eject-before-launch, and installed identities from both release manifests; the prior first-beta not-applicable branch is removed. Publication approval v2 consumes the verifier's descriptor-read digests for both release manifests/provenance records, inventory, lineage, set, ordered reports, and Sonoma report immediately before the sole PATCH. Remote-history completeness and real tester identity remain protected reviewer trust boundaries. This is deterministic local/mock policy evidence only—no inventory review, tester result, signing run, or publication has occurred.
- Keep the policy-owned stdout-only rejected-placeholder generator to the four supported inventory, lineage, report, and set shapes. Generated JSON uses the exact production key structure but reserved non-evidence values, false gates, invalid IDs/times/digests, and no host or candidate input; `verify-set` rejects it explicitly, and the public-history audit rejects a tracked sentinel under release evidence. This closes the operator-scaffolding gap without claiming an inventory review, tester result, or digest lineage.

Mandatory gates before public v0.1.0:

- Merge the manual-only unsigned release-preparation workflow and prove that it binds one existing annotated `v0.1.0` tag, exact commit, bundle version, exact DMG/checksum pair, and bilingual notes while creating only a draft prerelease. No workflow may publish automatically, create/move/delete a tag, overwrite assets, deploy the site, or consume Apple credentials.
- Protect the default branch and `v*` tag update/deletion boundary, enable immutable releases and private vulnerability reporting, and retain explicit human publication approval.
- Merge the locally reviewed guides, support/security routes, and provenance-reviewed media before deploying the bilingual site; set approved canonical HTTPS/release URLs, complete a bounded manual browser and final bilingual-copy pass, then verify every public link from a clean session.
- Complete exact-candidate evidence for browser download and real quarantine, checksum verification, the expected first-launch unidentified-developer block, one **Open Anyway** decision without disabling Gatekeeper, Finder installation at exact `/Applications/Desk Setup Switcher.app`, DMG eject-before-launch, first launch/login default-off, schema 0→1 migration, backup recovery, import/export, diagnostics, uninstall, and optional app-owned data removal.
- Complete at least one Apple Silicon external lifecycle report bound to the exact final DMG/checksum on macOS 14 Sonoma, with zero public P0/P1 issues and a confidential security-responder zero-blocker sign-off. Intel remains unclaimed until physical verification exists.
- Obtain the user's explicit approval for the final artifact, tag, release notes, site publication, and promotional posts. Until then, this milestone is **not a public release**.
- Homebrew remains a later optional milestone; it is not used to hide or bypass the unsigned Gatekeeper boundary.

Full VoiceOver certification is intentionally excluded from this release goal and is not claimed. The bounded accessibility contract remains localized keyboard behavior, accessible names/values/help where implemented, and non-color state cues; full VoiceOver/rotor evidence may be pursued independently without blocking v0.1.0.
