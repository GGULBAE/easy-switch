import Foundation
import Testing

@testable import DeskSetupCore
@testable import DeskSetupPresentation
@testable import EasySwitch

@Suite("Tray and profile surface clarity policies")
struct TraySurfaceClarityPolicyTests {
  @Test("About displays the release, beta and build independently in both languages")
  func aboutVersionMetadata() {
    var info: [String: Any] = [
      "CFBundleShortVersionString": "0.1.0", "CFBundleVersion": "6", "EasySwitchBetaNumber": 3,
    ]
    func label(_ language: String) -> String {
      aboutVersionLabel(info: info) { appLocalizedRuntime($0, languageCode: language) }
    }
    #expect(label("ko") == "버전 0.1.0 베타 3 (빌드 6)")
    #expect(label("en") == "Version 0.1.0 Beta 3 (Build 6)")
    info["EasySwitchBetaNumber"] = 4
    info["CFBundleVersion"] = "17"
    #expect(label("ko") == "버전 0.1.0 베타 4 (빌드 17)")
    info["EasySwitchBetaNumber"] = nil
    #expect(label("ko") == "버전 0.1.0 (빌드 17)")
    info["CFBundleVersion"] = nil
    #expect(label("en") == "Version 0.1.0")
    #expect(aboutVersionLabel(info: [:], localize: { $0 }) == "Version —")
  }

  @Test("compact profile actions ship concise English and Korean labels")
  func compactProfileActionCopy() {
    for (language, apply, edit) in [("en", "Review", "Edit"), ("ko", "검토", "수정하기")] {
      #expect(
        appLocalizedRuntime(TrayProfileCardPolicy.applyLabelKey, languageCode: language) == apply)
      #expect(
        appLocalizedRuntime(TrayProfileCardPolicy.editLabelKey, languageCode: language) == edit)
    }
    #expect(TrayProfileCardPolicy.applySystemImage == "chevron.right")
    #expect(
      appLocalizedRuntime(TrayProfileCardPolicy.availableApplyLabelKey, languageCode: "ko")
        == "가능한 항목 검토")
    #expect(
      appLocalizedRuntime(TrayProfileCardPolicy.availableApplyLabelKey, languageCode: "en")
        == "Review Available Settings")
  }

  @Test("tray volume matches the editor and an included false mute remains visible")
  func soundSummaryValues() {
    var settings = ProfileSettings()
    settings.audio.value.outputVolume = .init(value: 0.30891)
    settings.audio.value.inputVolume = .init(value: 1)
    settings.audio.value.outputMuted = .init(value: false)
    let summary = appSettingSummary(settings, snapshot: nil)
    #expect(summary.contains("30.9%"))
    #expect(summary.contains("100%"))
    #expect(summary.contains(appLocalized("Output unmuted")))
    settings.audio.value.inputVolume.isIncluded = false
    settings.audio.value.outputMuted.value = true
    settings.audio.value.outputVolume.value = 0
    let muted = appSettingSummary(settings, snapshot: nil)
    #expect(muted.contains(appLocalized("Output muted")))
    #expect(muted.contains("0%"))
    #expect(!muted.contains("30.9%"))
    ProfileSettingList.exclude(.audioOutputMute, from: &settings)
    #expect(!appSettingSummary(settings, snapshot: nil).contains(appLocalized("Output muted")))
    #expect(settings.audio.value.outputMuted.value == true)
  }

  @Test("keyboard summaries show localized exact targets, including custom values")
  func keyboardTargetSummaries() {
    #expect(appKeyboardTargetSummary(2, isDelay: false, languageCode: "en") == "Key repeat 33 ms")
    #expect(appKeyboardTargetSummary(24, isDelay: false, languageCode: "ko") == "키 반복 400ms")
    #expect(
      appKeyboardTargetSummary(30, isDelay: true, languageCode: "en") == "Repeat delay 500 ms")
    #expect(appKeyboardTargetSummary(68, isDelay: true, languageCode: "ko") == "지연 1133ms")
    #expect(
      appKeyboardTargetSummary(300, isDelay: true, languageCode: "en") == "Repeat delay 5000 ms")
    #expect(appKeyboardTargetSummary(121, isDelay: false, languageCode: "en") == "Key repeat speed")
    #expect(appKeyboardTargetSummary(301, isDelay: true, languageCode: "ko") == "반복 지연 시간")
    #expect(appKeyboardTargetSummary(0, isDelay: false, languageCode: "en") == "Key repeat off")
    #expect(appKeyboardTargetSummary(0, isDelay: false, languageCode: "ko") == "키 반복 끔")
    #expect(appKeyboardTargetSummary(0, isDelay: true, languageCode: "ko") == "반복 지연 시간")
    for value: Double? in [nil, .nan, .infinity, -.infinity, 0.5, -1] {
      #expect(
        appKeyboardTargetSummary(value, isDelay: false, languageCode: "en") == "Key repeat speed")
      #expect(appKeyboardTargetSummary(value, isDelay: true, languageCode: "ko") == "반복 지연 시간")
    }
  }

  @MainActor
  @Test("profile summaries retain exclusions and never expose a saved device UID")
  func keyboardSummaryExclusions() {
    var settings = ProfileSettings()
    for item in ProfileSettingList.order { ProfileSettingList.exclude(item, from: &settings) }
    settings.input.value.keyRepeatInterval = .init(value: 24)
    settings.input.value.initialKeyRepeatDelay = .init(value: 30)
    settings.audio.value.defaultInputUID = .init(value: "synthetic.saved.input.uid")
    let summary = appSettingSummary(settings, snapshot: nil)
    #expect(summary.contains("400"))
    #expect(summary.contains("500"))
    #expect(!summary.contains("synthetic.saved.input.uid"))
    settings.input.value.keyRepeatInterval.isIncluded = false
    #expect(!appSettingSummary(settings, snapshot: nil).contains("400"))
    #expect(appSettingSummary(settings, snapshot: nil).contains("500"))
  }

  @Test("a matching profile gets a persistent non-color current-state cue")
  func currentProfilePresentation() {
    let current = PrimaryApplyActionState(
      kind: .normal,
      isEnabled: false,
      disabledReason: .alreadyMatches
    )
    let available = PrimaryApplyActionState(kind: .normal, isEnabled: true)

    #expect(TrayProfileCardPolicy.isCurrentProfile(current))
    #expect(!TrayProfileCardPolicy.isCurrentProfile(available))
    #expect(TrayProfileCardPolicy.currentStatusSystemImage == "checkmark.seal.fill")
    #expect(
      appLocalizedRuntime(TrayProfileCardPolicy.currentStatusLabelKey, languageCode: "en")
        == "Current setup"
    )
    #expect(
      appLocalizedRuntime(TrayProfileCardPolicy.currentStatusLabelKey, languageCode: "ko")
        == "현재 설정"
    )
  }

  @Test("passive profile explanations stay hidden while actionable reasons remain")
  func compactProfileStatusSlot() {
    for reason: PrimaryApplyDisabledReason? in [nil, .alreadyMatches, .noAvailableOperations] {
      #expect(TrayProfileCardPolicy.visibleDisabledReason(reason) == nil)
    }
    for reason: PrimaryApplyDisabledReason in [
      .preparing, .readinessRefreshing, .applying, .transactionInProgress,
      .pendingSafetyConfirmation, .noIncludedSettings, .temporarilyUnavailable,
    ] {
      #expect(TrayProfileCardPolicy.visibleDisabledReason(reason) == reason)
    }
  }

  @Test("review and direct deletion keep preview and confirmation routing")
  func compactProfileActionRouting() {
    let profileID = UUID()
    for kind: PrimaryApplyActionKind in [.normal, .availableItems] {
      let state = PrimaryApplyActionState(kind: kind, isEnabled: true)
      #expect(
        TrayProfileCardPolicy.applyAction(profileID: profileID, state: state)
          == .openApplyPreview(profileID, kind.mode))
    }
    #expect(TrayProfileCardPolicy.deleteAction(profileID: profileID) == .requestDelete(profileID))
    #expect(TrayProfileCardPolicy.deleteAction(profileID: profileID).disposition == .stayOpen)
  }

  @Test("pristine empty tray exposes one primary capture action instead of a header icon")
  func pristineEmptyTrayCapturePlacement() {
    let placement = TrayCaptureAffordancePolicy.placement(
      profileCount: 0,
      capturePhase: .idle,
      hasCaptureSummary: false,
      hasHandoffError: false
    )

    #expect(placement == .emptyStatePrimary)
    #expect(placement.visibleActionCount == 1)
    #expect(placement.showsEmptyStatePrimary)
    #expect(!placement.showsCompactFooter)
    #expect(placement.focusTarget == .emptyState)
  }

  @Test("profiles and non-idle empty states retain one labeled footer capture action")
  func compactFooterCapturePlacement() {
    let fixtures: [TrayCaptureAffordancePlacement] = [
      TrayCaptureAffordancePolicy.placement(
        profileCount: 1,
        capturePhase: .idle,
        hasCaptureSummary: false,
        hasHandoffError: false
      ),
      TrayCaptureAffordancePolicy.placement(
        profileCount: 0,
        capturePhase: .running,
        hasCaptureSummary: false,
        hasHandoffError: false
      ),
      TrayCaptureAffordancePolicy.placement(
        profileCount: 0,
        capturePhase: .failure("Synthetic failure"),
        hasCaptureSummary: false,
        hasHandoffError: false
      ),
      TrayCaptureAffordancePolicy.placement(
        profileCount: 0,
        capturePhase: .success("Synthetic success"),
        hasCaptureSummary: false,
        hasHandoffError: false
      ),
      TrayCaptureAffordancePolicy.placement(
        profileCount: 0,
        capturePhase: .partial("Synthetic partial result"),
        hasCaptureSummary: false,
        hasHandoffError: false
      ),
      TrayCaptureAffordancePolicy.placement(
        profileCount: 0,
        capturePhase: .idle,
        hasCaptureSummary: true,
        hasHandoffError: false
      ),
      TrayCaptureAffordancePolicy.placement(
        profileCount: 0,
        capturePhase: .idle,
        hasCaptureSummary: false,
        hasHandoffError: true
      ),
    ]

    for placement in fixtures {
      #expect(placement == .compactFooter)
      #expect(placement.visibleActionCount == 1)
      #expect(placement.showsCompactFooter)
      #expect(!placement.showsEmptyStatePrimary)
      #expect(placement.focusTarget == .capture)
    }
  }

  @Test("primary capture copy has matching English and Korean meaning")
  func primaryCaptureLocalizationParity() {
    #expect(
      appLocalizedRuntime(TrayAccessibilityCopy.captureLabel, languageCode: "en")
        == "Capture Current Settings"
    )
    #expect(
      appLocalizedRuntime(TrayAccessibilityCopy.captureLabel, languageCode: "ko")
        == "현재 설정 캡처"
    )
    #expect(
      appLocalizedRuntime(TrayAccessibilityCopy.captureHelp, languageCode: "en")
        == "Reads current settings without changing the Mac and creates a profile."
    )
    #expect(
      appLocalizedRuntime(TrayAccessibilityCopy.captureHelp, languageCode: "ko")
        == "Mac 설정을 변경하지 않고 현재 설정을 읽어 프로필을 만듭니다."
    )
  }

  @Test("quit uses a power symbol instead of a popover-close symbol")
  func quitSymbolCommunicatesApplicationExit() {
    #expect(TrayHeaderIconPolicy.quitSystemImage.hasPrefix("power"))
    #expect(TrayHeaderIconPolicy.quitSystemImage != "xmark")
  }

  @Test("terminal capture results use one card when a summary is available")
  func terminalCaptureResultVisibility() {
    #expect(
      TrayCaptureStatusPresentationPolicy.showsStatusBanner(
        for: .running,
        hasCaptureSummary: false
      )
    )
    #expect(
      TrayCaptureStatusPresentationPolicy.showsStatusBanner(
        for: .success("Saved"),
        hasCaptureSummary: true
      )
    )
    #expect(
      !TrayCaptureStatusPresentationPolicy.showsStatusBanner(
        for: .partial("Partially saved"),
        hasCaptureSummary: true
      )
    )
    #expect(
      !TrayCaptureStatusPresentationPolicy.showsStatusBanner(
        for: .failure("Failed"),
        hasCaptureSummary: true
      )
    )
    #expect(
      TrayCaptureStatusPresentationPolicy.showsStatusBanner(
        for: .failure("Failed without details"),
        hasCaptureSummary: false
      )
    )
  }

  @Test("empty tray becomes scrollable at accessibility text sizes")
  func emptyTrayAccessibilityContainment() {
    let standard = TrayBodyPresentationPolicy.usesStaticEmptyBody(
      profileCount: 0,
      hasCaptureSummary: false,
      hasHandoffError: false,
      capturePhase: .idle,
      usesAccessibilityTextSize: false
    )
    let accessibility = TrayBodyPresentationPolicy.usesStaticEmptyBody(
      profileCount: 0,
      hasCaptureSummary: false,
      hasHandoffError: false,
      capturePhase: .idle,
      usesAccessibilityTextSize: true
    )

    #expect(standard)
    #expect(!accessibility)
  }

  @Test("fixed-width tray stacks header and profile titles at accessibility sizes")
  func accessibilityLayoutProtectsActions() {
    #expect(!TrayAdaptiveLayoutPolicy.usesStackedHeader(for: .large))
    #expect(!TrayAdaptiveLayoutPolicy.usesStackedProfileCard(for: .large))
    #expect(TrayAdaptiveLayoutPolicy.usesStackedHeader(for: .accessibility1))
    #expect(TrayAdaptiveLayoutPolicy.usesStackedHeader(for: .accessibility3))
    #expect(TrayAdaptiveLayoutPolicy.usesStackedProfileCard(for: .accessibility1))
    #expect(TrayAdaptiveLayoutPolicy.usesStackedProfileCard(for: .accessibility3))
    #expect(TrayAdaptiveLayoutPolicy.usesStackedProfileCard(for: .accessibility4))
    #expect(TrayAdaptiveLayoutPolicy.usesStackedProfileCard(for: .accessibility5))
  }

  @Test("profile empty-state copy names only visible actions")
  func profileEmptyStateCopyUsesReachablePaths() {
    let noProfiles = ProfileEditorEmptyStateCopy.noProfilesDescription.lowercased()
    let noSelection = ProfileEditorEmptyStateCopy.noSelectionDescription.lowercased()

    #expect(noProfiles.contains("tray"))
    #expect(noProfiles.contains("capture"))
    #expect(noProfiles.contains("+"))
    #expect(!noProfiles.contains("update"))
    #expect(!noProfiles.contains("refresh"))
    #expect(!noProfiles.contains("snapshot"))
    #expect(noSelection.contains("select"))
    #expect(noSelection.contains("+"))
  }

  @Test("profile empty-state copy ships in English and Korean")
  func profileEmptyStateCopyLocalizationParity() {
    #expect(
      appLocalizedRuntime(
        ProfileEditorEmptyStateCopy.noProfilesDescription,
        languageCode: "en"
      ) == "Capture from the tray, or choose + to create a blank profile."
    )
    #expect(
      appLocalizedRuntime(
        ProfileEditorEmptyStateCopy.noProfilesDescription,
        languageCode: "ko"
      ) == "트레이에서 캡처하거나 +를 눌러 빈 프로필을 만드세요."
    )
    #expect(
      appLocalizedRuntime(
        ProfileEditorEmptyStateCopy.noSelectionDescription,
        languageCode: "en"
      ) == "Select a profile, or choose + to create one."
    )
    #expect(
      appLocalizedRuntime(
        ProfileEditorEmptyStateCopy.noSelectionDescription,
        languageCode: "ko"
      ) == "프로필을 선택하거나 +를 눌러 새 프로필을 만드세요."
    )
  }
}
