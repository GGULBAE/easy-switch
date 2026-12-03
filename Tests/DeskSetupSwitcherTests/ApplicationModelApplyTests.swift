import Foundation
import ServiceManagement
import Testing

@testable import DeskSetupCore
@testable import DeskSetupPresentation
@testable import DeskSetupSwitcher
@testable import DeskSetupSystem

@Suite("Application apply handoff", .serialized)
@MainActor
struct ApplicationModelApplyTests {
  @Test(
    "direct editing detaches only the saved profile and preserves legacy settings and review guards"
  )
  func directEditingPreservesLegacyValues() async throws {
    let fixture = try await makeFixture(planBehavior: .stable, composed: true)
    defer { fixture.cleanup() }
    let model = fixture.model
    model.start()
    #expect(
      await waitUntil {
        model.profiles.count == 1 && !model.isProfileMutationLocked
          && !model.isReadinessRefreshInProgress
      })
    let original = try #require(model.profiles.first)
    let library = await fixture.store.currentDocument().settingPresets
    let other = try await fixture.store.duplicateProfile(id: original.id)
    model.prepareApply(profile: original, mode: .normal)
    #expect(await waitUntil { model.pendingApply != nil })
    var edited = original
    edited.settings.audio.value.outputVolume.value = 0.65
    guard case .saved(let saved) = await model.updateProfile(edited) else {
      Issue.record("Direct profile save failed")
      return
    }
    #expect(saved.settingPresetIDs == nil)
    #expect(saved.settings.audio.value.outputVolume.value == 0.65)
    #expect(await fixture.store.currentDocument().settingPresets == library)
    #expect(model.profiles.first { $0.id == other.id }?.settings == other.settings)
    #expect(model.profiles.first { $0.id == other.id }?.settingPresetIDs == other.settingPresetIDs)
    #expect(await fixture.adapter.applyCount == 0)
    #expect(model.executePendingApply() == .started)
    #expect(
      await waitUntil {
        model.pendingApply?.reviewReason == .refreshedSystemState
          && !model.isApplyTransactionInProgress
      })
    #expect(await fixture.adapter.applyCount == 0)
    let reloaded = try await fixture.store.load().document
    #expect(reloaded.settingPresets == library)
    #expect(reloaded.profiles.first { $0.id == original.id }?.settings == saved.settings)
  }

  @Test(
    "new profiles and read-only captures use independent settings without growing the legacy library"
  )
  func newProfilesAreIndependent() async throws {
    let fixture = try await makeFixture(planBehavior: .stable, composed: true)
    defer { fixture.cleanup() }
    let model = fixture.model
    model.start()
    #expect(
      await waitUntil {
        model.profiles.count == 1 && !model.isProfileMutationLocked
          && !model.isReadinessRefreshInProgress
      })
    let library = await fixture.store.currentDocument().settingPresets
    let originalID = try #require(model.profiles.first?.id)
    model.createProfile()
    #expect(await waitUntil { model.profiles.count == 2 && !model.isProfileMutationLocked })
    guard case .created(let captured, _) = await model.createProfileFromCurrentSettings() else {
      Issue.record("Synthetic capture did not create a profile")
      return
    }
    #expect(captured.settingPresetIDs == nil)
    #expect(model.profiles.filter { $0.id != originalID }.allSatisfy { $0.settingPresetIDs == nil })
    #expect(await fixture.store.currentDocument().settingPresets == library)
    #expect(await fixture.adapter.applyCount == 0)
  }

  @Test("confirmed stable preview reaches the adapter exactly once")
  func stablePreviewExecutes() async throws {
    let fixture = try await makeFixture(planBehavior: .stable)
    defer { fixture.cleanup() }
    let model = fixture.model

    #expect(model.executePendingApply() == .rejected(.noPendingRequest))
    model.start()
    #expect(
      await waitUntil {
        model.profiles.count == 1 && !model.isProfileMutationLocked
          && !model.isReadinessRefreshInProgress
      }
    )
    let profile = try #require(model.profiles.first)

    model.prepareApply(profile: profile, mode: .normal)
    #expect(await waitUntil { model.pendingApply != nil })
    #expect(model.pendingApply?.reviewReason == .initial)
    #expect(model.executePendingApply() == .started)
    #expect(
      await waitUntil {
        model.lastApplyResult != nil && !model.isApplyTransactionInProgress
      }
    )

    #expect(await fixture.adapter.applyCount == 1)
    #expect(model.lastApplyResult?.didExecute == true)
  }

  @Test("changed preflight returns a visible refreshed review without applying")
  func changedPreflightRequiresAnotherReview() async throws {
    let fixture = try await makeFixture(planBehavior: .changesOnExecutionPreflight)
    defer { fixture.cleanup() }
    let model = fixture.model

    model.start()
    #expect(
      await waitUntil {
        model.profiles.count == 1 && !model.isProfileMutationLocked
          && !model.isReadinessRefreshInProgress
      }
    )
    let profile = try #require(model.profiles.first)
    model.prepareApply(profile: profile, mode: .normal)
    #expect(await waitUntil { model.pendingApply != nil })
    #expect(model.executePendingApply() == .started)
    #expect(
      await waitUntil {
        model.pendingApply?.reviewReason == .refreshedSystemState
          && !model.isApplyTransactionInProgress
      }
    )

    #expect(await fixture.adapter.applyCount == 0)
    #expect(model.lastApplyResult == nil)
  }

  @Test("a persisted location condition remains dormant during manual apply")
  func dormantLocationConditionDoesNotBlockManualApply() async throws {
    let conditions = ProfileConditionSet(conditions: [
      .init(
        kind: .location(
          .init(latitude: 12.5, longitude: -42.5, radiusMeters: 500)
        )
      )
    ])
    let fixture = try await makeFixture(planBehavior: .stable, conditions: conditions)
    defer { fixture.cleanup() }
    let model = fixture.model

    model.start()
    #expect(
      await waitUntil {
        model.profiles.count == 1 && !model.isProfileMutationLocked
          && !model.isReadinessRefreshInProgress
      }
    )
    let profile = try #require(model.profiles.first)
    #expect(profile.conditions == conditions)
    #expect(model.lastConditionContext.location == nil)

    model.prepareApply(profile: profile, mode: .normal)
    #expect(await waitUntil { model.pendingApply != nil })
    #expect(
      model.pendingApply?.preparation.rejectionReasons.contains(.conditionsUnsatisfied) == false
    )
    #expect(model.executePendingApply() == .started)
    #expect(
      await waitUntil {
        model.lastApplyResult != nil && !model.isApplyTransactionInProgress
      }
    )

    #expect(await fixture.adapter.applyCount == 1)
    #expect(model.lastApplyResult?.didExecute == true)
  }

  @Test("closing a window invalidates a late read-only preview preparation")
  func windowCloseInvalidatesLatePreparation() async throws {
    let fixture = try await makeFixture(planBehavior: .stable)
    defer { fixture.cleanup() }
    let model = fixture.model

    model.start()
    #expect(
      await waitUntil {
        model.profiles.count == 1 && !model.isProfileMutationLocked
          && !model.isReadinessRefreshInProgress
      }
    )
    let profile = try #require(model.profiles.first)
    let editor = ProfileEditorModel()
    editor.initialize(profiles: model.profiles, preferredProfileID: profile.id)
    let presentation = TrayPresentationModel(
      model: model,
      locationPermission: LocationPermissionController(
        allowsSystemRequests: false,
        syntheticAuthorizationStatus: .authorized
      ),
      profileEditor: editor
    )

    await fixture.adapter.blockNextPlan()
    presentation.setWorkflowDestination(.applyPreview(profile.id, .normal))
    presentation.beginApplyWorkflow(profileID: profile.id, mode: .normal)
    await fixture.adapter.waitUntilPlanIsBlocked()
    #expect(model.isPreparingApply(for: profile))
    #expect(model.pendingApply == nil)

    presentation.handleWorkflowWindowClose()
    #expect(presentation.workflowDestination == nil)
    #expect(model.pendingApply == nil)

    await fixture.adapter.releaseBlockedPlan()
    #expect(await waitUntil { !model.isPreparingApply(for: profile) })
    #expect(model.pendingApply == nil)
  }

  @Test("closing and immediately reopening the same profile starts a fresh preview")
  func immediateSameProfileReopenStartsFreshPreparation() async throws {
    let fixture = try await makeFixture(planBehavior: .stable)
    defer { fixture.cleanup() }
    let model = fixture.model

    model.start()
    #expect(
      await waitUntil {
        model.profiles.count == 1 && !model.isProfileMutationLocked
          && !model.isReadinessRefreshInProgress
      }
    )
    let profile = try #require(model.profiles.first)
    let editor = ProfileEditorModel()
    editor.initialize(profiles: model.profiles, preferredProfileID: profile.id)
    let presentation = TrayPresentationModel(
      model: model,
      locationPermission: LocationPermissionController(
        allowsSystemRequests: false,
        syntheticAuthorizationStatus: .authorized
      ),
      profileEditor: editor
    )

    await fixture.adapter.blockNextPlan()
    presentation.setWorkflowDestination(.applyPreview(profile.id, .normal))
    presentation.beginApplyWorkflow(profileID: profile.id, mode: .normal)
    await fixture.adapter.waitUntilPlanIsBlocked()
    #expect(model.isPreparingApply(for: profile))

    presentation.handleWorkflowWindowClose()
    #expect(!model.isPreparingApply(for: profile))
    presentation.setWorkflowDestination(.applyPreview(profile.id, .normal))
    presentation.beginApplyWorkflow(profileID: profile.id, mode: .normal)

    #expect(await waitUntil { model.pendingApply?.profile.id == profile.id })
    #expect(presentation.workflowDestination == .applyPreview(profile.id, .normal))

    await fixture.adapter.releaseBlockedPlan()
    for _ in 0..<20 {
      await Task.yield()
    }
    #expect(model.pendingApply?.profile.id == profile.id)
  }

  @Test("reconnecting the saved device re-plans without applying and enables a zero-change review")
  func reviewAfterReconnection() async throws {
    let adapter = ReviewAudioAdapter()
    await adapter.setDevices([])
    let fixture = try await makeFixture(for: adapter, profile: reviewProfile())
    defer { fixture.cleanup() }
    let model = fixture.model
    model.start()
    #expect(
      await waitUntil {
        !model.isProfileMutationLocked && !model.isReadinessRefreshInProgress
          && !model.profiles.isEmpty
      })
    let profile = try #require(model.profiles.first)
    #expect(model.unavailableAudioRolesByProfile[profile.id] == [.output])
    let action = PrimaryApplyActionState(
      profile: profile, readiness: model.readiness(for: profile), normalOperationCount: 0,
      availableOperationCount: 0, canReviewUnavailableAudio: true)
    #expect(action.isEnabled)
    #expect(action.mode == .force)

    model.prepareApply(profile: profile, mode: .force)
    #expect(await waitUntil { model.pendingApply != nil })
    let missing = try #require(model.pendingApply)
    #expect(missing.audioReviews.first?.candidates.isEmpty == true)
    #expect(missing.preparation.operations.isEmpty)
    #expect(!missing.preparation.canExecute)

    await adapter.setDevices(ReviewAudioAdapter.devicesWithSaved)
    model.refreshAudioReview(missing)
    #expect(await waitUntil { model.pendingApply?.id != missing.id })
    let refreshed = try #require(model.pendingApply)
    #expect(refreshed.audioReviews.isEmpty)
    #expect(refreshed.effectiveProfile.settings == profile.settings)
    #expect(refreshed.preparation.operations.map(\.key) == ["defaultOutput"])
    #expect(await adapter.appliedUIDs.isEmpty)
    #expect(
      model.executePendingApply(expectedRequestID: missing.id) == .rejected(.noPendingRequest))
  }

  @Test(
    "a temporary target persists only as a review choice and a partial result can be reviewed again"
  )
  func oneTimeTargetWithPartialResult() async throws {
    let adapter = ReviewAudioAdapter()
    let fixture = try await makeFixture(for: adapter, profile: reviewProfile())
    defer { fixture.cleanup() }
    let model = fixture.model
    model.start()
    #expect(
      await waitUntil {
        !model.isProfileMutationLocked && !model.isReadinessRefreshInProgress
          && !model.profiles.isEmpty
      })
    let profile = try #require(model.profiles.first)
    let editor = ProfileEditorModel()
    editor.initialize(profiles: model.profiles, preferredProfileID: profile.id)
    let presentation = TrayPresentationModel(
      model: model,
      locationPermission: LocationPermissionController(allowsSystemRequests: false),
      profileEditor: editor
    )
    presentation.setWorkflowDestination(.applyPreview(profile.id, .force))
    presentation.beginApplyWorkflow(profileID: profile.id, mode: .force)
    #expect(await waitUntil { model.pendingApply != nil })
    let missing = try #require(model.pendingApply)
    let candidates = try #require(missing.audioReviews.first?.candidates)
    #expect(Set(candidates.map(\.uid)) == ["current-output", "backup-output", "other-output"])
    #expect(candidates.filter { $0.name == "Synthetic speaker" }.count == 2)
    #expect(missing.audioSubstitutions.isEmpty)
    model.chooseAudioDevice("input-only", role: .output, in: missing)
    #expect(!model.isPreparingApply(for: profile))
    #expect(model.pendingApply?.id == missing.id)

    model.chooseAudioDevice("backup-output", role: .output, in: missing)
    #expect(await waitUntil { model.pendingApply?.id != missing.id })
    let replacement = try #require(model.pendingApply)
    #expect(replacement.audioSubstitutions[.output]?.replacementUID == "backup-output")
    #expect(replacement.profile.settings == profile.settings)
    #expect(
      replacement.effectiveProfile.settings.audio.value.defaultOutputUID.value == "backup-output")
    #expect(await adapter.appliedUIDs.isEmpty)

    await adapter.setDevices(ReviewAudioAdapter.devicesWithSaved)
    model.refreshAudioReview(replacement)
    #expect(await waitUntil { model.pendingApply?.id != replacement.id })
    let refreshed = try #require(model.pendingApply)
    #expect(refreshed.audioSubstitutions == replacement.audioSubstitutions)
    presentation.confirmPendingApply(refreshed)
    #expect(await waitUntil { model.lastApplyResult != nil && !model.isApplyTransactionInProgress })

    #expect(await adapter.appliedUIDs == ["backup-output"])
    #expect(model.pendingApply == nil)
    #expect(model.lastApplyVerification?.notVerifiedCount == 0)
    #expect(model.lastApplyResult?.status == .partial)
    for url in [fixture.store.locations.primaryURL, fixture.store.locations.backupURL] {
      let data = try Data(contentsOf: url)
      let decoded = try ProfileJSONCodec().decode(data)
      #expect(decoded.document.profiles.first?.settings == profile.settings)
      #expect(!String(decoding: data, as: UTF8.self).contains("backup-output"))
    }

    let result = try #require(model.lastApplyResult)
    #expect(presentation.canReviewAudioResult(result))
    presentation.reviewAudioResultAgain(result)
    #expect(await waitUntil { model.pendingApply != nil })
    let retry = try #require(model.pendingApply)
    #expect(retry.audioSubstitutions.isEmpty)
    #expect(retry.effectiveProfile.settings == profile.settings)
    #expect(await adapter.appliedUIDs == ["backup-output"])
  }

  @Test("a lost temporary target stops the whole confirmation before any write")
  func lostTemporaryDeviceStopsConfirmation() async throws {
    let adapter = ReviewAudioAdapter()
    let fixture = try await makeFixture(for: adapter, profile: reviewProfile())
    defer { fixture.cleanup() }
    let model = fixture.model
    model.start()
    #expect(
      await waitUntil {
        !model.isProfileMutationLocked && !model.isReadinessRefreshInProgress
          && !model.profiles.isEmpty
      })
    let profile = try #require(model.profiles.first)
    model.prepareApply(profile: profile, mode: .force)
    #expect(await waitUntil { model.pendingApply != nil })
    let missing = try #require(model.pendingApply)
    model.chooseAudioDevice("backup-output", role: .output, in: missing)
    #expect(await waitUntil { model.pendingApply?.id != missing.id })
    let replacement = try #require(model.pendingApply)

    await adapter.setDevices(
      ReviewAudioAdapter.devicesWithSaved.filter { $0.uid != "backup-output" })
    #expect(model.executePendingApply(expectedRequestID: replacement.id) == .started)
    #expect(
      await waitUntil {
        model.pendingApply?.reviewReason == .audioDeviceUnavailable
          && !model.isApplyTransactionInProgress
      })
    let refreshed = try #require(model.pendingApply)
    #expect(refreshed.audioSubstitutions.isEmpty)
    #expect(refreshed.preparation.operations.map(\.key) == ["defaultOutput"])
    #expect(model.lastApplyResult == nil)
    #expect(await adapter.appliedUIDs.isEmpty)
  }

  @Test("cancelling audio review clears the substitute before opening the same profile")
  func cancelTemporaryDeviceReview() async throws {
    let adapter = ReviewAudioAdapter()
    let fixture = try await makeFixture(for: adapter, profile: reviewProfile())
    defer { fixture.cleanup() }
    let model = fixture.model
    model.start()
    #expect(
      await waitUntil {
        !model.isProfileMutationLocked && !model.isReadinessRefreshInProgress
          && !model.profiles.isEmpty
      })
    let profile = try #require(model.profiles.first)
    model.prepareApply(profile: profile, mode: .force)
    #expect(await waitUntil { model.pendingApply != nil })
    let missing = try #require(model.pendingApply)
    model.chooseAudioDevice("backup-output", role: .output, in: missing)
    #expect(await waitUntil { model.pendingApply?.id != missing.id })
    let replacement = try #require(model.pendingApply)
    #expect(replacement.audioSubstitutions[.output]?.replacementUID == "backup-output")

    model.setApplySetting(.audioDefaultOutput, includesChange: false, in: replacement)
    #expect(await waitUntil { model.pendingApply?.id != replacement.id })
    let excluded = try #require(model.pendingApply)
    #expect(excluded.audioSubstitutions == replacement.audioSubstitutions)
    #expect(excluded.audioReviews.isEmpty)
    #expect(excluded.preparation.operations.isEmpty)
    model.setApplySetting(.audioDefaultOutput, includesChange: true, in: excluded)
    #expect(await waitUntil { model.pendingApply?.id != excluded.id })
    let reselected = try #require(model.pendingApply)
    #expect(reselected.audioSubstitutions == replacement.audioSubstitutions)
    #expect(reselected.preparation.operations.map(\.key) == ["defaultOutput"])

    model.cancelPendingApply()
    model.refreshAudioReview(replacement)
    #expect(model.pendingApply == nil)
    #expect(!model.isPreparingApply(for: profile))
    model.prepareApply(profile: profile, mode: .force)
    #expect(await waitUntil { model.pendingApply != nil })
    #expect(model.pendingApply?.audioSubstitutions.isEmpty == true)
    #expect(model.pendingApply?.effectiveProfile.settings == profile.settings)
    #expect(await adapter.appliedUIDs.isEmpty)
  }

  @Test("scoped review rechecks only the chosen microphone and preserves saved values and export")
  func applySelectedMicrophone() async throws {
    let adapter = ReviewAudioAdapter()
    await adapter.setDevices(ReviewAudioAdapter.devicesWithSaved)
    var saved = reviewProfile()
    saved.settings.audio.value.defaultInputUID = .init(value: "input-only")
    let fixture = try await makeFixture(for: adapter, profile: saved)
    defer { fixture.cleanup() }
    let model = fixture.model
    model.start()
    #expect(
      await waitUntil {
        !model.isProfileMutationLocked && !model.isReadinessRefreshInProgress
          && !model.profiles.isEmpty
      })
    let profile = try #require(model.profiles.first)
    let editor = ProfileEditorModel()
    editor.initialize(profiles: model.profiles, preferredProfileID: profile.id)
    model.prepareApply(profile: profile, mode: .force)
    #expect(await waitUntil { model.pendingApply != nil })
    let initial = try #require(model.pendingApply)
    #expect(Set(initial.preparation.operations.map(\.key)) == ["defaultInput", "defaultOutput"])
    #expect(initial.preparation.omissions.map(\.key) == ["outputVolume"])

    model.setApplySetting(.audioDefaultOutput, includesChange: false, in: initial)
    #expect(await waitUntil { model.pendingApply?.id != initial.id })
    let scoped = try #require(model.pendingApply)
    #expect(scoped.reviewID == initial.reviewID)
    #expect(scoped.preparation.operations.map(\.key) == ["defaultInput"])
    #expect(scoped.preparation.omissions.isEmpty)
    #expect(
      scoped.settingExclusions == [
        .audioDefaultOutput: .user, .audioOutputVolume: .requiredDevice(.audioDefaultOutput),
      ])
    #expect(!editor.isDirty)
    #expect(model.operationCountByProfile[profile.id] == 2)
    #expect(await adapter.appliedUIDs.isEmpty)

    await adapter.setCurrentInput("another-input")
    #expect(model.executePendingApply(expectedRequestID: scoped.id) == .started)
    #expect(
      await waitUntil {
        model.pendingApply?.reviewReason == .refreshedSystemState
          && !model.isApplyTransactionInProgress
      })
    let refreshed = try #require(model.pendingApply)
    #expect(refreshed.selection == scoped.selection)
    #expect(refreshed.preparation.operations.map(\.key) == ["defaultInput"])
    #expect(await adapter.appliedUIDs.isEmpty)
    #expect(model.executePendingApply(expectedRequestID: scoped.id) == .rejected(.noPendingRequest))
    #expect(model.executePendingApply(expectedRequestID: refreshed.id) == .started)
    #expect(
      await waitUntil {
        !model.isApplyTransactionInProgress && model.lastApplySummary != nil
      })
    #expect(await adapter.appliedUIDs == ["input-only"])
    #expect(model.lastApplyResult?.itemResults.map(\.key) == ["defaultInput"])
    #expect(model.lastApplyVerification?.notVerifiedCount == 0)
    #expect(model.profiles.first?.settings == profile.settings)

    let codec = ProfileJSONCodec()
    for url in [fixture.store.locations.primaryURL, fixture.store.locations.backupURL] {
      #expect(
        try codec.decode(contentsOf: url).document.profiles.first?.settings == profile.settings)
    }
    let export = fixture.store.locations.directoryURL.appendingPathComponent("export.json")
    #expect(await model.exportProfiles(to: export))
    #expect(
      try codec.decode(contentsOf: export).document.profiles.first?.settings == profile.settings)
  }

  @Test("empty apply selection is blocked and cancellation restores the saved selection")
  func emptySelectionAndCancel() async throws {
    let fixture = try await makeFixture(planBehavior: .stable)
    defer { fixture.cleanup() }
    let model = fixture.model
    model.start()
    #expect(
      await waitUntil {
        !model.isProfileMutationLocked && !model.isReadinessRefreshInProgress
          && !model.profiles.isEmpty
      })
    let profile = try #require(model.profiles.first)
    model.prepareApply(profile: profile, mode: .normal)
    #expect(await waitUntil { model.pendingApply != nil })
    let original = try #require(model.pendingApply)
    model.setApplySetting(.audioOutputVolume, includesChange: false, in: original)
    #expect(await waitUntil { model.pendingApply?.id != original.id })
    let empty = try #require(model.pendingApply)
    #expect(empty.preparation.operations.isEmpty)
    #expect(empty.preparation.includedGroups.isEmpty)
    #expect(!empty.preparation.canExecute)
    #expect(model.executePendingApply(expectedRequestID: empty.id) == .rejected(.noSelectedChanges))
    #expect(await fixture.adapter.applyCount == 0)
    #expect(model.operationCountByProfile[profile.id] == 1)

    model.cancelPendingApply()
    model.prepareApply(profile: profile, mode: .normal)
    #expect(await waitUntil { model.pendingApply != nil })
    let reopened = try #require(model.pendingApply)
    #expect(reopened.reviewID != empty.reviewID)
    #expect(reopened.settingExclusions.isEmpty)
    #expect(reopened.preparation.operations.map(\.key) == ["outputVolume"])
    #expect(await fixture.adapter.applyCount == 0)
  }

  @Test("undo review can be cancelled, reopened from the result, and used once")
  func reviewAndConsumeLastApplyUndo() async throws {
    let adapter = ReviewAudioAdapter()
    let profile = DeskProfile(
      name: "Synthetic undo review",
      settings: .init(audio: .init(value: .init(defaultInputUID: .init(value: "input-only")))))
    let fixture = try await makeFixture(for: adapter, profile: profile)
    defer { fixture.cleanup() }
    let model = fixture.model
    model.start()
    #expect(
      await waitUntil {
        !model.isProfileMutationLocked && !model.isReadinessRefreshInProgress
          && !model.profiles.isEmpty
      })
    let saved = try #require(model.profiles.first)
    model.prepareApply(profile: saved, mode: .normal)
    #expect(await waitUntil { model.pendingApply != nil })
    #expect(model.executePendingApply() == .started)
    #expect(
      await waitUntil {
        model.lastApplyUndoID != nil && !model.isApplyTransactionInProgress
      })
    let firstRecordID = try #require(model.lastApplyUndoID)
    model.reviewLastApplyUndo()
    model.cancelApplyUndoReview()
    #expect(model.applyUndoPresentation == nil)
    #expect(model.lastApplyUndoID == firstRecordID)
    #expect(await adapter.restoredUIDs.isEmpty)

    model.reviewLastApplyUndo()
    #expect(
      await waitUntil {
        if case .review = model.applyUndoPresentation { return true }
        return false
      })
    guard case .review(let plan, false) = model.applyUndoPresentation else {
      Issue.record("Expected a read-only review in the existing result flow")
      return
    }
    #expect(plan.canExecute)
    #expect(await adapter.restoredUIDs.isEmpty)
    model.confirmApplyUndo(plan)
    #expect(await waitUntil { model.lastApplyUndoID == nil && !model.isApplyTransactionInProgress })
    guard case .result(let items) = model.applyUndoPresentation else {
      Issue.record("Expected a separate restore result")
      return
    }
    #expect(items.map(\.outcome) == [.restored])
    #expect(await adapter.restoredUIDs == ["current-input"])
    model.confirmApplyUndo(plan)
    #expect(await adapter.restoredUIDs == ["current-input"])
    #expect(model.profiles.first?.settings == saved.settings)

    let latest = try #require(model.profiles.first)
    model.prepareApply(profile: latest, mode: .normal)
    #expect(await waitUntil { model.pendingApply != nil })
    #expect(model.executePendingApply() == .started)
    #expect(model.applyUndoPresentation == nil)
    #expect(
      await waitUntil {
        model.lastApplyUndoID != nil && !model.isApplyTransactionInProgress
      })
    #expect(model.lastApplyUndoID != firstRecordID)
  }

  private func reviewProfile() -> DeskProfile {
    DeskProfile(
      name: "Synthetic audio review",
      settings: .init(
        audio: .init(
          value: .init(
            defaultOutputUID: .init(value: "saved-output"),
            outputVolume: .init(value: 0.75)))))
  }

  private func makeFixture(
    planBehavior: SequencedApplyAdapter.PlanBehavior,
    conditions: ProfileConditionSet = .init(),
    composed: Bool = false
  ) async throws
    -> ApplyModelFixture<SequencedApplyAdapter>
  {
    let profile = DeskProfile(
      name: "Synthetic apply",
      settings: ProfileSettings(
        audio: SettingGroupConfiguration(
          isIncluded: true,
          value: AudioProfileSettings(
            outputVolume: SettingOption(isIncluded: true, value: 0.2)
          )
        )
      ),
      conditions: conditions
    )
    return try await makeFixture(
      for: SequencedApplyAdapter(planBehavior: planBehavior), profile: profile, composed: composed)
  }

  private func makeFixture<Adapter: SystemSettingsAdapter>(
    for adapter: Adapter,
    profile: DeskProfile,
    composed: Bool = false
  ) async throws -> ApplyModelFixture<Adapter> {
    let identifier = "DeskSetupSwitcherTests.Apply.\(UUID().uuidString)"
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(
      identifier,
      isDirectory: true
    )
    let defaults = try #require(UserDefaults(suiteName: identifier))
    defaults.removePersistentDomain(forName: identifier)
    defaults.set(true, forKey: "launchAtLoginPreferenceCreated")
    defaults.set(false, forKey: "launchAtLoginEnabled")

    let store = ProfileStore(directoryURL: directory)
    _ = try await store.load()
    if composed {
      let preset = SettingPreset(
        name: "Synthetic output", kind: .soundOutput, settings: profile.settings)
      var linked = profile
      linked.settingPresetIDs = [preset.id]
      try await store.replaceAll(
        with: ProfileDocument(
          profiles: [linked], settingPresets: [preset], selectedProfileID: linked.id))
    } else {
      _ = try await store.createProfile(profile, selecting: true)
    }

    let conditionReader = EmptyConditionReader()
    let model = ApplicationModel(
      profileStore: store,
      snapshotCoordinator: SystemSnapshotCoordinator(adapters: [adapter]),
      conditionContextProvider: ConditionContextProvider(
        displayReader: conditionReader,
        audioReader: conditionReader,
        networkReader: conditionReader,
        hardwareReader: conditionReader
      ),
      applyEngine: ApplyEngine(registry: try AdapterRegistry([adapter])),
      diagnosticLog: nil,
      defaults: defaults,
      loginItemService: NoopLoginItemService()
    )
    return ApplyModelFixture(
      model: model,
      store: store,
      adapter: adapter,
      cleanup: {
        defaults.removePersistentDomain(forName: identifier)
        try? FileManager.default.removeItem(at: directory)
      }
    )
  }

  private func waitUntil(_ condition: @MainActor () -> Bool) async -> Bool {
    for _ in 0..<2_000 {
      if condition() { return true }
      await Task.yield()
    }
    return condition()
  }
}

@MainActor
private struct ApplyModelFixture<Adapter: SystemSettingsAdapter> {
  let model: ApplicationModel
  let store: ProfileStore
  let adapter: Adapter
  let cleanup: () -> Void
}

private actor SequencedApplyAdapter: SystemSettingsAdapter {
  enum PlanBehavior: Equatable, Sendable {
    case stable
    case changesOnExecutionPreflight
  }

  nonisolated let group: SettingGroup = .audio
  private let planBehavior: PlanBehavior
  private var planCount = 0
  private(set) var applyCount = 0
  private var shouldBlockNextPlan = false
  private var isPlanBlocked = false
  private var blockedPlanWaiters: [CheckedContinuation<Void, Never>] = []
  private var planReleaseWaiters: [CheckedContinuation<Void, Never>] = []

  init(planBehavior: PlanBehavior) {
    self.planBehavior = planBehavior
  }

  func blockNextPlan() {
    shouldBlockNextPlan = true
  }

  func waitUntilPlanIsBlocked() async {
    guard !isPlanBlocked else { return }
    await withCheckedContinuation { blockedPlanWaiters.append($0) }
  }

  func releaseBlockedPlan() {
    let waiters = planReleaseWaiters
    planReleaseWaiters.removeAll()
    for waiter in waiters {
      waiter.resume()
    }
  }

  func capability() async -> AdapterCapability {
    AdapterCapability(group: group, state: .supported, reason: "Synthetic audio is available.")
  }

  func snapshot() async throws -> AdapterSnapshot {
    AdapterSnapshot(
      group: group,
      capturedAt: Date(timeIntervalSince1970: 0),
      payload: .audio(
        AudioProfileSettings(
          outputVolume: SettingOption(isIncluded: true, value: 0.5)
        )
      ),
      items: [SnapshotItem(key: "outputVolume", label: "Synthetic output volume", state: .storable)]
    )
  }

  func validate(
    _ desired: SettingsPayload,
    against snapshot: AdapterSnapshot
  ) async -> [ValidationIssue] {
    []
  }

  func plan(
    _ desired: SettingsPayload,
    from snapshot: AdapterSnapshot,
    mode: ApplyMode
  ) async throws -> AdapterPlan {
    if shouldBlockNextPlan {
      shouldBlockNextPlan = false
      isPlanBlocked = true
      let waiters = blockedPlanWaiters
      blockedPlanWaiters.removeAll()
      for waiter in waiters {
        waiter.resume()
      }
      await withCheckedContinuation { planReleaseWaiters.append($0) }
      isPlanBlocked = false
    }
    planCount += 1
    let usesChangedRollback =
      planBehavior == .changesOnExecutionPreflight && planCount >= 3
    return AdapterPlan(
      group: group,
      operations: [
        PlannedOperation(
          group: group,
          key: "outputVolume",
          summary: "Change output volume",
          preview: OperationPreview(
            previousValue: usesChangedRollback ? "51%" : "50%",
            desiredValue: "20%"
          ),
          payload: Data([0x20]),
          rollbackPayload: Data([usesChangedRollback ? 0x51 : 0x50])
        )
      ]
    )
  }

  func apply(_ operation: PlannedOperation) async -> OperationResult {
    applyCount += 1
    return OperationResult(
      operationID: operation.id,
      status: .succeeded,
      message: "Synthetic apply succeeded."
    )
  }

  func rollback(_ operation: PlannedOperation) async -> OperationResult {
    OperationResult(
      operationID: operation.id,
      status: .rolledBack,
      message: "Synthetic rollback succeeded."
    )
  }

  func diagnostics() async -> [DiagnosticEntry] { [] }
}

private actor ReviewAudioAdapter: ApplyUndoSupporting {
  nonisolated let group: SettingGroup = .audio
  static let devicesWithoutSaved: [AudioDeviceCatalogEntry] = [
    .init(
      uid: "current-output", name: "Synthetic current", supportsInput: false, supportsOutput: true),
    .init(
      uid: "backup-output", name: "Synthetic speaker", supportsInput: false, supportsOutput: true),
    .init(
      uid: "other-output", name: "Synthetic speaker", supportsInput: false, supportsOutput: true),
    .init(uid: "input-only", name: "Synthetic input", supportsInput: true, supportsOutput: false),
  ]
  static let devicesWithSaved =
    devicesWithoutSaved + [
      .init(
        uid: "saved-output", name: "Synthetic saved", supportsInput: false, supportsOutput: true)
    ]

  private var devices = devicesWithoutSaved
  private var currentUID = "current-output"
  private var currentInputUID = "current-input"
  private(set) var appliedUIDs: [String] = []
  private(set) var restoredUIDs: [String] = []

  func setDevices(_ devices: [AudioDeviceCatalogEntry]) {
    self.devices = devices
  }

  func setCurrentInput(_ uid: String) {
    currentInputUID = uid
  }

  func capability() async -> AdapterCapability {
    .init(group: group, state: .supported, reason: "Synthetic audio")
  }

  func snapshot() async throws -> AdapterSnapshot {
    .init(
      group: group,
      capturedAt: Date(timeIntervalSince1970: 0),
      payload: .audio(
        .init(
          defaultInputUID: .init(value: currentInputUID),
          defaultOutputUID: .init(value: currentUID))),
      items: [],
      audioDeviceCatalog: devices
    )
  }

  func validate(_ desired: SettingsPayload, against snapshot: AdapterSnapshot) async
    -> [ValidationIssue]
  { [] }

  func plan(_ desired: SettingsPayload, from snapshot: AdapterSnapshot, mode: ApplyMode)
    async throws -> AdapterPlan
  {
    guard case .audio(let audio) = desired else { return .init(group: group) }
    var plan = AdapterPlan(group: group)
    if audio.defaultInputUID.isIncluded, let target = audio.defaultInputUID.value,
      target != currentInputUID
    {
      plan.operations.append(
        .init(
          group: group, key: "defaultInput", summary: "Synthetic microphone change",
          payload: Data(target.utf8), rollbackPayload: Data(currentInputUID.utf8)))
    }
    if audio.defaultOutputUID.isIncluded, let target = audio.defaultOutputUID.value {
      if !devices.contains(where: { $0.uid == target && $0.supportsOutput }) {
        plan.omissions.append(
          .init(
            group: group, key: "defaultOutput", status: .unsupported,
            reason: "Synthetic device missing"))
      } else if target != currentUID {
        plan.operations.append(
          .init(
            group: group, key: "defaultOutput", summary: "Synthetic device change",
            payload: Data(target.utf8), rollbackPayload: Data(currentUID.utf8)))
      }
    }
    if audio.outputVolume.isIncluded {
      plan.omissions.append(
        .init(
          group: group, key: "outputVolume", status: .unsupported,
          reason: "Synthetic volume unavailable"))
    }
    return plan
  }

  func apply(_ operation: PlannedOperation) async -> OperationResult {
    let target = String(decoding: operation.payload, as: UTF8.self)
    if operation.key == "defaultInput" {
      currentInputUID = target
    } else {
      currentUID = target
    }
    appliedUIDs.append(target)
    return .init(
      operationID: operation.id, status: .succeeded, message: "Synthetic switch applied",
      undoEvidence: Data(target.utf8))
  }

  func observeForUndo(_ operation: PlannedOperation) async -> ApplyUndoObservation {
    .state(Data((operation.key == "defaultInput" ? currentInputUID : currentUID).utf8))
  }

  func rollback(_ operation: PlannedOperation) async -> OperationResult {
    guard let state = operation.rollbackPayload else {
      return .init(
        operationID: operation.id, status: .rollbackFailed, message: "No synthetic backup")
    }
    let uid = String(decoding: state, as: UTF8.self)
    if operation.key == "defaultInput" {
      currentInputUID = uid
    } else {
      currentUID = uid
    }
    restoredUIDs.append(uid)
    return .init(operationID: operation.id, status: .rolledBack, message: "Synthetic rollback")
  }

  func diagnostics() async -> [DiagnosticEntry] { [] }
}

private actor EmptyConditionReader: ConditionDisplayReading, ConditionAudioReading,
  ConditionNetworkReading, ConditionHardwareReading
{
  func readActiveDisplayIdentities() async throws -> Set<DisplayIdentity> { [] }
  func readAudioFacts() async throws -> ConditionAudioFacts { .init() }
  func readNetworkFacts() async throws -> ConditionNetworkFacts { .init() }
  func readHardwareIdentifiers() async throws -> Set<String> { [] }
}

@MainActor
private final class NoopLoginItemService: LoginItemServicing {
  var status: SMAppService.Status { .notRegistered }
  func register() throws {}
  func unregister() throws {}
}
