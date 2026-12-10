# Technical specification

## Status and target

This is both the implementation contract and a description of the pre-release architecture. The current repository source is deliberately `0.0.9`/build 1, the protected predecessor for the planned `0.1.0`/build-2 public beta. A native Swift/SwiftUI menu-bar application, checked-in generated Xcode project, and Swift Package core/system/app targets have a macOS 14.0 deployment target. The planned initial beta target is Apple Silicon on macOS 14 or later, but current runtime evidence is from macOS 26.5.2; an exact-candidate lifecycle report on Apple Silicon/macOS 14 Sonoma is still required before claiming macOS 14 support. Core and adapter behavior can be tested without launching the app or changing the host Mac.

The repository targets both `arm64-apple-macos14.0` and `x86_64-apple-macos14.0`. The apply-reliability Swift Debug/Release, universal Xcode Debug/Release, Analyze, and packaged builds passed local `make verify` on 2026-07-14. No physical Intel Mac has been tested. Scripts use a process-local `DEVELOPER_DIR` fallback when full Xcode is installed but `xcode-select` points to Command Line Tools.

## Module boundaries

```text
DeskSetupSwitcherApp (AppKit tray ownership, SwiftUI content, settings, permissions)
        |
DeskSetupPresentation (draft state, friendly summaries, action/input presentation)
        |
DeskSetupCore (models, validation, conditions, persistence, planning)
        |
DeskSetupSystem (display, audio, network, input, conditions, Keychain)
        |
Public macOS frameworks / explicitly isolated experimental preferences
```

UI code never calls Core Graphics, Core Audio, CoreWLAN, SystemConfiguration, or preference mutation directly. `DeskSetupPresentation` depends on Core value types but not SwiftUI, AppKit, or system adapters. `DeskSetupCore` has no dependency on UI frameworks and tests use mock adapters.

## Concurrency

- UI models and dialogs are `@MainActor`.
- One app-lifetime `ProfileEditorModel` owns the pure draft session across Settings-window presentation and responsive layout changes. Profile saves return typed asynchronous results before the UI changes draft state; current-state capture is initiated from the tray and creates a reviewable profile instead of replacing an open draft.
- A menu Apply request first resolves the pure dirty-draft decision. No profile or system planning begins until save/discard/cancel completes; per-profile preparation state prevents duplicate requests.
- Profile persistence and transaction coordination are actors.
- Only one apply transaction may run at a time.
- The UI can cancel before execution. In-flight transaction cancellation between planned operations is not currently exposed; fatal failures and explicit high-risk rollback are the implemented interruption/recovery paths.
- Read-only groups and condition sources are attempted in stable order, with per-source failure isolation and deterministic result ordering.

## Versioned profile format

The top-level document contains:

- `schemaVersion`
- `profiles`
- `selectedProfileID`
- `updatedAt`

Every profile uses UUID identity and contains metadata, ordered setting groups, per-option inclusion flags, typed setting payloads, typed conditions, and an optional last application summary. The legacy profile-level `isEnabled` field remains decodable but normalization forces it to `true`; it is no longer user-editable or an applicability gate. Dates encode as UTC ISO-8601 with nine fractional-second digits and decode both fractional and legacy whole-second values. Unknown future fields are ignored; unknown required enum values fail validation with a user-facing error.

`ProfileApplicabilityNormalizer` applies the current surface/support policy without changing the schema or deleting values. It forces legacy activation to true; recognizes the five current Audio leaves plus key repeat interval and initial repeat delay; and excludes every Display leaf and group, keyboard brightness, pointer speed, natural scrolling, standard-function-key behavior, audio system-output, Wi‑Fi power/SSID, global IPv4, DNS, and proxy leaves. A new Capture includes readable current values and an explicit editor change opts a current leaf in; decode/normalization alone never reactivates formerly dormant data. Group inclusion derives from current included leaves. The transform is idempotent and runs at codec decode, local-store load/update, import, snapshot construction, and engine preparation boundaries. Thus older local or imported Display data cannot become a hidden mutation in normal or force mode, while round trips retain its values.

Current controls use typed ephemeral catalogs in `AdapterSnapshot` for Core Audio devices and writable volume/mute controls plus repeat controls. The lower-level snapshot type retains Display and Network catalogs for compatibility tests, but `LiveAdapterFactory` does not register those adapters in the normal app flow. The editor projects a control only when its capability evidence proves the complete vertical slice. Catalog entries, runtime identifiers, and rollback dictionaries are not part of `DeskProfile` JSON.

### Import limits

- Maximum file size: 5 MiB
- Maximum profiles per document: 500
- Maximum conditions per profile: 100
- Maximum user-visible string length: 1,024 Unicode scalar values
- Profile IDs must be unique
- Imported data may not contain paths or URLs used for file access
- Unsupported future schema versions are rejected without modifying current data

Migrations are explicit sequential transforms. The original imported file is never overwritten.

## Local storage

Canonical data lives under `~/Library/Application Support/Desk Setup Switcher/`.

1. Encode and validate a complete replacement document.
2. Open and verify the owner-controlled parent directory once, then remove and absence-verify extended ACLs on managed directories/files, create a short uniquely named sibling staging file, remove any inherited ACL, enforce `0600`, write, and synchronize it relative to that directory descriptor.
3. Revalidate the parent path and destination identity, then use `RENAME_EXCL` for an initially missing destination or `RENAME_SWAP` for an existing regular file. Verify the committed identities and perform only no-follow, identity-guarded rollback/cleanup relative to the same descriptor. There is no path-based mutation fallback.
4. Retain the last known-good backup.
5. On decoding failure, copy the bad file to a timestamped `Quarantine` directory, restore the valid backup when possible, and otherwise start with an empty document while surfacing diagnostics.
6. Enforce 0700 on app-managed profile/quarantine directories and 0600 on primary, backup, and quarantined files.

Darwin does not expose inode-conditional rename or unlink. The descriptor anchor, exclusive/swap operations, post-checks, and guarded rollback close the ancestor-redirection class and narrow leaf races, but cannot provide a kernel-level compare-and-swap guarantee against a noncooperative process running as the same UID. Replacing an existing leaf requires a swap followed by a separate unlink; abrupt process or power loss between them can leave the former private `0600` file under its randomized staging name. Parent-directory sync is best effort, so perfect sudden-power-loss durability is not claimed.

Export uses a user-selected destination and a distinct no-overwrite mode of the atomic writer. The selected parent is opened and identity-bound only when it is current-user-owned without shared POSIX writes, current-user-owned and sticky, or root-owned and sticky such as macOS `/tmp`; other-owner, non-sticky shared-write, and any extended-ACL ALLOW parent fails closed, while deny-only ACLs remain compatible. The short randomized sibling staging file has inherited ACLs removed and absence-verified before `0600` enforcement, is identity-revalidated immediately before commit, and does not inherit the final leaf's possible `NAME_MAX` length. Complete encoded bytes are synchronized before `RENAME_EXCL`, so any existing directory entry wins without cooperative replacement. Tests cover ALLOW-ACL rejection and inherited-ACL removal, commit-boundary destination insertion, existing regular/special entries, parent/staging replacement, maximum-length leaves, and injected failures before and after commit. The cooperative path publishes only complete bytes; a noncooperative same-UID process retains the documented final adjacent-syscall race. An abrupt stop before rename can leave a private staging residue; a detected staging replacement is deliberately not deleted; parent-directory sync remains best effort. Import reads only the selected file and passes the same size, schema, and semantic validation. Secrets use Keychain; profiles and backups never contain passwords.

## Profile draft and presentation state

`ProfileDraftSession` stores the selected saved profile, the user-editable draft, and an optional pending selection target. Dirty comparison covers name, description, symbol, settings/inclusion values, and conditions but deliberately ignores the legacy activation bit; last-application and storage metadata are not user-editable draft fields. Selection or replacement while dirty requires a typed save, discard, or cancel resolution.

Save marks the session clean only after `ProfileStore` returns the persisted value. Immediately before update, `ApplicationModel` reloads the authoritative profile and merges only editable draft fields so a stale draft cannot overwrite a newer last-application result or timestamp. The current Settings surface intentionally has no current-settings draft refresh action. Tray Capture rejects a snapshot without any usable payload and atomically creates plus selects the new reviewable profile in one store replacement.

Audio and Input share one vertically scrolling editor with seven directly visible kinds: output device/volume/mute, input device/volume, key repeat speed, and repeat delay. `VisibleSettingRegistry` requires exactly those seven kinds. Output and Input are flat sections separated by a divider; the redundant Sound heading and large section containers are absent, and the mute switch is trailing aligned. There is no Display, internal rail, segmented selector, Advanced disclosure, or Network editor route. `ProfileApplicabilityNormalizer` keeps the five Audio leaves and two repeat leaves applicable while disabling all Display, keyboard-brightness, legacy Network, pointer-speed, natural-scrolling, standard-function-key, and other retired options at decode/store/plan boundaries without deleting their values. `LiveAdapterFactory` constructs only Audio and Input adapters, and Capture bypasses Location and Input Monitoring permission. The Input adapter uses experimental undocumented CFPreferences keys for repeat values and has no keyboard-brightness runtime path. Device catalogs and per-device writable controls remain runtime-only. Last-application metadata remains stored but is not rendered. Display and Network adapter details below are compatibility/mock primitives, not current profile settings.

The current app does not expose condition editing. Persisted and imported conditions remain part of dirty comparison and storage for schema round trips, but current manual readiness, preview, and execution deliberately pass the dormant condition policy as non-blocking. The pure evaluator and condition choice/input-validation utilities remain compatibility regression support, not a current Settings feature. `DeskSetupPresentation` also owns deterministic included-value summaries, technical-detail separation, operation preview text, the state-aware primary action, dirty-Apply decisions, capture summaries, result/read-back classification, and field validation. Localization and accessibility delivery remain app-layer responsibilities so device names and other user data are never treated as localization keys.

## Adapter contract

Every setting adapter exposes the same operations:

- `capability()`: supported, experimental, permission-required, temporarily unavailable, or unsupported, with reason
- `snapshot()`: read-only state plus detected/unreadable/permission-required/unsupported items
- `validate(desired, snapshot)`: typed issues and fatality
- `plan(desired, snapshot, mode)`: ordered no-op-filtered operations and rollback metadata
- `apply(operation)`: per-item result
- `confirm(operation)`: promote an already-applied temporary high-risk operation; most adapters use the no-op success default
- `rollback(operation)`: per-item rollback result using the operation's rollback payload
- `diagnostics()`: safe adapter-originated support entries

Adapters are injected by group identifier. Domain tests never construct live adapters. The app currently persists sanitized transaction/snapshot/storage/login/safety events; it does not yet aggregate every adapter's optional `diagnostics()` result.

## Apply transaction

```text
resolve dirty draft -> normalize profile -> snapshot capabilities -> validate -> plan
         -> capture backup -> apply low-risk operations in order
         -> success OR fatal error -> reverse rollback
         -> fresh read-only plan -> verified / not verified result
```

One primary menu slot selects normal mode for a Ready profile with operations and available-items/force mode for a Partial profile with executable operations. Normal mode rejects a plan with any included applicable unavailable item. Force mode records unavailable changed items as omissions and proceeds only after explicit UI confirmation. A plan with zero applicable operations is rejected in both modes with a distinct already-matches or no-available-work reason. Adapter no-op comparison occurs before capability/rollback omissions so an already-satisfied included value cannot create a false partial state. A usable cached action can remain enabled during refresh, but transaction/protected-change locks and per-profile preparation always block execution. No-op comparisons are adapter-specific and tolerate insignificant numeric variance.

The preview is not an execution authorization for stale state. Before preview, a dirty editor draft must be explicitly saved, discarded, or left untouched by cancel; save failure never advances. Immediately before applying, the app reloads the current profile, recaptures readiness facts and adapter snapshots, and prepares a fresh plan under the dormant-condition manual policy. Generated timestamps and IDs may differ, but capabilities, readiness, validation, operations, omissions, payload values, and rollback values must be execution-equivalent. JSON object key ordering is canonicalized before payload comparison because encoder order is not state; non-JSON bytes and changed JSON values still require exact equality. Any meaningful difference replaces the request with a refreshed preview.

Each planned operation declares risk and fatal-on-failure behavior. The generic registry retains the historical stable group order, but the normal app registry contains only Input and Audio and current normalized profiles can plan only those groups. Display and Network values are excluded before adapter lookup, including in force mode. There is no general dependency graph in schema version 1.

The transaction engine retains its generic protected-change machinery for lower-level Display and Network compatibility tests, but the current profile workflow cannot create those operations and therefore does not present their 15-second safety prompt. These legacy paths remain mock verified only.

After an execution without pending protected confirmation—or after Keep finalizes one—the app performs a fresh read-only preparation. `PostApplyVerificationResult` compares the originally executed group/key references with operations still required. A succeeded operation becomes `notVerified` when it remains required or when its group cannot be read back because capability, snapshot, fatal validation, or infrastructure preparation is unavailable; intentional force omissions and newly required operations remain separate. The compact result card and itemized detail present succeeded, failed, skipped, unsupported, rollback, rollback-failed, and not-verified counts without payload values. This verifies adapter-observable state only; it is not a claim about perceived hardware behavior.

Rollback presentation reconciles a rollback with its original result by operation UUID, not a shared group/key pair, so multiple same-key operations cannot replace each other. A successful rollback replaces only the matching prior success; an initiating apply failure remains a failure even when restoration succeeds. Likewise, a force apply with omissions or unsupported work remains an operational Partial result rather than being promoted to Applied merely because its executable operations succeeded.

The experimental Input adapter snapshots immediately after synchronizing a repeat-preference write. A value mismatch returns a failed item rather than success. Rollback carries only the typed prior value captured during planning. Tests inject preference read-back and are deterministic; no live Input mutation has been run.

A failure is fatal only when continuing could create an inconsistent or unsafe configuration. Because an adapter can partially mutate before reporting failure, a fatal failing operation with rollback data is conservatively rolled back before earlier completed operations are reversed. Rollback failure is recorded separately and never replaces the original error.

## Capability and permission behavior

Capabilities are values, not thrown control flow. Permission denial produces an unavailable item and leaves unrelated groups operational. Keyboard Capture reads only repeat preferences and never checks or requests Input Monitoring. The app explains location use before its explicit permission action; stored legacy location conditions remain decodable but do not participate in current manual readiness or Apply. A complete SSID-triggered permission UX matrix is still pending. Login-item UI refreshes the effective macOS status when App Settings opens and exposes status refresh/retry only for mismatch, approval, or error states; there is no permanent technical-details disclosure. This presentation does not alter TCC or `SMAppService` semantics. Listing or selecting a Core Audio input device does not start microphone capture and must not request microphone permission.

## Stable device identity

- Display: UUID when available plus vendor/model/serial, built-in flag, and a conservative fallback fingerprint; runtime display IDs are session-only.
- Audio: Core Audio device UID; names are presentation only.
- Keyboard: repeat values are global preferences. Keyboard brightness remains a dormant schema value and has no runtime identity or adapter path.
- Network: persisted service identity is service kind plus service name and interface type. BSD interface names and SystemConfiguration service IDs are runtime/session-only resolution data; SSIDs are condition values, not credentials.
- USB/hardware: stable registry attributes available through public IOKit APIs, with capability reasons when identity is ambiguous.

Ambiguous matching never silently chooses a device. It produces a validation issue that the user can resolve.

For Wi-Fi, CoreWLAN's powered-on `nil` SSID is also treated as ambiguous/unavailable rather than “not associated,” so it cannot become a disassociation rollback assumption. Saved-network association requires a read-only preflight of the target saved profile/access and, when currently associated, a preflighted rollback association. If either side is not safely restorable, the switch is omitted.

## Logging and diagnostics

Structured local log entries contain timestamp, severity, component, safe event code, and a redacted summary. The redactor removes secrets, exact location, SSIDs where diagnostics do not need them, IP host portions, filesystem home paths, and Keychain material. Logs rotate by size and count. There is no remote logger and no application-owned outbound network request.

## App lifecycle

`LSUIElement` requests an accessory/menu-bar lifecycle. Production owns one `NSStatusItem`, one `.applicationDefined` `NSPopover`, and one persistent `NSHostingController`; SwiftUI supplies contained tray content but does not own the surface lifecycle. `TrayGeometry` selects a 368-point-wide viewport. One-to-three-profile content is measured once in a detached, non-interactive hosting view before opening, using the same localized content without its ScrollView or scroll/focus tasks. The resulting height is rounded up and clamped to the active screen and 560-point maximum. The 260/260/316/480/560-point count tiers remain fallbacks for 0/1/2/3/4+ profiles when fitting is unavailable, with empty/overflow policy unchanged. `TrayOpenSessionGeometry` freezes the selected viewport for the open generation; attached content never feeds back another size. The root ignores the native container's horizontal safe area and applies exactly one symmetric 16-point inset. Empty idle content is non-scrolling; all nonempty/transient overflow uses one generation-keyed `ScrollView` with a top default and size-based bounce.

`TrayActionRouter` is the only close/order-out boundary. Every `TrayAction` declares `stayOpen`, `handoff(destination)`, or `terminate`. Stay-open execution receives no surface reference. Handoff presents an app-lifetime Settings/workflow window, awaits visible and key state, checks that the originating generation is still current, then closes. Identical in-flight actions coalesce; failed/cancelled destinations leave the tray open; old completions cannot close a reopened tray. The status-item owner installs scoped outside-mouse and app-deactivation dismissal monitors only while open. Esc is handled by the root command. No global key monitor, event injection, UI automation, or arbitrary presentation delay is used.

App-lifetime controllers own deletion/focus intent, capture phase/task, permission task, dirty-draft decisions, apply preview/safety/result work, and destination errors. Popover disappearance does not cancel or duplicate these operations. Persistent `NSWindowController` + `NSHostingController` surfaces handle Settings, permission, dirty capture/apply, preview, safety confirmation, and result details. Settings retains its 680×480 minimum, one 210-point-sidebar/390-point-minimum-editor horizontal anatomy, stable footer/action bars, and shared navigation/editor objects. A presentation generation resets scroll only when a hidden window reopens; profile identity resets it when selection changes. The runtime catalog remains unchanged while a read-only refresh is in flight, adopts at most its first completed refresh in that presentation, and remains fixed until a true reopen. Workflow child screens fill one persistent canvas; each new apply request supplies a new top-reset identity. Apply Preview starts at 620×440 with a 520×360 minimum and keeps one ordered review-to-decision scroll sequence for genuine overflow. It leads with localized change/skip/review counts and compact before → after operation cards. Standard-width, non-accessibility layouts use two 250-point-minimum columns when at least 510 points are available; narrower or accessibility-text layouts use one column. Omissions, validation, and rejections stay inside one disclosure, and a blocking plan expands it automatically. The preview does not repeat the repository's hardware-verification status. Refreshed-plan warning, protected-change timer, and final decision notice remain visible outside ordinary collapsed details. The standard two-change state keeps both actions visible without scrolling; at the accessibility-text minimum, the plan appears before the decision actions in the scroll sequence. Escape remains the cancel shortcut and Apply has no default Return shortcut.

Profile rows expose one state-aware Review slot and direct Edit. Ready selects Review; Partial with executable operations changes the same button to Review Available. These actions open a persistent preview and never mutate settings. The separate Apply Profile confirmation repeats read-only preparation, starts the adapter transaction only when execution-equivalent, and otherwise returns to a visibly marked refreshed review. Rejected confirmation guards surface a workflow error. No ellipsis, separate availability review, or manual-refresh control is present. Readiness refreshes automatically when the menu opens, and old applied/failed outcomes are retained in the result presentation rather than permanently overriding new readiness. Apply results appear as a compact menu card with a Details sheet.

Direct Edit and general Settings select the shared navigation tab, show the owned window, and activate the accessory app; direct Edit also routes dirty-draft replacement through save/discard/cancel. The same protected decision now precedes Apply. The app owns profile draft state above the hosted Settings view and prompts save/discard/cancel before ordinary termination when the draft is dirty; an active apply transaction or pending protected confirmation retains termination deferral and triggers rollback. A historical 2026-07-15 installed interaction verified the window is AX-resizable and preserves selection, draft value, focus, and Save availability across 980→680→980; it predates the flat editor. `SMAppService.mainApp` controls login-at-launch; registration failure remains visible and nonfatal. Baseline default-on registration succeeded, Background Task Management reported `[enabled, allowed, notified]`, UI opt-out disabled it, and re-enable restored enabled status. Final cleanup opted out and left only disabled BTM history. Current-tree approval-required/retry states and actual login-at-boot after a reboot remain untested.

## Testing policy

- Unit: serialization, migration, validation, conditions, identity matching, CIDR, planning, redaction, error classification, rollback order.
- Presentation unit: saved/draft transitions, save/discard/cancel, external metadata refresh, snapshot-to-draft, inclusion-value preservation, included-value summaries, identifier disclosure, state-aware normal/available-items action selection, dirty-Apply decisions, typed capture summaries, read-back result classification, and field validation. Detected condition choices and typed condition input validation remain compatibility coverage, not current-UI coverage.
- Core/system unit and mock integration: applicability normalization/idempotence and store/import boundaries, additive Keyboard schema compatibility with brightness forced dormant, supported display-mode catalog capture, repeat capability/snapshot/plan/apply/read-back/rollback, crafted legacy-brightness operation rejection, immediate Input read-back disagreement, success, partial available-items apply, dormant-condition manual planning, fatal failure and reverse rollback, rollback failure, missing device, corrupt storage, and import/export.
- Live safe tests: opt-in read-only display, audio, network, input, and readiness-context discovery. Basic login-item registration/status/opt-out/re-enable is manually smoke tested; approval/retry/reboot paths remain pending.
- Live mutation: never in CI and never locally without an explicit environment flag and user action.

All fixtures use synthetic names, documentation-only addresses, and non-personal device identifiers.

The preceding header/editor follow-up passed full local `make verify` with 215 default tests: 112 XCTest cases with five opt-in skips and 103 Swift Testing cases with one opt-in skip. Across both frameworks, five were read-only hardware cases and one was a Keychain-write case. Its 56 presentation-specific cases comprised 29 draft XCTest cases and 27 presentation/condition Swift Testing cases. Swift and universal Xcode Debug/Release, Analyze, DMG/checksum, mounted resources/architectures, and ad-hoc signature classification passed; local DMG SHA-256 was `45772d20e6d7655c41ed4ff5d0261257b98f1361f4cf8cc38ebf837720d5820b`. UI-hardening commit `5f0cabc` and [GitHub Actions run `29181900967`](https://github.com/GGULBAE/easy-switch/actions/runs/29181900967) provide historical remote CI/artifact evidence.

Tray Surface v2 passed integrated non-live `make verify` on 2026-07-15 with 326 default cases: 130 XCTest cases and 196 Swift Testing cases, with six opt-in skips and zero failures. Across both frameworks, five skips are read-only hardware cases and one is a Keychain-write case. Lint/localization policy, Swift Debug/Release, universal Xcode Debug/Release, Analyze, package/checksum, mounted metadata/resources/architectures, and ad-hoc signature classification passed. Separately, `git diff --check` passed. The preceding measured-height and stable permission-handoff gates remain historical evidence.

On 2026-07-20, `DESK_SETUP_LIVE_READ_TESTS=1 make test` passed all 506 then-current app cases on an Apple M5 Mac running macOS 26.5.2. Display, Audio, Network, Input, ConditionContext, and ApplyLivePreparation group/base paths ran read-only. The display gate accepted the legitimate zero-active state while an online session display slept, verified a typed nonfatal empty snapshot in that state, and retained full count, identity, mode, and item assertions whenever active displays existed. The dated run did not itemize actual ColorSync-profile, input-volume, or exact service-IPv4 field presence/read on that host, so those item-level claims and every apply/rollback path remain mock-only. The historical fresh install created one schema-v1 Ready profile from a read-only snapshot with all four groups, and its zero-operation plan kept Apply and Force Apply disabled. There is no live mutation, hardware rollback, live Keychain write, physical Intel, latest permission-flow screenshot, complete keyboard traversal/focused-control AX observation, or TCC matrix evidence. Signing/notarization and release publication were not performed.

## Static and release verification

The preceding UI-stability follow-up passed 375 default non-live cases: 134 XCTest cases with five skipped opt-in cases and 241 Swift Testing cases with two disabled opt-in cases. Lint/localization policy, Swift Debug/Release, universal Xcode Debug/Release, Xcode Analyze, package/checksum creation, and mounted DMG metadata/resource/architecture/signature verification passed. Its historical no-Developer-ID DMG SHA-256 is `516b968718aeb3c1c247e1a2deca7a28d45820d119f31ea992d4b475071f3638`. No live mutation flag was set. That app replaced the `/Applications` bundle and passed read-only identity/version/architecture/signature/executable-equality checks; it was not launched after replacement.

The historical settings-lifecycle/UI-declutter refactor passed 401 default non-live cases: 144 XCTest cases with five skipped opt-in cases and 257 Swift Testing cases with two default-disabled opt-in cases. Lint/localization policy, Swift Debug/Release, universal Xcode Debug/Release, Xcode Analyze, package/checksum creation, and mounted DMG metadata/resource/architecture/signature verification passed. Its historical no-Developer-ID DMG SHA-256 is `f3aa610026179161208dec2cb2ef6185768843becd8e0e56bccc9f8abab37f2b`. No live flag was set, and the package was not installed or launched.

Canonical commands are `build`, `test`, `lint`, `analyze`, `package`, `verify-package`, `verify`, and `clean` through the checked-in Makefile. `lint` includes source-policy checks and English/Korean key-parity, duplicate-key, format-placeholder, and static-localization-key validation. `verify` runs format/lint, app tests, the deterministic release-policy/guard suite, Swift and universal Xcode Debug/Release builds, Xcode Analyze, DMG creation, checksum validation, mounted-DMG inspection, ad-hoc signature classification, and the stricter release app-bundle verifier that rejects unexpected executables or Mach-O files. The local closure gate runs `git diff --check` separately. CI performs no live discovery or system mutation. Initial run `29154880831` for `0d8f510` exposed the Swift 6.1 actor-isolation issue, and repair [run `29155207923`](https://github.com/GGULBAE/easy-switch/actions/runs/29155207923) remains historical compatibility evidence. UI-hardening commit `5f0cabc` passed full `make verify` and unsigned-package upload in [run `29181900967`](https://github.com/GGULBAE/easy-switch/actions/runs/29181900967). The current local workflow definition is unpushed; no current remote CI result is claimed.

The release-only scripts additionally require GitHub's `RUNNER_ENVIRONMENT=github-hosted`. Canonical secret-bearing steps use direct `/bin/bash` exec, copy each secret to a deliberately non-exported variable, and unset its workflow environment name before any child command. Private randomized certificate/Keychain/notary paths live below `RUNNER_TEMP`; only non-secret signing path names pass to later steps through `GITHUB_ENV`. Each decoded credential is removed at the earliest safe point with an absence check. Notarization runs in a tracked process group; catchable `INT`/`TERM` uses a bounded `TERM` grace period, escalates the group to `KILL`, and enters status-preserving cleanup plus an idempotent always-cleanup. `SIGKILL` delivered directly to the runner shell or runner loss necessarily falls back to GitHub-hosted runner teardown, and `security import -P` briefly carries the certificate passphrase in that isolated process argument rather than a child environment. The four-workflow release contract retains distinct attempt-1 exact-nine-asset origins for protected `v0.0.9`/build 1 and `v0.1.0`/build 2. A separate `prepare-draft` dispatch binds only the final origin run/artifact ID/archive SHA-256, verifies its raw archive and attestations before mutation, preserves the manifest's origin run and attempt, and uses a fail-closed additive-only draft reconciler that rejects conflicting state and never clobbers, edits, deletes, publishes, or moves a tag. The predecessor creates no Release. Draft-run retries remain separate from both origin artifacts; rerunning either origin build is forbidden because GitHub full reruns remove that artifact.

Strict, duplicate-key-free notary verification emits the normalized submission ID from its one verified input snapshot. JSON and text sanitizers replace longest overlapping paths first so repository and runner-temp tokens are not consumed by a broader home path. Later release-policy checks still bind the sanitized result and log to the exact submission ID, pre-notary archive, and final evidence manifest. Deterministic mock command tests cover successful/failed import, handoff/cleanup, symlink refusal, child-environment isolation, and tracked cancellation; they do not substitute for a protected credentialed run.

Packaging builds with automatic signing disabled, then ad-hoc signs the staged app. The verifier requires `Signature=adhoc`, no identity authority, a structurally valid signature, no unexpected executable or Mach-O files, exactly `arm64+x86_64`, and macOS 14.0 in each slice's `LC_BUILD_VERSION`. The current `v0.0.9`/build-1 universal `artifacts/Desk-Setup-Switcher-0.0.9-unsigned.dmg` passed the mounted verification gate with SHA-256 `6a77ad1f830f30faa620a1e6f29ab1f9fb035c43ad43b9e6426ddcc58b355cff`; its final ad-hoc-signed mounted and installed executable SHA-256 is `6d67115a107fb35d098b6d8640cadb025a1e60d716235f5ae618b82614411d0a`. It remains local development evidence and was not uploaded or published. Earlier local and installed-interaction checksums remain historical in the completion ledger; downloaded CI artifact ID `8256718472` verified the earlier UI-hardening package at SHA-256 `f3d82b033e8e375c9063a9b72cbd174d94a03f0cdd4414961895db3b3dcfc3f4`. The DMGs are not byte-for-byte reproducible. These signatures provide code integrity only: the app has no Developer ID identity, no notarization, and no verified Gatekeeper trust path.

## Tray reopen and simplified editor specification

### Reopen invariants

- One status item, popover, hosting controller, root SwiftUI tree, and scoped event-monitor pair exist per application lifetime.
- Each open generation has a fixed `contentSize`; the hosting view frame and bounds origins are `(0, 0)` before and after show.
- Native horizontal safe-area values do not participate in SwiftUI content width; the root owns one symmetric 16-point inset.
- `trayDidOpen` creates the open generation and a new top-default scroll identity; after `NSPopover.show`, `trayContentDidAttach` publishes the guarded top-scroll request. The root attaches the anchor ID directly to its first content block, so no anchor-only sibling contributes stack spacing.
- Reopening never reads prior content offset to calculate height and never adds a corrective padding or offset.
- The deterministic AppKit regression corrupts the host origin deliberately and checks 20 open/close cycles.
- Status-item title/width changes are deduplicated and deferred for the complete visible generation because that button is also the popover anchor.

### Persistent destination invariants

- Settings and workflow controllers conform to presentation protocols and are strongly held by the app coordinator.
- A red-close event calls `orderOut` and returns `false` from `windowShouldClose`; controller, root model, and unsaved draft survive.
- Visible destinations participate in the ordinary application/window cycle through one shared coordinator. The first presentation sets `.regular`; hiding the last destination or failing presentation restores `.accessory`.
- Concurrent requests coalesce by presentation generation. Cancellation and completion pass through one exactly-once awaiter.
- Success means visible, key, and ordered front after application activation; only then may the action router close the tray.

### Status-item state

`TrayStatusItemState` is one of `noMatch`, `matching(profileID, symbolName, displayName)`, or `applying(profileID?, symbolName, displayName)`. A matching profile must have a usable readiness cache, contain at least one included applicable payload, and have a known zero-operation plan. Starting a background refresh does not invalidate that cache. The selected profile wins ties. User names are trimmed and capped at 18 characters for the status item; full context remains in localized tooltip/accessibility text. Symbol lookup failure uses `square.stack.3d.up`.

### Visible profile document projection

| Area | Visible controls | Hidden, excluded, or deliberately unpersisted controls |
| --- | --- | --- |
| Metadata | Alias and symbol | Legacy activation, description, and conditions |
| Display | None | All Display values are legacy schema-compatible data and are forced dormant before Capture presentation, validation, planning, and Apply |
| Audio | Default input, default output, input volume, output volume, output mute | System output UID |
| Network | None | All legacy network values, including service IPv4, are dormant; default capture never queries the network adapter |
| Input / Keyboard | Key repeat speed, repeat delay | Keyboard brightness, pointer speed, natural scrolling, standard-function-key behavior |

Hidden values remain meaningful document data. `ProfileApplicabilityNormalizer` excludes their options before readiness and planning, and repeated normalization is idempotent.

### Input volume

`inputVolume` is `SettingOption<Double?>`. Missing JSON decodes as `.excluded(nil)`. Included values must be finite in `0...1`. Snapshot calls the injected or public Core Audio input scalar getter for the default input UID and records unsupported or non-settable capability without failing default-device discovery. Planning requires a matched current device and writable input-volume element, stores the prior scalar as rollback, filters no-ops, and keeps missing or hot-plug failures typed and isolated.

`outputMuted` is `SettingOption<Bool?>`. Missing legacy JSON still decodes as `.excluded(nil)`. Snapshot reads the public Core Audio output mute property for the default output UID and separately catalogs every connected output device's readable/settable mute capability. Planning resolves the profile's eventual output UID, stores the prior Boolean as rollback, applies and reads back the desired value, and treats an unsupported or non-settable changed target as an item-level omission. Volume and mute values remain independently nullable and independently planned; the current UI exposes no participation switches.

### Service IPv4 and legacy ColorSync compatibility

`NetworkServiceIPv4Settings` persists `NetworkServiceIdentity(kind, serviceName, interfaceType)` plus DHCP or manual configuration. The snapshot also carries the exact serialized IPv4 protocol dictionary for rollback, but that data remains session-only. No current editor row or Apply operation is projected for this data. Retained legacy adapter tests cover the earlier contract: a row required one exact portable-identity match plus rollback evidence, and Apply used Authorization Services with `SCPreferencesCreateWithAuthorization`, exact service/protocol re-resolution, lock/set/commit/apply/unlock checks, dynamic-store completion, and exact DHCP/manual read-back. Authorization denial, timeout, mismatch, ambiguity, disappearance, and every preferences failure remain typed and non-secret compatibility behavior.

ColorSync is no longer a capture/edit/apply option. Legacy `ColorSyncProfileTarget` data retains registered profile ID, SHA-256 of ICC file bytes, and display name, but is always normalized to excluded. The following lower-level adapter primitives remain only for compatibility/regression coverage and are not requested by the current profile workflow. Runtime file URLs exist only in the current public ColorSync catalog. The adapter resolves exactly one ID/hash pair for the display, captures the existing custom-profile mapping, applies the new mapping, reads it back, and rolls the exact mapping back on failure or Revert. Display topology applies before color; rollback reverses that order. This contract is ICC profile selection only, not a claim about HDR, pixel encoding, vendor presets, or arbitrary “color mode.”
