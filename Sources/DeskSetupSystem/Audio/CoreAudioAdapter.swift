import Foundation

#if canImport(DeskSetupCore)
  import DeskSetupCore
#endif

public struct CoreAudioAdapter: ApplyUndoSupporting {
  public let group: SettingGroup = .audio

  private let api: any AudioSystemAPI
  private let now: @Sendable () -> Date

  public init(
    api: any AudioSystemAPI = CoreAudioSystemAPI(),
    now: @escaping @Sendable () -> Date = { Date() }
  ) {
    self.api = api
    self.now = now
  }

  public func capability() async -> AdapterCapability {
    do {
      let devices = try api.devices()
      return AdapterCapability(
        group: group,
        state: .supported,
        reason: "Core Audio reported \(devices.count) device(s)."
      )
    } catch {
      return AdapterCapability(
        group: group,
        state: .temporarilyUnavailable,
        reason: "Core Audio device discovery is currently unavailable."
      )
    }
  }

  public func snapshot() async throws -> AdapterSnapshot {
    let devices = try api.devices()
    var items = devices.map(deviceItem)

    let defaultInputUID = readDefaultDevice(
      role: .input,
      devices: devices,
      items: &items
    )
    let defaultOutputUID = readDefaultDevice(
      role: .output,
      devices: devices,
      items: &items
    )
    var inputVolume = SettingOption<Double?>(isIncluded: false, value: nil)
    var outputVolume = SettingOption<Double?>(isIncluded: false, value: nil)
    var outputMuted = SettingOption<Bool?>(isIncluded: false, value: nil)
    if let defaultInputUID {
      inputVolume = readInputVolume(deviceUID: defaultInputUID, items: &items)
    } else {
      items.append(
        SnapshotItem(
          key: "inputVolume",
          label: "Input volume",
          state: .unreadable,
          detail: "No default input device is available."
        )
      )
    }
    if let defaultOutputUID {
      outputVolume = readVolume(deviceUID: defaultOutputUID, items: &items)
      outputMuted = readMute(deviceUID: defaultOutputUID, items: &items)
    } else {
      items.append(
        SnapshotItem(
          key: "outputVolume",
          label: "Output volume",
          state: .unreadable,
          detail: "No default output device is available."
        )
      )

    }

    let settings = AudioProfileSettings(
      defaultInputUID: SettingOption(
        isIncluded: defaultInputUID != nil,
        value: defaultInputUID
      ),
      defaultOutputUID: SettingOption(
        isIncluded: defaultOutputUID != nil,
        value: defaultOutputUID
      ),
      systemOutputUID: SettingOption(isIncluded: false, value: nil),
      inputVolume: inputVolume,
      outputVolume: outputVolume,
      outputMuted: outputMuted
    )
    return AdapterSnapshot(
      group: group,
      capturedAt: now(),
      payload: .audio(settings),
      items: items,
      audioDeviceCatalog: devices.map {
        AudioDeviceCatalogEntry(
          uid: $0.uid,
          name: $0.name,
          supportsInput: $0.supportsInput,
          supportsOutput: $0.supportsOutput
        )
      },
      audioVolumeControlCatalog: volumeControlCatalog(for: devices),
      audioMuteControlCatalog: muteControlCatalog(for: devices)
    )
  }

  public func validate(
    _ desired: SettingsPayload,
    against snapshot: AdapterSnapshot
  ) async -> [ValidationIssue] {
    guard case .audio(let settings) = desired else {
      return [fatalIssue(key: "payload", message: "The audio adapter received another group.")]
    }
    guard snapshot.group == .audio,
      case .audio? = snapshot.payload
    else {
      return [fatalIssue(key: "snapshot", message: "The audio snapshot is invalid.")]
    }

    let devices: [AudioDeviceDescriptor]
    do {
      devices = try api.devices()
    } catch {
      return [fatalIssue(key: "devices", message: "Connected audio devices could not be read.")]
    }

    var issues: [ValidationIssue] = []
    validateDefaultOption(
      settings.defaultInputUID,
      role: .input,
      devices: devices,
      issues: &issues
    )
    validateDefaultOption(
      settings.defaultOutputUID,
      role: .output,
      devices: devices,
      issues: &issues
    )
    validateDefaultOption(
      settings.systemOutputUID,
      role: .systemOutput,
      devices: devices,
      issues: &issues
    )

    let inputUID: String?
    if settings.defaultInputUID.isIncluded {
      inputUID = settings.defaultInputUID.value
    } else {
      inputUID = try? api.defaultDeviceUID(for: .input)
    }
    if settings.inputVolume.isIncluded {
      if let value = settings.inputVolume.value {
        if !value.isFinite || !(0.0...1.0).contains(value) {
          issues.append(
            fatalIssue(
              key: "inputVolume",
              message: "Input volume must be a scalar between 0 and 1."
            )
          )
        }
      } else {
        issues.append(fatalIssue(key: "inputVolume", message: "No input volume was saved."))
      }
      if let inputUID,
        devices.contains(where: { $0.uid == inputUID && $0.supportsInput })
      {
        appendControlIssue(
          try? api.inputVolume(forDeviceUID: inputUID),
          desiredValue: settings.inputVolume.value,
          key: "inputVolume",
          label: "input software volume",
          issues: &issues
        )
      } else {
        issues.append(
          unavailableIssue(
            key: "inputVolume",
            message: "The input device for volume is unavailable."
          )
        )
      }
    }

    let needsOutputControl = settings.outputVolume.isIncluded || settings.outputMuted.isIncluded
    let outputUID: String?
    if settings.defaultOutputUID.isIncluded {
      outputUID = settings.defaultOutputUID.value
    } else {
      outputUID = try? api.defaultDeviceUID(for: .output)
    }

    if settings.outputVolume.isIncluded {
      if let value = settings.outputVolume.value {
        if !value.isFinite || !(0.0...1.0).contains(value) {
          issues.append(
            fatalIssue(
              key: "outputVolume",
              message: "Output volume must be a scalar between 0 and 1."
            )
          )
        }
      } else {
        issues.append(fatalIssue(key: "outputVolume", message: "No output volume was saved."))
      }
    }

    if settings.outputMuted.isIncluded, settings.outputMuted.value == nil {
      issues.append(fatalIssue(key: "outputMute", message: "No output mute value was saved."))
    }

    if needsOutputControl {
      guard let outputUID,
        let device = devices.first(where: { $0.uid == outputUID }),
        device.supportsOutput
      else {
        if settings.outputVolume.isIncluded {
          issues.append(
            unavailableIssue(
              key: "outputVolume",
              message: "The output device for volume is unavailable."
            )
          )
        }
        if settings.outputMuted.isIncluded {
          issues.append(
            unavailableIssue(
              key: "outputMute",
              message: "The output device for mute is unavailable."
            )
          )
        }
        return issues
      }

      if settings.outputVolume.isIncluded {
        appendControlIssue(
          try? api.outputVolume(forDeviceUID: outputUID),
          desiredValue: settings.outputVolume.value,
          key: "outputVolume",
          label: "software volume",
          issues: &issues
        )
      }
      if settings.outputMuted.isIncluded {
        appendControlIssue(
          try? api.outputMute(forDeviceUID: outputUID),
          desiredValue: settings.outputMuted.value,
          key: "outputMute",
          label: "software mute",
          issues: &issues
        )
      }
    }

    return issues
  }

  public func plan(
    _ desired: SettingsPayload,
    from snapshot: AdapterSnapshot,
    mode: ApplyMode
  ) async throws -> AdapterPlan {
    guard case .audio(let settings) = desired else {
      return AdapterPlan(
        group: group,
        issues: [fatalIssue(key: "payload", message: "The audio adapter received another group.")]
      )
    }
    guard snapshot.group == .audio else {
      return AdapterPlan(
        group: group,
        issues: [fatalIssue(key: "snapshot", message: "The audio snapshot is invalid.")]
      )
    }

    let devices = try api.devices()
    var operations: [PlannedOperation] = []
    var omissions: [PlanOmission] = []

    let inputUID = try planDefaultDevice(
      settings.defaultInputUID,
      role: .input,
      devices: devices,
      isRequiredForControls: settings.inputVolume.isIncluded,
      operations: &operations,
      omissions: &omissions
    )
    let outputUID = try planDefaultDevice(
      settings.defaultOutputUID,
      role: .output,
      devices: devices,
      isRequiredForControls: settings.outputVolume.isIncluded || settings.outputMuted.isIncluded,
      operations: &operations,
      omissions: &omissions
    )
    _ = try planDefaultDevice(
      settings.systemOutputUID,
      role: .systemOutput,
      devices: devices,
      isRequiredForControls: false,
      operations: &operations,
      omissions: &omissions
    )

    planInputVolume(
      settings.inputVolume,
      deviceUID: inputUID,
      devices: devices,
      operations: &operations,
      omissions: &omissions
    )

    planVolume(
      settings.outputVolume,
      deviceUID: outputUID,
      devices: devices,
      operations: &operations,
      omissions: &omissions
    )
    planMute(
      settings.outputMuted,
      deviceUID: outputUID,
      devices: devices,
      operations: &operations,
      omissions: &omissions
    )

    return AdapterPlan(
      group: group,
      operations: operations,
      omissions: omissions
    )
  }

  public func apply(_ operation: PlannedOperation) async -> OperationResult {
    guard operation.group == group else {
      return OperationResult(
        operationID: operation.id,
        status: .failed,
        message: "The operation belongs to another settings group."
      )
    }
    do {
      let confirmed = try performAndVerify(decode(operation.payload))
      return OperationResult(
        operationID: operation.id,
        status: .succeeded,
        message: "The audio setting was applied.",
        undoEvidence: try? encode(confirmed)
      )
    } catch {
      return OperationResult(
        operationID: operation.id,
        status: .failed,
        message: "Core Audio rejected the requested setting."
      )
    }
  }

  public func rollback(_ operation: PlannedOperation) async -> OperationResult {
    guard operation.group == group, let rollbackPayload = operation.rollbackPayload else {
      return OperationResult(
        operationID: operation.id,
        status: .rollbackFailed,
        message: "No valid audio rollback value was captured."
      )
    }
    do {
      _ = try performAndVerify(decode(rollbackPayload))
      return OperationResult(
        operationID: operation.id,
        status: .rolledBack,
        message: "The previous audio setting was restored."
      )
    } catch {
      return OperationResult(
        operationID: operation.id,
        status: .rollbackFailed,
        message: "Core Audio could not restore the previous setting."
      )
    }
  }

  public func observeForUndo(_ operation: PlannedOperation) async -> ApplyUndoObservation {
    guard operation.group == group, let oldData = operation.rollbackPayload else {
      return .unavailable
    }
    do {
      let target = try decode(operation.payload)
      let old = try decode(oldData)
      let locator = undoLocator(target)
      let previous = undoLocator(old)
      guard locator.key == operation.key, previous.key == locator.key,
        locator.role != .systemOutput
      else { return .unavailable }
      let devices = try api.devices()
      for uid in Set([locator.uid, previous.uid]) {
        let matches = devices.filter { $0.uid == uid }
        guard matches.count == 1, let device = matches.first,
          locator.role == .input ? device.supportsInput : device.supportsOutput
        else { return .unavailable }
      }
      guard let currentDefault = try api.defaultDeviceUID(for: locator.role) else {
        return .unavailable
      }

      if case .setDefaultDevice = target {
        return .state(try encode(.setDefaultDevice(role: locator.role, uid: currentDefault)))
      }
      guard locator.uid == previous.uid, currentDefault == locator.uid else { return .changed }
      let current: AudioOperationCommand
      switch target {
      case .setDefaultDevice:
        return .unavailable
      case .setInputVolume(let uid, _):
        guard case .available(let actual, true) = try api.inputVolume(forDeviceUID: uid)
        else { return .unavailable }
        current = .setInputVolume(deviceUID: uid, value: actual)
      case .setOutputVolume(let uid, _):
        guard case .available(let actual, true) = try api.outputVolume(forDeviceUID: uid)
        else { return .unavailable }
        current = .setOutputVolume(deviceUID: uid, value: actual)
      case .setOutputMute(let uid, _):
        guard case .available(let actual, true) = try api.outputMute(forDeviceUID: uid)
        else { return .unavailable }
        current = .setOutputMute(deviceUID: uid, value: actual)
      }
      return .state(try encode(current))
    } catch {
      return .unavailable
    }
  }

  private func undoLocator(_ command: AudioOperationCommand)
    -> (key: String, role: AudioDefaultDeviceRole, uid: String)
  {
    switch command {
    case .setDefaultDevice(let role, let uid): return (role.settingKey, role, uid)
    case .setInputVolume(let uid, _): return ("inputVolume", .input, uid)
    case .setOutputVolume(let uid, _): return ("outputVolume", .output, uid)
    case .setOutputMute(let uid, _): return ("outputMute", .output, uid)
    }
  }

  public func diagnostics() async -> [DiagnosticEntry] {
    do {
      let devices = try api.devices()
      return [
        DiagnosticEntry(
          severity: .info,
          component: "adapter.audio",
          code: "audio.devices.available",
          message: "Core Audio reported \(devices.count) device(s); identifiers were omitted."
        )
      ]
    } catch {
      return [
        DiagnosticEntry(
          severity: .error,
          component: "adapter.audio",
          code: "audio.devices.unavailable",
          message: "Core Audio device discovery failed."
        )
      ]
    }
  }

  private func deviceItem(_ device: AudioDeviceDescriptor) -> SnapshotItem {
    var scopes: [String] = []
    if device.supportsInput { scopes.append("Input") }
    if device.supportsOutput { scopes.append("Output") }
    return SnapshotItem(
      key: "device:\(device.uid)",
      label: device.name,
      state: .detected,
      detail:
        "\(scopes.isEmpty ? "No I/O scopes" : scopes.joined(separator: ", ")) • UID \(device.uid)"
    )
  }

  private func readDefaultDevice(
    role: AudioDefaultDeviceRole,
    devices: [AudioDeviceDescriptor],
    items: inout [SnapshotItem]
  ) -> String? {
    do {
      guard let uid = try api.defaultDeviceUID(for: role) else {
        items.append(
          SnapshotItem(
            key: role.settingKey,
            label: role.displayName.capitalized,
            state: .unreadable,
            detail: "No device is currently selected."
          )
        )
        return nil
      }
      let device = devices.first(where: { $0.uid == uid })
      items.append(
        SnapshotItem(
          key: role.settingKey,
          label: role.displayName.capitalized,
          state: .storable,
          detail: device?.name ?? "Connected device"
        )
      )
      return uid
    } catch {
      items.append(
        SnapshotItem(
          key: role.settingKey,
          label: role.displayName.capitalized,
          state: .unreadable,
          detail: "Core Audio could not read this default device."
        )
      )
      return nil
    }
  }

  private func readVolume(
    deviceUID: String,
    items: inout [SnapshotItem]
  ) -> SettingOption<Double?> {
    do {
      switch try api.outputVolume(forDeviceUID: deviceUID) {
      case .available(let value, let isSettable):
        items.append(
          SnapshotItem(
            key: "outputVolume",
            label: "Output volume",
            state: .storable,
            detail: isSettable ? "Readable and writable" : "Readable, but not writable"
          )
        )
        return SettingOption(isIncluded: true, value: value)
      case .unsupported:
        items.append(unsupportedControlItem(key: "outputVolume", label: "Output volume"))
      case .unreadable(let reason):
        items.append(
          SnapshotItem(
            key: "outputVolume",
            label: "Output volume",
            state: .unreadable,
            detail: reason
          )
        )
      }
    } catch {
      items.append(
        SnapshotItem(
          key: "outputVolume",
          label: "Output volume",
          state: .unreadable,
          detail: "Core Audio could not inspect software volume."
        )
      )
    }
    return SettingOption(isIncluded: false, value: nil)
  }

  private func readInputVolume(
    deviceUID: String,
    items: inout [SnapshotItem]
  ) -> SettingOption<Double?> {
    do {
      switch try api.inputVolume(forDeviceUID: deviceUID) {
      case .available(let value, let isSettable):
        items.append(
          SnapshotItem(
            key: "inputVolume",
            label: "Input volume",
            state: .storable,
            detail: isSettable ? "Readable and writable" : "Readable, but not writable"
          )
        )
        return SettingOption(isIncluded: true, value: value)
      case .unsupported:
        items.append(
          unsupportedControlItem(
            key: "inputVolume",
            label: "Input volume",
            deviceRole: "input"
          )
        )
      case .unreadable(let reason):
        items.append(
          SnapshotItem(
            key: "inputVolume",
            label: "Input volume",
            state: .unreadable,
            detail: reason
          )
        )
      }
    } catch {
      items.append(
        SnapshotItem(
          key: "inputVolume",
          label: "Input volume",
          state: .unreadable,
          detail: "Core Audio could not inspect input software volume."
        )
      )
    }
    return SettingOption(isIncluded: false, value: nil)
  }

  private func readMute(
    deviceUID: String,
    items: inout [SnapshotItem]
  ) -> SettingOption<Bool?> {
    do {
      switch try api.outputMute(forDeviceUID: deviceUID) {
      case .available(let value, let isSettable):
        items.append(
          SnapshotItem(
            key: "outputMute",
            label: "Output mute",
            state: .storable,
            detail: isSettable ? "Readable and writable" : "Readable, but not writable"
          )
        )
        return SettingOption(isIncluded: true, value: value)
      case .unsupported:
        items.append(unsupportedControlItem(key: "outputMute", label: "Output mute"))
      case .unreadable(let reason):
        items.append(
          SnapshotItem(
            key: "outputMute",
            label: "Output mute",
            state: .unreadable,
            detail: reason
          )
        )
      }
    } catch {
      items.append(
        SnapshotItem(
          key: "outputMute",
          label: "Output mute",
          state: .unreadable,
          detail: "Core Audio could not inspect software mute."
        )
      )
    }
    return SettingOption(isIncluded: false, value: nil)
  }

  private func unsupportedControlItem(
    key: String,
    label: String,
    deviceRole: String = "output"
  ) -> SnapshotItem {
    SnapshotItem(
      key: key,
      label: label,
      state: .unsupported,
      detail: "The default \(deviceRole) device has no software \(label.lowercased()) control."
    )
  }

  private func volumeControlCatalog(
    for devices: [AudioDeviceDescriptor]
  ) -> [AudioVolumeControlCatalogEntry] {
    devices.flatMap { device in
      var entries: [AudioVolumeControlCatalogEntry] = []
      if device.supportsInput {
        let state = try? api.inputVolume(forDeviceUID: device.uid)
        entries.append(
          AudioVolumeControlCatalogEntry(
            role: .input,
            deviceUID: device.uid,
            currentValue: state?.value,
            canApply: state?.isSettable == true
          )
        )
      }
      if device.supportsOutput {
        let state = try? api.outputVolume(forDeviceUID: device.uid)
        entries.append(
          AudioVolumeControlCatalogEntry(
            role: .output,
            deviceUID: device.uid,
            currentValue: state?.value,
            canApply: state?.isSettable == true
          )
        )
      }
      return entries
    }
  }

  private func muteControlCatalog(
    for devices: [AudioDeviceDescriptor]
  ) -> [AudioMuteControlCatalogEntry] {
    devices.compactMap { device in
      guard device.supportsOutput else { return nil }
      let state = try? api.outputMute(forDeviceUID: device.uid)
      return AudioMuteControlCatalogEntry(
        deviceUID: device.uid,
        currentValue: state?.value,
        canApply: state?.isSettable == true
      )
    }
  }

  private func validateDefaultOption(
    _ option: SettingOption<String?>,
    role: AudioDefaultDeviceRole,
    devices: [AudioDeviceDescriptor],
    issues: inout [ValidationIssue]
  ) {
    guard option.isIncluded else { return }
    guard let uid = option.value, !uid.isEmpty else {
      issues.append(
        fatalIssue(key: role.settingKey, message: "No \(role.displayName) device UID was saved.")
      )
      return
    }
    guard let device = devices.first(where: { $0.uid == uid }) else {
      issues.append(
        unavailableIssue(
          key: role.settingKey, message: "The saved \(role.displayName) device is absent.")
      )
      return
    }
    let supportsRole = role == .input ? device.supportsInput : device.supportsOutput
    if !supportsRole {
      issues.append(
        unavailableIssue(
          key: role.settingKey,
          message: "The saved device does not support the \(role.displayName) scope."
        )
      )
    }
  }

  private func appendControlIssue<Value>(
    _ state: AudioControlState<Value>?,
    desiredValue: Value?,
    key: String,
    label: String,
    issues: inout [ValidationIssue]
  ) where Value: Hashable & Sendable {
    let message: String?
    switch state {
    case .available(_, true):
      message = nil
    case .available(let currentValue, false):
      message =
        currentValue == desiredValue
        ? nil : "The selected device's \(label) control is read-only."
    case .unsupported:
      message = "The selected device has no \(label) control."
    case .unreadable, nil:
      message = "The selected device's \(label) control could not be read."
    }
    if let message {
      issues.append(unavailableIssue(key: key, message: message))
    }
  }

  private func planDefaultDevice(
    _ option: SettingOption<String?>,
    role: AudioDefaultDeviceRole,
    devices: [AudioDeviceDescriptor],
    isRequiredForControls: Bool,
    operations: inout [PlannedOperation],
    omissions: inout [PlanOmission]
  ) throws -> String? {
    guard option.isIncluded else {
      return isRequiredForControls ? try? api.defaultDeviceUID(for: role) : nil
    }
    guard let desiredUID = option.value,
      let descriptor = devices.first(where: { $0.uid == desiredUID }),
      role == .input ? descriptor.supportsInput : descriptor.supportsOutput
    else {
      omissions.append(
        unsupportedOmission(
          key: role.settingKey,
          reason: "The saved \(role.displayName) device is unavailable or has the wrong scope."
        )
      )
      return nil
    }
    let currentUID: String?
    do {
      currentUID = try api.defaultDeviceUID(for: role)
    } catch {
      omissions.append(
        skippedOmission(
          key: role.settingKey,
          reason: "The current \(role.displayName) device could not be read."
        )
      )
      return nil
    }
    guard let currentUID,
      devices.contains(where: {
        $0.uid == currentUID && (role == .input ? $0.supportsInput : $0.supportsOutput)
      })
    else {
      omissions.append(
        unsupportedOmission(
          key: role.settingKey,
          reason: "The current \(role.displayName) device could not be backed up."
        )
      )
      return nil
    }
    guard currentUID != desiredUID else {
      return desiredUID
    }

    operations.append(
      try makeOperation(
        key: role.settingKey,
        summary: "Change the \(role.displayName) device",
        desired: .setDefaultDevice(role: role, uid: desiredUID),
        rollback: .setDefaultDevice(role: role, uid: currentUID),
        isFatalOnFailure: isRequiredForControls,
        preview: OperationPreview(
          previousValue: previewDevice(currentUID, among: devices),
          desiredValue: previewDevice(desiredUID, among: devices)
        )
      )
    )
    return desiredUID
  }

  private func planVolume(
    _ option: SettingOption<Double?>,
    deviceUID: String?,
    devices: [AudioDeviceDescriptor],
    operations: inout [PlannedOperation],
    omissions: inout [PlanOmission]
  ) {
    guard option.isIncluded else { return }
    guard let desiredValue = option.value,
      desiredValue.isFinite,
      (0.0...1.0).contains(desiredValue),
      let deviceUID,
      devices.contains(where: { $0.uid == deviceUID && $0.supportsOutput })
    else {
      omissions.append(
        unsupportedOmission(
          key: "outputVolume",
          reason: "No valid output device and scalar volume are available."
        )
      )
      return
    }

    do {
      switch try api.outputVolume(forDeviceUID: deviceUID) {
      case .available(let currentValue, true):
        guard abs(currentValue - desiredValue) > 0.0001 else {
          return
        }
        operations.append(
          try makeOperation(
            key: "outputVolume",
            summary: "Change output volume",
            desired: .setOutputVolume(deviceUID: deviceUID, value: desiredValue),
            rollback: .setOutputVolume(deviceUID: deviceUID, value: currentValue),
            preview: OperationPreview(
              previousValue: previewVolume(currentValue),
              desiredValue: previewVolume(desiredValue)
            )
          )
        )
      case .available(let currentValue, false):
        guard abs(currentValue - desiredValue) > 0.0001 else { return }
        omissions.append(
          unsupportedOmission(
            key: "outputVolume",
            reason: "The selected output device has no writable software volume control."
          )
        )
      case .unsupported:
        omissions.append(
          unsupportedOmission(
            key: "outputVolume",
            reason: "The selected output device has no writable software volume control."
          )
        )
      case .unreadable:
        omissions.append(
          skippedOmission(
            key: "outputVolume",
            reason: "The selected output device's software volume could not be read safely."
          )
        )
      }
    } catch {
      omissions.append(
        skippedOmission(
          key: "outputVolume",
          reason: "The selected output device's software volume could not be read safely."
        )
      )
    }
  }

  private func planInputVolume(
    _ option: SettingOption<Double?>,
    deviceUID: String?,
    devices: [AudioDeviceDescriptor],
    operations: inout [PlannedOperation],
    omissions: inout [PlanOmission]
  ) {
    guard option.isIncluded else { return }
    guard let desiredValue = option.value,
      desiredValue.isFinite,
      (0.0...1.0).contains(desiredValue),
      let deviceUID,
      devices.contains(where: { $0.uid == deviceUID && $0.supportsInput })
    else {
      omissions.append(
        unsupportedOmission(
          key: "inputVolume",
          reason: "No valid input device and scalar volume are available."
        )
      )
      return
    }

    do {
      switch try api.inputVolume(forDeviceUID: deviceUID) {
      case .available(let currentValue, true):
        guard abs(currentValue - desiredValue) > 0.0001 else { return }
        operations.append(
          try makeOperation(
            key: "inputVolume",
            summary: "Change input volume",
            desired: .setInputVolume(deviceUID: deviceUID, value: desiredValue),
            rollback: .setInputVolume(deviceUID: deviceUID, value: currentValue),
            preview: OperationPreview(
              previousValue: previewVolume(currentValue),
              desiredValue: previewVolume(desiredValue)
            )
          )
        )
      case .available(let currentValue, false):
        guard abs(currentValue - desiredValue) > 0.0001 else { return }
        omissions.append(
          unsupportedOmission(
            key: "inputVolume",
            reason: "The selected input device has no writable software volume control."
          )
        )
      case .unsupported:
        omissions.append(
          unsupportedOmission(
            key: "inputVolume",
            reason: "The selected input device has no writable software volume control."
          )
        )
      case .unreadable:
        omissions.append(
          skippedOmission(
            key: "inputVolume",
            reason: "The selected input device's software volume could not be read safely."
          )
        )
      }
    } catch {
      omissions.append(
        skippedOmission(
          key: "inputVolume",
          reason: "The selected input device's software volume could not be read safely."
        )
      )
    }
  }

  private func planMute(
    _ option: SettingOption<Bool?>,
    deviceUID: String?,
    devices: [AudioDeviceDescriptor],
    operations: inout [PlannedOperation],
    omissions: inout [PlanOmission]
  ) {
    guard option.isIncluded else { return }
    guard let desiredValue = option.value,
      let deviceUID,
      devices.contains(where: { $0.uid == deviceUID && $0.supportsOutput })
    else {
      omissions.append(
        unsupportedOmission(
          key: "outputMute",
          reason: "No valid output device and mute value are available."
        )
      )
      return
    }

    do {
      switch try api.outputMute(forDeviceUID: deviceUID) {
      case .available(let currentValue, true):
        guard currentValue != desiredValue else {
          return
        }
        operations.append(
          try makeOperation(
            key: "outputMute",
            summary: "Change output mute",
            desired: .setOutputMute(deviceUID: deviceUID, value: desiredValue),
            rollback: .setOutputMute(deviceUID: deviceUID, value: currentValue),
            preview: OperationPreview(
              previousValue: currentValue ? "On" : "Off",
              desiredValue: desiredValue ? "On" : "Off"
            )
          )
        )
      case .available(let currentValue, false):
        guard currentValue != desiredValue else { return }
        omissions.append(
          unsupportedOmission(
            key: "outputMute",
            reason: "The selected output device has no writable software mute control."
          )
        )
      case .unsupported:
        omissions.append(
          unsupportedOmission(
            key: "outputMute",
            reason: "The selected output device has no writable software mute control."
          )
        )
      case .unreadable:
        omissions.append(
          skippedOmission(
            key: "outputMute",
            reason: "The selected output device's software mute state could not be read safely."
          )
        )
      }
    } catch {
      omissions.append(
        skippedOmission(
          key: "outputMute",
          reason: "The selected output device's software mute state could not be read safely."
        )
      )
    }
  }

  private func makeOperation(
    key: String,
    summary: String,
    desired: AudioOperationCommand,
    rollback: AudioOperationCommand,
    isFatalOnFailure: Bool = false,
    preview: OperationPreview
  ) throws -> PlannedOperation {
    PlannedOperation(
      group: group,
      key: key,
      summary: summary,
      risk: .low,
      isFatalOnFailure: isFatalOnFailure,
      preview: preview,
      payload: try encode(desired),
      rollbackPayload: try encode(rollback)
    )
  }

  private func previewDevice(
    _ uid: String,
    among devices: [AudioDeviceDescriptor]
  ) -> String {
    guard let device = devices.first(where: { $0.uid == uid }) else {
      return uid
    }
    return "\(device.name) [\(uid)]"
  }

  private func previewVolume(_ value: Double) -> String {
    "\(Int((value * 100).rounded()))%"
  }

  private func perform(_ command: AudioOperationCommand) throws {
    switch command {
    case .setDefaultDevice(let role, let uid):
      try api.setDefaultDeviceUID(uid, for: role)
    case .setOutputVolume(let deviceUID, let value):
      try api.setOutputVolume(value, forDeviceUID: deviceUID)
    case .setInputVolume(let deviceUID, let value):
      try api.setInputVolume(value, forDeviceUID: deviceUID)
    case .setOutputMute(let deviceUID, let value):
      try api.setOutputMute(value, forDeviceUID: deviceUID)
    }
  }

  private func performAndVerify(_ command: AudioOperationCommand) throws -> AudioOperationCommand {
    try perform(command)
    switch command {
    case .setDefaultDevice(let role, let uid):
      guard try api.defaultDeviceUID(for: role) == uid else {
        throw AudioSystemError.malformedProperty("default device read-back")
      }
      return command
    case .setOutputVolume(let deviceUID, let value):
      guard case .available(let actual, _) = try api.outputVolume(forDeviceUID: deviceUID),
        abs(actual - value) <= 0.01
      else {
        throw AudioSystemError.malformedProperty("output volume read-back")
      }
      return .setOutputVolume(deviceUID: deviceUID, value: actual)
    case .setInputVolume(let deviceUID, let value):
      guard case .available(let actual, _) = try api.inputVolume(forDeviceUID: deviceUID),
        abs(actual - value) <= 0.01
      else {
        throw AudioSystemError.malformedProperty("input volume read-back")
      }
      return .setInputVolume(deviceUID: deviceUID, value: actual)
    case .setOutputMute(let deviceUID, let value):
      guard case .available(let actual, _) = try api.outputMute(forDeviceUID: deviceUID),
        actual == value
      else {
        throw AudioSystemError.malformedProperty("output mute read-back")
      }
      return command
    }
  }

  private func encode(_ command: AudioOperationCommand) throws -> Data {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys]
    return try encoder.encode(command)
  }

  private func decode(_ data: Data) throws -> AudioOperationCommand {
    try JSONDecoder().decode(AudioOperationCommand.self, from: data)
  }

  private func fatalIssue(key: String, message: String) -> ValidationIssue {
    ValidationIssue(
      group: group,
      key: key,
      severity: .error,
      isFatal: true,
      message: message
    )
  }

  private func unavailableIssue(key: String, message: String) -> ValidationIssue {
    ValidationIssue(
      group: group,
      key: key,
      severity: .warning,
      isFatal: false,
      message: message
    )
  }

  private func unsupportedOmission(key: String, reason: String) -> PlanOmission {
    PlanOmission(group: group, key: key, status: .unsupported, reason: reason)
  }

  private func skippedOmission(key: String, reason: String) -> PlanOmission {
    PlanOmission(group: group, key: key, status: .skipped, reason: reason)
  }
}
