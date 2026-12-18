import CoreLocation
import Foundation
import Testing

@testable import DeskSetupCore
@testable import DeskSetupSystem
@testable import EasySwitch

#if DEBUG
  @Suite("App-lifetime tray presentation state")
  @MainActor
  struct TrayPresentationModelTests {
    @Test("the menu bar name defaults on and persists explicit choices across launches")
    func menuBarNamePreference() throws {
      let suite = "EasySwitchTests.MenuBar.\(UUID().uuidString)"
      let defaults = try #require(UserDefaults(suiteName: suite))
      defer { defaults.removePersistentDomain(forName: suite) }
      func makeModel() -> ApplicationModel {
        ApplicationModel(
          snapshotCoordinator: SystemSnapshotCoordinator(adapters: []),
          applyEngine: ApplyEngine(registry: AdapterRegistry()), diagnosticLog: nil,
          defaults: defaults)
      }
      let first = makeModel()
      #expect(first.showsMenuBarProfileName)
      first.setShowsMenuBarProfileName(false)
      let next = makeModel()
      #expect(!next.showsMenuBarProfileName)
      next.configureForUIAudit(UIAuditFixtures.fixture(.traySingle))
      #expect(next.showsMenuBarProfileName)
      next.setShowsMenuBarProfileName(false)
      next.setShowsMenuBarProfileName(true)
      #expect(!makeModel().showsMenuBarProfileName)
      first.setShowsMenuBarProfileName(true)
      #expect(makeModel().showsMenuBarProfileName)
    }

    @Test("toggling the menu bar name updates the current icon without changing its profile")
    func menuBarNameUpdatesStatusItem() async throws {
      let model = UIAuditFixtures.makeModel(configuration: .disabled)
      let fixture = UIAuditFixtures.fixture(.traySingle)
      let profile = try #require(fixture.profiles.first)
      model.configureForUIAudit(
        .init(
          profiles: [profile], selectedProfileID: profile.id, snapshot: fixture.snapshot,
          readinessByProfile: [profile.id: .ready], operationCountByProfile: [profile.id: 0],
          availableOperationCountByProfile: [:], captureSummary: nil, applySummary: nil))
      let presentation = makePresentation(model: model)
      var updates: [TrayStatusItemPresentation] = []
      presentation.setStatusItemPresentationHandler { updates.append($0) }
      let initial = try #require(updates.last)
      #expect(initial.state == .matching(profile))
      #expect(!initial.title.isEmpty)
      for enabled in [false, true] {
        model.setShowsMenuBarProfileName(enabled)
        // Publication is enqueued on the main queue after objectWillChange.
        await withCheckedContinuation { continuation in
          DispatchQueue.main.async { continuation.resume() }
        }
        var expected = initial
        if !enabled { expected.title = "" }
        #expect(updates.last == expected)
      }
      #expect(model.profiles == [profile])
      #expect(model.selectedProfileID == profile.id)
    }

    @Test("dismiss and reopen preserve inline deletion state and focus intent")
    func deletionStateSurvivesViewLifetime() async {
      let fixture = UIAuditFixtures.fixture(.overview)
      let model = UIAuditFixtures.makeModel(configuration: .disabled)
      model.configureForUIAudit(fixture)
      let presentation = makePresentation(model: model)
      let first = fixture.profiles[0].id

      presentation.trayDidOpen(
        sessionGeneration: 1,
        viewport: CGSize(width: 368, height: 560)
      )
      presentation.trayContentDidAttach(sessionGeneration: 1)
      #expect(
        presentation.scrollResetRequest
          == TrayScrollResetRequest(sessionGeneration: 1, anchor: .top)
      )
      await presentation.executeStayOpen(.requestDelete(first))
      #expect(presentation.deletion.pendingProfileID == first)
      #expect(presentation.focusTarget == .cancelDelete(first))

      presentation.trayDidClose(sessionGeneration: 1)
      presentation.trayDidOpen(
        sessionGeneration: 2,
        viewport: CGSize(width: 368, height: 560)
      )
      presentation.trayContentDidAttach(sessionGeneration: 2)
      #expect(
        presentation.scrollResetRequest
          == TrayScrollResetRequest(sessionGeneration: 2, anchor: .top)
      )
      #expect(presentation.deletion.pendingProfileID == first)
      #expect(presentation.focusTarget == .cancelDelete(first))

      await presentation.executeStayOpen(.cancelDelete(first))
      #expect(presentation.deletion.pendingProfileID == nil)
      #expect(presentation.focusTarget == .delete(first))
    }

    @Test("view disappearance neither cancels nor duplicates capture work")
    func captureTaskSurvivesDismissAndDeduplicates() async {
      let fixture = UIAuditFixtures.fixture(.overview)
      let model = UIAuditFixtures.makeModel(configuration: .disabled)
      model.configureForUIAudit(fixture)
      let gate = CaptureGate()
      let presentation = makePresentation(model: model) {
        await gate.enterAndWait()
        return .rejected(message: "Synthetic capture failure")
      }

      presentation.trayDidOpen(
        sessionGeneration: 10,
        viewport: CGSize(width: 368, height: 560)
      )
      presentation.trayContentDidAttach(sessionGeneration: 10)
      await presentation.executeStayOpen(.capture)
      await gate.waitUntilEntered()
      #expect(presentation.capturePhase == .running)
      #expect(presentation.hasCaptureTask)

      presentation.trayDidClose(sessionGeneration: 10)
      presentation.trayDidOpen(
        sessionGeneration: 11,
        viewport: CGSize(width: 368, height: 560)
      )
      presentation.trayContentDidAttach(sessionGeneration: 11)
      await presentation.executeStayOpen(.capture)
      #expect(await gate.entryCount == 1)
      #expect(presentation.capturePhase == .running)

      await gate.release()
      for _ in 0..<20 where presentation.hasCaptureTask {
        await Task.yield()
      }
      #expect(presentation.capturePhase == .failure("Synthetic capture failure"))
      #expect(!presentation.hasCaptureTask)
    }

    @Test("twenty open generations each request a fresh top scroll")
    func everyReopenRequestsTopScroll() {
      let model = UIAuditFixtures.makeModel(configuration: .disabled)
      let presentation = makePresentation(model: model)
      let viewport = CGSize(width: 368, height: 560)

      for generation in UInt64(1)...20 {
        let previousRequest = presentation.scrollResetRequest
        presentation.trayDidOpen(sessionGeneration: generation, viewport: viewport)
        #expect(presentation.scrollResetRequest == previousRequest)
        presentation.trayContentDidAttach(sessionGeneration: generation &- 1)
        #expect(presentation.scrollResetRequest == previousRequest)
        presentation.trayContentDidAttach(sessionGeneration: generation)
        #expect(
          presentation.scrollResetRequest
            == TrayScrollResetRequest(sessionGeneration: generation, anchor: .top)
        )
        #expect(presentation.viewport == viewport)
        let resized = CGSize(width: viewport.width, height: 420)
        let scroll = presentation.scrollResetRequest
        let focus = presentation.focusRequest
        presentation.trayDidResize(sessionGeneration: generation &- 1, viewport: resized)
        #expect(presentation.viewport == viewport)
        presentation.trayDidResize(sessionGeneration: generation, viewport: resized)
        #expect(presentation.viewport == resized)
        #expect(presentation.scrollResetRequest == scroll)
        #expect(presentation.focusRequest == focus)
        presentation.trayDidClose(sessionGeneration: generation)
      }
    }

    @Test("handoff failures move focus and scrolling to the recoverable error")
    func handoffFailureVisibilityPolicy() async {
      let model = UIAuditFixtures.makeModel(configuration: .disabled)
      let presentation = makePresentation(model: model)
      let viewport = CGSize(width: 368, height: 260)

      presentation.trayDidOpen(sessionGeneration: 31, viewport: viewport)
      presentation.trayContentDidAttach(sessionGeneration: 31)
      #expect(
        presentation.scrollResetRequest
          == TrayScrollResetRequest(sessionGeneration: 31, anchor: .top)
      )

      presentation.reportHandoffFailure(
        "Synthetic destination failure",
        retryDestination: .settings
      )

      #expect(presentation.focusTarget == .handoffError)
      #expect(presentation.handoffErrorKind == .destinationHandoff)
      #expect(presentation.handoffErrorTitle == "Could Not Open Destination")
      #expect(presentation.handoffRetryAction == .openSettings)
      #expect(
        presentation.scrollResetRequest
          == TrayScrollResetRequest(
            sessionGeneration: 31,
            anchor: .handoffError,
            revision: 1
          )
      )

      presentation.dismissHandoffError()
      #expect(presentation.handoffError == nil)
      #expect(presentation.handoffRetryAction == nil)
      #expect(presentation.focusTarget == nil)

      let profileID = model.profiles[0].id
      await presentation.executeStayOpen(.requestDelete(profileID))
      let focusRequestBeforeFailure = presentation.focusRequest
      presentation.reportHandoffFailure("Synthetic persistence failure")

      #expect(presentation.focusTarget == .handoffError)
      #expect(presentation.focusRequest.target == .handoffError)
      #expect(presentation.focusRequest != focusRequestBeforeFailure)
      #expect(
        presentation.scrollResetRequest
          == TrayScrollResetRequest(
            sessionGeneration: 31,
            anchor: .handoffError,
            revision: 2
          )
      )

      presentation.trayDidClose(sessionGeneration: 31)
      presentation.trayDidOpen(sessionGeneration: 32, viewport: viewport)
      presentation.trayContentDidAttach(sessionGeneration: 32)
      #expect(presentation.focusTarget == .handoffError)
      #expect(
        presentation.scrollResetRequest
          == TrayScrollResetRequest(sessionGeneration: 32, anchor: .handoffError)
      )

      presentation.dismissHandoffError()
      #expect(presentation.handoffError == nil)
      #expect(presentation.focusTarget == .cancelDelete(profileID))
      #expect(presentation.focusRequest.target == .cancelDelete(profileID))
    }

    @Test("starting a new workflow clears an error-owned focus request")
    func handoffFocusDoesNotOutliveItsError() {
      let model = UIAuditFixtures.makeModel(configuration: .disabled)
      let presentation = makePresentation(model: model)

      presentation.reportHandoffFailure("Synthetic destination failure")
      let errorFocusRequest = presentation.focusRequest
      #expect(errorFocusRequest.target == .handoffError)

      presentation.beginPermissionWorkflow(.systemSettings)

      #expect(presentation.handoffError == nil)
      #expect(presentation.focusTarget == nil)
      #expect(presentation.focusRequest.target == nil)
      #expect(presentation.focusRequest != errorFocusRequest)
    }

    @Test("delete confirmation focuses cancel, then delete, then the next profile")
    func deletionFocusPolicy() async {
      let fixture = UIAuditFixtures.fixture(.overview)
      let model = UIAuditFixtures.makeModel(configuration: .disabled)
      model.configureForUIAudit(fixture)
      let presentation = makePresentation(model: model)
      let first = fixture.profiles[0].id
      let next = fixture.profiles[1].id

      await presentation.executeStayOpen(.requestDelete(first))
      #expect(presentation.focusTarget == .cancelDelete(first))
      await presentation.executeStayOpen(.cancelDelete(first))
      #expect(presentation.focusTarget == .delete(first))
      await presentation.executeStayOpen(.requestDelete(first))
      await presentation.executeStayOpen(.confirmDelete(first))
      #expect(presentation.focusTarget == .profile(next))
    }

    @Test("SwiftUI tray root owns no second full-surface material")
    func singleSurfaceMaterialPolicy() {
      #expect(TraySurfaceStylePolicy.swiftUIFullSurfaceBackgroundLayerCount == 0)
    }

    @Test("icon actions expose labels, help, and non-color status copy")
    func accessibilityCopyIsExplicit() {
      #expect(TrayAccessibilityCopy.captureLabel == "Capture Current Settings")
      #expect(TrayAccessibilityCopy.captureHelp.contains("without changing"))
      #expect(TrayHeaderIconPolicy.settingsSystemImage == "gearshape")
      #expect(TrayAccessibilityCopy.settingsLabel == "Manage Profiles")
      #expect(TrayAccessibilityCopy.settingsHelp.contains("Manage Profiles"))
      #expect(TrayAccessibilityCopy.settingsHelp.contains("without changing"))
      #expect(TrayAccessibilityCopy.quitLabel == "Quit Easy Switch")
    }

    @Test("late cancelled capture cannot clear an immediate replacement task")
    func captureTaskOwnershipSurvivesImmediateRestart() async {
      let gate = SequencedCaptureGate()
      let model = UIAuditFixtures.makeModel(configuration: .disabled)
      let presentation = makePresentation(model: model) {
        await gate.capture()
      }

      presentation.startCapture()
      await gate.waitUntilEntryCount(1)
      #expect(presentation.hasCaptureTask)
      #expect(presentation.capturePhase == .running)

      presentation.cancelCapture()
      presentation.startCapture()
      await gate.waitUntilEntryCount(2)
      #expect(presentation.hasCaptureTask)
      #expect(presentation.capturePhase == .running)

      await gate.release(index: 1, message: "Stale first failure")
      for _ in 0..<20 {
        await Task.yield()
      }
      #expect(presentation.hasCaptureTask)
      #expect(presentation.capturePhase == .running)

      await gate.release(index: 2, message: "Current second failure")
      for _ in 0..<100 where presentation.hasCaptureTask {
        await Task.yield()
      }
      #expect(!presentation.hasCaptureTask)
      #expect(presentation.capturePhase == .failure("Current second failure"))
    }

    @Test("display and sound capture never requires Location access")
    func captureDoesNotGateOnLocation() {
      let model = UIAuditFixtures.makeModel(configuration: .disabled)
      for status: CLAuthorizationStatus in [.notDetermined, .denied, .restricted, .authorized] {
        let presentation = TrayPresentationModel(
          model: model,
          locationPermission: LocationPermissionController(
            allowsSystemRequests: false, syntheticAuthorizationStatus: status
          ),
          profileEditor: ProfileEditorModel()
        )
        #expect(presentation.captureAction == .capture)
      }
    }

    private func makePresentation(
      model: ApplicationModel,
      capture: TrayPresentationModel.CaptureOperation? = nil,
      delete: TrayPresentationModel.DeleteOperation? = { _ in .deleted }
    ) -> TrayPresentationModel {
      TrayPresentationModel(
        model: model,
        locationPermission: LocationPermissionController(
          allowsSystemRequests: false,
          syntheticAuthorizationStatus: .authorized
        ),
        profileEditor: ProfileEditorModel(),
        captureOperation: capture,
        deleteOperation: delete
      )
    }
  }

  private actor CaptureGate {
    private(set) var entryCount = 0
    private var entered = false
    private var released = false
    private var entryWaiters: [CheckedContinuation<Void, Never>] = []
    private var releaseWaiters: [CheckedContinuation<Void, Never>] = []

    func enterAndWait() async {
      entryCount += 1
      entered = true
      let waiters = entryWaiters
      entryWaiters.removeAll()
      for waiter in waiters {
        waiter.resume()
      }
      guard !released else { return }
      await withCheckedContinuation { releaseWaiters.append($0) }
    }

    func waitUntilEntered() async {
      guard !entered else { return }
      await withCheckedContinuation { entryWaiters.append($0) }
    }

    func release() {
      released = true
      let waiters = releaseWaiters
      releaseWaiters.removeAll()
      for waiter in waiters {
        waiter.resume()
      }
    }
  }

  private actor SequencedCaptureGate {
    private var entryCount = 0
    private var entryWaiters: [(count: Int, continuation: CheckedContinuation<Void, Never>)] = []
    private var resultWaiters: [Int: CheckedContinuation<ProfileCreationCaptureResult, Never>] =
      [:]

    func capture() async -> ProfileCreationCaptureResult {
      entryCount += 1
      let index = entryCount
      let ready = entryWaiters.filter { $0.count <= entryCount }
      entryWaiters.removeAll { $0.count <= entryCount }
      for waiter in ready {
        waiter.continuation.resume()
      }
      return await withCheckedContinuation { resultWaiters[index] = $0 }
    }

    func waitUntilEntryCount(_ expected: Int) async {
      guard entryCount < expected else { return }
      await withCheckedContinuation {
        entryWaiters.append((count: expected, continuation: $0))
      }
    }

    func release(index: Int, message: String) {
      guard let continuation = resultWaiters.removeValue(forKey: index) else { return }
      continuation.resume(returning: .rejected(message: message))
    }
  }
#endif
