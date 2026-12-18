import AppKit
import SwiftUI
import Testing

@testable import DeskSetupCore
@testable import DeskSetupPresentation
@testable import EasySwitch

#if DEBUG
  @Suite("Attached offscreen UI evidence rendering", .serialized)
  @MainActor
  struct TrayOffscreenEvidenceTests {
    struct Fixture {
      let name: String
      let variant: UIAuditVariant
      let languageCode: String
      let colorScheme: ColorScheme
      let largeText: Bool
      let reduceTransparency: Bool
      let increasedContrast: Bool
      let handoffErrorKey: String?
      let dynamicTypeSizeOverride: DynamicTypeSize?
      let usesPartialProfileOnly: Bool

      var dynamicTypeSize: DynamicTypeSize {
        dynamicTypeSizeOverride ?? (largeText ? .accessibility3 : .large)
      }

      var dynamicTypeName: String {
        dynamicTypeSizeOverride == .accessibility5
          ? "accessibility5"
          : (largeText ? "accessibility3" : "large")
      }

      init(
        name: String,
        variant: UIAuditVariant,
        languageCode: String,
        colorScheme: ColorScheme,
        largeText: Bool,
        reduceTransparency: Bool,
        increasedContrast: Bool,
        handoffErrorKey: String? = nil,
        dynamicTypeSizeOverride: DynamicTypeSize? = nil,
        usesPartialProfileOnly: Bool = false
      ) {
        self.name = name
        self.variant = variant
        self.languageCode = languageCode
        self.colorScheme = colorScheme
        self.largeText = largeText
        self.reduceTransparency = reduceTransparency
        self.increasedContrast = increasedContrast
        self.handoffErrorKey = handoffErrorKey
        self.dynamicTypeSizeOverride = dynamicTypeSizeOverride
        self.usesPartialProfileOnly = usesPartialProfileOnly
      }
    }

    struct TrayActionCopy {
      let captureLabel: String
      let captureHelp: String
      let settingsLabel: String
      let quitLabel: String
    }

    struct SettingsFixture {
      enum State: String {
        case standard
        case dirtyDraft = "dirty-draft"
        case storageError = "storage-error"
      }

      let name: String
      let variant: UIAuditVariant
      let languageCode: String
      let colorScheme: ColorScheme
      let displayMode: UIAuditDisplayMode
      let size: CGSize
      let state: State
      let dynamicTypeSizeOverride: DynamicTypeSize?
      let expandsProfileDetails: Bool
      let allSettingsOff: Bool
      let repeatOff: Bool
      let onlyThreeSettings: Bool
      let composition: Bool
      let tabOverride: SettingsTab?

      var dynamicTypeSize: DynamicTypeSize {
        dynamicTypeSizeOverride ?? (displayMode == .largeText ? .accessibility3 : .large)
      }

      var dynamicTypeName: String {
        dynamicTypeSizeOverride == .accessibility5
          ? "accessibility5"
          : (displayMode == .largeText ? "accessibility3" : "large")
      }

      var selectedTab: SettingsTab {
        if let tabOverride { return tabOverride }
        switch variant {
        case .permissions, .diagnostics:
          return .system
        default:
          return .profiles
        }
      }

      var isProfileSurface: Bool { selectedTab == .profiles }

      init(
        name: String,
        variant: UIAuditVariant,
        languageCode: String,
        colorScheme: ColorScheme,
        displayMode: UIAuditDisplayMode,
        size: CGSize,
        state: State = .standard,
        dynamicTypeSizeOverride: DynamicTypeSize? = nil,
        expandsProfileDetails: Bool = false,
        allSettingsOff: Bool = false,
        repeatOff: Bool = false,
        onlyThreeSettings: Bool = false,
        composition: Bool = false,
        tabOverride: SettingsTab? = nil
      ) {
        self.name = name
        self.variant = variant
        self.languageCode = languageCode
        self.colorScheme = colorScheme
        self.displayMode = displayMode
        self.size = size
        self.state = state
        self.dynamicTypeSizeOverride = dynamicTypeSizeOverride
        self.expandsProfileDetails = expandsProfileDetails
        self.allSettingsOff = allSettingsOff
        self.repeatOff = repeatOff
        self.onlyThreeSettings = onlyThreeSettings
        self.composition = composition
        self.tabOverride = tabOverride
      }
    }

    struct SettingsRenderEvidence {
      let png: Data
      let accessibility: String
      let layoutFrames: [String: CGRect]
      let includedSettings: [VisibleSettingKind]
      let sidebarActionGeometry: SidebarActionGeometry?
      let footerDarkPixelCount: Int
      let storageErrorAccentPixelCount: Int
      let nearBlackSampleRatio: Double
      let lightBackgroundSampleRatio: Double
    }

    struct SidebarActionGeometry {
      let logicalYFromTop: CGFloat
      let runs: [ClosedRange<CGFloat>]
    }

    struct ApplyPreviewFixture {
      let name: String
      let languageCode: String
      let reviewReason: ApplyPreviewReviewReason
      let mode: ApplyMode
      let size: CGSize
      let largeText: Bool
      var includesReviewDetails = false
      var darkAppearance = false
    }

    @Test("all tray states render offscreen with readable accessibility structure")
    func rendersSyntheticMatrix() throws {
      let allFixtures = [
        Fixture(
          name: "01-empty-en-light", variant: .trayEmpty, languageCode: "en", colorScheme: .light,
          largeText: false, reduceTransparency: false, increasedContrast: false),
        Fixture(
          name: "01b-empty-ko-light", variant: .trayEmpty, languageCode: "ko",
          colorScheme: .light, largeText: false, reduceTransparency: false,
          increasedContrast: false),
        Fixture(
          name: "01c-empty-ko-accessibility3", variant: .trayEmpty, languageCode: "ko",
          colorScheme: .light, largeText: true, reduceTransparency: false,
          increasedContrast: false),
        Fixture(
          name: "01d-empty-en-dark", variant: .trayEmpty, languageCode: "en",
          colorScheme: .dark, largeText: false, reduceTransparency: false,
          increasedContrast: false),
        Fixture(
          name: "02-single-en-light", variant: .traySingle, languageCode: "en", colorScheme: .light,
          largeText: false, reduceTransparency: false, increasedContrast: false),
        Fixture(
          name: "03-three-en-light", variant: .overview, languageCode: "en", colorScheme: .light,
          largeText: false, reduceTransparency: false, increasedContrast: false),
        Fixture(
          name: "03b-three-ko-dark", variant: .overview, languageCode: "ko", colorScheme: .dark,
          largeText: false, reduceTransparency: false, increasedContrast: false),
        Fixture(
          name: "03c-three-compact-ko-light", variant: .overview, languageCode: "ko",
          colorScheme: .light, largeText: false, reduceTransparency: false,
          increasedContrast: false),
        Fixture(
          name: "03d-three-compact-en-light", variant: .overview, languageCode: "en",
          colorScheme: .light, largeText: false, reduceTransparency: false,
          increasedContrast: false),
        Fixture(
          name: "04-overflow-en-light", variant: .trayOverflow, languageCode: "en",
          colorScheme: .light, largeText: false, reduceTransparency: false, increasedContrast: false
        ),
        Fixture(
          name: "05-delete-en-light", variant: .trayDelete, languageCode: "en", colorScheme: .light,
          largeText: false, reduceTransparency: false, increasedContrast: false),
        Fixture(
          name: "06-capture-permission-en-light", variant: .trayCapturePermission,
          languageCode: "en", colorScheme: .light, largeText: false, reduceTransparency: false,
          increasedContrast: false),
        Fixture(
          name: "07-capture-success-en-dark", variant: .trayCaptureSuccess, languageCode: "en",
          colorScheme: .dark, largeText: false, reduceTransparency: false, increasedContrast: false),
        Fixture(
          name: "08-capture-failure-en-light", variant: .trayCaptureFailure, languageCode: "en",
          colorScheme: .light, largeText: false, reduceTransparency: false, increasedContrast: true),
        Fixture(
          name: "08b-handoff-error-ko-light", variant: .traySingle, languageCode: "ko",
          colorScheme: .light, largeText: false, reduceTransparency: false,
          increasedContrast: true,
          handoffErrorKey: "The destination window could not be shown."
        ),
        Fixture(
          name: "09-apply-result-en-dark", variant: .trayApplyResult, languageCode: "en",
          colorScheme: .dark, largeText: false, reduceTransparency: true, increasedContrast: false),
        Fixture(
          name: "10-overflow-ko-light", variant: .trayOverflow, languageCode: "ko",
          colorScheme: .light, largeText: false, reduceTransparency: false, increasedContrast: false
        ),
        Fixture(
          name: "11-delete-ko-dark", variant: .trayDelete, languageCode: "ko", colorScheme: .dark,
          largeText: false, reduceTransparency: false, increasedContrast: false),
        Fixture(
          name: "12-overflow-ko-large-text", variant: .trayOverflow, languageCode: "ko",
          colorScheme: .light, largeText: true, reduceTransparency: true, increasedContrast: false),
        Fixture(
          name: "12b-overflow-ko-accessibility5", variant: .trayOverflow, languageCode: "ko",
          colorScheme: .light, largeText: true, reduceTransparency: true,
          increasedContrast: false,
          dynamicTypeSizeOverride: .accessibility5
        ),
        Fixture(
          name: "12c-partial-ko-accessibility3", variant: .overview, languageCode: "ko",
          colorScheme: .light, largeText: true, reduceTransparency: false,
          increasedContrast: false,
          usesPartialProfileOnly: true
        ),
      ]
      let selectedFixture = ProcessInfo.processInfo.environment[
        "DESK_SETUP_TRAY_EVIDENCE_FIXTURE"
      ]
      let fixtures =
        selectedFixture.map { selected in
          allFixtures.filter { $0.name == selected }
        } ?? allFixtures
      #expect(selectedFixture == nil || fixtures.count == 1)

      let outputDirectory = evidenceOutputDirectory
      if let outputDirectory {
        try FileManager.default.createDirectory(
          at: outputDirectory,
          withIntermediateDirectories: true
        )
      }

      for fixture in fixtures {
        let actionCopy = TrayActionCopy(
          captureLabel: appLocalizedRuntime(
            TrayAccessibilityCopy.captureLabel,
            languageCode: fixture.languageCode
          ),
          captureHelp: appLocalizedRuntime(
            TrayAccessibilityCopy.captureHelp,
            languageCode: fixture.languageCode
          ),
          settingsLabel: appLocalizedRuntime(
            TrayAccessibilityCopy.settingsLabel,
            languageCode: fixture.languageCode
          ),
          quitLabel: appLocalizedRuntime(
            TrayAccessibilityCopy.quitLabel,
            languageCode: fixture.languageCode
          )
        )
        setenv("DESK_SETUP_UI_AUDIT_LANGUAGE", fixture.languageCode, 1)
        defer { unsetenv("DESK_SETUP_UI_AUDIT_LANGUAGE") }
        let rendered = try render(fixture, actionCopy: actionCopy)

        #expect(rendered.png.count > 10_000)
        #expect(rendered.accessibility.contains("AX"))
        #expect(rendered.accessibility.contains("declared-icon-labels="))
        #expect(rendered.accessibility.contains("tray-apply-summary-visible=false"))
        if fixture.variant == .trayApplyResult {
          #expect(
            !rendered.accessibility.contains(
              appLocalizedRuntime("Dismiss Apply Result", languageCode: fixture.languageCode)
            )
          )
        }
        if fixture.variant == .trayEmpty {
          #expect(rendered.accessibility.contains("capture-affordance=empty-state-primary"))
          #expect(rendered.accessibility.contains("capture-visible-action-count=1"))
          #expect(rendered.accessibility.contains("capture-default-key=return"))
          #expect(
            rendered.accessibility.contains(
              "declared-primary-action=" + actionCopy.captureLabel
            )
          )
        } else {
          #expect(rendered.accessibility.contains("capture-affordance=compact-footer"))
          #expect(rendered.accessibility.contains("capture-visible-action-count=1"))
          #expect(rendered.accessibility.contains("capture-default-key=none"))
          #expect(rendered.accessibility.contains("declared-primary-action=none"))
        }
        #expect(!rendered.accessibility.contains("/Users/"))
        #expect(!rendered.accessibility.localizedCaseInsensitiveContains("password"))

        let representation = try #require(NSBitmapImageRep(data: rendered.png))
        if fixture.name.contains("three-compact") {
          #expect(rendered.accessibility.contains("current-profile-card-count=1"))
          #expect(rendered.viewport.height <= TrayGeometry.maximumHeight)
          let capture = try #require(rendered.layoutFrames["tray.capture.button"])
          #expect(capture.maxY < rendered.viewport.height - 12)
          let compactProfiles = UIAuditFixtures.fixture(.overview).profiles
          let currentCard = try #require(
            rendered.layoutFrames["tray.\(compactProfiles[0].id).card"]
          )
          let ordinaryCard = try #require(
            rendered.layoutFrames["tray.\(compactProfiles[1].id).card"]
          )
          let currentAccentPixelCount = pixelCount(
            in: representation,
            viewport: rendered.viewport,
            logicalRegion: currentCard
          ) { color in
            color.blueComponent - color.redComponent > 0.05
              && color.blueComponent - color.greenComponent > 0.02
          }
          let ordinaryAccentPixelCount = pixelCount(
            in: representation,
            viewport: rendered.viewport,
            logicalRegion: ordinaryCard
          ) { color in
            color.blueComponent - color.redComponent > 0.05
              && color.blueComponent - color.greenComponent > 0.02
          }
          #expect(currentAccentPixelCount > ordinaryAccentPixelCount + 500)

          for profile in compactProfiles {
            let prefix = "tray.\(profile.id)."
            let card = try #require(rendered.layoutFrames[prefix + "card"])
            let edit = try #require(rendered.layoutFrames[prefix + "edit"])
            let delete = try #require(rendered.layoutFrames[prefix + "delete"])
            let title = try #require(rendered.layoutFrames[prefix + "title"])
            let summary = try #require(rendered.layoutFrames[prefix + "summary"])
            for frame in [edit, delete, title, summary] {
              #expect(containsRenderedFrame(frame, in: card))
            }
            #expect(title.maxX <= edit.minX)
            #expect(edit.maxX <= delete.minX)
            #expect(summary.minY >= max(title.maxY, delete.maxY))
            #expect(summary.width > card.width * 0.8, "Direct actions must not squeeze the summary")
            if profile.id != compactProfiles[0].id {
              let review = try #require(rendered.layoutFrames[prefix + "apply"])
              #expect(containsRenderedFrame(review, in: card))
              #expect(review.minY >= summary.maxY)
            } else {
              #expect(rendered.layoutFrames[prefix + "apply"] == nil)
            }
            #expect(rendered.layoutFrames[prefix + "menu"] == nil)

          }
        }
        if fixture.largeText, fixture.variant != .trayEmpty {
          for key in ["tray.header.settings", "tray.header.quit"] {
            let button = try #require(rendered.layoutFrames[key])
            #expect(button.minX >= 0 && button.maxX <= rendered.viewport.width)
            #expect(
              pixelCount(in: representation, viewport: rendered.viewport, logicalRegion: button) {
                perceivedBrightness($0) < 0.45
              } >= 20)
          }
        }

        if fixture.usesPartialProfileOnly {
          #expect(rendered.accessibility.contains("profile-action-layout=direct-icons-and-review"))
          #expect(rendered.accessibility.contains("declared-partial-profile-actions="))
          #expect(
            rendered.accessibility.contains(
              appLocalizedRuntime(
                "Review Available Settings",
                languageCode: fixture.languageCode
              )
            )
          )
        }
        if let handoffErrorKey = fixture.handoffErrorKey {
          let localizedError = appLocalizedRuntime(
            handoffErrorKey,
            languageCode: fixture.languageCode
          )
          #expect(rendered.accessibility.contains("handoff-error-visible=true"))
          #expect(rendered.accessibility.contains("declared-handoff-error=\(localizedError)"))
          let errorAccentPixelCount = pixelCount(
            in: representation,
            viewport: rendered.viewport,
            logicalRegion: CGRect(origin: .zero, size: rendered.viewport)
          ) { color in
            color.redComponent - color.greenComponent > 0.02
              && color.redComponent - color.blueComponent > 0.02
          }
          #expect(errorAccentPixelCount > 500)
          let errorAccentBounds = try #require(
            logicalVerticalBounds(
              in: representation,
              viewport: rendered.viewport,
              logicalRegion: CGRect(origin: .zero, size: rendered.viewport)
            ) { color in
              color.redComponent - color.greenComponent > 0.02
                && color.redComponent - color.blueComponent > 0.02
            }
          )
          #expect(errorAccentBounds.upperBound < rendered.viewport.height - 40)
          #expect(rendered.accessibility.contains("handoff-scroll-anchor=top"))
          #expect(rendered.accessibility.contains("handoff-focus-target=dismiss"))
          #expect(
            rendered.accessibility.contains(
              "handoff-retry-action="
                + appLocalizedRuntime("Try Again", languageCode: fixture.languageCode)
            )
          )
        }

        if let outputDirectory {
          try rendered.png.write(
            to: outputDirectory.appendingPathComponent("\(fixture.name).png"),
            options: .atomic
          )
          try rendered.accessibility.write(
            to: outputDirectory.appendingPathComponent("\(fixture.name).ax.txt"),
            atomically: true,
            encoding: .utf8
          )
        }
        unsetenv("DESK_SETUP_UI_AUDIT_LANGUAGE")
      }
    }

    @Test("profile and App Settings render offscreen in English and Korean")
    func rendersSimplifiedProfileSections() throws {
      let allFixtures = [
        SettingsFixture(
          name: "12-all-settings-off-ko-light",
          variant: .editorDisplay,
          languageCode: "ko", colorScheme: .light, displayMode: .standard,
          size: CGSize(width: 900, height: 700), allSettingsOff: true
        ),
        SettingsFixture(
          name: "13-display-en-light",
          variant: .editorDisplay,
          languageCode: "en",
          colorScheme: .light,
          displayMode: .standard,
          size: CGSize(width: 900, height: 700)
        ),
        SettingsFixture(
          name: "14-audio-ko-light",
          variant: .editorAudio,
          languageCode: "ko",
          colorScheme: .light,
          displayMode: .standard,
          size: CGSize(width: 900, height: 700)
        ),
        SettingsFixture(
          name: "15-audio-en-dark",
          variant: .editorAudio,
          languageCode: "en",
          colorScheme: .dark,
          displayMode: .standard,
          size: CGSize(width: 900, height: 700)
        ),
        SettingsFixture(
          name: "16-profile-ko-minimum",
          variant: .editorDisplay,
          languageCode: "ko",
          colorScheme: .light,
          displayMode: .minimum,
          size: CGSize(width: 680, height: 480)
        ),
        SettingsFixture(
          name: "16b-profile-ko-minimum-large-text",
          variant: .editorDisplay,
          languageCode: "ko",
          colorScheme: .light,
          displayMode: .largeText,
          size: CGSize(width: 680, height: 480)
        ),
        SettingsFixture(
          name: "16c-profile-dirty-export-ko-minimum-large-text",
          variant: .editorDisplay,
          languageCode: "ko",
          colorScheme: .light,
          displayMode: .largeText,
          size: CGSize(width: 680, height: 480),
          state: .dirtyDraft
        ),
        SettingsFixture(
          name: "16d-profile-storage-error-ko-minimum-large-text",
          variant: .editorDisplay,
          languageCode: "ko",
          colorScheme: .light,
          displayMode: .largeText,
          size: CGSize(width: 680, height: 480),
          state: .storageError
        ),
        SettingsFixture(
          name: "17-audio-en-large-text",
          variant: .editorAudio,
          languageCode: "en",
          colorScheme: .light,
          displayMode: .largeText,
          size: CGSize(width: 900, height: 700)
        ),
        SettingsFixture(
          name: "18-display-resolution-en-dark",
          variant: .editorDisplayColor,
          languageCode: "en",
          colorScheme: .dark,
          displayMode: .standard,
          size: CGSize(width: 900, height: 900)
        ),
        SettingsFixture(
          name: "19-audio-unsupported-en-light",
          variant: .editorAudioUnsupported,
          languageCode: "en",
          colorScheme: .light,
          displayMode: .standard,
          size: CGSize(width: 900, height: 700)
        ),
        SettingsFixture(
          name: "19b-audio-grouped-sections-ko-light",
          variant: .editorAudio,
          languageCode: "ko",
          colorScheme: .light,
          displayMode: .standard,
          size: CGSize(width: 900, height: 900),
          repeatOff: true
        ),
        SettingsFixture(
          name: "20-display-en-minimum",
          variant: .editorDisplay,
          languageCode: "en",
          colorScheme: .light,
          displayMode: .minimum,
          size: CGSize(width: 680, height: 480)
        ),
        SettingsFixture(
          name: "21-audio-ko-minimum",
          variant: .editorAudio,
          languageCode: "ko",
          colorScheme: .light,
          displayMode: .minimum,
          size: CGSize(width: 680, height: 480)
        ),
        SettingsFixture(
          name: "22-display-ko-dark",
          variant: .editorDisplay,
          languageCode: "en",
          colorScheme: .dark,
          displayMode: .standard,
          size: CGSize(width: 900, height: 700)
        ),
        SettingsFixture(
          name: "23-system-en-dark",
          variant: .permissions,
          languageCode: "en",
          colorScheme: .dark,
          displayMode: .standard,
          size: CGSize(width: 900, height: 700)
        ),
        SettingsFixture(
          name: "24-system-ko-minimum-large-text",
          variant: .permissions,
          languageCode: "ko",
          colorScheme: .light,
          displayMode: .largeText,
          size: CGSize(width: 680, height: 480)
        ),
        SettingsFixture(
          name: "25-audio-ko-accessibility5",
          variant: .editorAudio,
          languageCode: "ko",
          colorScheme: .light,
          displayMode: .largeText,
          size: CGSize(width: 900, height: 700),
          dynamicTypeSizeOverride: .accessibility5
        ),
        SettingsFixture(
          name: "26-validation-ko-minimum-large-text",
          variant: .validation,
          languageCode: "ko",
          colorScheme: .light,
          displayMode: .largeText,
          size: CGSize(width: 680, height: 480)
        ),
        SettingsFixture(
          name: "27-legacy-network-editor-en-light",
          variant: .editorNetwork,
          languageCode: "en",
          colorScheme: .light,
          displayMode: .standard,
          size: CGSize(width: 900, height: 700)
        ),
        SettingsFixture(
          name: "28-keyboard-ko-light",
          variant: .editorKeyboard,
          languageCode: "ko",
          colorScheme: .light,
          displayMode: .standard,
          size: CGSize(width: 900, height: 700)
        ),
        SettingsFixture(
          name: "29-keyboard-en-large-text",
          variant: .editorKeyboard,
          languageCode: "en",
          colorScheme: .light,
          displayMode: .largeText,
          size: CGSize(width: 900, height: 700)
        ),
        SettingsFixture(
          name: "30-setting-list-ko", variant: .editorAudio,
          languageCode: "ko", colorScheme: .light, displayMode: .standard,
          size: CGSize(width: 900, height: 700), onlyThreeSettings: true
        ),
        SettingsFixture(
          name: "31-setting-list-en-dark", variant: .editorAudio,
          languageCode: "en", colorScheme: .dark, displayMode: .standard,
          size: CGSize(width: 900, height: 700), onlyThreeSettings: true
        ),
        SettingsFixture(
          name: "32-setting-list-ko-reference", variant: .editorAudio,
          languageCode: "ko", colorScheme: .light, displayMode: .standard,
          size: CGSize(width: 744, height: 528), onlyThreeSettings: true
        ),
      ]
      let selectedFixture = ProcessInfo.processInfo.environment[
        "DESK_SETUP_REFINEMENT_EVIDENCE_FIXTURE"
      ]
      let footerComparisonFixtureNames: Set<String> = [
        "16b-profile-ko-minimum-large-text",
        "16c-profile-dirty-export-ko-minimum-large-text",
      ]
      let selectedFixtureNames = selectedFixture.map { selected in
        footerComparisonFixtureNames.contains(selected)
          ? footerComparisonFixtureNames : Set([selected])
      }
      let fixtures =
        selectedFixtureNames.map { names in
          allFixtures.filter { names.contains($0.name) }
        } ?? allFixtures
      if let selectedFixtureNames {
        #expect(fixtures.count == selectedFixtureNames.count)
      }
      let outputDirectory = refinementEvidenceOutputDirectory
      if let outputDirectory {
        try FileManager.default.createDirectory(
          at: outputDirectory,
          withIntermediateDirectories: true
        )
      }

      var renderedEvidenceByFixtureName: [String: SettingsRenderEvidence] = [:]
      for fixture in fixtures {
        setenv("DESK_SETUP_UI_AUDIT_LANGUAGE", fixture.languageCode, 1)
        let rendered = try autoreleasepool { try renderSettings(fixture) }
        unsetenv("DESK_SETUP_UI_AUDIT_LANGUAGE")

        if let outputDirectory {
          try rendered.png.write(
            to: outputDirectory.appendingPathComponent("\(fixture.name).png"), options: .atomic)
          try rendered.accessibility.write(
            to: outputDirectory.appendingPathComponent("\(fixture.name).ax.txt"), atomically: true,
            encoding: .utf8)
        }
        #expect(rendered.png.count > 10_000)
        #expect(rendered.accessibility.contains("synthetic-settings-host=true"))
        try assertSettingsHeader(rendered, fixture: fixture)
        if fixture.isProfileSurface {
          let identity = try #require(rendered.layoutFrames["profile.identity"])
          let name = try #require(rendered.layoutFrames["profile.identity.name"])
          let icon = try #require(rendered.layoutFrames["profile.identity.icon"])
          let instructions = try #require(rendered.layoutFrames["profile.inclusion-instructions"])
          let add = try #require(rendered.layoutFrames["profile.add-setting"])
          #expect(containsRenderedFrame(name, in: identity))
          #expect(containsRenderedFrame(icon, in: identity))
          #expect(icon.width >= 32)
          #expect(icon.maxX < name.minX)
          #expect(abs(icon.midY - name.midY) < 2)
          #expect(identity.maxY < instructions.minY)
          #expect(instructions.maxY < add.minY)
          for removed in [
            "audio-output.enabled", "audio-input.enabled", "keyboard-section.enabled",
            "profile-section-display.heading", "profile-section-audio.heading",
          ] {
            #expect(rendered.layoutFrames[removed] == nil)
          }
          let rows = try rendered.includedSettings.map { item in
            let row = try #require(rendered.layoutFrames["profile.setting." + item.rawValue])
            let actions = try #require(
              rendered.layoutFrames["profile.setting." + item.rawValue + ".actions"])
            #expect(
              containsRenderedFrame(actions, in: row),
              "Every included setting must remain removable")
            #expect(instructions.maxY < row.minY)
            #expect(row.maxY < add.minY)
            return row
          }
          for item in ProfileSettingList.order where !rendered.includedSettings.contains(item) {
            #expect(
              rendered.layoutFrames["profile.setting." + item.rawValue] == nil,
              "Excluded settings must not add more controls to the editor")
          }
          for (upper, lower) in zip(rows, rows.dropFirst()) {
            #expect(
              upper.maxY < lower.minY, "Included settings must form a single nonoverlapping list")
            #expect(abs(upper.width - lower.width) <= 1)
          }
          if ["14-audio-ko-light", "15-audio-en-dark"].contains(fixture.name) {
            let viewport = try #require(rendered.layoutFrames["profile.form.viewport"])
            #expect(rendered.includedSettings.count == 7)
            for row in rows {
              #expect(
                containsRenderedFrame(row, in: viewport),
                "All seven settings must fit the standard editor")
            }
          }
          if fixture.onlyThreeSettings {
            #expect(
              rendered.includedSettings == [
                .audioDefaultOutput, .audioOutputVolume, .keyboardKeyRepeatSpeed,
              ])
            let viewport = try #require(rendered.layoutFrames["profile.form.viewport"])
            #expect(containsRenderedFrame(add, in: viewport))
            #expect(rows.allSatisfy { containsRenderedFrame($0, in: viewport) })
          }
          for removedHeading in [
            "Display settings", "Sound settings", "When applying", "Apply with profile",
          ] {
            #expect(
              !rendered.accessibility.contains(
                appLocalizedRuntime(removedHeading, languageCode: fixture.languageCode)))
          }
        }
        if fixture.allSettingsOff {
          let empty = try #require(rendered.layoutFrames["profile.settings.empty"])
          let add = try #require(rendered.layoutFrames["profile.add-setting"])
          let viewport = try #require(rendered.layoutFrames["profile.form.viewport"])
          #expect(rendered.includedSettings.isEmpty)
          #expect(containsRenderedFrame(empty, in: viewport))
          #expect(containsRenderedFrame(add, in: viewport))
          #expect(rendered.layoutFrames["audio-output.mute.switch"] == nil)
          #expect(rendered.layoutFrames["keyboard.key-repeat-speed.slider"] == nil)
        }
        if fixture.name == "19b-audio-grouped-sections-ko-light" {
          let output = try #require(rendered.layoutFrames["profile.settings.section.output"])
          let input = try #require(rendered.layoutFrames["profile.settings.section.input"])
          #expect(output.maxY < input.minY)
          let delay = try #require(rendered.layoutFrames["profile.setting.keyboardRepeatDelay"])
          let offNote = try #require(rendered.layoutFrames["keyboard.repeat-delay.off-note"])
          #expect(containsRenderedFrame(offNote, in: delay))
          for (items, section) in [
            (
              [VisibleSettingKind.audioDefaultOutput, .audioOutputVolume, .audioOutputMute], output
            ),
            ([VisibleSettingKind.audioDefaultInput, .audioInputVolume], input),
          ] {
            for item in items {
              let frame = try #require(rendered.layoutFrames["profile.setting." + item.rawValue])
              #expect(containsRenderedFrame(frame, in: section))
            }
          }
          let representation = try #require(NSBitmapImageRep(data: rendered.png))
          let muteRow = try #require(rendered.layoutFrames["audio-output.mute"])
          let muteSwitch = try #require(rendered.layoutFrames["audio-output.mute.switch"])
          let viewport = try #require(rendered.layoutFrames["profile.form.viewport"])
          #expect(muteSwitch.minX > muteRow.midX)
          #expect(containsRenderedFrame(muteSwitch, in: muteRow))
          for item in rendered.includedSettings {
            let row = try #require(rendered.layoutFrames["profile.setting." + item.rawValue])
            #expect(containsRenderedFrame(row, in: viewport))
            #expect(
              pixelCount(in: representation, viewport: fixture.size, logicalRegion: row) {
                perceivedBrightness($0) < 0.8
              } > 20, "Each included setting must render visible content")
          }
        }
        if fixture.variant == .editorKeyboard {
          let representation = try #require(NSBitmapImageRep(data: rendered.png))
          let speedRow = try #require(
            rendered.layoutFrames["profile.setting.keyboardKeyRepeatSpeed"])
          let delayRow = try #require(rendered.layoutFrames["profile.setting.keyboardRepeatDelay"])
          let keyboard = speedRow.union(delayRow)
          let formViewport = try #require(rendered.layoutFrames["profile.form.viewport"])
          let identifiers = [
            "keyboard.key-repeat-speed",
            "keyboard.repeat-delay",
          ]
          let rows = try identifiers.map { identifier in
            try #require(rendered.layoutFrames[identifier])
          }
          #expect(containsRenderedFrame(keyboard, in: formViewport))
          #expect(rows.allSatisfy { containsRenderedFrame($0, in: keyboard) })
          for (upper, lower) in zip(rows, rows.dropFirst()) {
            #expect(upper.maxY < lower.minY, "Keyboard controls must remain distinct rows")
          }
          for identifier in identifiers {
            let slider = try #require(rendered.layoutFrames[identifier + ".slider"])
            let scale = try #require(rendered.layoutFrames[identifier + ".scale"])
            let leading = try #require(rendered.layoutFrames[identifier + ".scale.leading"])
            let trailing = try #require(rendered.layoutFrames[identifier + ".scale.trailing"])
            #expect(containsRenderedFrame(slider, in: keyboard))
            #expect(containsRenderedFrame(scale, in: keyboard))
            #expect(slider.maxY < scale.minY)
            #expect(leading.maxX < trailing.minX)
            let ink = renderedInkEvidence(
              in: representation,
              viewport: fixture.size,
              region: slider
            )
            #expect(
              ink.verticalBounds != nil,
              "Each keyboard slider must render visible track and thumb content: \(identifier); contrast=\(ink.brightnessRange), bounds=\(slider)"
            )
          }
        }
        #expect(!rendered.accessibility.contains("/Users/"))
        #expect(!rendered.accessibility.localizedCaseInsensitiveContains("password"))
        if fixture.colorScheme == .light {
          #expect(rendered.nearBlackSampleRatio < 0.01)
          #expect(
            rendered.lightBackgroundSampleRatio > 0.65,
            "\(fixture.name) must have a predominantly light background"
          )
        }
        if fixture.isProfileSurface,
          fixture.size == CGSize(width: 680, height: 480),
          fixture.displayMode == .largeText
        {
          if fixture.state != .storageError {
            let create = try #require(rendered.layoutFrames["sidebar.new.button"])
            let label = try #require(rendered.layoutFrames["sidebar.new.label"])
            let actions = try #require(rendered.layoutFrames["sidebar.actions"])
            let buttons = try ProfileManagementActionPolicy.secondaryActionGroups.flatMap { $0 }.map
            { action in
              try #require(rendered.layoutFrames["sidebar.action.\(action)"])
            }
            #expect(containsRenderedFrame(label, in: create))
            let allButtons = [create] + buttons
            for button in allButtons { #expect(containsRenderedFrame(button, in: actions)) }
            for (left, right) in zip(allButtons, allButtons.dropFirst()) {
              #expect(left.maxX <= right.minX)
              #expect(abs(left.midY - right.midY) <= 1)
            }
            for (index, pair) in [(1, (2, 3)), (2, (4, 5))] {
              let separator = try #require(rendered.layoutFrames["sidebar.separator.\(index)"])
              #expect(allButtons[pair.0].maxX < separator.minX)
              #expect(separator.maxX < allButtons[pair.1].minX)
            }
            let bitmap = try #require(NSBitmapImageRep(data: rendered.png))
            for region in [label, buttons[0]] {
              let ink = renderedInkEvidence(in: bitmap, viewport: fixture.size, region: region)
              #expect(ink.verticalBounds != nil, "Visible actions must render their icon")
              #expect(ink.brightnessRange > 0.1)
            }
          }
          #expect(rendered.accessibility.contains("dynamic-type=\(fixture.dynamicTypeName)"))
          #expect(
            rendered.accessibility.contains(
              "per-setting-inclusion-controls=add-menu-and-row-removal"))
          #expect(rendered.accessibility.contains("sidebar-primary-action="))
          #expect(rendered.accessibility.contains("sidebar-secondary-actions="))
        }
        if fixture.dynamicTypeSizeOverride == .accessibility5 {
          #expect(rendered.accessibility.contains("dynamic-type=accessibility5"))
          #expect(
            rendered.accessibility.contains(
              "per-setting-inclusion-controls=add-menu-and-row-removal"))
        }
        if fixture.variant == .validation {
          #expect(rendered.accessibility.contains("validation-summary-visible=true"))
          #expect(
            rendered.accessibility.contains(
              "declared-validation-heading="
                + appLocalizedRuntime("Review Before Saving", languageCode: fixture.languageCode)
            )
          )
          #expect(rendered.storageErrorAccentPixelCount > 100)
        }
        if [.editorNetworkEthernetManual, .editorNetworkWiFiManual].contains(fixture.variant) {
          #expect(
            rendered.accessibility.contains(
              "declared-manual-ipv4-labels="
                + ["IP address", "Subnet mask", "Router (optional)"]
                .map { appLocalizedRuntime($0, languageCode: fixture.languageCode) }
                .joined(separator: "|")
            )
          )
        }
        if !fixture.isProfileSurface {
          #expect(rendered.accessibility.contains("settings-tab=system"))
          #expect(rendered.accessibility.contains("sidebar-primary-action=not-applicable"))
          #expect(rendered.accessibility.contains("login-item-details-visible=false"))
          #expect(rendered.accessibility.contains("login-status-refresh-placement=mismatch-only"))
        }
        switch fixture.state {
        case .standard:
          break
        case .dirtyDraft:
          #expect(rendered.layoutFrames["profile.editor.status"] != nil)
          #expect(rendered.accessibility.contains("export-notice-placement=export-dialog-and-help"))
          #expect(rendered.accessibility.contains("export-source=persisted-document-only"))
        case .storageError:
          #expect(rendered.accessibility.contains("storage-error-card-visible=true"))
          #expect(rendered.accessibility.contains("storage-error-action-count=1"))
          #expect(rendered.accessibility.contains("profile-workspace-disabled=true"))
          #expect(rendered.accessibility.contains("storage-error-focus-target=heading"))
          #expect(
            rendered.accessibility.contains(
              "storage-error-action="
                + appLocalizedRuntime("Dismiss Error", languageCode: fixture.languageCode)
            )
          )
          #expect(rendered.storageErrorAccentPixelCount > 500)
        }
        renderedEvidenceByFixtureName[fixture.name] = rendered
      }

      if let standard = renderedEvidenceByFixtureName[
        "16b-profile-ko-minimum-large-text"
      ],
        let dirty = renderedEvidenceByFixtureName[
          "16c-profile-dirty-export-ko-minimum-large-text"
        ]
      {
        let differenceCount = try pixelDifferenceCount(
          baseline: standard.png,
          comparison: dirty.png,
          viewport: CGSize(width: 680, height: 480),
          logicalRegion: try #require(dirty.layoutFrames["profile.editor.actions"]),
          minimumChannelDelta: 0.08
        )
        // Inspect the actual editor action bar: dirty state still changes its
        // visible status and enabled actions after removing the global export notice.
        #expect(differenceCount > 750)
        #expect(standard.accessibility.contains("state=standard"))
        #expect(dirty.accessibility.contains("state=dirty-draft"))
        #expect(dirty.layoutFrames["profile.editor.status"] != nil)
        #expect(dirty.accessibility.contains("export-notice-placement=export-dialog-and-help"))

        if let outputDirectory {
          let comparisonNotes =
            [
              "source=paired opaque profile settings evidence",
              "baseline-fixture=16b-profile-ko-minimum-large-text",
              "comparison-fixture=16c-profile-dirty-export-ko-minimum-large-text",
              "viewport=680x480",
              "image-has-alpha=false",
              "logical-region=profile.editor.actions",
              "minimum-channel-delta=0.08",
              "footer-pairwise-pixel-difference-count=\(differenceCount)",
              "comparison-state=dirty-draft",
              "export-action-scope-notice="
                + appLocalizedRuntime(
                  ProfileExportScopePolicy.unsavedDraftNotice,
                  languageCode: "ko"
                ),
            ].joined(separator: "\n") + "\n"
          try comparisonNotes.write(
            to: outputDirectory.appendingPathComponent(
              "16b-16c-profile-footer-comparison.ax.txt"
            ),
            atomically: true,
            encoding: .utf8
          )
        }
      }
    }

    @Test("apply previews render from the top at default and minimum large-text canvases")
    func rendersApplyPreviewStates() throws {
      let fixtures = [
        ApplyPreviewFixture(
          name: "23-apply-preview-en-initial",
          languageCode: "en",
          reviewReason: .initial,
          mode: .normal,
          size: CGSize(width: 620, height: 440),
          largeText: false
        ),
        ApplyPreviewFixture(
          name: "24-apply-preview-ko-refreshed",
          languageCode: "ko",
          reviewReason: .refreshedSystemState,
          mode: .normal,
          size: CGSize(width: 620, height: 500),
          largeText: false
        ),
        ApplyPreviewFixture(
          name: "25-apply-preview-ko-minimum-large-text",
          languageCode: "ko",
          reviewReason: .refreshedSystemState,
          mode: .force,
          size: CGSize(width: 520, height: 360),
          largeText: true
        ),
        ApplyPreviewFixture(
          name: "26-apply-preview-ko-compact-details",
          languageCode: "ko",
          reviewReason: .initial,
          mode: .force,
          size: CGSize(width: 620, height: 440),
          largeText: false,
          includesReviewDetails: true,
          darkAppearance: true
        ),
        ApplyPreviewFixture(
          name: "27-apply-preview-ko-compact-details-light",
          languageCode: "ko",
          reviewReason: .initial,
          mode: .force,
          size: CGSize(width: 620, height: 440),
          largeText: false,
          includesReviewDetails: true
        ),
      ]
      let outputDirectory = workflowEvidenceOutputDirectory
      let bottomOutputDirectory = workflowBottomEvidenceOutputDirectory
      if let outputDirectory {
        try FileManager.default.createDirectory(
          at: outputDirectory,
          withIntermediateDirectories: true
        )
      }
      if let bottomOutputDirectory {
        try FileManager.default.createDirectory(
          at: bottomOutputDirectory,
          withIntermediateDirectories: true
        )
      }

      for fixture in fixtures {
        setenv("DESK_SETUP_UI_AUDIT_LANGUAGE", fixture.languageCode, 1)
        let rendered = try renderApplyPreview(fixture)
        let bottomRendered =
          fixture.largeText
          ? try renderApplyPreview(fixture, initialScrollAnchor: .bottom)
          : nil
        unsetenv("DESK_SETUP_UI_AUDIT_LANGUAGE")

        #expect(rendered.png.count > 10_000)
        if let bottomRendered {
          #expect(bottomRendered.png.count > 10_000)
          #expect(rendered.png != bottomRendered.png)
          #expect(bottomRendered.accessibility.contains("initial-scroll-anchor=bottom"))
          let bottomRepresentation = try #require(
            NSBitmapImageRep(data: bottomRendered.png)
          )
          let cancelActionInkCount = pixelCount(
            in: bottomRepresentation,
            viewport: fixture.size,
            logicalRegion: CGRect(
              x: 15,
              y: fixture.size.height - 95,
              width: 130,
              height: 75
            )
          ) { perceivedBrightness($0) < 0.75 }
          let applyActionInkCount = pixelCount(
            in: bottomRepresentation,
            viewport: fixture.size,
            logicalRegion: CGRect(
              x: fixture.size.width - 190,
              y: fixture.size.height - 65,
              width: 175,
              height: 50
            )
          ) { perceivedBrightness($0) < 0.75 }
          #expect(cancelActionInkCount > 50)
          #expect(applyActionInkCount > 200)
          if let bottomOutputDirectory {
            try bottomRendered.png.write(
              to: bottomOutputDirectory.appendingPathComponent(
                "\(fixture.name)-bottom.png"
              ),
              options: .atomic
            )
            try bottomRendered.accessibility.write(
              to: bottomOutputDirectory.appendingPathComponent(
                "\(fixture.name)-bottom.ax.txt"
              ),
              atomically: true,
              encoding: .utf8
            )
          }
        }
        #expect(rendered.accessibility.contains("synthetic-apply-preview=true"))
        let expectedColumnCount = ApplyPreviewOperationGridPolicy.columnCount(
          for: fixture.size.width - WorkflowSurfaceMetrics.contentInset * 2,
          usesAccessibilityText: fixture.largeText
        )
        #expect(
          rendered.accessibility.contains(
            "planned-change-column-count=\(expectedColumnCount)"
          )
        )
        #expect(!rendered.accessibility.contains("Beta hardware verification"))
        #expect(!rendered.accessibility.contains("베타 하드웨어 검증"))
        #expect(!rendered.accessibility.contains("/Users/"))
        #expect(!rendered.accessibility.localizedCaseInsensitiveContains("password"))
        if fixture.name == "27-apply-preview-ko-compact-details-light" {
          let topRepresentation = try #require(NSBitmapImageRep(data: rendered.png))
          let cancelActionInkCount = pixelCount(
            in: topRepresentation,
            viewport: fixture.size,
            logicalRegion: CGRect(
              x: 15,
              y: fixture.size.height - 65,
              width: 130,
              height: 50
            )
          ) { perceivedBrightness($0) < 0.75 }
          let applyActionInkCount = pixelCount(
            in: topRepresentation,
            viewport: fixture.size,
            logicalRegion: CGRect(
              x: fixture.size.width - 190,
              y: fixture.size.height - 65,
              width: 175,
              height: 50
            )
          ) { perceivedBrightness($0) < 0.75 }
          #expect(cancelActionInkCount > 50)
          #expect(applyActionInkCount > 200)
        }
        if let outputDirectory {
          try rendered.png.write(
            to: outputDirectory.appendingPathComponent("\(fixture.name).png"),
            options: .atomic
          )
          try rendered.accessibility.write(
            to: outputDirectory.appendingPathComponent("\(fixture.name).ax.txt"),
            atomically: true,
            encoding: .utf8
          )
        }
      }
    }

    @Test("filtered asymmetric safe area matches zero-inset empty rendering")
    func emptyContentIgnoresAsymmetricNativeSafeArea() throws {
      let configuration = UIAuditConfiguration(
        isEnabled: true,
        variant: .trayEmpty,
        displayMode: .standard,
        showsStatusPopover: false
      )
      let model = UIAuditFixtures.makeModel(configuration: configuration)
      let permission = LocationPermissionController(
        allowsSystemRequests: false,
        syntheticAuthorizationStatus: .denied
      )
      let editor = ProfileEditorModel()
      let presentation = TrayPresentationModel(
        model: model,
        locationPermission: permission,
        profileEditor: editor
      )
      let router = TrayActionRouter(
        executor: presentation,
        destinationPresenter: OffscreenDestinationPresenter(),
        terminateApplication: {}
      )
      let viewport = CGSize(width: TrayGeometry.width, height: TrayGeometry.compactHeight)
      presentation.trayDidOpen(sessionGeneration: 1, viewport: viewport)
      presentation.trayContentDidAttach(sessionGeneration: 1)
      let root = TrayRootView(presentation: presentation, router: router)
        .environmentObject(model)
        .environmentObject(permission)
        .environmentObject(editor)
        .frame(width: viewport.width, height: viewport.height)
        .background(Color.white)
      let baseline = try renderTraySafeAreaFixture(
        root: root,
        viewport: viewport,
        nativeSafeAreaInsets: NSEdgeInsets(top: 0, left: 0, bottom: 0, right: 0)
      )
      let asymmetric = try renderTraySafeAreaFixture(
        root: root,
        viewport: viewport,
        nativeSafeAreaInsets: NSEdgeInsets(top: 0, left: 24, bottom: 0, right: 0)
      )
      let unfilteredControl = try renderTraySafeAreaFixture(
        root: root,
        viewport: viewport,
        nativeSafeAreaInsets: NSEdgeInsets(top: 0, left: 24, bottom: 0, right: 0),
        filtersHorizontalSafeArea: false
      )

      #expect(asymmetric.hostingSafeAreaInsets.top == 0)
      #expect(asymmetric.hostingSafeAreaInsets.left == 0)
      #expect(asymmetric.hostingSafeAreaInsets.bottom == 0)
      #expect(asymmetric.hostingSafeAreaInsets.right == 0)

      let baselineInkCenter = try #require(
        horizontalEmptyStateInkCenter(in: baseline.representation)
      )
      let asymmetricInkCenter = try #require(
        horizontalEmptyStateInkCenter(in: asymmetric.representation)
      )
      let unfilteredInkCenter = try #require(
        horizontalEmptyStateInkCenter(in: unfilteredControl.representation)
      )
      #expect(abs(asymmetricInkCenter - baselineInkCenter) <= 4)
      #expect(abs(unfilteredInkCenter - baselineInkCenter) > 4)
    }

    private func renderTraySafeAreaFixture<Content: View>(
      root: Content,
      viewport: CGSize,
      nativeSafeAreaInsets: NSEdgeInsets,
      filtersHorizontalSafeArea: Bool = true
    ) throws -> (representation: NSBitmapImageRep, hostingSafeAreaInsets: NSEdgeInsets) {
      let hostingController = NSHostingController(rootView: root)
      hostingController.sizingOptions = []
      let contentController: NSViewController =
        filtersHorizontalSafeArea
        ? TrayPopoverContentController(hostedController: hostingController)
        : hostingController
      let host = hostingController.view
      host.frame = NSRect(origin: .zero, size: viewport)
      // The ink classifier assumes the fixture's white background. Do not let
      // the system's automatic dark appearance render white foreground on it.
      host.appearance = NSAppearance(named: .aqua)
      let boundaryView = contentController.view
      boundaryView.frame = NSRect(origin: .zero, size: viewport)
      let nativeContainer = AsymmetricSafeAreaContainerView(
        frame: NSRect(origin: .zero, size: viewport),
        injectedSafeAreaInsets: nativeSafeAreaInsets
      )
      let window = NSWindow(
        contentRect: NSRect(origin: .zero, size: viewport),
        styleMask: .borderless,
        backing: .buffered,
        defer: false
      )
      window.contentView = nativeContainer
      boundaryView.autoresizingMask = [.width, .height]
      nativeContainer.addSubview(boundaryView)
      nativeContainer.layoutSubtreeIfNeeded()
      RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
      nativeContainer.layoutSubtreeIfNeeded()
      host.needsLayout = true
      host.layoutSubtreeIfNeeded()
      host.displayIfNeeded()

      let hostingSafeAreaInsets = host.safeAreaInsets
      let representation = try #require(
        host.bitmapImageRepForCachingDisplay(in: host.bounds)
      )
      host.cacheDisplay(in: host.bounds, to: representation)
      withExtendedLifetime((window, contentController, hostingController)) {}
      return (representation, hostingSafeAreaInsets)
    }

    private var evidenceOutputDirectory: URL? {
      guard ProcessInfo.processInfo.environment["DESK_SETUP_WRITE_TRAY_EVIDENCE"] == "1",
        let path = ProcessInfo.processInfo.environment["DESK_SETUP_TRAY_EVIDENCE_DIR"]
      else { return nil }
      return URL(fileURLWithPath: path, isDirectory: true)
    }

    private var refinementEvidenceOutputDirectory: URL? {
      guard ProcessInfo.processInfo.environment["DESK_SETUP_WRITE_REFINEMENT_EVIDENCE"] == "1",
        let path = ProcessInfo.processInfo.environment["DESK_SETUP_REFINEMENT_EVIDENCE_DIR"]
      else { return nil }
      return URL(fileURLWithPath: path, isDirectory: true)
    }

    private var workflowEvidenceOutputDirectory: URL? {
      guard ProcessInfo.processInfo.environment["DESK_SETUP_WRITE_WORKFLOW_EVIDENCE"] == "1",
        let path = ProcessInfo.processInfo.environment["DESK_SETUP_WORKFLOW_EVIDENCE_DIR"]
      else { return nil }
      return URL(fileURLWithPath: path, isDirectory: true)
    }

    private var workflowBottomEvidenceOutputDirectory: URL? {
      guard
        ProcessInfo.processInfo.environment[
          "DESK_SETUP_WRITE_WORKFLOW_BOTTOM_EVIDENCE"
        ] == "1",
        let path = ProcessInfo.processInfo.environment[
          "DESK_SETUP_WORKFLOW_BOTTOM_EVIDENCE_DIR"
        ]
      else { return nil }
      return URL(fileURLWithPath: path, isDirectory: true)
    }

    private func renderApplyPreview(
      _ fixture: ApplyPreviewFixture,
      initialScrollAnchor: UnitPoint = .top
    ) throws -> (png: Data, accessibility: String) {
      let configuration = UIAuditConfiguration(
        isEnabled: true,
        variant: .editorDisplay,
        displayMode: fixture.largeText ? .largeText : .standard,
        showsStatusPopover: false
      )
      let model = UIAuditFixtures.makeModel(configuration: configuration)
      var profile = try #require(model.profiles.first)
      if fixture.name == "27-apply-preview-ko-compact-details-light" {
        profile.name = "집-스피커"
      }
      var operations = [
        PlannedOperation(
          group: .audio,
          key: "inputVolume",
          summary: "Change input volume",
          risk: .low,
          preview: OperationPreview(previousValue: "50%", desiredValue: "5%")
        ),
        PlannedOperation(
          group: .audio,
          key: "outputVolume",
          summary: "Change output volume",
          risk: .low,
          preview: OperationPreview(previousValue: "68%", desiredValue: "4%")
        ),
        PlannedOperation(
          group: .display,
          key: "displayConfiguration",
          summary: "Apply the complete display configuration",
          risk: .high,
          preview: OperationPreview(
            previousValue: "Built-in Display · 1512×982 @ 120 Hz",
            desiredValue: "Built-in Display · 3024×1964 @ 48 Hz"
          )
        ),
      ]
      if fixture.name == "27-apply-preview-ko-compact-details-light" {
        operations = [
          PlannedOperation(
            group: .audio,
            key: "defaultOutput",
            summary: "Change the default output device",
            risk: .low,
            preview: OperationPreview(
              previousValue: "USB Audio Device [synthetic-output-old]",
              desiredValue: "MacBook Pro 스피커 [synthetic-output-new]"
            )
          ),
          PlannedOperation(
            group: .audio,
            key: "inputVolume",
            summary: "Change input volume",
            risk: .low,
            preview: OperationPreview(previousValue: "78%", desiredValue: "50%")
          ),
        ]
      } else if fixture.includesReviewDetails {
        operations = [
          PlannedOperation(
            group: .audio,
            key: "outputVolume",
            summary: "Change output volume",
            risk: .low,
            preview: OperationPreview(previousValue: "90%", desiredValue: "0%")
          ),
          PlannedOperation(
            group: .audio,
            key: "outputMute",
            summary: "Change output mute",
            risk: .low,
            preview: OperationPreview(previousValue: "Off", desiredValue: "On")
          ),
        ]
      }
      let inactiveDisplayMessage = "The saved display is not currently active."
      let inactiveColorProfileMessage =
        "The saved display for this ColorSync ICC profile is not currently active."
      let omissions: [PlanOmission]
      if fixture.name == "27-apply-preview-ko-compact-details-light" {
        omissions = [
          PlanOmission(
            group: .display,
            key: "displayConfiguration",
            status: .skipped,
            reason: inactiveDisplayMessage
          )
        ]
      } else if fixture.includesReviewDetails {
        omissions = [
          PlanOmission(
            group: .display,
            key: "displayConfiguration",
            status: .skipped,
            reason: inactiveDisplayMessage
          ),
          PlanOmission(
            group: .display,
            key: "colorProfile",
            status: .skipped,
            reason: inactiveColorProfileMessage
          ),
        ]
      } else {
        omissions = []
      }
      let validationIssues: [ValidationIssue]
      if fixture.name == "27-apply-preview-ko-compact-details-light" {
        validationIssues = [
          ValidationIssue(
            group: .display,
            key: "displayConfiguration",
            severity: .warning,
            isFatal: false,
            message: inactiveDisplayMessage
          )
        ]
      } else if fixture.includesReviewDetails {
        validationIssues = [
          ValidationIssue(
            group: .display,
            key: "displayConfiguration",
            severity: .warning,
            isFatal: false,
            message: inactiveDisplayMessage
          ),
          ValidationIssue(
            group: .display,
            key: "colorProfile",
            severity: .warning,
            isFatal: false,
            message: inactiveColorProfileMessage
          ),
        ]
      } else {
        validationIssues = []
      }
      let preparation = ApplyPreparation(
        profileID: profile.id,
        mode: fixture.mode,
        preparedAt: Date(timeIntervalSince1970: 1_700_000_000),
        includedGroups: [.display, .audio],
        capabilities: [],
        snapshots: [],
        validationIssues: validationIssues,
        operations: operations,
        omissions: omissions,
        readiness: ReadinessEvaluation(
          status: .ready,
          applicableGroups: [.display, .audio],
          unavailableGroups: [],
          reasons: []
        ),
        rejectionReasons: []
      )
      let request = PendingApplyRequest(
        profile: profile,
        preparation: preparation,
        reviewReason: fixture.reviewReason
      )
      let size = fixture.size
      let root = ApplyPreviewView(
        request: request,
        initialScrollAnchor: initialScrollAnchor,
        onConfirm: {}
      )
      .environmentObject(model)
      .environment(\.locale, Locale(identifier: fixture.languageCode))
      .dynamicTypeSize(fixture.largeText ? .accessibility3 : .large)
      .uiAuditEnvironment(configuration)
      .frame(width: size.width, height: size.height)
      .preferredColorScheme(fixture.darkAppearance ? .dark : .light)
      .background(fixture.darkAppearance ? Color.black : Color.white)
      let host = NSHostingView(rootView: root)
      host.frame = NSRect(origin: .zero, size: size)
      host.appearance = NSAppearance(
        named: fixture.darkAppearance ? .darkAqua : .aqua)
      let window = NSWindow(
        contentRect: NSRect(origin: .zero, size: size),
        styleMask: .borderless,
        backing: .buffered,
        defer: false
      )
      window.contentView = host
      window.setContentSize(size)
      host.layoutSubtreeIfNeeded()
      host.displayIfNeeded()
      RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
      host.needsLayout = true
      host.needsDisplay = true
      host.layoutSubtreeIfNeeded()
      host.displayIfNeeded()

      let sourceRepresentation = try #require(
        host.bitmapImageRepForCachingDisplay(in: host.bounds)
      )
      host.cacheDisplay(in: host.bounds, to: sourceRepresentation)
      let representation = try opaqueRepresentation(
        from: sourceRepresentation,
        background: fixture.darkAppearance ? .black : .white
      )
      #expect(!representation.hasAlpha)
      let png = try #require(
        representation.representation(
          using: NSBitmapImageRep.FileType.png,
          properties: [:]
        )
      )
      let plannedChangeColumnCount = ApplyPreviewOperationGridPolicy.columnCount(
        for: size.width - WorkflowSurfaceMetrics.contentInset * 2,
        usesAccessibilityText: fixture.largeText
      )
      var lines = [
        "source=ApplyPreviewView in attached offscreen NSWindow",
        "synthetic-apply-preview=true",
        "fixture=\(fixture.name)",
        "language=\(fixture.languageCode)",
        "viewport=\(Int(size.width))x\(Int(size.height))",
        "review-reason=\(String(describing: fixture.reviewReason))",
        "mode=\(String(describing: fixture.mode))",
        "declared-change-count=\(request.preparation.operations.count)",
        "declared-skipped-count=\(request.preparation.omissions.count)",
        "declared-review-count=\(request.preparation.validationIssues.count + request.preparation.rejectionReasons.count)",
        "review-details-expanded-by-default=\(!request.preparation.canExecute)",
        "large-text=\(fixture.largeText)",
        "initial-scroll-anchor=\(initialScrollAnchor == .bottom ? "bottom" : "top")",
        "planned-change-column-count=\(plannedChangeColumnCount)",
        "live-display-audio-network-mutations=false",
        "offscreen-ax-limit=SwiftUI descendants may remain collapsed into AXGroup without ordering the window front",
      ]
      var visited: Set<ObjectIdentifier> = []
      appendAccessibility(host, depth: 0, lines: &lines, visited: &visited)
      return (png, lines.joined(separator: "\n") + "\n")
    }

    @Test("standalone editing preserves old linked values in a compact profile workspace")
    func rendersStandaloneProfiles() throws {
      let compact = RuntimeSettingsWindowLayoutPolicy.initialContentSize
      let fixtures = [
        SettingsFixture(
          name: "40-former-composition-ko", variant: .editorAudio,
          languageCode: "ko", colorScheme: .light, displayMode: .standard,
          size: CGSize(width: 900, height: 700), composition: true),
        SettingsFixture(
          name: "41-former-composition-en-dark", variant: .editorAudio,
          languageCode: "en", colorScheme: .dark, displayMode: .standard,
          size: compact, composition: true),
        SettingsFixture(
          name: "42-former-composition-ko-minimum-large", variant: .editorAudio,
          languageCode: "ko", colorScheme: .light, displayMode: .largeText,
          size: CGSize(width: 680, height: 480), composition: true),
        SettingsFixture(
          name: "43-direct-profile-ko", variant: .editorAudio,
          languageCode: "ko", colorScheme: .light, displayMode: .standard,
          size: compact, onlyThreeSettings: true),
        SettingsFixture(
          name: "44-direct-profile-en-dark", variant: .editorAudio,
          languageCode: "en", colorScheme: .dark, displayMode: .standard,
          size: compact, onlyThreeSettings: true),
        SettingsFixture(
          name: "45-empty-profile-ko-minimum", variant: .editorAudio,
          languageCode: "ko", colorScheme: .light, displayMode: .standard,
          size: CGSize(width: 680, height: 480), allSettingsOff: true),
        SettingsFixture(
          name: "46-former-composition-en-minimum-dirty", variant: .editorAudio,
          languageCode: "en", colorScheme: .light, displayMode: .largeText,
          size: CGSize(width: 680, height: 480), state: .dirtyDraft, composition: true),
        SettingsFixture(
          name: "47-former-composition-ko-compact", variant: .editorAudio,
          languageCode: "ko", colorScheme: .light, displayMode: .standard,
          size: compact, composition: true),
      ]
      if let directory = refinementEvidenceOutputDirectory {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
      }
      let selected = ProcessInfo.processInfo.environment["DESK_SETUP_STANDALONE_EVIDENCE_FIXTURE"]
      for fixture in fixtures where selected == nil || selected == fixture.name {
        setenv("DESK_SETUP_UI_AUDIT_LANGUAGE", fixture.languageCode, 1)
        defer { unsetenv("DESK_SETUP_UI_AUDIT_LANGUAGE") }
        let rendered = try autoreleasepool { try renderSettings(fixture) }
        try assertSettingsHeader(rendered, fixture: fixture)
        let viewport = try #require(rendered.layoutFrames["profile.form.viewport"])
        let actions = try #require(rendered.layoutFrames["profile.editor.actions"])
        #expect(abs(actions.minY - viewport.maxY) < 2)
        #expect(actions.minY >= 0 && actions.maxY <= fixture.size.height - 16)
        #expect(rendered.layoutFrames["profile.add-setting"] != nil)
        for kind in SettingPresetKind.allCases {
          #expect(rendered.layoutFrames["composition." + kind.rawValue] == nil)
        }
        let pixels = try #require(NSBitmapImageRep(data: rendered.png))
        let region = try #require(rendered.layoutFrames["profile.identity.name"])
        #expect(
          pixelCount(in: pixels, viewport: fixture.size, logicalRegion: region) {
            fixture.colorScheme == .dark
              ? perceivedBrightness($0) > 0.55 : perceivedBrightness($0) < 0.45
          } > 20)
        if fixture.allSettingsOff {
          #expect(rendered.layoutFrames["profile.settings.empty"] != nil)
        } else {
          for item in [VisibleSettingKind.audioOutputVolume, .keyboardKeyRepeatSpeed] {
            let row = try #require(rendered.layoutFrames["profile.setting." + item.rawValue])
            #expect(row.minX >= 0 && row.maxX <= fixture.size.width)
            if fixture.onlyThreeSettings { #expect(row.maxY <= viewport.maxY + 1) }
          }
        }
        if let directory = refinementEvidenceOutputDirectory {
          try rendered.png.write(to: directory.appendingPathComponent(fixture.name + ".png"))
          try rendered.accessibility.write(
            to: directory.appendingPathComponent(fixture.name + ".ax.txt"),
            atomically: true, encoding: .utf8)
        }
      }
    }

    private func assertSettingsHeader(_ rendered: SettingsRenderEvidence, fixture: SettingsFixture)
      throws
    {
      let pixels = try #require(NSBitmapImageRep(data: rendered.png))
      let tabs = try #require(rendered.layoutFrames["settings.tabs"])
      let content = try #require(rendered.layoutFrames["settings.content"])
      #expect(tabs.maxY <= content.minY)
      #expect(content.maxY <= fixture.size.height)
      #expect(content.width >= fixture.size.width - 32)
      #expect(rendered.layoutFrames["settings.auxiliary.close"] == nil)
      if fixture.selectedTab == .system {
        let nameSwitch = try #require(rendered.layoutFrames["settings.show-profile-name"])
        let diagnostics = try #require(rendered.layoutFrames["settings.open-diagnostics"])
        #expect(containsRenderedFrame(nameSwitch, in: content))
        #expect(nameSwitch.maxY < diagnostics.minY)
        #expect(containsRenderedFrame(diagnostics, in: content))
      }
      if !fixture.isProfileSurface {
        #expect(rendered.layoutFrames["profile.form.viewport"] == nil)
      }
      // Each segment contains its own text in the native equal-width picker.
      for index in 0..<3 {
        let width = tabs.width / 3
        let frame = CGRect(
          x: tabs.minX + CGFloat(index) * width + 4, y: tabs.minY + 4,
          width: width - 8, height: tabs.height - 8)
        #expect(frame.minX >= 0 && frame.maxX <= fixture.size.width)
        #expect(
          pixelCount(in: pixels, viewport: fixture.size, logicalRegion: frame) {
            fixture.colorScheme == .dark
              ? perceivedBrightness($0) > 0.55 : perceivedBrightness($0) < 0.45
          } >= 8, "Navigation controls must render visible content")
      }
    }

    @Test("profile icon choices pair each symbol with a name and mark just the current choice")
    func iconPickerShowsImagesAndTitles() throws {
      let configuration = UIAuditConfiguration(
        isEnabled: true, variant: .editorAudio, displayMode: .standard, showsStatusPopover: false)
      let choices = ProfileIconChoice.all
      #expect(Set(choices.map(\.symbolName)).count == 8)
      for (symbol, typeSize) in [
        ("house", DynamicTypeSize.large), ("keyboard", .accessibility3), ("custom.symbol", .large),
      ] {
        let recorder = UIAuditLayoutRecorder()
        let root = ProfileIconPicker(selection: .constant(symbol))
          .environment(\.uiAuditConfiguration, configuration)
          .dynamicTypeSize(typeSize)
          .modifier(UIAuditLayoutCaptureModifier(recorder: recorder))
        let host = NSHostingView(rootView: root)
        let window = NSWindow(
          contentRect: NSRect(origin: .zero, size: host.fittingSize),
          styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        window.contentView = host
        let deadline = Date().addingTimeInterval(2)
        repeat {
          host.layoutSubtreeIfNeeded()
          RunLoop.current.run(until: Date().addingTimeInterval(0.01))
        } while recorder.frames.isEmpty && Date() < deadline
        var previousBottom: CGFloat = 0
        for choice in choices {
          #expect(
            NSImage(systemSymbolName: choice.symbolName, accessibilityDescription: nil) != nil)
          let key = "profile.icon." + choice.symbolName
          let image = try #require(recorder.frames[key + ".image"])
          let title = try #require(recorder.frames[key + ".title"])
          #expect(image.minY > previousBottom)
          #expect(image.maxX < title.minX)
          #expect(title.width > 0 && title.maxX <= host.bounds.width)
          #expect(abs(image.midY - title.midY) < 2)
          let checkmark = recorder.frames[key + ".selected"]
          #expect((checkmark != nil) == (choice.symbolName == symbol))
          if let checkmark { #expect(title.maxX < checkmark.minX) }
          previousBottom = max(image.maxY, title.maxY)
        }
      }
    }

    @Test("visiting Settings and About preserves the open profile and unsaved audio values")
    func switchingTabsKeepsDraft() throws {
      let configuration = UIAuditConfiguration(
        isEnabled: true, variant: .editorAudio, displayMode: .standard, showsStatusPopover: false)
      let model = UIAuditFixtures.makeModel(configuration: configuration)
      let editor = ProfileEditorModel()
      let navigation = SettingsNavigationModel(selectedTab: .profiles)
      let recorder = UIAuditLayoutRecorder()
      let controller = RuntimeSettingsWindowController(
        rootView: RuntimeSettingsRoot(navigation: navigation, uiAuditConfiguration: configuration)
          .environmentObject(model)
          .environmentObject(editor)
          .environmentObject(
            LocationPermissionController(
              allowsSystemRequests: false, syntheticAuthorizationStatus: .denied)
          )
          .modifier(UIAuditLayoutCaptureModifier(recorder: recorder)))
      let window = try #require(controller.window)
      let frame = window.frame
      func display(_ tab: SettingsTab, anchor: String) throws {
        navigation.selectedTab = tab
        let deadline = Date().addingTimeInterval(2)
        repeat {
          window.contentView?.layoutSubtreeIfNeeded()
          RunLoop.current.run(until: Date().addingTimeInterval(0.01))
        } while recorder.frames[anchor] == nil && Date() < deadline
        try #require(recorder.frames[anchor] != nil)
        #expect(recorder.frames["settings.tabs"] != nil)
        #expect(window.attachedSheet == nil)
        #expect(window.frame == frame)
      }
      try display(.profiles, anchor: "profile.form.viewport")
      let saved = try #require(editor.draft)
      #expect(
        editor.updateDraft {
          $0.settings.audio.value.outputMuted.value = true
          $0.settings.audio.value.outputVolume.value = 0.30891
        })
      try display(.system, anchor: "settings.open-diagnostics")
      try display(.about, anchor: "about.source-code")
      #expect(recorder.frames["about.version"] != nil)
      try display(.profiles, anchor: "profile.form.viewport")
      #expect(editor.selectedProfileID == saved.id)
      #expect(editor.isDirty)
      #expect(editor.draft?.settings.audio.value.outputMuted.value == true)
      #expect(editor.draft?.settings.audio.value.outputVolume.value == 0.30891)
      #expect(model.profiles.first { $0.id == saved.id }?.settings == saved.settings)
    }

    @Test("Settings and About share the full window and keep the tab bar visible")
    func rendersSettingsTabs() throws {
      let fixtures = [
        SettingsFixture(
          name: "48-app-settings-ko", variant: .permissions, languageCode: "ko",
          colorScheme: .light, displayMode: .standard,
          size: RuntimeSettingsWindowLayoutPolicy.initialContentSize, tabOverride: .system),
        SettingsFixture(
          name: "49-about-en-dark", variant: .editorAudio, languageCode: "en",
          colorScheme: .dark, displayMode: .standard,
          size: RuntimeSettingsWindowLayoutPolicy.initialContentSize, tabOverride: .about),
        SettingsFixture(
          name: "50-about-ko-minimum-large", variant: .editorAudio, languageCode: "ko",
          colorScheme: .light, displayMode: .largeText,
          size: CGSize(width: 680, height: 480), tabOverride: .about),
      ]
      if let directory = refinementEvidenceOutputDirectory {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
      }
      for fixture in fixtures {
        setenv("DESK_SETUP_UI_AUDIT_LANGUAGE", fixture.languageCode, 1)
        defer { unsetenv("DESK_SETUP_UI_AUDIT_LANGUAGE") }
        let rendered = try autoreleasepool { try renderSettings(fixture) }
        try assertSettingsHeader(rendered, fixture: fixture)
        #expect(rendered.png.count > 10000)
        if let directory = refinementEvidenceOutputDirectory {
          try rendered.png.write(to: directory.appendingPathComponent(fixture.name + ".png"))
          try rendered.accessibility.write(
            to: directory.appendingPathComponent(fixture.name + ".ax.txt"),
            atomically: true, encoding: .utf8)
        }
      }
    }

    private func renderSettings(
      _ fixture: SettingsFixture
    ) throws -> SettingsRenderEvidence {
      let configuration = UIAuditConfiguration(
        isEnabled: true,
        variant: fixture.variant,
        displayMode: fixture.displayMode,
        showsStatusPopover: false,
        expandsProfileDetails: fixture.expandsProfileDetails
      )
      let model = UIAuditFixtures.makeModel(configuration: configuration)
      let locationPermission = LocationPermissionController(
        allowsSystemRequests: false,
        syntheticAuthorizationStatus: .denied
      )
      let editor = ProfileEditorModel()
      switch fixture.state {
      case .standard:
        break
      case .dirtyDraft:
        let selectedProfile = try #require(
          model.profiles.first(where: { $0.id == model.selectedProfileID })
            ?? model.profiles.first
        )
        editor.initialize(profiles: model.profiles, preferredProfileID: selectedProfile.id)
        #expect(
          editor.updateDraft {
            $0.name = "저장하지 않은 변경사항이 있는 프로필"
          }
        )
      case .storageError:
        model.configureProfileStorageFailureForUIAudit()
      }
      if fixture.allSettingsOff {
        editor.initialize(profiles: model.profiles, preferredProfileID: model.selectedProfileID)
        #expect(
          editor.updateDraft { profile in
            for section in ProfileSettingSection.allCases {
              profile.settings.setIncluded(false, for: section)
            }
          })
      }
      if fixture.repeatOff {
        editor.initialize(profiles: model.profiles, preferredProfileID: model.selectedProfileID)
        #expect(
          editor.updateDraft { profile in
            profile.settings.input.value.keyRepeatInterval = .init(value: KeyRepeatSpeed.off)
            profile.settings.audio.value.outputMuted = .init(value: true)
          })
      }
      if fixture.onlyThreeSettings {
        editor.initialize(profiles: model.profiles, preferredProfileID: model.selectedProfileID)
        #expect(
          editor.updateDraft { profile in
            for item in ProfileSettingList.order
            where ![.audioDefaultOutput, .audioOutputVolume, .keyboardKeyRepeatSpeed].contains(item)
            {
              ProfileSettingList.exclude(item, from: &profile.settings)
            }
            profile.settings.audio.value.outputVolume.value = 0.4
            profile.settings.input.value.keyRepeatInterval.value = 24
          })
      }
      if fixture.composition {
        model.configureCompositionForUIAudit()
        if fixture.state == .dirtyDraft {
          editor.initialize(profiles: model.profiles, preferredProfileID: model.selectedProfileID)
          _ = editor.updateDraft { $0.name = "Unsaved synthetic profile" }
        }
      }
      let size = fixture.size
      let navigation = SettingsNavigationModel(selectedTab: fixture.selectedTab)
      navigation.beginPresentation()
      let layoutRecorder = UIAuditLayoutRecorder()
      let root = ZStack {
        (fixture.colorScheme == .dark ? Color.black : Color.white)
          .ignoresSafeArea()
        RuntimeSettingsRoot(navigation: navigation, uiAuditConfiguration: configuration)
          .environmentObject(model)
          .environmentObject(locationPermission)
          .environmentObject(editor)
      }
      .environment(\.locale, Locale(identifier: fixture.languageCode))
      .environment(\.uiAuditConfiguration, configuration)
      .dynamicTypeSize(fixture.dynamicTypeSize)
      .preferredColorScheme(fixture.colorScheme)
      .frame(width: size.width, height: size.height)
      .modifier(UIAuditLayoutCaptureModifier(recorder: layoutRecorder))

      let host = NSHostingView(rootView: root)
      host.frame = NSRect(origin: .zero, size: size)
      host.autoresizingMask = [.width, .height]
      host.appearance = NSAppearance(
        named: fixture.colorScheme == .dark ? .darkAqua : .aqua
      )
      let opaqueBackground = fixture.colorScheme == .dark ? NSColor.black : NSColor.white
      let container = NSView(frame: NSRect(origin: .zero, size: size))
      container.wantsLayer = true
      container.layer?.backgroundColor = opaqueBackground.cgColor
      container.addSubview(host)
      let window = NSWindow(
        contentRect: NSRect(origin: .zero, size: size),
        styleMask: .borderless,
        backing: .buffered,
        defer: false
      )
      window.isReleasedWhenClosed = false
      defer { window.close() }
      window.contentView = container
      window.setContentSize(size)
      host.layoutSubtreeIfNeeded()
      host.displayIfNeeded()
      // Profile initialization and locale propagation publish once from
      // onAppear. Drain that offscreen-host update before caching pixels.
      RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.25))
      host.needsLayout = true
      host.needsDisplay = true
      host.layoutSubtreeIfNeeded()
      host.displayIfNeeded()

      // Content-height measurement publishes during layout. Drain that update
      // and force a full redraw so the offscreen cache includes every label.
      RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
      host.layoutSubtreeIfNeeded()
      host.display()
      container.display()

      let sourceRepresentation = try #require(
        container.bitmapImageRepForCachingDisplay(in: container.bounds)
      )
      container.cacheDisplay(in: container.bounds, to: sourceRepresentation)
      let representation = try opaqueRepresentation(
        from: sourceRepresentation,
        background: opaqueBackground
      )
      #expect(!representation.hasAlpha)
      let png = try #require(
        representation.representation(using: .png, properties: [:])
      )
      let evidenceRepresentation = try #require(NSBitmapImageRep(data: png))
      #expect(!evidenceRepresentation.hasAlpha)
      let imageStatistics = try sampledImageStatistics(in: evidenceRepresentation)
      let sidebarActionGeometry = sidebarActionGeometry(
        in: evidenceRepresentation,
        viewport: size
      )
      // This cached representation indexes y from the rendered top. Inspect
      // only the bottom 100-point footer band; the top contains the synthetic
      // selected-tab shape and must never satisfy the dirty-notice check.
      let footerDarkPixelCount = pixelCount(
        in: evidenceRepresentation,
        viewport: size,
        logicalRegion: CGRect(x: 20, y: size.height - 100, width: 640, height: 100)
      ) { color in
        perceivedBrightness(color) < 0.63
      }
      let storageErrorAccentPixelCount = pixelCount(
        in: evidenceRepresentation,
        viewport: size,
        logicalRegion: CGRect(origin: .zero, size: size)
      ) { color in
        color.redComponent > 0.55
          && color.redComponent - color.greenComponent > 0.08
          && color.redComponent - color.blueComponent > 0.08
      }
      let sidebarRuns =
        sidebarActionGeometry?.runs.map {
          String(format: "%.1f...%.1f", $0.lowerBound, $0.upperBound)
        }.joined(separator: "|") ?? "unavailable"
      var lines = [
        "source=RuntimeSettingsRoot in attached offscreen NSWindow",
        "synthetic-settings-host=true",
        "fixture=\(fixture.name)",
        "language=\(fixture.languageCode)",
        "viewport=\(Int(size.width))x\(Int(size.height))",
        "variant=\(fixture.variant.rawValue)",
        "settings-tab=\(fixture.selectedTab)",
        "display-mode=\(fixture.displayMode.rawValue)",
        "state=\(fixture.state.rawValue)",
        "image-format=png",
        "image-has-alpha=false",
        "near-black-sample-ratio=\(imageStatistics.nearBlackRatio)",
        "light-background-sample-ratio=\(imageStatistics.lightBackgroundRatio)",
        "dynamic-type=\(fixture.dynamicTypeName)",
        "sidebar-primary-action=\(fixture.isProfileSurface ? appLocalizedRuntime("New Profile") : "not-applicable")",
        "sidebar-secondary-actions=\(fixture.isProfileSurface ? "duplicate,delete,moveUp,moveDown,import,export" : "not-applicable")",
        "sidebar-action-background-runs=\(sidebarRuns)",
        "per-setting-inclusion-controls=add-menu-and-row-removal",
        "profile-setting-layout=\(fixture.isProfileSurface ? "included-item-list" : "not-applicable")",
        "profile-setting-order=\(fixture.isProfileSurface ? ProfileSettingList.order.map(\.rawValue).joined(separator: ",") : "not-applicable")",
        "login-item-details-visible=false",
        "login-status-refresh-placement=mismatch-only",
        "export-notice-placement=export-dialog-and-help",
        "export-action-scope-notice=\(appLocalizedRuntime(ProfileExportScopePolicy.unsavedDraftNotice))",
        "export-source=persisted-document-only",
        "storage-error-card-visible=\(fixture.state == .storageError)",
        "storage-error-action-count=\(fixture.state == .storageError ? 1 : 0)",
        "storage-error-action=\(fixture.state == .storageError ? appLocalizedRuntime("Dismiss Error") : "none")",
        "profile-workspace-disabled=\(fixture.state == .storageError)",
        "storage-error-focus-target=\(fixture.state == .storageError ? "heading" : "none")",
        "validation-summary-visible=\(fixture.variant == .validation)",
        "declared-validation-heading=\(fixture.variant == .validation ? appLocalizedRuntime("Review Before Saving") : "none")",
        "declared-manual-ipv4-labels=\([.editorNetworkEthernetManual, .editorNetworkWiFiManual].contains(fixture.variant) ? ["IP address", "Subnet mask", "Router (optional)"].map(appLocalizedRuntime).joined(separator: "|") : "none")",
        "footer-dark-pixel-threshold=0.63",
        "footer-dark-pixel-count=\(footerDarkPixelCount)",
        "storage-error-accent-pixel-count=\(storageErrorAccentPixelCount)",
        "live-display-audio-network-mutations=false",
        "live-keyboard-mutations=false",
        "offscreen-ax-limit=virtual SwiftUI children require an onscreen accessibility host",
      ]
      var visited: Set<ObjectIdentifier> = []
      appendAccessibility(host, depth: 0, lines: &lines, visited: &visited)
      withExtendedLifetime((window, container, host)) {}
      return SettingsRenderEvidence(
        png: png,
        accessibility: lines.joined(separator: "\n") + "\n",
        layoutFrames: layoutRecorder.frames,
        includedSettings: ProfileSettingList.includedItems(
          in: editor.draft?.settings ?? model.profiles.first?.settings ?? .init()),
        sidebarActionGeometry: sidebarActionGeometry,
        footerDarkPixelCount: footerDarkPixelCount,
        storageErrorAccentPixelCount: storageErrorAccentPixelCount,
        nearBlackSampleRatio: imageStatistics.nearBlackRatio,
        lightBackgroundSampleRatio: imageStatistics.lightBackgroundRatio
      )
    }

    private func sampledImageStatistics(
      in representation: NSBitmapImageRep
    ) throws -> (nearBlackRatio: Double, lightBackgroundRatio: Double) {
      // The profile form uses AppKit's window background. Its Aqua gray
      // varies across macOS versions, so allow for that color and PNG rounding.
      let aqua = try #require(NSAppearance(named: .aqua))
      var windowGray: NSColor?
      aqua.performAsCurrentDrawingAppearance {
        windowGray = NSColor.windowBackgroundColor.usingColorSpace(.deviceRGB)
      }
      let lightBackgroundFloor = max(0.75, perceivedBrightness(try #require(windowGray)) - 0.025)
      var nearBlackCount = 0
      var lightBackgroundCount = 0
      var sampleCount = 0
      for y in stride(from: 0, to: representation.pixelsHigh, by: 4) {
        for x in stride(from: 0, to: representation.pixelsWide, by: 4) {
          guard
            let color = representation.colorAt(x: x, y: y)?
              .usingColorSpace(.deviceRGB)
          else { continue }
          sampleCount += 1
          if max(color.redComponent, color.greenComponent, color.blueComponent) < 0.06 {
            nearBlackCount += 1
          }
          if perceivedBrightness(color) >= lightBackgroundFloor {
            lightBackgroundCount += 1
          }
        }
      }
      guard sampleCount > 0 else { return (0, 0) }
      return (
        Double(nearBlackCount) / Double(sampleCount),
        Double(lightBackgroundCount) / Double(sampleCount)
      )
    }

    private func opaqueRepresentation(
      from source: NSBitmapImageRep,
      background: NSColor
    ) throws -> NSBitmapImageRep {
      let width = source.pixelsWide
      let height = source.pixelsHigh
      let opaque = try #require(
        NSBitmapImageRep(
          bitmapDataPlanes: nil,
          pixelsWide: width,
          pixelsHigh: height,
          bitsPerSample: 8,
          samplesPerPixel: 3,
          hasAlpha: false,
          isPlanar: false,
          colorSpaceName: .deviceRGB,
          bytesPerRow: width * 3,
          bitsPerPixel: 24
        )
      )
      let destination = try #require(opaque.bitmapData)
      let backgroundRGB = try #require(background.usingColorSpace(.deviceRGB))
      for y in 0..<height {
        autoreleasepool {
          for x in 0..<width {
            let sourceColor =
              source.colorAt(x: x, y: y)?.usingColorSpace(.deviceRGB) ?? .clear
            let alpha = sourceColor.alphaComponent
            let destinationOffset = y * opaque.bytesPerRow + x * 3
            destination[destinationOffset] = byte(
              sourceColor.redComponent * alpha
                + backgroundRGB.redComponent * (1 - alpha)
            )
            destination[destinationOffset + 1] = byte(
              sourceColor.greenComponent * alpha
                + backgroundRGB.greenComponent * (1 - alpha)
            )
            destination[destinationOffset + 2] = byte(
              sourceColor.blueComponent * alpha
                + backgroundRGB.blueComponent * (1 - alpha)
            )
          }
        }
      }
      opaque.size = source.size
      return opaque
    }

    private func byte(_ component: CGFloat) -> UInt8 {
      UInt8(max(0, min(255, Int((component * 255).rounded()))))
    }

    private func pixelDifferenceCount(
      baseline baselineData: Data,
      comparison comparisonData: Data,
      viewport: CGSize,
      logicalRegion: CGRect,
      minimumChannelDelta: CGFloat
    ) throws -> Int {
      let baseline = try #require(NSBitmapImageRep(data: baselineData))
      let comparison = try #require(NSBitmapImageRep(data: comparisonData))
      #expect(!baseline.hasAlpha)
      #expect(!comparison.hasAlpha)
      #expect(baseline.pixelsWide == comparison.pixelsWide)
      #expect(baseline.pixelsHigh == comparison.pixelsHigh)

      let scaleX = CGFloat(baseline.pixelsWide) / viewport.width
      let scaleY = CGFloat(baseline.pixelsHigh) / viewport.height
      let lowerX = max(0, Int((logicalRegion.minX * scaleX).rounded(.down)))
      let upperX = min(
        baseline.pixelsWide,
        Int((logicalRegion.maxX * scaleX).rounded(.up))
      )
      let lowerY = max(0, Int((logicalRegion.minY * scaleY).rounded(.down)))
      let upperY = min(
        baseline.pixelsHigh,
        Int((logicalRegion.maxY * scaleY).rounded(.up))
      )

      var differenceCount = 0
      for y in lowerY..<upperY {
        for x in lowerX..<upperX {
          guard
            let baselineColor = baseline.colorAt(x: x, y: y)?
              .usingColorSpace(.deviceRGB),
            let comparisonColor = comparison.colorAt(x: x, y: y)?
              .usingColorSpace(.deviceRGB)
          else { continue }
          let maximumChannelDelta = max(
            abs(baselineColor.redComponent - comparisonColor.redComponent),
            abs(baselineColor.greenComponent - comparisonColor.greenComponent),
            abs(baselineColor.blueComponent - comparisonColor.blueComponent)
          )
          if maximumChannelDelta > minimumChannelDelta {
            differenceCount += 1
          }
        }
      }
      return differenceCount
    }

    private func render(
      _ fixture: Fixture,
      actionCopy: TrayActionCopy
    ) throws -> (png: Data, accessibility: String, viewport: CGSize, layoutFrames: [String: CGRect])
    {
      let configuration = UIAuditConfiguration(
        isEnabled: true,
        variant: fixture.variant,
        displayMode: fixture.largeText ? .largeText : .standard,
        showsStatusPopover: false
      )
      let model = UIAuditFixtures.makeModel(configuration: configuration)
      if fixture.name.contains("three-compact") {
        let state = UIAuditFixtures.fixture(.overview)
        let ids = state.profiles.map(\.id)
        let compactProfiles = state.profiles.enumerated().map { index, original in
          var profile = original
          profile.name = fixture.languageCode == "ko" ? "테스트 \(index + 1)" : "Test \(index + 1)"
          return profile
        }
        model.configureForUIAudit(
          UIAuditFixtureState(
            profiles: compactProfiles,
            selectedProfileID: ids[0],
            snapshot: state.snapshot,
            readinessByProfile: [ids[0]: .ready, ids[1]: .partial, ids[2]: .unavailable],
            operationCountByProfile: [ids[0]: 0, ids[1]: 7, ids[2]: 0],
            availableOperationCountByProfile: [ids[0]: 0, ids[1]: 3, ids[2]: 0],
            captureSummary: nil,
            applySummary: nil
          )
        )
      }
      if fixture.name == "03b-three-ko-dark" {
        let state = UIAuditFixtures.fixture(.overview)
        model.configureForUIAudit(
          UIAuditFixtureState(
            profiles: state.profiles,
            selectedProfileID: state.selectedProfileID,
            snapshot: state.snapshot,
            readinessByProfile: state.readinessByProfile,
            operationCountByProfile: state.operationCountByProfile,
            availableOperationCountByProfile: state.availableOperationCountByProfile,
            captureSummary: nil,
            applySummary: nil
          )
        )
      }
      if fixture.usesPartialProfileOnly {
        let state = UIAuditFixtures.fixture(.overview)
        let partialProfile = try #require(
          state.profiles.first { state.readinessByProfile[$0.id] == .partial }
        )
        model.configureForUIAudit(
          UIAuditFixtureState(
            profiles: [partialProfile],
            selectedProfileID: partialProfile.id,
            snapshot: state.snapshot,
            readinessByProfile: [partialProfile.id: .partial],
            operationCountByProfile: [partialProfile.id: 7],
            availableOperationCountByProfile: [partialProfile.id: 3],
            captureSummary: nil,
            applySummary: nil
          )
        )
      }
      if fixture.variant == .trayCaptureFailure {
        let state = UIAuditFixtures.fixture(.trayCaptureFailure)
        model.configureForUIAudit(
          UIAuditFixtureState(
            profiles: state.profiles,
            selectedProfileID: state.selectedProfileID,
            snapshot: state.snapshot,
            readinessByProfile: state.readinessByProfile,
            operationCountByProfile: state.operationCountByProfile,
            availableOperationCountByProfile: state.availableOperationCountByProfile,
            captureSummary: ProfileCaptureSummary(items: [
              .init(group: .display, key: "display", disposition: .unreadable)
            ]),
            applySummary: state.applySummary
          )
        )
      }
      let locationPermission = LocationPermissionController(
        allowsSystemRequests: false,
        syntheticAuthorizationStatus: .denied
      )
      let profileEditor = ProfileEditorModel()
      let presentation = TrayPresentationModel(
        model: model,
        locationPermission: locationPermission,
        profileEditor: profileEditor,
        initialDeletionProfileID: fixture.variant == .trayDelete
          ? UIAuditFixtures.readyProfileID
          : nil
      )
      switch fixture.variant {
      case .trayCaptureSuccess:
        presentation.configureForUIAudit(
          capturePhase: .success(
            appLocalized("Captured current settings without changing the Mac."))
        )
      case .trayCaptureFailure:
        presentation.configureForUIAudit(
          capturePhase: .failure(
            appLocalized("No settings could be added safely from this snapshot."))
        )
      default:
        break
      }
      if let handoffErrorKey = fixture.handoffErrorKey {
        presentation.reportHandoffFailure(
          appLocalizedRuntime(handoffErrorKey, languageCode: fixture.languageCode),
          retryDestination: .settings
        )
      }

      let destinationPresenter = OffscreenDestinationPresenter()
      let router = TrayActionRouter(
        executor: presentation,
        destinationPresenter: destinationPresenter,
        terminateApplication: {}
      )
      let trayContent = TrayRootView(presentation: presentation, router: router)
        .environmentObject(model)
        .environmentObject(locationPermission)
        .environmentObject(profileEditor)
        .environment(\.locale, Locale(identifier: fixture.languageCode))
        .dynamicTypeSize(fixture.dynamicTypeSize)
        .preferredColorScheme(fixture.colorScheme)
        .environment(\.uiAuditConfiguration, configuration)
      var geometryContext = presentation.geometryContext
      if (1...3).contains(geometryContext.profileCount) {
        geometryContext.fittedContentHeight = TrayContentMeasurement.height(
          of: trayContent, width: TrayGeometry.width
        )
      }
      let viewport = TrayGeometry().viewport(
        for: geometryContext,
        on: TrayScreenMetrics(
          visibleFrame: CGRect(x: 0, y: 0, width: 1_440, height: 900),
          backingScaleFactor: 2
        )
      )
      presentation.trayDidOpen(sessionGeneration: 1, viewport: viewport)
      presentation.trayContentDidAttach(sessionGeneration: 1)

      let layoutRecorder = UIAuditLayoutRecorder()
      let root =
        trayContent
        .frame(width: viewport.width, height: viewport.height)
        .background(fixture.colorScheme == .dark ? Color.black : Color.white)
        .modifier(UIAuditLayoutCaptureModifier(recorder: layoutRecorder))

      let host = NSHostingView(rootView: root)
      host.frame = NSRect(origin: .zero, size: viewport)
      let appearanceName: NSAppearance.Name =
        if fixture.increasedContrast {
          fixture.colorScheme == .dark
            ? .accessibilityHighContrastDarkAqua : .accessibilityHighContrastAqua
        } else {
          fixture.colorScheme == .dark ? .darkAqua : .aqua
        }
      host.appearance = NSAppearance(named: appearanceName)
      let window = NSWindow(
        contentRect: NSRect(origin: .zero, size: viewport),
        styleMask: .borderless,
        backing: .buffered,
        defer: false
      )
      window.contentView = host
      window.setContentSize(viewport)
      host.layoutSubtreeIfNeeded()
      host.displayIfNeeded()
      // Allow localized text and SF Symbol providers to settle once, then
      // capture a stable frame from the same synthetic host.
      RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.25))
      host.needsLayout = true
      host.needsDisplay = true
      host.layoutSubtreeIfNeeded()
      host.displayIfNeeded()

      // Use a fixed backing scale: ink-count checks must not depend on the
      // contributor's current display being Retina or 1x. Thresholds stay intact.
      let sourceRepresentation = try #require(
        NSBitmapImageRep(
          bitmapDataPlanes: nil,
          pixelsWide: Int(ceil(viewport.width * 2)),
          pixelsHigh: Int(ceil(viewport.height * 2)),
          bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
          colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
      sourceRepresentation.size = viewport
      host.cacheDisplay(in: host.bounds, to: sourceRepresentation)
      let representation = try opaqueRepresentation(
        from: sourceRepresentation,
        background: fixture.colorScheme == .dark ? .black : .white
      )
      #expect(!representation.hasAlpha)
      let png = try #require(
        representation.representation(
          using: NSBitmapImageRep.FileType.png,
          properties: [:]
        )
      )
      let accessibility = accessibilitySnapshot(
        root: host,
        fixture: fixture,
        viewport: viewport,
        profileCount: model.profiles.count,
        currentProfileCardCount: model.profiles.filter { profile in
          model.readiness(for: profile) == .ready
            && model.operationCountByProfile[profile.id] == 0
        }.count,
        actionCopy: actionCopy,
        captureAffordancePlacement: TrayCaptureAffordancePolicy.placement(
          profileCount: model.profiles.count,
          capturePhase: presentation.capturePhase,
          hasCaptureSummary: model.lastCaptureSummary != nil,
          hasHandoffError: presentation.handoffError != nil
        )
      )
      return (png, accessibility, viewport, layoutRecorder.frames)
    }

    private func accessibilitySnapshot(
      root: NSView,
      fixture: Fixture,
      viewport: CGSize,
      profileCount: Int,
      currentProfileCardCount: Int,
      actionCopy: TrayActionCopy,
      captureAffordancePlacement: TrayCaptureAffordancePlacement
    ) -> String {
      let primaryAction =
        captureAffordancePlacement.showsEmptyStatePrimary ? actionCopy.captureLabel : "none"
      let iconLabels = [
        captureAffordancePlacement.showsCompactFooter ? actionCopy.captureLabel : nil,
        actionCopy.settingsLabel,
        actionCopy.quitLabel,
      ].compactMap { $0 }.joined(separator: " | ")
      let profileActionLayout = "direct-icons-and-review"
      let partialProfileActions =
        fixture.usesPartialProfileOnly
        ? [
          appLocalizedRuntime(
            "Review Available Settings", languageCode: fixture.languageCode),
          appLocalizedRuntime(
            TrayProfileCardPolicy.editLabelKey, languageCode: fixture.languageCode),
          appLocalizedRuntime("Delete Profile", languageCode: fixture.languageCode),
        ].joined(separator: " | ")
        : "not-applicable"
      var lines = [
        "source=TrayRootView in attached offscreen NSWindow read-only accessibility attributes",
        "fixture=\(fixture.name)",
        "language=\(fixture.languageCode)",
        "dynamic-type=\(fixture.dynamicTypeName)",
        "viewport=\(Int(viewport.width))x\(Int(viewport.height))",
        "profile-count=\(profileCount)",
        "requested-reduce-transparency=\(fixture.reduceTransparency)",
        "applied-reduce-transparency=false",
        "reduce-transparency-limit=SwiftUI exposes this environment value as read-only in an offscreen host",
        "applied-increased-contrast=\(fixture.increasedContrast)",
        "swiftui-full-surface-background-layers=\(TraySurfaceStylePolicy.swiftUIFullSurfaceBackgroundLayerCount)",
        "capture-affordance=\(captureAffordancePlacement.rawValue)",
        "capture-visible-action-count=\(captureAffordancePlacement.visibleActionCount)",
        "capture-default-key=\(captureAffordancePlacement.showsEmptyStatePrimary ? "return" : "none")",
        "declared-capture-label=\(actionCopy.captureLabel)",
        "declared-capture-help=\(actionCopy.captureHelp)",
        "declared-primary-action=\(primaryAction)",
        "declared-icon-labels=\(iconLabels)",
        "profile-action-layout=\(profileActionLayout)",
        "current-profile-card-count=\(currentProfileCardCount)",
        "tray-apply-summary-visible=false",
        "declared-partial-profile-actions=\(partialProfileActions)",
        "handoff-error-visible=\(fixture.handoffErrorKey != nil)",
        "declared-handoff-error=\(fixture.handoffErrorKey.map { appLocalizedRuntime($0, languageCode: fixture.languageCode) } ?? "none")",
        "handoff-scroll-anchor=\(fixture.handoffErrorKey == nil ? "none" : "top")",
        "handoff-focus-target=\(fixture.handoffErrorKey == nil ? "none" : "dismiss")",
        "handoff-retry-action=\(fixture.handoffErrorKey == nil ? "none" : appLocalizedRuntime("Try Again", languageCode: fixture.languageCode))",
        "offscreen-ax-limit=virtual SwiftUI children may remain pending without ordering the window front",
      ]
      var visited: Set<ObjectIdentifier> = []
      appendAccessibility(root, depth: 0, lines: &lines, visited: &visited)
      return lines.joined(separator: "\n") + "\n"
    }

    private func appendAccessibility(
      _ object: AnyObject,
      depth: Int,
      lines: inout [String],
      visited: inout Set<ObjectIdentifier>
    ) {
      guard depth < 20 else { return }
      let identifier = ObjectIdentifier(object)
      guard visited.insert(identifier).inserted else { return }

      let role: String
      let label: String?
      let help: String?
      let children: [Any]
      if let view = object as? NSView {
        role = view.accessibilityRole()?.rawValue ?? "AXUnknown"
        label = view.accessibilityLabel()
        help = view.accessibilityHelp()
        children = view.accessibilityChildren() ?? view.subviews
      } else if let element = object as? NSAccessibilityElement {
        role = element.accessibilityRole()?.rawValue ?? "AXUnknown"
        label = element.accessibilityLabel()
        help = element.accessibilityHelp()
        children = element.accessibilityChildren() ?? []
      } else {
        return
      }

      let indentation = String(repeating: "  ", count: depth)
      let values = [
        "role=\(role)",
        label.map { "label=\($0)" },
        help.map { "help=\($0)" },
      ].compactMap { $0 }
      lines.append(indentation + values.joined(separator: " "))
      for child in children {
        appendAccessibility(child as AnyObject, depth: depth + 1, lines: &lines, visited: &visited)
      }
    }

    private func sidebarActionGeometry(
      in representation: NSBitmapImageRep,
      viewport: CGSize
    ) -> SidebarActionGeometry? {
      let scaleX = CGFloat(representation.pixelsWide) / viewport.width
      let scaleY = CGFloat(representation.pixelsHigh) / viewport.height
      guard scaleX > 0, scaleY > 0 else { return nil }

      var best: SidebarActionGeometry?
      var bestWidth: CGFloat = 0
      for logicalY in stride(from: CGFloat(20), through: viewport.height - 20, by: 1) {
        let pixelY = min(
          representation.pixelsHigh - 1,
          max(0, Int((logicalY * scaleY).rounded()))
        )
        var pixelRuns: [ClosedRange<Int>] = []
        var runStart: Int?
        let lowerX = max(0, Int((15 * scaleX).rounded()))
        let upperX = min(
          representation.pixelsWide,
          Int(((ProfileWorkspaceLayoutPolicy.sidebarWidth + 25) * scaleX).rounded())
        )

        for pixelX in lowerX..<upperX {
          let color = representation.colorAt(x: pixelX, y: pixelY)?
            .usingColorSpace(.deviceRGB)
          let isControlBackground = color.map { perceivedBrightness($0) < 0.94 } ?? false
          if isControlBackground, runStart == nil {
            runStart = pixelX
          } else if !isControlBackground, let start = runStart {
            if pixelX - start >= Int((40 * scaleX).rounded()) {
              pixelRuns.append(start...(pixelX - 1))
            }
            runStart = nil
          }
        }
        if let start = runStart, upperX - start >= Int((40 * scaleX).rounded()) {
          pixelRuns.append(start...(upperX - 1))
        }
        guard pixelRuns.count == 2 else { continue }

        let logicalRuns = pixelRuns.map {
          CGFloat($0.lowerBound) / scaleX...CGFloat($0.upperBound) / scaleX
        }
        let totalWidth = logicalRuns.reduce(CGFloat.zero) {
          $0 + $1.upperBound - $1.lowerBound
        }
        let gap = logicalRuns[1].lowerBound - logicalRuns[0].upperBound
        guard gap > 20, totalWidth > bestWidth else { continue }
        bestWidth = totalWidth
        best = SidebarActionGeometry(
          logicalYFromTop: logicalY,
          runs: logicalRuns
        )
      }
      return best
    }

    private func pixelCount(
      in representation: NSBitmapImageRep,
      viewport: CGSize,
      logicalRegion: CGRect,
      matching predicate: (NSColor) -> Bool
    ) -> Int {
      let scaleX = CGFloat(representation.pixelsWide) / viewport.width
      let scaleY = CGFloat(representation.pixelsHigh) / viewport.height
      let lowerX = max(0, Int((logicalRegion.minX * scaleX).rounded(.down)))
      let upperX = min(
        representation.pixelsWide,
        Int((logicalRegion.maxX * scaleX).rounded(.up))
      )
      let lowerY = max(0, Int((logicalRegion.minY * scaleY).rounded(.down)))
      let upperY = min(
        representation.pixelsHigh,
        Int((logicalRegion.maxY * scaleY).rounded(.up))
      )
      var count = 0
      for y in lowerY..<upperY {
        for x in lowerX..<upperX {
          guard
            let color = representation.colorAt(x: x, y: y)?.usingColorSpace(.deviceRGB),
            predicate(color)
          else { continue }
          count += 1
        }
      }
      return count
    }

    private func logicalVerticalBounds(
      in representation: NSBitmapImageRep,
      viewport: CGSize,
      logicalRegion: CGRect,
      matching predicate: (NSColor) -> Bool
    ) -> ClosedRange<CGFloat>? {
      let scaleX = CGFloat(representation.pixelsWide) / viewport.width
      let scaleY = CGFloat(representation.pixelsHigh) / viewport.height
      let lowerX = max(0, Int((logicalRegion.minX * scaleX).rounded(.down)))
      let upperX = min(
        representation.pixelsWide,
        Int((logicalRegion.maxX * scaleX).rounded(.up))
      )
      let lowerY = max(0, Int((logicalRegion.minY * scaleY).rounded(.down)))
      let upperY = min(
        representation.pixelsHigh,
        Int((logicalRegion.maxY * scaleY).rounded(.up))
      )
      var minimumY = representation.pixelsHigh
      var maximumY = -1
      for y in lowerY..<upperY {
        for x in lowerX..<upperX {
          guard
            let color = representation.colorAt(x: x, y: y)?.usingColorSpace(.deviceRGB),
            predicate(color)
          else { continue }
          minimumY = min(minimumY, y)
          maximumY = max(maximumY, y)
        }
      }
      guard maximumY >= minimumY else { return nil }
      return (CGFloat(minimumY) / scaleY)...(CGFloat(maximumY + 1) / scaleY)
    }

    private func perceivedBrightness(_ color: NSColor) -> CGFloat {
      0.2126 * color.redComponent
        + 0.7152 * color.greenComponent
        + 0.0722 * color.blueComponent
    }

    private func horizontalEmptyStateInkCenter(
      in representation: NSBitmapImageRep
    ) -> CGFloat? {
      let lowerY = Int(CGFloat(representation.pixelsHigh) * 0.10)
      let upperY = Int(CGFloat(representation.pixelsHigh) * 0.50)
      var minimumX = representation.pixelsWide
      var maximumX = -1
      for y in lowerY..<upperY {
        for x in 0..<representation.pixelsWide {
          guard
            let color = representation.colorAt(x: x, y: y)?.usingColorSpace(.deviceRGB),
            color.alphaComponent > 0.5
          else { continue }
          let brightness =
            0.2126 * color.redComponent
            + 0.7152 * color.greenComponent
            + 0.0722 * color.blueComponent
          if brightness < 0.82 {
            minimumX = min(minimumX, x)
            maximumX = max(maximumX, x)
          }
        }
      }
      guard maximumX >= minimumX else { return nil }
      return CGFloat(minimumX + maximumX) / 2
    }
  }

  @MainActor
  private final class AsymmetricSafeAreaContainerView: NSView {
    private let injectedSafeAreaInsets: NSEdgeInsets

    init(frame: NSRect, injectedSafeAreaInsets: NSEdgeInsets) {
      self.injectedSafeAreaInsets = injectedSafeAreaInsets
      super.init(frame: frame)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
      fatalError("init(coder:) is unavailable")
    }

    override var safeAreaInsets: NSEdgeInsets {
      injectedSafeAreaInsets
    }
  }

  @MainActor
  private final class OffscreenDestinationPresenter: TrayDestinationPresenting {
    func present(_ destination: TrayDestination) async -> TrayDestinationPresentation {
      .failed("Synthetic offscreen host does not present windows.")
    }
  }
#endif
