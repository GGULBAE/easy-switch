import Foundation
import XCTest

@testable import DeskSetupSystem

#if canImport(DeskSetupCore)
  import DeskSetupCore
#endif

final class AudioAdapterTests: XCTestCase {
  func testUndoRequiresNewReviewAndPreservesAnExternalAudioChange() async throws {
    let api = makeAPI()
    let engine = ApplyEngine(registry: try AdapterRegistry([makeAdapter(api: api)]))
    let result = await engine.apply(profile: undoAudioProfile(), mode: .normal)
    let record = await engine.recordApplyUndo(
      for: result, verifiedIDs: Set(result.preparation.operations.map(\.id)))
    let id = try XCTUnwrap(record)
    let initial = await engine.prepareApplyUndo(recordID: id)
    let approved = try XCTUnwrap(initial)
    XCTAssertEqual(approved.items.count, 4)
    XCTAssertTrue(approved.items.allSatisfy { $0.exclusion == nil })
    api.setVolumeState(.available(value: 0.751, isSettable: true), for: "output-B")
    let before = api.mutations()

    guard case .needsReview(let updated) = await engine.executeApplyUndo(approved) else {
      return XCTFail("An external adjustment requires another review")
    }
    XCTAssertEqual(api.mutations(), before)
    XCTAssertEqual(updated.items.map(\.exclusion), [nil, .relatedChange, .changed, .relatedChange])
    guard case .finished(let restored) = await engine.executeApplyUndo(updated) else {
      return XCTFail("The independent microphone change should restore")
    }
    XCTAssertEqual(
      restored.map(\.outcome),
      [
        .restored, .excluded(.relatedChange), .excluded(.changed), .excluded(.relatedChange),
      ])
    XCTAssertEqual(
      Array(api.mutations().dropFirst(before.count)),
      [
        .setDefaultDevice(role: .input, uid: "input-A")
      ])
    XCTAssertEqual(api.volume(for: "output-B")?.value, 0.751)
    let reused = await engine.executeApplyUndo(updated)
    XCTAssertEqual(reused, .unavailable)
  }

  func testUndoStopsDependentRestoreAfterFailureAndChecksForMissingDevice() async throws {
    let api = makeAPI()
    let engine = ApplyEngine(registry: try AdapterRegistry([makeAdapter(api: api)]))
    let result = await engine.apply(profile: undoAudioProfile(), mode: .normal)
    let record = await engine.recordApplyUndo(
      for: result, verifiedIDs: Set(result.preparation.operations.map(\.id)))
    let id = try XCTUnwrap(record)
    let plan = await engine.prepareApplyUndo(recordID: id)
    let approved = try XCTUnwrap(plan)
    api.setIgnoredMutation(.setOutputMute(deviceUID: "output-B", value: false))
    guard case .finished(let restored) = await engine.executeApplyUndo(approved) else {
      return XCTFail("Expected itemized restore results")
    }
    XCTAssertEqual(
      restored.map(\.outcome),
      [
        .restored, .excluded(.relatedChange), .excluded(.relatedChange), .failed,
      ])
    XCTAssertEqual(api.defaultUID(for: .output), "output-B")

    let next = await engine.apply(profile: undoAudioProfile(), mode: .normal)
    let nextRecord = await engine.recordApplyUndo(
      for: next, verifiedIDs: Set(next.preparation.operations.map(\.id)))
    let nextID = try XCTUnwrap(nextRecord)
    api.removeDevice(uid: "input-A")
    let changed = await engine.prepareApplyUndo(recordID: nextID)
    XCTAssertEqual(changed?.items.first?.exclusion, .unavailable)
    XCTAssertFalse(changed?.canExecute ?? true)
  }

  private func undoAudioProfile() -> DeskProfile {
    DeskProfile(
      name: "Synthetic undo audio",
      settings: .init(
        audio: .init(
          value: .init(
            defaultInputUID: .init(value: "input-B"),
            defaultOutputUID: .init(value: "output-B"),
            outputVolume: .init(value: 0.75), outputMuted: .init(value: true)))))
  }

  func testOneTimeMicrophoneSelectionNeverWritesOrRestoresOtherAudioSettings() async throws {
    let api = makeAPI()
    let adapter = makeAdapter(api: api)
    let engine = ApplyEngine(registry: try AdapterRegistry([adapter]))
    let profile = DeskProfile(
      name: "Synthetic full audio profile",
      settings: .init(
        audio: .init(
          value: .init(
            defaultInputUID: .init(value: "input-B"),
            defaultOutputUID: .init(value: "output-B"),
            inputVolume: .init(value: 0.65),
            outputVolume: .init(value: 0.75),
            outputMuted: .init(value: true)))))
    let initial = await engine.prepare(profile: profile, mode: .normal)
    XCTAssertEqual(initial.operations.count, 5)

    let selection = ApplySettingSelection(excludedSettings: [
      .audioDefaultOutput, .audioInputVolume,
    ])
    XCTAssertEqual(
      selection.exclusions(in: profile.settings),
      [
        .audioDefaultOutput: .user,
        .audioInputVolume: .user,
        .audioOutputVolume: .requiredDevice(.audioDefaultOutput),
        .audioOutputMute: .requiredDevice(.audioDefaultOutput),
      ])
    let projected = selection.project(profile)
    let plan = await engine.prepare(profile: projected, mode: .normal)
    XCTAssertEqual(plan.operations.map(\.key), ["defaultInput"])
    XCTAssertFalse(try XCTUnwrap(plan.operations.first).isFatalOnFailure)
    XCTAssertTrue(plan.omissions.isEmpty)
    XCTAssertTrue(api.mutations().isEmpty)

    let result = await engine.execute(plan)
    XCTAssertTrue(result.didExecute)
    let verified = await engine.prepare(profile: projected, mode: .normal)
    XCTAssertTrue(verified.operations.isEmpty)
    XCTAssertTrue(verified.omissions.isEmpty)
    for operation in plan.operations.reversed() {
      let rollback = await adapter.rollback(operation)
      XCTAssertEqual(rollback.status, .rolledBack)
    }
    XCTAssertEqual(
      api.mutations(),
      [
        .setDefaultDevice(role: .input, uid: "input-B"),
        .setDefaultDevice(role: .input, uid: "input-A"),
      ])
    XCTAssertEqual(api.volume(for: "output-A")?.value, 0.25)
    XCTAssertEqual(api.volume(for: "output-B")?.value, 0.4)
  }

  func testOneTimeInputDeviceExclusionKeepsIndependentOutputControls() async throws {
    let api = makeAPI()
    let engine = ApplyEngine(registry: try AdapterRegistry([makeAdapter(api: api)]))
    let profile = DeskProfile(
      name: "Synthetic independent controls",
      settings: .init(
        audio: .init(
          value: .init(
            defaultInputUID: .init(value: "input-B"),
            defaultOutputUID: .init(isIncluded: false, value: "output-B"),
            inputVolume: .init(value: 0.65),
            outputVolume: .init(value: 0.75),
            outputMuted: .init(value: true)))))
    let selection = ApplySettingSelection(excludedSettings: [.audioDefaultInput])
    XCTAssertEqual(
      selection.exclusions(in: profile.settings),
      [
        .audioDefaultInput: .user, .audioInputVolume: .requiredDevice(.audioDefaultInput),
      ])
    let result = await engine.apply(profile: selection.project(profile), mode: .normal)
    XCTAssertEqual(result.preparation.operations.map(\.key), ["outputVolume", "outputMute"])
    XCTAssertEqual(api.defaultUID(for: .input), "input-A")
    XCTAssertEqual(api.defaultUID(for: .output), "output-A")
    XCTAssertEqual(api.volume(for: "output-A")?.value, 0.75)
    XCTAssertEqual(api.volume(for: "output-B")?.value, 0.4)
    XCTAssertEqual(api.mute(for: "output-A")?.value, true)
    XCTAssertEqual(api.mute(for: "output-B")?.value, false)
    XCTAssertEqual(api.mutations().count, 2)
  }

  func testMuteBothWaysAndFractionalVolumesSurviveReviewApplyAndRollback() async throws {
    for muted in [true, false] {
      let api = makeAPI()
      api.setMuteState(.available(value: !muted, isSettable: true), for: "output-A")
      let adapter = makeAdapter(api: api)
      let engine = ApplyEngine(registry: try AdapterRegistry([adapter]))
      let volume = muted ? 0.0 : 0.30891
      let profile = DeskProfile(
        name: "Audio review",
        settings: .init(
          audio: .init(
            value: .init(
              inputVolume: .init(value: 0.8051),
              outputVolume: .init(value: volume), outputMuted: .init(value: muted)))))
      let codec = ProfileJSONCodec()
      let decoded = try codec.decode(codec.encode(.init(profiles: [profile]))).document.profiles[0]
      let preview = await engine.prepare(profile: decoded, mode: .normal)
      XCTAssertEqual(preview.operations.map(\.key), ["inputVolume", "outputVolume", "outputMute"])
      XCTAssertEqual(
        preview.operations.compactMap(\.preview),
        [
          .init(previousValue: "35%", desiredValue: "80.5%"),
          .init(previousValue: "25%", desiredValue: muted ? "0%" : "30.9%"),
          .init(previousValue: muted ? "Off" : "On", desiredValue: muted ? "On" : "Off"),
        ])
      let excluded = ApplySettingSelection(excludedSettings: [.audioOutputMute]).project(decoded)
      let partial = await engine.prepare(profile: excluded, mode: .normal)
      XCTAssertEqual(partial.operations.map(\.key), ["inputVolume", "outputVolume"])
      XCTAssertTrue(api.mutations().isEmpty)

      let result = await engine.apply(profile: decoded, mode: .normal)
      XCTAssertEqual(api.mute(for: "output-A")?.value, muted)
      XCTAssertEqual(api.volume(for: "output-A")?.value, volume)
      XCTAssertEqual(api.inputVolume(for: "input-A")?.value, 0.8051)
      let match = await engine.prepare(profile: decoded, mode: .normal)
      XCTAssertTrue(match.operations.isEmpty)
      for operation in result.preparation.operations.reversed() {
        let rollback = await adapter.rollback(operation)
        XCTAssertEqual(rollback.status, .rolledBack)
      }
      XCTAssertEqual(api.mute(for: "output-A")?.value, !muted)
      XCTAssertEqual(api.volume(for: "output-A")?.value, 0.25)
      XCTAssertEqual(api.inputVolume(for: "input-A")?.value, 0.35)
    }
  }

  func testEveryAudioSelectionAppliesAndRollsBackOnlyEnabledOptions() async throws {
    let keys = ["defaultInput", "defaultOutput", "inputVolume", "outputVolume", "outputMute"]
    for mode in [ApplyMode.normal, .force] {
      for mask in 0..<32 {
        let api = makeAPI()
        let adapter = makeAdapter(api: api)
        let selected = keys.indices.map { mask & (1 << $0) != 0 }
        var settings = ProfileSettings(
          audio: .init(
            value: .init(
              defaultInputUID: .init(isIncluded: selected[0], value: "input-B"),
              defaultOutputUID: .init(isIncluded: selected[1], value: "output-B"),
              inputVolume: .init(isIncluded: selected[2], value: 0.65),
              outputVolume: .init(isIncluded: selected[3], value: 0.75),
              outputMuted: .init(isIncluded: selected[4], value: true))))
        settings = ProfileApplicabilityNormalizer().normalize(settings)
        let profile = DeskProfile(name: "Synthetic selection", settings: settings)
        let codec = ProfileJSONCodec()
        let imported = try codec.decode(codec.encode(.init(profiles: [profile]))).document.profiles[
          0]
        let engine = ApplyEngine(registry: try AdapterRegistry([adapter]))
        let result = await engine.apply(profile: imported, mode: mode)
        XCTAssertEqual(
          result.preparation.operations.map(\.key),
          keys.indices.compactMap {
            selected[$0] ? keys[$0] : nil
          })
        XCTAssertEqual(api.mutations().count, selected.filter { $0 }.count)
        XCTAssertEqual(api.defaultUID(for: .input), selected[0] ? "input-B" : "input-A")
        XCTAssertEqual(api.defaultUID(for: .output), selected[1] ? "output-B" : "output-A")
        XCTAssertEqual(
          api.inputVolume(for: selected[0] ? "input-B" : "input-A")?.value,
          selected[2] ? 0.65 : (selected[0] ? 0.55 : 0.35))
        XCTAssertEqual(
          api.volume(for: selected[1] ? "output-B" : "output-A")?.value,
          selected[3] ? 0.75 : (selected[1] ? 0.4 : 0.25))
        XCTAssertEqual(api.mute(for: selected[1] ? "output-B" : "output-A")?.value, selected[4])
        for operation in result.preparation.operations.reversed() {
          let rollback = await adapter.rollback(operation)
          XCTAssertEqual(rollback.status, .rolledBack)
        }
        XCTAssertEqual(api.mutations().count, selected.filter { $0 }.count * 2)
        XCTAssertEqual(api.defaultUID(for: .input), "input-A")
        XCTAssertEqual(api.defaultUID(for: .output), "output-A")
        XCTAssertEqual(api.inputVolume(for: "input-A")?.value, 0.35)
        XCTAssertEqual(api.volume(for: "output-A")?.value, 0.25)
        XCTAssertEqual(api.mute(for: "output-A")?.value, false)
      }
    }
  }

  func testExcludedUnavailableDeviceDoesNotBlockSelectedVolume() async throws {
    let api = makeAPI()
    let adapter = makeAdapter(api: api)
    let engine = ApplyEngine(registry: try AdapterRegistry([adapter]))
    let profile = DeskProfile(
      name: "Synthetic disconnected device",
      settings: .init(
        audio: .init(
          value: .init(
            defaultOutputUID: .init(isIncluded: false, value: "disconnected"),
            outputVolume: .init(value: 0.7)))))
    let result = await engine.apply(profile: profile, mode: .normal)
    XCTAssertEqual(result.status, .applied)
    XCTAssertEqual(result.preparation.operations.map(\.key), ["outputVolume"])
    XCTAssertEqual(api.defaultUID(for: .output), "output-A")
    XCTAssertEqual(api.volume(for: "output-A")?.value, 0.7)
  }

  func testSnapshotUsesUIDsAndReportsScopesAndControls() async throws {
    let api = makeAPI()
    let adapter = makeAdapter(api: api)

    let snapshot = try await adapter.snapshot()

    XCTAssertEqual(snapshot.group, .audio)
    XCTAssertEqual(snapshot.capturedAt, Date(timeIntervalSince1970: 1_700_000_000))
    XCTAssertEqual(
      Set(snapshot.items.filter { $0.key.hasPrefix("device:") }.map(\.key)),
      ["device:input-A", "device:input-B", "device:output-A", "device:output-B"]
    )
    XCTAssertEqual(
      snapshot.items.filter { $0.label == "USB Audio" }.count,
      2,
      "Identical presentation names must remain separate UID-backed devices."
    )

    guard case .audio(let settings)? = snapshot.payload else {
      return XCTFail("Expected an audio payload")
    }
    XCTAssertEqual(settings.defaultInputUID.value, "input-A")
    XCTAssertEqual(settings.defaultOutputUID.value, "output-A")
    XCTAssertNil(settings.systemOutputUID.value)
    XCTAssertFalse(settings.systemOutputUID.isIncluded)
    XCTAssertEqual(settings.inputVolume.value, 0.35)
    XCTAssertEqual(settings.outputVolume.value, 0.25)
    XCTAssertEqual(settings.outputMuted.value, false)
    XCTAssertTrue(settings.inputVolume.isIncluded)
    XCTAssertTrue(settings.outputVolume.isIncluded)
    XCTAssertTrue(settings.outputMuted.isIncluded)
    let volumeCatalog = try XCTUnwrap(snapshot.audioVolumeControlCatalog)
    XCTAssertEqual(volumeCatalog.count, 4)
    XCTAssertTrue(
      volumeCatalog.contains {
        $0.role == .input && $0.deviceUID == "input-B" && $0.currentValue == 0.55
          && $0.canApply
      }
    )
    XCTAssertTrue(
      volumeCatalog.contains {
        $0.role == .output && $0.deviceUID == "output-B" && $0.currentValue == 0.4
          && $0.canApply
      }
    )
    let muteCatalog = try XCTUnwrap(snapshot.audioMuteControlCatalog)
    XCTAssertEqual(muteCatalog.count, 2)
    XCTAssertTrue(muteCatalog.allSatisfy { $0.currentValue == false && $0.canApply })
    XCTAssertTrue(snapshot.items.contains { $0.key == "outputMute" && $0.state == .storable })
    XCTAssertFalse(snapshot.items.contains { $0.key == "systemOutput" })
    XCTAssertTrue(api.mutations().isEmpty)

    let capability = await adapter.capability()
    XCTAssertEqual(capability.state, .supported)
  }

  func testProfileApplyIncludesOutputMuteButNotLegacySystemOutput() async throws {
    for mode in [ApplyMode.normal, .force] {
      let api = makeAPI()
      let adapter = makeAdapter(api: api)
      let engine = ApplyEngine(registry: try AdapterRegistry([adapter]))
      let profile = DeskProfile(
        name: "Synthetic five audio options",
        settings: .init(
          audio: .init(
            value: .init(
              defaultInputUID: .init(value: "input-B"),
              defaultOutputUID: .init(value: "output-B"),
              systemOutputUID: .init(value: "output-B"),
              inputVolume: .init(value: 0.65),
              outputVolume: .init(value: 0.75),
              outputMuted: .init(value: true)
            )))
      )
      let result = await engine.apply(profile: profile, mode: mode)
      XCTAssertEqual(result.status, .applied)
      XCTAssertEqual(
        result.preparation.operations.map(\.key),
        [
          "defaultInput", "defaultOutput", "inputVolume", "outputVolume", "outputMute",
        ])
      XCTAssertEqual(api.defaultUID(for: .systemOutput), "output-A")
      XCTAssertEqual(api.mute(for: "output-B")?.value, true)
      XCTAssertEqual(api.mute(for: "output-A")?.value, false)
      XCTAssertEqual(api.inputVolume(for: "input-B")?.value, 0.65)
      XCTAssertEqual(api.volume(for: "output-B")?.value, 0.75)
    }
  }

  func testUnsupportedMuteCaptureDoesNotInventAnUnmutedValue() async throws {
    let api = makeAPI()
    api.setMuteState(.unsupported, for: "output-A")
    let snapshot = try await makeAdapter(api: api).snapshot()
    guard case .audio(let settings)? = snapshot.payload else {
      return XCTFail("Expected an audio payload")
    }
    XCTAssertNil(settings.outputMuted.value)
    XCTAssertFalse(settings.outputMuted.isIncluded)
    XCTAssertEqual(settings.outputVolume.value, 0.25)
    XCTAssertTrue(snapshot.items.contains { $0.key == "outputMute" && $0.state == .unsupported })
    XCTAssertTrue(
      snapshot.audioMuteControlCatalog?.contains {
        $0.deviceUID == "output-A" && !$0.canApply && $0.currentValue == nil
      } == true)
    XCTAssertTrue(api.mutations().isEmpty)
  }

  func testUnsupportedMuteBlocksNormalButAllowsAvailableVolumeInForceMode() async throws {
    let api = makeAPI()
    api.setMuteState(.unsupported, for: "output-A")
    let engine = ApplyEngine(registry: try AdapterRegistry([makeAdapter(api: api)]))
    let profile = DeskProfile(
      name: "Synthetic unsupported mute",
      settings: .init(
        audio: .init(
          value: .init(
            outputVolume: .init(value: 0.75), outputMuted: .init(value: true)
          ))))
    let normal = await engine.apply(profile: profile, mode: .normal)
    XCTAssertFalse(normal.didExecute)
    XCTAssertTrue(api.mutations().isEmpty)
    let force = await engine.apply(profile: profile, mode: .force)
    XCTAssertTrue(force.didExecute)
    XCTAssertEqual(force.preparation.operations.map(\.key), ["outputVolume"])
    XCTAssertEqual(force.preparation.omissions.map(\.key), ["outputMute"])
    XCTAssertEqual(api.volume(for: "output-A")?.value, 0.75)
    XCTAssertEqual(api.mutations(), [.setOutputVolume(deviceUID: "output-A", value: 0.75)])
  }

  func testProfileWithoutSavedMuteDoesNotUnmuteCurrentOutput() async throws {
    let api = makeAPI()
    api.setMuteState(.available(value: true, isSettable: true), for: "output-A")
    let engine = ApplyEngine(registry: try AdapterRegistry([makeAdapter(api: api)]))
    let profile = DeskProfile(
      name: "Synthetic volume only",
      settings: .init(
        audio: .init(value: .init(outputVolume: .init(value: 0.75)))))
    let result = await engine.apply(profile: profile, mode: .normal)
    XCTAssertTrue(result.didExecute)
    XCTAssertEqual(result.preparation.operations.map(\.key), ["outputVolume"])
    XCTAssertEqual(api.mute(for: "output-A")?.value, true)
  }

  func testPlansTypedUIDOperationsAndApplyRollbackRoundTrip() async throws {
    let api = makeAPI()
    let adapter = makeAdapter(api: api)
    let snapshot = try await adapter.snapshot()
    let desired = AudioProfileSettings(
      defaultInputUID: .init(isIncluded: true, value: "input-B"),
      defaultOutputUID: .init(isIncluded: true, value: "output-B"),
      systemOutputUID: .init(isIncluded: true, value: "output-B"),
      inputVolume: .init(isIncluded: true, value: 0.65),
      outputVolume: .init(isIncluded: true, value: 0.75),
      outputMuted: .init(isIncluded: true, value: true)
    )

    let issues = await adapter.validate(.audio(desired), against: snapshot)
    XCTAssertFalse(issues.contains(where: \.isFatal))
    let plan = try await adapter.plan(.audio(desired), from: snapshot, mode: .force)

    XCTAssertEqual(
      plan.operations.map(\.key),
      [
        "defaultInput", "defaultOutput", "systemOutput", "inputVolume", "outputVolume",
        "outputMute",
      ]
    )
    XCTAssertTrue(plan.omissions.isEmpty)
    let volumeOperation = try XCTUnwrap(
      plan.operations.first(where: { $0.key == "outputVolume" })
    )
    XCTAssertEqual(volumeOperation.preview?.previousValue, "40%")
    XCTAssertEqual(volumeOperation.preview?.desiredValue, "75%")
    let inputOperation = try XCTUnwrap(
      plan.operations.first(where: { $0.key == "defaultInput" })
    )
    XCTAssertTrue(inputOperation.preview?.previousValue.contains("Built-in Audio") == true)
    XCTAssertTrue(inputOperation.preview?.desiredValue.contains("USB Microphone") == true)
    XCTAssertEqual(
      try JSONDecoder().decode(
        AudioOperationCommand.self,
        from: try XCTUnwrap(volumeOperation.rollbackPayload)
      ),
      .setOutputVolume(deviceUID: "output-B", value: 0.4)
    )

    for operation in plan.operations {
      let result = await adapter.apply(operation)
      XCTAssertEqual(result.status, .succeeded)
    }
    XCTAssertEqual(api.defaultUID(for: .input), "input-B")
    XCTAssertEqual(api.defaultUID(for: .output), "output-B")
    XCTAssertEqual(api.defaultUID(for: .systemOutput), "output-B")
    XCTAssertEqual(api.inputVolume(for: "input-B")?.value, 0.65)
    XCTAssertEqual(api.volume(for: "output-B")?.value, 0.75)
    XCTAssertEqual(api.mute(for: "output-B")?.value, true)

    for operation in plan.operations.reversed() {
      let result = await adapter.rollback(operation)
      XCTAssertEqual(result.status, .rolledBack)
    }
    XCTAssertEqual(api.defaultUID(for: .input), "input-A")
    XCTAssertEqual(api.defaultUID(for: .output), "output-A")
    XCTAssertEqual(api.defaultUID(for: .systemOutput), "output-A")
    XCTAssertEqual(api.inputVolume(for: "input-B")?.value, 0.55)
    XCTAssertEqual(api.volume(for: "output-B")?.value, 0.4)
    XCTAssertEqual(api.mute(for: "output-B")?.value, false)
  }

  func testUnsupportedIncludedControlsProduceExplicitFailuresAndOmissions() async throws {
    let api = makeAPI()
    api.setInputVolumeState(.unsupported, for: "input-A")
    api.setVolumeState(.unsupported, for: "output-A")
    api.setMuteState(.unsupported, for: "output-A")
    let adapter = makeAdapter(api: api)
    let snapshot = try await adapter.snapshot()
    let desired = AudioProfileSettings(
      inputVolume: .init(isIncluded: true, value: 0.5),
      outputVolume: .init(isIncluded: true, value: 0.5),
      outputMuted: .init(isIncluded: true, value: true)
    )

    let issues = await adapter.validate(.audio(desired), against: snapshot)
    let plan = try await adapter.plan(.audio(desired), from: snapshot, mode: .force)

    XCTAssertEqual(Set(issues.map(\.key)), ["inputVolume", "outputVolume", "outputMute"])
    XCTAssertFalse(issues.contains(where: \.isFatal))
    XCTAssertTrue(plan.operations.isEmpty)
    XCTAssertEqual(Set(plan.omissions.map(\.key)), ["inputVolume", "outputVolume", "outputMute"])
    XCTAssertTrue(plan.omissions.allSatisfy { $0.status == .unsupported })
  }

  func testNoOpsAreNotPlannedOrReportedUnavailable() async throws {
    let api = makeAPI()
    let adapter = makeAdapter(api: api)
    let snapshot = try await adapter.snapshot()
    let desired = AudioProfileSettings(
      defaultInputUID: .init(isIncluded: true, value: "input-A"),
      defaultOutputUID: .init(isIncluded: true, value: "output-A"),
      systemOutputUID: .init(isIncluded: true, value: "output-A"),
      inputVolume: .init(isIncluded: true, value: 0.35),
      outputVolume: .init(isIncluded: true, value: 0.25),
      outputMuted: .init(isIncluded: true, value: false)
    )

    let issues = await adapter.validate(.audio(desired), against: snapshot)
    let plan = try await adapter.plan(.audio(desired), from: snapshot, mode: .normal)

    XCTAssertTrue(issues.isEmpty)
    XCTAssertTrue(plan.operations.isEmpty)
    XCTAssertTrue(plan.omissions.isEmpty)
    XCTAssertTrue(api.mutations().isEmpty)
  }

  func testAlreadySatisfiedReadOnlyControlsDoNotProduceOperationsOrOmissions() async throws {
    let api = makeAPI()
    api.setInputVolumeState(.available(value: 0.35, isSettable: false), for: "input-A")
    api.setVolumeState(.available(value: 0.25, isSettable: false), for: "output-A")
    api.setMuteState(.available(value: false, isSettable: false), for: "output-A")
    let adapter = makeAdapter(api: api)
    let snapshot = try await adapter.snapshot()
    let desired = AudioProfileSettings(
      inputVolume: .init(value: 0.35),
      outputVolume: .init(value: 0.25),
      outputMuted: .init(value: false)
    )

    let issues = await adapter.validate(.audio(desired), against: snapshot)
    let plan = try await adapter.plan(.audio(desired), from: snapshot, mode: .normal)

    XCTAssertTrue(issues.isEmpty)
    XCTAssertTrue(plan.operations.isEmpty)
    XCTAssertTrue(plan.omissions.isEmpty)
    XCTAssertTrue(api.mutations().isEmpty)
  }

  func testValidationUsesUIDAndRequiredScopeRatherThanName() async throws {
    let api = makeAPI()
    let adapter = makeAdapter(api: api)
    let snapshot = try await adapter.snapshot()
    let desired = AudioProfileSettings(
      defaultInputUID: .init(isIncluded: true, value: "output-B"),
      defaultOutputUID: .init(isIncluded: true, value: "missing")
    )

    let issues = await adapter.validate(.audio(desired), against: snapshot)

    XCTAssertEqual(Set(issues.map(\.key)), ["defaultInput", "defaultOutput"])
    XCTAssertFalse(issues.contains(where: \.isFatal))
    let plan = try await adapter.plan(.audio(desired), from: snapshot, mode: .force)
    XCTAssertTrue(plan.operations.isEmpty)
    XCTAssertEqual(Set(plan.omissions.map(\.key)), ["defaultInput", "defaultOutput"])
  }

  func testApplyFailsWithoutCallingReadOnlyControlSetter() async throws {
    let api = makeAPI()
    api.setVolumeState(.available(value: 0.25, isSettable: false), for: "output-A")
    let adapter = makeAdapter(api: api)
    let payload = try JSONEncoder().encode(
      AudioOperationCommand.setOutputVolume(deviceUID: "output-A", value: 0.8)
    )
    let operation = PlannedOperation(
      group: .audio,
      key: "outputVolume",
      summary: "Synthetic read-only test",
      payload: payload
    )

    let result = await adapter.apply(operation)

    XCTAssertEqual(result.status, .failed)
    XCTAssertEqual(api.volume(for: "output-A")?.value, 0.25)
    XCTAssertTrue(api.mutations().isEmpty)
  }

  func testDeviceSwitchPlansBeforeVolumeAndResolvesTheNewDeviceControl() async throws {
    let api = makeAPI()
    let adapter = makeAdapter(api: api)
    let snapshot = try await adapter.snapshot()
    let desired = AudioProfileSettings(
      defaultOutputUID: .init(value: "output-B"),
      outputVolume: .init(value: 0.8)
    )

    let plan = try await adapter.plan(.audio(desired), from: snapshot, mode: .normal)
    let commands = try plan.operations.map {
      try JSONDecoder().decode(AudioOperationCommand.self, from: $0.payload)
    }

    XCTAssertEqual(
      commands,
      [
        .setDefaultDevice(role: .output, uid: "output-B"),
        .setOutputVolume(deviceUID: "output-B", value: 0.8),
      ]
    )
    for operation in plan.operations {
      let result = await adapter.apply(operation)
      XCTAssertEqual(result.status, .succeeded)
    }
    XCTAssertEqual(
      api.mutations(),
      [
        .setDefaultDevice(role: .output, uid: "output-B"),
        .setOutputVolume(deviceUID: "output-B", value: 0.8),
      ]
    )
  }

  func testDeviceSwitchCannotSilentlyDropReadOnlyTargetVolume() async throws {
    let api = makeAPI()
    api.setVolumeState(.available(value: 0.4, isSettable: false), for: "output-B")
    let adapter = makeAdapter(api: api)
    let snapshot = try await adapter.snapshot()
    let desired = AudioProfileSettings(
      defaultOutputUID: .init(value: "output-B"),
      outputVolume: .init(value: 0.8)
    )

    let issues = await adapter.validate(.audio(desired), against: snapshot)
    let plan = try await adapter.plan(.audio(desired), from: snapshot, mode: .normal)

    XCTAssertTrue(issues.contains { $0.key == "outputVolume" && !$0.isFatal })
    XCTAssertEqual(plan.operations.map(\.key), ["defaultOutput"])
    XCTAssertEqual(plan.omissions.map(\.key), ["outputVolume"])
    XCTAssertEqual(plan.omissions.first?.status, .unsupported)
  }

  func testReadBackMismatchAndHotPlugFailClosed() async throws {
    let mismatchAPI = makeAPI()
    mismatchAPI.setIgnoredMutation(.setOutputVolume(deviceUID: "output-A", value: 0.9))
    let mismatchAdapter = makeAdapter(api: mismatchAPI)
    let mismatchSnapshot = try await mismatchAdapter.snapshot()
    let mismatchPlan = try await mismatchAdapter.plan(
      .audio(.init(outputVolume: .init(value: 0.9))),
      from: mismatchSnapshot,
      mode: .normal
    )
    let mismatchOperation = try XCTUnwrap(mismatchPlan.operations.first)

    let mismatchResult = await mismatchAdapter.apply(mismatchOperation)
    XCTAssertEqual(mismatchResult.status, .failed)

    let hotPlugAPI = makeAPI()
    let hotPlugAdapter = makeAdapter(api: hotPlugAPI)
    let hotPlugSnapshot = try await hotPlugAdapter.snapshot()
    let hotPlugPlan = try await hotPlugAdapter.plan(
      .audio(.init(defaultOutputUID: .init(value: "output-B"))),
      from: hotPlugSnapshot,
      mode: .normal
    )
    hotPlugAPI.removeDevice(uid: "output-B")

    let hotPlugOperation = try XCTUnwrap(hotPlugPlan.operations.first)
    let hotPlugResult = await hotPlugAdapter.apply(hotPlugOperation)
    XCTAssertEqual(hotPlugResult.status, .failed)
  }

  func testMissingInputInAReviewLeavesIndependentOutputAvailable() async throws {
    let api = makeAPI()
    let engine = ApplyEngine(registry: try AdapterRegistry([makeAdapter(api: api)]))
    let profile = DeskProfile(
      name: "Synthetic missing input",
      settings: .init(
        audio: .init(
          value: .init(
            defaultInputUID: .init(value: "missing"),
            inputVolume: .init(value: 0.65),
            outputVolume: .init(value: 0.75)))))
    let normal = await engine.prepare(profile: profile, mode: .normal)
    XCTAssertFalse(normal.canExecute)
    let available = await engine.prepare(profile: profile, mode: .force)
    XCTAssertTrue(available.canExecute)
    XCTAssertEqual(available.operations.map(\.key), ["outputVolume"])
    XCTAssertEqual(Set(available.omissions.map(\.key)), ["defaultInput", "inputVolume"])
    XCTAssertTrue(api.mutations().isEmpty)
  }

  func testReplacementChecksVolumeAndMuteOnTheSelectedDevice() async throws {
    let api = makeAPI()
    api.setMuteState(.unsupported, for: "output-B")
    let engine = ApplyEngine(registry: try AdapterRegistry([makeAdapter(api: api)]))
    let original = DeskProfile(
      name: "Synthetic replacement output",
      settings: .init(
        audio: .init(
          value: .init(
            defaultOutputUID: .init(value: "disconnected"),
            outputVolume: .init(value: 0.75),
            outputMuted: .init(value: true)))))
    let replacement = original.replacingAudioDevices([
      .output: AudioDeviceSubstitution(savedUID: "disconnected", replacementUID: "output-B")
    ])
    let preparation = await engine.prepare(profile: replacement, mode: .force)
    XCTAssertEqual(preparation.operations.map(\.key), ["defaultOutput", "outputVolume"])
    XCTAssertEqual(preparation.omissions.map(\.key), ["outputMute"])
    let result = await engine.execute(preparation)
    XCTAssertTrue(result.didExecute)
    XCTAssertTrue(
      result.itemResults.contains { $0.key == "outputMute" && $0.status == .unsupported })
    XCTAssertEqual(
      api.mutations(),
      [
        .setDefaultDevice(role: .output, uid: "output-B"),
        .setOutputVolume(deviceUID: "output-B", value: 0.75),
      ])
    XCTAssertEqual(original.settings.audio.value.defaultOutputUID.value, "disconnected")
  }

  func testDependentControlsNeverWriteAfterDeviceSwitchFails() async throws {
    let api = makeAPI()
    api.setIgnoredMutation(.setDefaultDevice(role: .output, uid: "output-B"))
    let engine = ApplyEngine(registry: try AdapterRegistry([makeAdapter(api: api)]))
    let profile = DeskProfile(
      name: "Synthetic failed device switch",
      settings: .init(
        audio: .init(
          value: .init(
            defaultOutputUID: .init(value: "output-B"),
            outputVolume: .init(value: 0.75),
            outputMuted: .init(value: true)))))
    let result = await engine.apply(profile: profile, mode: .force)
    XCTAssertEqual(
      api.mutations(),
      [
        .setDefaultDevice(role: .output, uid: "output-B"),
        .setDefaultDevice(role: .output, uid: "output-A"),
      ])
    XCTAssertEqual(
      result.itemResults.filter { $0.status == .skipped }.map(\.key),
      ["outputVolume", "outputMute"])
  }

  func testUnavailableRollbackTargetOmitsTheSwitchAndDependentControls() async throws {
    let api = makeAPI()
    api.removeDevice(uid: "output-A")
    let engine = ApplyEngine(registry: try AdapterRegistry([makeAdapter(api: api)]))
    let profile = DeskProfile(
      name: "Synthetic unavailable rollback",
      settings: .init(
        audio: .init(
          value: .init(
            defaultOutputUID: .init(value: "output-B"),
            outputVolume: .init(value: 0.75),
            outputMuted: .init(value: true)))))
    let preparation = await engine.prepare(profile: profile, mode: .force)
    XCTAssertFalse(preparation.canExecute)
    XCTAssertEqual(
      Set(preparation.omissions.map(\.key)), ["defaultOutput", "outputVolume", "outputMute"])
    XCTAssertTrue(api.mutations().isEmpty)
  }

  private func makeAdapter(api: MockAudioSystemAPI) -> CoreAudioAdapter {
    CoreAudioAdapter(
      api: api,
      now: { Date(timeIntervalSince1970: 1_700_000_000) }
    )
  }

  private func makeAPI() -> MockAudioSystemAPI {
    MockAudioSystemAPI(
      devices: [
        AudioDeviceDescriptor(
          uid: "input-A",
          name: "Built-in Audio",
          supportsInput: true,
          supportsOutput: false
        ),
        AudioDeviceDescriptor(
          uid: "output-A",
          name: "USB Audio",
          supportsInput: false,
          supportsOutput: true
        ),
        AudioDeviceDescriptor(
          uid: "input-B",
          name: "USB Microphone",
          supportsInput: true,
          supportsOutput: false
        ),
        AudioDeviceDescriptor(
          uid: "output-B",
          name: "USB Audio",
          supportsInput: false,
          supportsOutput: true
        ),
      ],
      defaults: [
        .input: "input-A",
        .output: "output-A",
        .systemOutput: "output-A",
      ],
      inputVolumes: [
        "input-A": .available(value: 0.35, isSettable: true),
        "input-B": .available(value: 0.55, isSettable: true),
      ],
      volumes: [
        "output-A": .available(value: 0.25, isSettable: true),
        "output-B": .available(value: 0.4, isSettable: true),
      ],
      mutes: [
        "output-A": .available(value: false, isSettable: true),
        "output-B": .available(value: false, isSettable: true),
      ]
    )
  }
}

final class MockAudioSystemAPI: AudioSystemAPI, @unchecked Sendable {
  private let lock = NSLock()
  private var deviceValues: [AudioDeviceDescriptor]
  private var defaultValues: [AudioDefaultDeviceRole: String]
  private var inputVolumeValues: [String: AudioControlState<Double>]
  private var volumeValues: [String: AudioControlState<Double>]
  private var muteValues: [String: AudioControlState<Bool>]
  private var mutationValues: [AudioOperationCommand] = []
  private var ignoredMutation: AudioOperationCommand?

  init(
    devices: [AudioDeviceDescriptor],
    defaults: [AudioDefaultDeviceRole: String],
    inputVolumes: [String: AudioControlState<Double>],
    volumes: [String: AudioControlState<Double>],
    mutes: [String: AudioControlState<Bool>]
  ) {
    deviceValues = devices
    defaultValues = defaults
    inputVolumeValues = inputVolumes
    volumeValues = volumes
    muteValues = mutes
  }

  func devices() throws -> [AudioDeviceDescriptor] {
    withLock { deviceValues }
  }

  func defaultDeviceUID(for role: AudioDefaultDeviceRole) throws -> String? {
    withLock { defaultValues[role] }
  }

  func outputVolume(forDeviceUID uid: String) throws -> AudioControlState<Double> {
    try withLock {
      guard deviceValues.contains(where: { $0.uid == uid && $0.supportsOutput }) else {
        throw AudioSystemError.deviceNotFound(uid: uid)
      }
      return volumeValues[uid] ?? .unsupported
    }
  }

  func inputVolume(forDeviceUID uid: String) throws -> AudioControlState<Double> {
    try withLock {
      guard deviceValues.contains(where: { $0.uid == uid && $0.supportsInput }) else {
        throw AudioSystemError.deviceNotFound(uid: uid)
      }
      return inputVolumeValues[uid] ?? .unsupported
    }
  }

  func outputMute(forDeviceUID uid: String) throws -> AudioControlState<Bool> {
    try withLock {
      guard deviceValues.contains(where: { $0.uid == uid && $0.supportsOutput }) else {
        throw AudioSystemError.deviceNotFound(uid: uid)
      }
      return muteValues[uid] ?? .unsupported
    }
  }

  func setDefaultDeviceUID(_ uid: String, for role: AudioDefaultDeviceRole) throws {
    try withLock {
      guard let device = deviceValues.first(where: { $0.uid == uid }) else {
        throw AudioSystemError.deviceNotFound(uid: uid)
      }
      let supported = role == .input ? device.supportsInput : device.supportsOutput
      guard supported else {
        throw AudioSystemError.deviceHasWrongScope(uid: uid, role: role)
      }
      let command = AudioOperationCommand.setDefaultDevice(role: role, uid: uid)
      if ignoredMutation == command {
        mutationValues.append(command)
        return
      }
      defaultValues[role] = uid
      mutationValues.append(command)
    }
  }

  func setOutputVolume(_ value: Double, forDeviceUID uid: String) throws {
    try withLock {
      guard value.isFinite, (0.0...1.0).contains(value) else {
        throw AudioSystemError.invalidVolume(value)
      }
      switch volumeValues[uid] ?? .unsupported {
      case .available(_, true):
        let command = AudioOperationCommand.setOutputVolume(deviceUID: uid, value: value)
        if ignoredMutation == command {
          mutationValues.append(command)
          return
        }
        volumeValues[uid] = .available(value: value, isSettable: true)
        mutationValues.append(command)
      case .available(_, false):
        throw AudioSystemError.controlNotSettable(uid: uid, key: "volume")
      case .unsupported:
        throw AudioSystemError.unsupportedControl(uid: uid, key: "volume")
      case .unreadable:
        throw AudioSystemError.malformedProperty("volume")
      }
    }
  }

  func setInputVolume(_ value: Double, forDeviceUID uid: String) throws {
    try withLock {
      guard value.isFinite, (0.0...1.0).contains(value) else {
        throw AudioSystemError.invalidVolume(value)
      }
      switch inputVolumeValues[uid] ?? .unsupported {
      case .available(_, true):
        let command = AudioOperationCommand.setInputVolume(deviceUID: uid, value: value)
        if ignoredMutation == command {
          mutationValues.append(command)
          return
        }
        inputVolumeValues[uid] = .available(value: value, isSettable: true)
        mutationValues.append(command)
      case .available(_, false):
        throw AudioSystemError.controlNotSettable(uid: uid, key: "input volume")
      case .unsupported:
        throw AudioSystemError.unsupportedControl(uid: uid, key: "input volume")
      case .unreadable:
        throw AudioSystemError.malformedProperty("input volume")
      }
    }
  }

  func setOutputMute(_ value: Bool, forDeviceUID uid: String) throws {
    try withLock {
      switch muteValues[uid] ?? .unsupported {
      case .available(_, true):
        let command = AudioOperationCommand.setOutputMute(deviceUID: uid, value: value)
        if ignoredMutation != command {
          muteValues[uid] = .available(value: value, isSettable: true)
        }
        mutationValues.append(command)
      case .available(_, false):
        throw AudioSystemError.controlNotSettable(uid: uid, key: "mute")
      case .unsupported:
        throw AudioSystemError.unsupportedControl(uid: uid, key: "mute")
      case .unreadable:
        throw AudioSystemError.malformedProperty("mute")
      }
    }
  }

  func defaultUID(for role: AudioDefaultDeviceRole) -> String? {
    withLock { defaultValues[role] }
  }

  func volume(for uid: String) -> AudioControlState<Double>? {
    withLock { volumeValues[uid] }
  }

  func inputVolume(for uid: String) -> AudioControlState<Double>? {
    withLock { inputVolumeValues[uid] }
  }

  func mute(for uid: String) -> AudioControlState<Bool>? {
    withLock { muteValues[uid] }
  }

  func mutations() -> [AudioOperationCommand] {
    withLock { mutationValues }
  }

  func setVolumeState(_ state: AudioControlState<Double>, for uid: String) {
    withLock { volumeValues[uid] = state }
  }

  func setInputVolumeState(_ state: AudioControlState<Double>, for uid: String) {
    withLock { inputVolumeValues[uid] = state }
  }

  func setMuteState(_ state: AudioControlState<Bool>, for uid: String) {
    withLock { muteValues[uid] = state }
  }

  func setIgnoredMutation(_ command: AudioOperationCommand?) {
    withLock { ignoredMutation = command }
  }

  func removeDevice(uid: String) {
    withLock { deviceValues.removeAll { $0.uid == uid } }
  }

  private func withLock<T>(_ body: () throws -> T) rethrows -> T {
    lock.lock()
    defer { lock.unlock() }
    return try body()
  }
}
