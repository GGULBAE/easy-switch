import DeskSetupPresentation
import Foundation
import ServiceManagement
import SwiftUI
import Testing

@testable import DeskSetupCore
@testable import DeskSetupSystem
@testable import EasySwitch

#if DEBUG
  @Suite("Synthetic UI audit safety", .serialized)
  @MainActor
  struct UIAuditSafetyTests {
    @Test("public audit actions never reach adapters, stores, diagnostics, or login items")
    func publicActionsRemainSideEffectFree() async throws {
      let identifier = "EasySwitchTests.UIAudit.\(UUID().uuidString)"
      let defaults = try #require(UserDefaults(suiteName: identifier))
      defaults.removePersistentDomain(forName: identifier)
      defer { defaults.removePersistentDomain(forName: identifier) }

      let storeDirectory = FileManager.default.temporaryDirectory
        .appendingPathComponent(identifier, isDirectory: true)
      defer { try? FileManager.default.removeItem(at: storeDirectory) }

      let adapter = MockSystemSettingsAdapter(group: .display)
      let conditionReaders = RecordingConditionReaders()
      let conditionProvider = ConditionContextProvider(
        displayReader: conditionReaders,
        audioReader: conditionReaders,
        networkReader: conditionReaders,
        hardwareReader: conditionReaders
      )
      let loginItem = RecordingLoginItemService()
      let diagnosticLog = RecordingDiagnosticLog()
      let model = ApplicationModel(
        profileStore: ProfileStore(directoryURL: storeDirectory),
        snapshotCoordinator: SystemSnapshotCoordinator(adapters: [adapter]),
        conditionContextProvider: conditionProvider,
        applyEngine: ApplyEngine(registry: try AdapterRegistry([adapter])),
        diagnosticLog: diagnosticLog,
        defaults: defaults,
        loginItemService: loginItem
      )
      let fixture = UIAuditFixtures.fixture(.editor)
      model.configureForUIAudit(fixture)
      let selected = try #require(fixture.profiles.first)

      model.start()
      model.refreshReadinessFacts()
      model.createProfile()
      model.duplicateProfile(id: selected.id)
      let deleteResult = await model.deleteProfile(id: selected.id)
      model.moveProfile(id: selected.id, by: 1)
      model.setLaunchAtLogin(false)
      model.retryLaunchAtLoginRegistration()
      model.refreshLoginItemStatusFromSystem()
      model.refreshDiagnostics()
      model.clearDiagnostics()
      model.prepareApply(profile: selected, mode: .normal)
      model.executePendingApply()
      model.confirmHighRiskChanges()
      model.revertHighRiskChanges()

      let saveResult = await model.updateProfile(selected)
      let createResult = await model.createProfileFromCurrentSettings()
      let captureResult = await model.captureCurrentProfileSettings()

      #expect(
        saveResult
          == .rejected(
            message: appLocalized("System access is disabled for this synthetic review."))
      )
      #expect(
        deleteResult
          == .rejected(
            message: appLocalized("System access is disabled for this synthetic review."))
      )
      #expect(
        createResult
          == .rejected(
            message: appLocalized("System access is disabled for this synthetic review."),
            summary: fixture.captureSummary
          )
      )
      #expect(
        captureResult
          == .rejected(
            message: appLocalized("System access is disabled for this synthetic review."),
            summary: fixture.captureSummary
          )
      )
      #expect(model.profiles == fixture.profiles)
      #expect(model.launchAtLoginDesired)
      #expect(await adapter.recordedInvocations().isEmpty)
      #expect(await conditionReaders.invocationCount == 0)
      #expect(loginItem.invocations.isEmpty)
      #expect(await diagnosticLog.invocations.isEmpty)
      #expect(defaults.persistentDomain(forName: identifier) == nil)
      #expect(!FileManager.default.fileExists(atPath: storeDirectory.path))
    }

    @Test("synthetic permission requests never call the authorization request closure")
    func permissionRequestRemainsSideEffectFree() {
      let recorder = PermissionRequestRecorder()
      let controller = LocationPermissionController(
        allowsSystemRequests: false,
        syntheticAuthorizationStatus: .notDetermined,
        requestWhenInUseAuthorization: recorder.requestAuthorization
      )

      controller.requestAccess()

      #expect(recorder.invocations.isEmpty)
      #expect(
        controller.lastError
          == appLocalized("System access is disabled for this synthetic review."))
    }

    @Test("explicit capture permission action calls the injected macOS request")
    func explicitPermissionRequestUsesInjectedClosure() {
      let recorder = PermissionRequestRecorder()
      let controller = LocationPermissionController(
        allowsSystemRequests: true,
        syntheticAuthorizationStatus: .notDetermined,
        requestWhenInUseAuthorization: recorder.requestAuthorization,
        openSystemSettingsApplication: recorder.openSystemSettings
      )

      controller.requestAccess()

      #expect(recorder.invocations == ["authorization"])
    }

    @Test("an authorized status remains authorization-only and performs no system action")
    func authorizedPermissionDoesNotRequestCoordinates() {
      let recorder = PermissionRequestRecorder()
      let controller = LocationPermissionController(
        allowsSystemRequests: true,
        syntheticAuthorizationStatus: .authorized,
        requestWhenInUseAuthorization: recorder.requestAuthorization,
        openSystemSettingsApplication: recorder.openSystemSettings
      )

      controller.requestAccess()

      #expect(controller.isAuthorized)
      #expect(controller.lastError == nil)
      #expect(recorder.invocations.isEmpty)
    }

    @Test("denied capture permission opens only the injected System Settings action")
    func deniedPermissionUsesInjectedSystemSettingsAction() {
      let recorder = PermissionRequestRecorder()
      let controller = LocationPermissionController(
        allowsSystemRequests: true,
        syntheticAuthorizationStatus: .denied,
        requestWhenInUseAuthorization: recorder.requestAuthorization,
        openSystemSettingsApplication: recorder.openSystemSettings
      )

      controller.openSystemSettings()

      #expect(recorder.invocations == ["settings"])
      #expect(controller.lastError == nil)
    }

    @Test("tray deletion request, cancel, and confirmation are deterministic")
    func trayDeletionStateTransitions() {
      let first = UUID()
      let second = UUID()
      var state = MenuProfileDeletionState()

      state.request(profileID: first)
      #expect(state.isPending(profileID: first))
      let wrongConfirmation = state.confirm(profileID: second)
      #expect(!wrongConfirmation)
      #expect(state.pendingProfileID == first)

      state.cancel()
      #expect(state.pendingProfileID == nil)

      state.request(profileID: first)
      let matchingConfirmation = state.confirm(profileID: first)
      #expect(matchingConfirmation)
      #expect(state.pendingProfileID == nil)
    }

    @Test("settings workspace and invalid-save handoff remain structurally stable")
    func stableSettingsWorkspacePolicy() {
      #expect(ProfileWorkspaceLayoutPolicy.sidebarWidth == 210)
      #expect(ProfileWorkspaceLayoutPolicy.minimumEditorWidth == 390)
      #expect(ProfileWorkspaceLayoutPolicy.minimumContentWidth <= 640)
      #expect(ProfileEditorSurfacePolicy.visibleGroups == [.audio, .input])
      #expect(!ProfileEditorSurfacePolicy.showsActivationControl)
      #expect(!ProfileEditorSurfacePolicy.showsUnsupportedControls)
      #expect(!ProfileEditorSurfacePolicy.showsDescription)
      #expect(!ProfileEditorSurfacePolicy.showsConditions)
      #expect(!ProfileEditorSurfacePolicy.showsCurrentSettingsDraftRefresh)
      #expect(ProfileEditorStepPolicy.orderedGroups == [.audio, .input])
      #expect(ProfileEditorStepPolicy.group(for: .displayPrimary) == nil)
      #expect(
        ProfileEditorStepPolicy.group(for: .audio(.defaultOutputDevice)) == .audio
      )
      #expect(ProfileEditorStepPolicy.group(for: .input(.keyRepeatInterval)) == .input)
      #expect(
        ProfileEditorStepPolicy.group(for: .networkService(at: 0, .ipv4Address))
          == nil
      )
      #expect(ProfileEditorStepPolicy.group(for: .profileName) == nil)
      #expect(
        ProfileEditorSavePolicy.canAttemptSave(
          hasDraft: true,
          isDirty: true,
          isBusy: false
        )
      )
      #expect(
        !ProfileEditorSavePolicy.canAttemptSave(
          hasDraft: true,
          isDirty: true,
          isBusy: true
        )
      )

      var handoff = UnsavedPromptValidationHandoff()
      #expect(
        handoff.rejectInvalidSave(firstInvalidField: .profileName)
          == .cancelDeferredActionAndDismiss
      )
      #expect(handoff.presentationChanged(isPresented: true) == .none)
      #expect(
        handoff.presentationChanged(isPresented: false)
          == .focusAndShowValidationSummary(.profileName)
      )
      #expect(handoff.presentationChanged(isPresented: false) == .none)
    }

    @Test("profile sections remain in one stable vertical order")
    func stableProfileSectionOrder() {
      #expect(ProfileEditorStepPolicy.orderedGroups == [.audio, .input])
      #expect(ProfileEditorSurfacePolicy.visibleGroups == [.audio, .input])
      #expect(ProfileEditorStepPolicy.group(for: .audio(.defaultInputDevice)) == .audio)
      #expect(ProfileEditorStepPolicy.group(for: .input(.keyRepeatInterval)) == .input)
      #expect(ProfileEditorStepPolicy.group(for: .networkService(at: 1, .ipv4Address)) == nil)
    }

    @Test("current UI audit evidence contains only the seven Sound and Keyboard settings")
    func currentUIAuditFixtureMatchesVisibleScope() throws {
      let fixture = UIAuditFixtures.fixture(.editorAudio)
      let profile = try #require(fixture.profiles.first)

      #expect(fixture.snapshot.groups.map(\.group) == [.audio, .input])
      #expect(profile.settings.display.value.displays.isEmpty)
      #expect(!profile.settings.display.value.hasIncludedOption)
      #expect(profile.settings.network.value.serviceIPv4.isEmpty)
      #expect(!profile.settings.network.value.hasIncludedOption)
      #expect(Set(profile.lastApplication?.items.map(\.group) ?? []) == [.audio, .input])

      let overview = UIAuditFixtures.fixture(.overview)
      let capture = try #require(overview.captureSummary)
      #expect(capture.applicableCount == 7)
      #expect(capture.items.count == 7)
      #expect(Set(capture.items.map(\.group)) == [.audio, .input])

      let apply = try #require(overview.applySummary)
      #expect(apply.totalCount == 7)
      #expect(apply.succeededCount == 6)
      #expect(apply.notVerifiedCount == 1)
    }

    @Test("keyboard editor uses native semantic steps without rewriting dormant values")
    func keyboardOptionActivationPolicy() {
      let dormant = SettingOption<Double?>(isIncluded: false, value: 12)

      #expect(
        ProfileEditorKeyboardOptionPolicy.effectiveValue(
          dormant,
          suggestedValue: 30
        ) == 12
      )
      #expect(
        ProfileEditorKeyboardOptionPolicy.effectiveValue(
          .init(isIncluded: true, value: 12),
          suggestedValue: 30
        ) == 12
      )

      let edited = ProfileEditorKeyboardOptionPolicy.updating(dormant, to: 45)
      #expect(edited.isIncluded)
      #expect(edited.value == 45)

      #expect(ProfileEditorKeyboardOptionPolicy.keyRepeatSteps == [0, 120, 90, 60, 30, 12, 5, 2])
      #expect(ProfileEditorKeyboardOptionPolicy.repeatDelaySteps == [120, 94, 68, 30, 25, 15])

      for (index, rawValue) in ProfileEditorKeyboardOptionPolicy.keyRepeatSteps.enumerated() {
        let sliderValue = Double(index + 1)
        #expect(
          ProfileEditorKeyboardOptionPolicy.sliderValue(
            fromStoredValue: rawValue,
            scale: .keyRepeatSpeed
          ) == sliderValue
        )
        #expect(
          ProfileEditorKeyboardOptionPolicy.storedValue(
            fromSliderValue: sliderValue,
            scale: .keyRepeatSpeed
          ) == rawValue
        )
      }

      for (index, rawValue) in ProfileEditorKeyboardOptionPolicy.repeatDelaySteps.enumerated() {
        let sliderValue = Double(index + 1)
        #expect(
          ProfileEditorKeyboardOptionPolicy.sliderValue(
            fromStoredValue: rawValue,
            scale: .repeatDelay
          ) == sliderValue
        )
        #expect(
          ProfileEditorKeyboardOptionPolicy.storedValue(
            fromSliderValue: sliderValue,
            scale: .repeatDelay
          ) == rawValue
        )
      }

      // Custom interval 1 is as close to 0 as it is to 2, but it is enabled.
      #expect(
        ProfileEditorKeyboardOptionPolicy.sliderValue(
          fromStoredValue: 1, scale: .keyRepeatSpeed) == 8)
      // 120 is the slowest enabled step, never the native Off state.
      #expect(
        ProfileEditorKeyboardOptionPolicy.sliderValue(
          fromStoredValue: 120,
          scale: .keyRepeatSpeed
        ) == 2
      )
      // A custom imported value is represented by its nearest step without
      // changing the stored value until the user moves the slider.
      #expect(
        ProfileEditorKeyboardOptionPolicy.sliderValue(
          fromStoredValue: 45,
          scale: .keyRepeatSpeed
        ) == 4
      )
      #expect(dormant.value == 12)
      #expect(!dormant.isIncluded)
    }

    @Test("apply result count presentation hides zero outcomes without losing safety states")
    func applyResultCountPresentationFiltersOnlyZeros() throws {
      var summary = try #require(UIAuditFixtures.fixture(.trayApplyResult).applySummary)
      summary.succeededCount = 3
      summary.failedCount = 0
      summary.skippedCount = 2
      summary.unsupportedCount = 0
      summary.notVerifiedCount = 1
      summary.rolledBackCount = 0
      summary.rollbackFailedCount = 1

      #expect(
        ApplyResultCountPresentation.nonzeroItems(for: summary) == [
          ApplyResultCountItem(kind: .succeeded, count: 3),
          ApplyResultCountItem(kind: .skipped, count: 2),
          ApplyResultCountItem(kind: .notVerified, count: 1),
          ApplyResultCountItem(kind: .rollbackFailed, count: 1),
        ])

      summary.failedCount = 1
      summary.unsupportedCount = 1
      summary.rolledBackCount = 1
      #expect(
        ApplyResultCountPresentation.nonzeroItems(for: summary).map(\.kind)
          == ApplyResultCountKind.allCases
      )
    }

    @Test("audio volume capability follows the device the profile will target")
    func audioVolumeCapabilityUsesTargetDevice() {
      let catalog = [
        AudioVolumeControlCatalogEntry(
          role: .output,
          deviceUID: "writable-output",
          currentValue: 0.42,
          canApply: true
        ),
        AudioVolumeControlCatalogEntry(
          role: .output,
          deviceUID: "read-only-output",
          currentValue: 0.8,
          canApply: false
        ),
      ]

      #expect(
        ProfileEditorAudioVolumeCapabilityResolver.resolve(
          role: .output,
          selectedDevice: SettingOption(isIncluded: false, value: nil),
          currentDeviceUID: "writable-output",
          catalog: catalog
        ) == ProfileEditorAudioVolumeCapability(isWritable: true, suggestedValue: 0.42)
      )
      #expect(
        ProfileEditorAudioVolumeCapabilityResolver.resolve(
          role: .output,
          selectedDevice: SettingOption(isIncluded: true, value: "read-only-output"),
          currentDeviceUID: "writable-output",
          catalog: catalog
        ) == ProfileEditorAudioVolumeCapability(isWritable: false, suggestedValue: 0.8)
      )
      #expect(
        ProfileEditorAudioVolumeCapabilityResolver.resolve(
          role: .output,
          selectedDevice: SettingOption(isIncluded: false, value: "read-only-output"),
          currentDeviceUID: "writable-output",
          catalog: catalog
        ) == ProfileEditorAudioVolumeCapability(isWritable: true, suggestedValue: 0.42)
      )
    }

    @Test("audio mute capability follows the output device the profile will target")
    func audioMuteCapabilityUsesTargetDevice() {
      let catalog = [
        AudioMuteControlCatalogEntry(
          deviceUID: "writable-output",
          currentValue: false,
          canApply: true
        ),
        AudioMuteControlCatalogEntry(
          deviceUID: "read-only-output",
          currentValue: true,
          canApply: false
        ),
      ]

      #expect(
        ProfileEditorAudioMuteCapabilityResolver.resolve(
          selectedDevice: SettingOption(isIncluded: false, value: nil),
          currentDeviceUID: "writable-output",
          catalog: catalog
        ) == ProfileEditorAudioMuteCapability(isWritable: true, suggestedValue: false)
      )
      #expect(
        ProfileEditorAudioMuteCapabilityResolver.resolve(
          selectedDevice: SettingOption(isIncluded: true, value: "read-only-output"),
          currentDeviceUID: "writable-output",
          catalog: catalog
        ) == ProfileEditorAudioMuteCapability(isWritable: false, suggestedValue: true)
      )
    }

    @Test(
      "mute uses the current output when saved device switching is excluded")
    func muteCapabilityHonorsRegisteredDeviceAndReadability() {
      let catalog = [
        AudioMuteControlCatalogEntry(deviceUID: "current", currentValue: false, canApply: true),
        AudioMuteControlCatalogEntry(deviceUID: "saved", currentValue: true, canApply: false),
        AudioMuteControlCatalogEntry(deviceUID: "unreadable", currentValue: nil, canApply: true),
      ]
      #expect(
        ProfileEditorAudioMuteCapabilityResolver.resolve(
          selectedDevice: .init(isIncluded: false, value: "saved"),
          currentDeviceUID: "current", catalog: catalog
        ) == ProfileEditorAudioMuteCapability(isWritable: true, suggestedValue: false))
      #expect(
        ProfileEditorAudioMuteCapabilityResolver.resolve(
          selectedDevice: .init(value: "unreadable"),
          currentDeviceUID: "current", catalog: catalog
        ) == ProfileEditorAudioMuteCapability(isWritable: false, suggestedValue: nil))
    }

    @Test("only included unavailable settings receive an editor repair control")
    func unavailableIncludedSettingsRemainRepairable() {
      #expect(
        ProfileEditorUnavailableIncludedSettingPolicy.showsRepairControl(
          isIncluded: true,
          isRuntimeAvailable: false,
          hasRuntimeEvidence: true
        )
      )
      #expect(
        !ProfileEditorUnavailableIncludedSettingPolicy.showsRepairControl(
          isIncluded: false,
          isRuntimeAvailable: false,
          hasRuntimeEvidence: true
        )
      )
      #expect(
        !ProfileEditorUnavailableIncludedSettingPolicy.showsRepairControl(
          isIncluded: true,
          isRuntimeAvailable: true,
          hasRuntimeEvidence: true
        )
      )
      #expect(
        !ProfileEditorUnavailableIncludedSettingPolicy.showsRepairControl(
          isIncluded: true,
          isRuntimeAvailable: false,
          hasRuntimeEvidence: false
        )
      )

      let available = NetworkServiceIdentity(
        kind: .ethernet,
        serviceName: "Available synthetic service",
        interfaceType: "Ethernet"
      )
      let unavailable = NetworkServiceIdentity(
        kind: .ethernet,
        serviceName: "Unavailable synthetic service",
        interfaceType: "Ethernet"
      )
      let excluded = NetworkServiceIdentity(
        kind: .ethernet,
        serviceName: "Excluded synthetic service",
        interfaceType: "Ethernet"
      )
      let otherKind = NetworkServiceIdentity(
        kind: .wifi,
        serviceName: "Unavailable synthetic Wi-Fi",
        interfaceType: "IEEE80211"
      )
      let targets = [
        NetworkServiceIPv4Settings(
          identity: available,
          configuration: .init(value: .dhcp)
        ),
        NetworkServiceIPv4Settings(
          identity: unavailable,
          configuration: .init(value: .dhcp)
        ),
        NetworkServiceIPv4Settings(
          identity: excluded,
          configuration: .init(isIncluded: false, value: .dhcp)
        ),
        NetworkServiceIPv4Settings(
          identity: otherKind,
          configuration: .init(value: .dhcp)
        ),
      ]

      #expect(
        ProfileEditorUnavailableIncludedSettingPolicy.unavailableNetworkServiceIndices(
          in: targets,
          kind: .ethernet,
          availableIdentities: [available]
        ) == [1]
      )
    }

    @Test("settings catalog stays stable within a presentation and refreshes on reopen")
    func settingsCatalogSessionLifetime() {
      let first = UIAuditFixtures.fixture(.editorDisplay).snapshot
      let refreshed = UIAuditFixtures.fixture(.editorAudioUnsupported).snapshot
      var session = ProfileEditorCatalogSession()

      session.beginPresentation(
        generation: 1,
        snapshot: first,
        isRefreshInProgress: false
      )
      session.observe(snapshot: refreshed)
      #expect(session.snapshot == first)

      session.beginRefresh()
      session.observe(snapshot: refreshed)
      #expect(session.snapshot == refreshed)
      #expect(session.hasConsumedRefresh)

      session.beginRefresh()
      #expect(!session.isAwaitingRefresh)
      session.observe(snapshot: first)
      #expect(session.snapshot == refreshed)

      session.beginPresentation(
        generation: 2,
        snapshot: first,
        isRefreshInProgress: true
      )
      #expect(session.snapshot == first)
      #expect(session.isAwaitingRefresh)
      session.observe(snapshot: refreshed)
      #expect(session.snapshot == refreshed)
      #expect(!session.isAwaitingRefresh)
      #expect(session.hasConsumedRefresh)

      session.beginPresentation(
        generation: 3,
        snapshot: first,
        isRefreshInProgress: true
      )
      session.finishRefresh(snapshot: refreshed)
      #expect(session.snapshot == refreshed)
      #expect(session.hasConsumedRefresh)
    }

    @Test("network validation selects the service that owns the invalid field")
    func networkValidationSelectsOwningConnection() {
      let targets = (0...10).map { index in
        NetworkServiceIPv4Settings(
          identity: NetworkServiceIdentity(
            kind: .ethernet,
            serviceName: "Synthetic Connection \(index)",
            interfaceType: "Ethernet"
          ),
          configuration: .init(value: .dhcp)
        )
      }
      for field: NetworkDraftField in [.ipv4, .ipv4Address, .ipv4SubnetMask, .ipv4Router] {
        #expect(
          ProfileEditorNetworkSelectionPolicy.identity(
            for: .networkService(at: 1, field), in: targets
          ) == targets[1].identity
        )
        #expect(
          ProfileEditorNetworkSelectionPolicy.identity(
            for: .networkService(at: 10, field), in: targets
          ) == targets[10].identity
        )
      }
      let unrelatedFields: [DraftFieldIdentifier] = [
        .profileName, .audio(.outputVolume),
        .network(.ipv4), .networkService(at: 11, .ipv4Address),
      ]
      for field in unrelatedFields {
        #expect(ProfileEditorNetworkSelectionPolicy.identity(for: field, in: targets) == nil)
      }
      #expect(
        ProfileEditorNetworkSelectionPolicy.identity(
          for: .networkService(at: 0, .ipv4Address), in: []
        ) == nil
      )
    }

    @Test("simple network selection preserves other included connections")
    func simpleNetworkSelectionPreservesOtherConnections() {
      let ethernet = NetworkServiceIdentity(
        kind: .ethernet,
        serviceName: "Synthetic Ethernet",
        interfaceType: "Ethernet"
      )
      let wifi = NetworkServiceIdentity(
        kind: .wifi,
        serviceName: "Synthetic Wi-Fi",
        interfaceType: "IEEE80211"
      )
      let targets = [
        NetworkServiceIPv4Settings(
          identity: ethernet,
          configuration: .init(value: .dhcp)
        ),
        NetworkServiceIPv4Settings(
          identity: wifi,
          configuration: .init(value: .dhcp)
        ),
      ]

      let updated = ProfileEditorNetworkSelectionPolicy.updatingInclusion(
        in: targets,
        selectedIdentity: ethernet,
        isIncluded: false,
        runtimeChoices: targets
      )

      #expect(updated[0].configuration.isIncluded == false)
      #expect(updated[1].configuration.isIncluded == true)

      let thunderbolt = NetworkServiceIdentity(
        kind: .ethernet,
        serviceName: "Synthetic Thunderbolt",
        interfaceType: "Ethernet"
      )
      let runtimeChoices =
        targets + [
          NetworkServiceIPv4Settings(
            identity: thunderbolt,
            configuration: .init(isIncluded: false, value: nil)
          )
        ]
      let appended = ProfileEditorNetworkSelectionPolicy.updatingInclusion(
        in: targets,
        selectedIdentity: thunderbolt,
        isIncluded: true,
        runtimeChoices: runtimeChoices
      )

      #expect(appended.count == 3)
      #expect(appended[0].configuration.isIncluded == true)
      #expect(appended[1].configuration.isIncluded == true)
      #expect(appended[2].configuration.isIncluded == true)
      #expect(appended[2].configuration.value == .dhcp)
    }

    @Test("runtime settings window exposes stable resizable geometry")
    func runtimeSettingsWindowGeometry() throws {
      let controller = RuntimeSettingsWindowController(rootView: Color.clear)
      let window = try #require(controller.window)

      #expect(window.styleMask.contains(.resizable))
      #expect(window.contentMinSize == CGSize(width: 680, height: 480))
      #expect(window.contentView?.bounds.width == 780)
      #expect(window.contentView?.bounds.height == 560)
      let minimumFrameSize = window.frameRect(
        forContentRect: NSRect(origin: .zero, size: window.contentMinSize)
      ).size
      #expect(
        controller.windowWillResize(window, to: CGSize(width: 500, height: 300))
          == minimumFrameSize
      )
      #expect(
        controller.windowWillResize(window, to: CGSize(width: 760, height: 520))
          == CGSize(width: 760, height: 520)
      )
      #expect(!window.isReleasedWhenClosed)
      #expect(window.collectionBehavior.contains(.managed))
      #expect(window.collectionBehavior.contains(.participatesInCycle))
    }

    @Test("app lifecycle scene cannot open an empty system Settings window")
    func appLifecycleSceneSuppressesBlankSettingsWindow() throws {
      let testFile = URL(fileURLWithPath: #filePath)
      let repositoryRoot =
        testFile
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .deletingLastPathComponent()
      let source = try String(
        contentsOf: repositoryRoot.appendingPathComponent(
          "Sources/EasySwitch/EasySwitchApp.swift"
        ),
        encoding: .utf8
      )

      #expect(!source.contains("Settings {\n      EmptyView()"))
      #expect(
        source.contains(
          "MenuBarExtra(\n      \"Easy Switch Lifecycle\",\n      isInserted: .constant(false)"
        )
      )
      #expect(!source.contains("Settings {"))
      #expect(source.components(separatedBy: "CommandGroup(replacing: .appSettings)").count == 2)
    }

    @Test("advanced diagnostics is contained by the minimum Settings viewport")
    func advancedDiagnosticsFitsMinimumSettingsViewport() {
      #expect(
        RuntimeSettingsWindowLayoutPolicy.minimumContentSize
          == CGSize(width: 680, height: 480)
      )
      #expect(
        AdvancedDiagnosticsLayoutPolicy.minimumContentSize
          == CGSize(width: 520, height: 360)
      )
      #expect(
        AdvancedDiagnosticsLayoutPolicy.idealContentSize.width
          <= RuntimeSettingsWindowLayoutPolicy.minimumContentSize.width
      )
      #expect(
        AdvancedDiagnosticsLayoutPolicy.idealContentSize.height
          <= RuntimeSettingsWindowLayoutPolicy.minimumContentSize.height
      )
      #expect(
        AdvancedDiagnosticsLayoutPolicy.isContained(
          in: RuntimeSettingsWindowLayoutPolicy.minimumContentSize
        )
      )
      #expect(
        !AdvancedDiagnosticsLayoutPolicy.isContained(
          in: CGSize(width: 519, height: 480)
        )
      )
      #expect(
        !AdvancedDiagnosticsLayoutPolicy.isContained(
          in: CGSize(width: 680, height: 359)
        )
      )
    }

    @Test("disclosures expose localized state and the next keyboard action")
    func disclosureAccessibilitySemanticsAreExplicit() {
      #expect(DisclosureAccessibilityPolicy.value(isExpanded: false) == "Collapsed")
      #expect(DisclosureAccessibilityPolicy.value(isExpanded: true) == "Expanded")
      #expect(
        DisclosureAccessibilityPolicy.actionHint(isExpanded: false)
          == "Expands this section"
      )
      #expect(
        DisclosureAccessibilityPolicy.actionHint(isExpanded: true)
          == "Collapses this section"
      )

      setenv("DESK_SETUP_UI_AUDIT_LANGUAGE", "ko", 1)
      defer { unsetenv("DESK_SETUP_UI_AUDIT_LANGUAGE") }
      #expect(DisclosureAccessibilityPolicy.value(isExpanded: false) == "접힘")
      #expect(DisclosureAccessibilityPolicy.value(isExpanded: true) == "펼쳐짐")
      #expect(
        DisclosureAccessibilityPolicy.actionHint(isExpanded: false)
          == "이 섹션을 펼칩니다"
      )
      #expect(
        DisclosureAccessibilityPolicy.actionHint(isExpanded: true)
          == "이 섹션을 접습니다"
      )
    }

    @Test("settings red-close preserves one controller and root for ten reopen cycles")
    func runtimeSettingsWindowReopenLifecycle() throws {
      let activation = ApplicationWindowActivationCoordinator { _ in }
      let controller = RuntimeSettingsWindowController(
        rootView: Color.clear,
        activationCoordinator: activation
      )
      let window = try #require(controller.window)
      let contentController = try #require(window.contentViewController)

      for _ in 0..<10 {
        activation.windowWillPresent(window)
        #expect(controller.windowShouldClose(window) == false)
        #expect(activation.presentedWindowCount == 0)
        #expect(controller.window === window)
        #expect(window.contentViewController === contentController)
        #expect(!window.isReleasedWhenClosed)
        controller.prepareForPresentation()
      }
    }

    @Test("settings red-close cancels an in-flight request and immediate reopen stays fresh")
    func runtimeSettingsInFlightCloseIsDeterministic() async throws {
      var policies: [NSApplication.ActivationPolicy] = []
      let activation = ApplicationWindowActivationCoordinator { policy in
        policies.append(policy)
      }
      var syntheticState = (isVisible: true, isKey: false)
      var scheduledSettlement: (@MainActor () -> Void)?
      var presentationActionCount = 0
      let controller = RuntimeSettingsWindowController(
        rootView: Color.clear,
        activationCoordinator: activation,
        makePresentationAwaiter: { window in
          WindowPresentationAwaiter(
            window: window,
            stateProvider: { syntheticState },
            scheduleLivenessDeadline: {
              scheduledSettlement = $0
              return nil
            }
          )
        },
        presentationAction: { _ in presentationActionCount += 1 }
      )
      let window = try #require(controller.window)
      let pending = Task { @MainActor in
        await controller.presentAndWaitUntilKey()
      }

      while presentationActionCount == 0 { await Task.yield() }
      #expect(scheduledSettlement != nil)
      #expect(activation.presentedWindowCount == 1)
      #expect(policies == [.regular])

      #expect(controller.windowShouldClose(window) == false)

      syntheticState = (isVisible: true, isKey: true)
      let reopenedResult = await controller.presentAndWaitUntilKey()

      #expect(await pending.value == .cancelled)
      #expect(
        reopenedResult == .presented(isVisible: true, isKeyOrActive: true)
      )
      #expect(presentationActionCount == 2)
      #expect(activation.presentedWindowCount == 1)
      #expect(policies == [.regular, .accessory, .regular])

      #expect(controller.windowShouldClose(window) == false)
      #expect(activation.presentedWindowCount == 0)
      #expect(policies == [.regular, .accessory, .regular, .accessory])
    }

    @Test("workflow window is persistent and strongly retains its content window")
    func workflowWindowGeometry() throws {
      let controller = TrayWorkflowWindowController(rootView: Color.clear)
      let window = try #require(controller.window)
      let expectedContentSize = CGSize(width: 620, height: 440)
      let expectedFrameSize = window.frameRect(
        forContentRect: NSRect(origin: .zero, size: expectedContentSize)
      ).size

      #expect(window.styleMask.contains(.resizable))
      #expect(window.contentMinSize == CGSize(width: 520, height: 360))
      #expect(window.contentRect(forFrameRect: window.frame).size == expectedContentSize)
      #expect(window.contentView?.bounds.size == expectedContentSize)
      #expect(window.frame.size == expectedFrameSize)
      let minimumFrameSize = window.frameRect(
        forContentRect: NSRect(origin: .zero, size: window.contentMinSize)
      ).size
      #expect(
        controller.windowWillResize(window, to: CGSize(width: 112, height: 248))
          == minimumFrameSize
      )
      #expect(
        controller.windowWillResize(window, to: expectedFrameSize) == expectedFrameSize
      )
      #expect(!window.isReleasedWhenClosed)
      #expect(window.collectionBehavior.contains(.managed))
      #expect(window.collectionBehavior.contains(.participatesInCycle))
    }

    @Test("workflow root transitions preserve default and user-owned window geometry")
    func workflowDynamicRootDoesNotResizeWindow() throws {
      let probe = DynamicWindowGeometryProbe()
      let controller = TrayWorkflowWindowController(
        rootView: DynamicWindowGeometryProbeView(probe: probe)
      )
      let window = try #require(controller.window)
      let hostingController = try #require(
        window.contentViewController
          as? NSHostingController<DynamicWindowGeometryProbeView>
      )
      let initialFrame = window.frame

      #expect(hostingController.sizingOptions.isEmpty)
      #expect(
        window.contentRect(forFrameRect: initialFrame).size
          == CGSize(width: 620, height: 440)
      )

      probe.phase = .workflow
      settleDynamicHostingLayout(window)
      #expect(window.frame == initialFrame)
      #expect(window.contentView?.bounds.size == CGSize(width: 620, height: 440))

      let userContentSize = CGSize(width: 570, height: 420)
      window.setContentSize(userContentSize)
      let userFrame = window.frame
      probe.phase = .alternateWorkflow
      settleDynamicHostingLayout(window)
      #expect(window.frame == userFrame)
      #expect(window.contentView?.bounds.size == userContentSize)
    }

    @Test("workflow presentation repairs only an undersized content window")
    func workflowPresentationClampsUndersizedWindow() throws {
      let controller = TrayWorkflowWindowController(rootView: Color.clear)
      let window = try #require(controller.window)
      let minimumContentSize = CGSize(width: 520, height: 360)

      window.contentMinSize = .zero
      window.setContentSize(CGSize(width: 112, height: 248))
      #expect(window.contentMinSize == .zero)
      #expect(
        window.contentRect(forFrameRect: window.frame).size == CGSize(width: 112, height: 248))

      controller.prepareForPresentation()
      #expect(window.contentMinSize == minimumContentSize)
      #expect(window.contentRect(forFrameRect: window.frame).size == minimumContentSize)
      #expect(window.contentView?.bounds.size == minimumContentSize)

      let validUserContentSize = CGSize(width: 570, height: 420)
      window.setContentSize(validUserContentSize)
      let validUserFrame = window.frame

      controller.prepareForPresentation()
      #expect(window.contentRect(forFrameRect: window.frame).size == validUserContentSize)
      #expect(window.frame == validUserFrame)
    }

    @Test("settings root transitions preserve default and user-owned window geometry")
    func settingsDynamicRootDoesNotResizeWindow() throws {
      let probe = DynamicWindowGeometryProbe()
      let controller = RuntimeSettingsWindowController(
        rootView: DynamicWindowGeometryProbeView(probe: probe)
      )
      let window = try #require(controller.window)
      let hostingController = try #require(
        window.contentViewController
          as? NSHostingController<DynamicWindowGeometryProbeView>
      )
      let initialFrame = window.frame

      #expect(hostingController.sizingOptions.isEmpty)
      #expect(
        window.contentRect(forFrameRect: initialFrame).size
          == CGSize(width: 780, height: 560)
      )

      probe.phase = .workflow
      settleDynamicHostingLayout(window)
      #expect(window.frame == initialFrame)
      #expect(window.contentView?.bounds.size == CGSize(width: 780, height: 560))

      let userContentSize = CGSize(width: 760, height: 520)
      window.setContentSize(userContentSize)
      let userFrame = window.frame
      probe.phase = .alternateWorkflow
      settleDynamicHostingLayout(window)
      #expect(window.frame == userFrame)
      #expect(window.contentView?.bounds.size == userContentSize)
    }

    @Test("settings presentation repairs only an undersized content window")
    func settingsPresentationClampsUndersizedWindow() throws {
      let controller = RuntimeSettingsWindowController(rootView: Color.clear)
      let window = try #require(controller.window)
      let minimumContentSize = CGSize(width: 680, height: 480)

      window.contentMinSize = .zero
      window.setContentSize(CGSize(width: 500, height: 300))
      #expect(window.contentMinSize == .zero)
      #expect(
        window.contentRect(forFrameRect: window.frame).size == CGSize(width: 500, height: 300)
      )

      controller.prepareForPresentation()
      #expect(window.contentMinSize == minimumContentSize)
      #expect(window.contentRect(forFrameRect: window.frame).size == minimumContentSize)
      #expect(window.contentView?.bounds.size == minimumContentSize)

      let validUserContentSize = CGSize(width: 760, height: 520)
      window.setContentSize(validUserContentSize)
      let validUserFrame = window.frame

      controller.prepareForPresentation()
      #expect(window.contentRect(forFrameRect: window.frame).size == validUserContentSize)
      #expect(window.frame == validUserFrame)
    }

    @Test("closing the persistent safety host invokes its rollback hook")
    func workflowCloseInvokesSafetyHook() throws {
      var closeRequests = 0
      let controller = TrayWorkflowWindowController(
        rootView: Color.clear,
        onWindowClose: { closeRequests += 1 }
      )
      let window = try #require(controller.window)

      #expect(controller.windowShouldClose(window) == false)
      #expect(closeRequests == 1)
      #expect(!window.isReleasedWhenClosed)
    }

    @Test("workflow red-close cancels an in-flight request and immediate reopen stays fresh")
    func workflowInFlightCloseIsDeterministic() async throws {
      var policies: [NSApplication.ActivationPolicy] = []
      let activation = ApplicationWindowActivationCoordinator { policy in
        policies.append(policy)
      }
      var syntheticState = (isVisible: true, isKey: false)
      var scheduledSettlement: (@MainActor () -> Void)?
      var presentationActionCount = 0
      var closeRequests = 0
      let controller = TrayWorkflowWindowController(
        rootView: Color.clear,
        activationCoordinator: activation,
        onWindowClose: { closeRequests += 1 },
        makePresentationAwaiter: { window in
          WindowPresentationAwaiter(
            window: window,
            stateProvider: { syntheticState },
            scheduleLivenessDeadline: {
              scheduledSettlement = $0
              return nil
            }
          )
        },
        presentationAction: { _ in presentationActionCount += 1 }
      )
      let window = try #require(controller.window)
      let pending = Task { @MainActor in
        await controller.presentAndWaitUntilKey()
      }

      while presentationActionCount == 0 { await Task.yield() }
      #expect(scheduledSettlement != nil)
      #expect(activation.presentedWindowCount == 1)
      #expect(policies == [.regular])

      #expect(controller.windowShouldClose(window) == false)

      syntheticState = (isVisible: true, isKey: true)
      let reopenedResult = await controller.presentAndWaitUntilKey()

      #expect(await pending.value == .cancelled)
      #expect(
        reopenedResult == .presented(isVisible: true, isKeyOrActive: true)
      )
      #expect(presentationActionCount == 2)
      #expect(closeRequests == 1)
      #expect(activation.presentedWindowCount == 1)
      #expect(policies == [.regular, .accessory, .regular])

      #expect(controller.windowShouldClose(window) == false)
      #expect(closeRequests == 2)
      #expect(activation.presentedWindowCount == 0)
      #expect(policies == [.regular, .accessory, .regular, .accessory])
    }

    @Test("safety state records network scope and sanitized change summaries")
    func safetyStateDescribesNetworkChanges() {
      let state = SafetyConfirmationState(
        id: UUID(),
        profileID: UUID(),
        guardedGroups: [.network],
        changeSummaries: ["Apply the service IPv4 configuration with authorization."],
        secondsRemaining: 15
      )

      #expect(state.guardedGroups == [.network])
      #expect(state.changeSummaries.count == 1)
      #expect(state.secondsRemaining == 15)
    }

    @Test("ordinary app activation remains until the last destination is hidden")
    func persistentWindowActivationLifetime() {
      var policies: [NSApplication.ActivationPolicy] = []
      let activation = ApplicationWindowActivationCoordinator { policy in
        policies.append(policy)
      }
      let settings = NSWindow()
      let workflow = NSWindow()

      activation.windowWillPresent(settings)
      activation.windowWillPresent(settings)
      activation.windowWillPresent(workflow)
      #expect(activation.presentedWindowCount == 2)
      #expect(policies == [.regular])

      activation.windowDidHide(settings)
      activation.windowDidHide(settings)
      #expect(activation.presentedWindowCount == 1)
      #expect(policies == [.regular])

      activation.windowDidHide(workflow)
      #expect(activation.presentedWindowCount == 0)
      #expect(policies == [.regular, .accessory])
    }

    @Test("workflow red-close preserves one controller and root for ten reopen cycles")
    func workflowWindowReopenLifecycle() throws {
      let activation = ApplicationWindowActivationCoordinator { _ in }
      let controller = TrayWorkflowWindowController(
        rootView: Color.clear,
        activationCoordinator: activation
      )
      let window = try #require(controller.window)
      let contentController = try #require(window.contentViewController)

      for _ in 0..<10 {
        activation.windowWillPresent(window)
        #expect(controller.windowShouldClose(window) == false)
        #expect(activation.presentedWindowCount == 0)
        #expect(controller.window === window)
        #expect(window.contentViewController === contentController)
        #expect(!window.isReleasedWhenClosed)
        controller.prepareForPresentation()
      }
    }

    @Test("settings and profile destinations remain presentable across ten reopen cycles")
    func destinationCoordinatorReopensSettingsAndEditor() async throws {
      let fixture = UIAuditFixtures.fixture(.overview)
      let model = UIAuditFixtures.makeModel(configuration: .disabled)
      model.configureForUIAudit(fixture)
      let profile = try #require(fixture.profiles.first)
      let editor = ProfileEditorModel()
      editor.initialize(profiles: fixture.profiles, preferredProfileID: profile.id)
      let navigation = SettingsNavigationModel(selectedTab: .system)
      let presenter = ReopenableSettingsPresenter()
      let presentation = TrayPresentationModel(
        model: model,
        locationPermission: LocationPermissionController(
          allowsSystemRequests: false,
          syntheticAuthorizationStatus: .authorized
        ),
        profileEditor: editor
      )
      let coordinator = TrayDestinationCoordinator(
        model: model,
        profileEditor: editor,
        settingsNavigation: navigation,
        settingsController: presenter,
        workflowController: nil,
        presentation: presentation
      )

      #expect(SettingsTab.allCases == [.profiles, .system, .about])
      for _ in 0..<10 {
        navigation.selectedTab = .about
        #expect(
          await coordinator.present(.settings) == .presented(isVisible: true, isKeyOrActive: true))
        #expect(navigation.selectedTab == .profiles)
        presenter.close()
      }
      for _ in 0..<10 {
        #expect(
          await coordinator.present(.profileEditor(profile.id))
            == .presented(isVisible: true, isKeyOrActive: true)
        )
        presenter.close()
      }

      #expect(presenter.presentationCount == 20)
      #expect(navigation.selectedTab == .profiles)
      #expect(navigation.presentationGeneration == 20)
      #expect(editor.selectedProfileID == profile.id)
    }

    @Test("closing a destination before it becomes key reports cancellation")
    func destinationCloseBeforeKey() async {
      let window = NSWindow(
        contentRect: NSRect(x: 0, y: 0, width: 320, height: 240),
        styleMask: [.titled, .closable],
        backing: .buffered,
        defer: false
      )
      let waiter = WindowPresentationAwaiter(window: window)

      let result = await waiter.present {
        NotificationCenter.default.post(name: NSWindow.willCloseNotification, object: window)
      }

      #expect(result == .cancelled)
      #expect(!window.isVisible)
    }

    @Test("already-key and visible non-key destination states complete exactly once")
    func destinationStateTransitionsAreDeterministic() async {
      let window = NSWindow(
        contentRect: NSRect(x: 0, y: 0, width: 320, height: 240),
        styleMask: [.titled, .closable],
        backing: .buffered,
        defer: false
      )
      var state = (isVisible: true, isKey: true)
      var actionCount = 0
      var waiter = WindowPresentationAwaiter(window: window, stateProvider: { state })

      let alreadyKey = await waiter.present { actionCount += 1 }

      #expect(alreadyKey == .presented(isVisible: true, isKeyOrActive: true))
      #expect(actionCount == 1)

      state = (isVisible: true, isKey: false)
      var scheduledSettlement: (@MainActor () -> Void)?
      waiter = WindowPresentationAwaiter(
        window: window,
        stateProvider: { state },
        scheduleLivenessDeadline: {
          scheduledSettlement = $0
          return nil
        }
      )
      var actionStarted = false
      let pending = Task { @MainActor in
        await waiter.present { actionStarted = true }
      }
      while !actionStarted { await Task.yield() }
      #expect(scheduledSettlement != nil)
      state = (isVisible: true, isKey: true)
      NotificationCenter.default.post(name: NSWindow.didBecomeKeyNotification, object: window)
      NotificationCenter.default.post(name: NSWindow.didBecomeKeyNotification, object: window)

      #expect(await pending.value == .presented(isVisible: true, isKeyOrActive: true))
    }

    @Test("visible non-key destination resolves at the injected liveness deadline")
    func visibleNonKeyDestinationSettles() async throws {
      let window = NSWindow(
        contentRect: NSRect(x: 0, y: 0, width: 320, height: 240),
        styleMask: [.titled, .closable],
        backing: .buffered,
        defer: false
      )
      let state = (isVisible: true, isKey: false)
      var scheduledSettlement: (@MainActor () -> Void)?
      var actionStarted = false
      let waiter = WindowPresentationAwaiter(
        window: window,
        stateProvider: { state },
        scheduleLivenessDeadline: {
          scheduledSettlement = $0
          return nil
        }
      )
      let pending = Task { @MainActor in
        await waiter.present { actionStarted = true }
      }

      while !actionStarted { await Task.yield() }
      let settle = try #require(scheduledSettlement)
      settle()

      #expect(
        await pending.value == .presented(isVisible: true, isKeyOrActive: false)
      )
    }

    @Test("cancellation before waiter startup never performs the presentation action")
    func preCancelledWaiterDoesNotPresent() async {
      let window = NSWindow(
        contentRect: NSRect(x: 0, y: 0, width: 320, height: 240),
        styleMask: [.titled, .closable],
        backing: .buffered,
        defer: false
      )
      let waiter = WindowPresentationAwaiter(
        window: window,
        stateProvider: { (isVisible: true, isKey: false) }
      )
      var presentationActionCount = 0
      let pending = Task { @MainActor in
        await waiter.present { presentationActionCount += 1 }
      }

      pending.cancel()

      #expect(await pending.value == .cancelled)
      #expect(presentationActionCount == 0)
    }

    @Test("pre-cancelled controller request never starts its waiter or activation")
    func preCancelledControllerDoesNotPresent() async {
      var policies: [NSApplication.ActivationPolicy] = []
      let activation = ApplicationWindowActivationCoordinator { policy in
        policies.append(policy)
      }
      var awaiterFactoryCount = 0
      var presentationActionCount = 0
      let controller = RuntimeSettingsWindowController(
        rootView: Color.clear,
        activationCoordinator: activation,
        makePresentationAwaiter: { window in
          awaiterFactoryCount += 1
          return WindowPresentationAwaiter(
            window: window,
            stateProvider: { (isVisible: true, isKey: false) }
          )
        },
        presentationAction: { _ in presentationActionCount += 1 }
      )
      let pending = Task { @MainActor in
        await controller.presentAndWaitUntilKey()
      }

      pending.cancel()

      #expect(await pending.value == .cancelled)
      #expect(awaiterFactoryCount == 0)
      #expect(presentationActionCount == 0)
      #expect(activation.presentedWindowCount == 0)
      #expect(policies.isEmpty)
    }

    @Test("cancelling a controller presentation task finishes and balances activation")
    func controllerPresentationTaskCancellationIsDeterministic() async {
      var policies: [NSApplication.ActivationPolicy] = []
      let activation = ApplicationWindowActivationCoordinator { policy in
        policies.append(policy)
      }
      let state = (isVisible: true, isKey: false)
      var scheduledSettlement: (@MainActor () -> Void)?
      var actionStarted = false
      let controller = RuntimeSettingsWindowController(
        rootView: Color.clear,
        activationCoordinator: activation,
        makePresentationAwaiter: { window in
          WindowPresentationAwaiter(
            window: window,
            stateProvider: { state },
            scheduleLivenessDeadline: {
              scheduledSettlement = $0
              return nil
            }
          )
        },
        presentationAction: { _ in actionStarted = true }
      )
      let pending = Task { @MainActor in
        await controller.presentAndWaitUntilKey()
      }

      while !actionStarted { await Task.yield() }
      #expect(scheduledSettlement != nil)
      #expect(activation.presentedWindowCount == 1)
      pending.cancel()

      #expect(await pending.value == .cancelled)
      #expect(activation.presentedWindowCount == 0)
      #expect(policies == [.regular, .accessory])
      #expect(!controller.isPresentationVisible)
    }

    @Test("cancelling one coalesced caller preserves the shared presentation")
    func coalescedCallerCancellationIsConsumerLocal() async throws {
      var policies: [NSApplication.ActivationPolicy] = []
      let activation = ApplicationWindowActivationCoordinator { policy in
        policies.append(policy)
      }
      var state = (isVisible: true, isKey: false)
      var scheduledDeadline: (@MainActor () -> Void)?
      var presentationActionCount = 0
      let controller = RuntimeSettingsWindowController(
        rootView: Color.clear,
        activationCoordinator: activation,
        makePresentationAwaiter: { window in
          WindowPresentationAwaiter(
            window: window,
            stateProvider: { state },
            scheduleLivenessDeadline: {
              scheduledDeadline = $0
              return nil
            }
          )
        },
        presentationAction: { _ in presentationActionCount += 1 }
      )
      let window = try #require(controller.window)
      let first = Task { @MainActor in
        await controller.presentAndWaitUntilKey()
      }

      while controller.inFlightPresentationConsumerCount != 1
        || presentationActionCount != 1
        || scheduledDeadline == nil
      {
        await Task.yield()
      }
      #expect(presentationActionCount == 1)
      #expect(scheduledDeadline != nil)

      let second = Task { @MainActor in
        await controller.presentAndWaitUntilKey()
      }
      while controller.inFlightPresentationConsumerCount != 2 {
        await Task.yield()
      }

      second.cancel()

      #expect(await second.value == .cancelled)
      #expect(controller.inFlightPresentationConsumerCount == 1)
      #expect(presentationActionCount == 1)
      #expect(activation.presentedWindowCount == 1)
      #expect(policies == [.regular])

      state = (isVisible: true, isKey: true)
      NotificationCenter.default.post(name: NSWindow.didBecomeKeyNotification, object: window)

      #expect(
        await first.value == .presented(isVisible: true, isKeyOrActive: true)
      )
      #expect(controller.inFlightPresentationConsumerCount == 0)
      #expect(presentationActionCount == 1)
      #expect(activation.presentedWindowCount == 1)
      #expect(policies == [.regular])

      #expect(controller.windowShouldClose(window) == false)
      #expect(activation.presentedWindowCount == 0)
      #expect(policies == [.regular, .accessory])
    }

    @Test("application Settings command preserves an already-visible presentation")
    func commandSettingsUsesPersistentPresenter() async {
      let navigation = SettingsNavigationModel(selectedTab: .system)
      let presenter = ReopenableSettingsPresenter()

      let firstResult = await presentApplicationSettings(
        navigation: navigation,
        presenter: presenter
      )
      let secondResult = await presentApplicationSettings(
        navigation: navigation,
        presenter: presenter
      )

      navigation.selectedTab = .about
      let visibleResult = await presentApplicationSettings(
        navigation: navigation,
        presenter: presenter
      )

      presenter.close()
      navigation.selectedTab = .system
      let reopenedResult = await presentApplicationSettings(
        navigation: navigation,
        presenter: presenter
      )

      #expect(firstResult == .presented(isVisible: true, isKeyOrActive: true))
      #expect(secondResult == .presented(isVisible: true, isKeyOrActive: true))
      #expect(visibleResult == .presented(isVisible: true, isKeyOrActive: true))
      #expect(reopenedResult == .presented(isVisible: true, isKeyOrActive: true))
      #expect(navigation.selectedTab == .profiles)
      #expect(navigation.presentationGeneration == 2)
      #expect(presenter.presentationCount == 4)
    }

    @Test("a stale Settings presentation cannot restore an older tab")
    func staleSettingsPresentationCannotRevertCommandRoute() async {
      let navigation = SettingsNavigationModel(selectedTab: .system)
      let presenter = DeferredSettingsPresenter()

      let first = Task { @MainActor in
        await presentApplicationSettings(navigation: navigation, presenter: presenter)
      }
      while presenter.presentationCount < 1 { await Task.yield() }

      navigation.selectedTab = .about
      let second = Task { @MainActor in
        await presentApplicationSettings(navigation: navigation, presenter: presenter)
      }
      while presenter.presentationCount < 2 { await Task.yield() }

      #expect(navigation.selectedTab == .profiles)
      #expect(navigation.presentationGeneration == 1)

      presenter.resolvePresentation(at: 1)
      #expect(await second.value == .presented(isVisible: true, isKeyOrActive: true))
      presenter.resolvePresentation(at: 0)
      #expect(await first.value == .presented(isVisible: true, isKeyOrActive: true))

      #expect(navigation.selectedTab == .profiles)
      #expect(navigation.presentationGeneration == 1)
    }
  }

  private actor RecordingConditionReaders: ConditionDisplayReading, ConditionAudioReading,
    ConditionNetworkReading, ConditionHardwareReading
  {
    private(set) var invocationCount = 0

    func readActiveDisplayIdentities() async throws -> Set<DisplayIdentity> {
      invocationCount += 1
      return []
    }

    func readAudioFacts() async throws -> ConditionAudioFacts {
      invocationCount += 1
      return .init()
    }

    func readNetworkFacts() async throws -> ConditionNetworkFacts {
      invocationCount += 1
      return .init()
    }

    func readHardwareIdentifiers() async throws -> Set<String> {
      invocationCount += 1
      return []
    }

  }

  @MainActor
  private final class ReopenableSettingsPresenter: RuntimeSettingsWindowPresenting {
    private(set) var presentationCount = 0
    private(set) var isPresentationVisible = false

    func presentAndWaitUntilKey() async -> TrayDestinationPresentation {
      presentationCount += 1
      isPresentationVisible = true
      return .presented(isVisible: true, isKeyOrActive: true)
    }

    func close() {
      isPresentationVisible = false
    }
  }

  @MainActor
  private final class DeferredSettingsPresenter: RuntimeSettingsWindowPresenting {
    private(set) var presentationCount = 0
    private(set) var isPresentationVisible = false
    private var continuations: [CheckedContinuation<TrayDestinationPresentation, Never>?] = []

    func presentAndWaitUntilKey() async -> TrayDestinationPresentation {
      presentationCount += 1
      isPresentationVisible = true
      return await withCheckedContinuation { continuation in
        continuations.append(continuation)
      }
    }

    func resolvePresentation(at index: Int) {
      guard continuations.indices.contains(index), let continuation = continuations[index] else {
        return
      }
      continuations[index] = nil
      continuation.resume(returning: .presented(isVisible: true, isKeyOrActive: true))
    }
  }

  private actor RecordingDiagnosticLog: DiagnosticLogStoring {
    enum Invocation: Equatable {
      case append
      case entries
      case removeAll
    }

    private(set) var invocations: [Invocation] = []

    func append(_ entry: DiagnosticEntry) async throws {
      invocations.append(.append)
    }

    func entries() async throws -> [DiagnosticEntry] {
      invocations.append(.entries)
      return []
    }

    func removeAll() async throws {
      invocations.append(.removeAll)
    }
  }

  @MainActor
  private final class RecordingLoginItemService: LoginItemServicing {
    private(set) var invocations: [String] = []

    var status: SMAppService.Status {
      invocations.append("status")
      return .notRegistered
    }

    func register() throws {
      invocations.append("register")
    }

    func unregister() throws {
      invocations.append("unregister")
    }
  }

  @MainActor
  private final class PermissionRequestRecorder {
    private(set) var invocations: [String] = []

    func requestAuthorization() {
      invocations.append("authorization")
    }

    func openSystemSettings() -> Bool {
      invocations.append("settings")
      return true
    }
  }

  private enum DynamicWindowGeometryPhase {
    case noWorkflow
    case workflow
    case alternateWorkflow
  }

  @MainActor
  private final class DynamicWindowGeometryProbe: ObservableObject {
    @Published var phase: DynamicWindowGeometryPhase = .noWorkflow
  }

  private struct DynamicWindowGeometryProbeView: View {
    @ObservedObject var probe: DynamicWindowGeometryProbe

    var body: some View {
      Group {
        switch probe.phase {
        case .noWorkflow:
          Text("No Workflow")
        case .workflow:
          VStack {
            ForEach(0..<18, id: \.self) { index in
              Text("Workflow row \(index)")
            }
          }
          .frame(width: 311, height: 277)
        case .alternateWorkflow:
          HStack {
            ForEach(0..<8, id: \.self) { index in
              Text("\(index)")
            }
          }
          .frame(width: 419, height: 193)
        }
      }
    }
  }

  @MainActor
  private func settleDynamicHostingLayout(_ window: NSWindow) {
    // Pump actual AppKit/SwiftUI layout turns. Without explicit sizing
    // ownership, these intrinsic-size transitions resize NSWindow here and
    // reproduce the installed first-open regression.
    for _ in 0..<12 {
      window.contentView?.needsLayout = true
      window.contentView?.layoutSubtreeIfNeeded()
      RunLoop.main.run(until: Date().addingTimeInterval(0.005))
    }
  }
#endif
