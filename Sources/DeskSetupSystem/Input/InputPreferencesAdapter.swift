import Foundation

#if canImport(DeskSetupCore)
  import DeskSetupCore
#endif

private struct InputPreferenceWrite: Codable, Sendable {
  let key: InputPreferenceKey
  let persistedValue: Double?
  let runtimeNanoseconds: Int64

  var rollbackValue: KeyboardPreferenceRollback {
    KeyboardPreferenceRollback(
      persistedValue: persistedValue, runtimeNanoseconds: runtimeNanoseconds)
  }

  func replacingRuntime(with runtime: Int64) -> InputPreferenceWrite {
    InputPreferenceWrite(key: key, persistedValue: persistedValue, runtimeNanoseconds: runtime)
  }
}

private struct RepeatModeWrite: Codable, Sendable {
  // Disabling repeat changes only the active delay, leaving the configured speed and delay intact.
  let interval: InputPreferenceWrite?
  let threshold: InputPreferenceWrite
}

public struct InputPreferencesAdapter: ApplyUndoSupporting {
  public let group = SettingGroup.input

  private let api: any InputPreferencesAPI
  private let now: @Sendable () -> Date
  private let encoder: JSONEncoder = {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys]
    return encoder
  }()
  private let decoder = JSONDecoder()

  public init(
    api: any InputPreferencesAPI = CFPreferencesInputPreferencesAPI(),
    now: @escaping @Sendable () -> Date = { Date() }
  ) {
    self.api = api
    self.now = now
  }

  public func capability() async -> AdapterCapability {
    AdapterCapability(
      group: group,
      state: .experimental,
      reason: "Key-repeat preferences use undocumented global keys."
    )
  }

  public func snapshot() async throws -> AdapterSnapshot {
    let repeatRuntime = api.runtimeNanoseconds(for: .keyRepeatInterval)
    let delayRuntime = api.runtimeNanoseconds(for: .initialKeyRepeatDelay)
    let activeInterval = validSnapshotNumber(
      repeatRuntime.map(KeyboardRepeatTiming.ticks),
      range: KeyRepeatSpeed.enabledRange
    )
    let repeatIsOff = api.supportsRepeatOff && delayRuntime == 0
    let initialDelay = validSnapshotNumber(
      delayRuntime.map(KeyboardRepeatTiming.ticks),
      range: 1...300
    )
    let repeatInterval =
      repeatIsOff
      ? KeyRepeatSpeed.off : (api.supportsRepeatOff && initialDelay == nil ? nil : activeInterval)
    let repeatRollback = rollbackState(
      for: .keyRepeatInterval, runtime: repeatRuntime, range: KeyRepeatSpeed.enabledRange)
    let delayRollback = rollbackState(
      for: .initialKeyRepeatDelay, runtime: delayRuntime, range: 1...300)
    let settings = InputProfileSettings(
      keyRepeatInterval: .init(isIncluded: repeatInterval != nil, value: repeatInterval),
      initialKeyRepeatDelay: .init(isIncluded: initialDelay != nil, value: initialDelay)
    )

    return AdapterSnapshot(
      group: group,
      capturedAt: now(),
      payload: .input(settings),
      items: [
        snapshotItem(
          .keyRepeatInterval,
          valuePresent: repeatInterval != nil,
          label: "Key repeat speed"
        ),
        snapshotItem(
          .initialKeyRepeatDelay,
          valuePresent: initialDelay != nil,
          label: "Repeat delay"
        ),
      ],
      keyboardControlCatalog: [
        .init(
          kind: .keyRepeatInterval,
          currentValue: repeatInterval,
          canApply: repeatRollback != nil && repeatInterval != nil,
          preferenceRollback: repeatRollback
        ),
        .init(
          kind: .initialKeyRepeatDelay,
          currentValue: initialDelay ?? (repeatIsOff ? delayRollback?.persistedValue : nil),
          canApply: delayRollback != nil,
          preferenceRollback: delayRollback
        ),
      ]
    )
  }

  public func validate(
    _ desired: SettingsPayload,
    against snapshot: AdapterSnapshot
  ) async -> [ValidationIssue] {
    guard case .input(let settings) = desired else {
      return [
        ValidationIssue(
          group: group,
          key: "payload",
          severity: .error,
          isFatal: true,
          message: "The input adapter received a different settings payload."
        )
      ]
    }

    var issues: [ValidationIssue] = []
    if settings.keyRepeatInterval.value != KeyRepeatSpeed.off {
      validateNumber(
        settings.keyRepeatInterval,
        key: InputPreferenceKey.keyRepeatInterval.rawValue,
        range: KeyRepeatSpeed.enabledRange,
        issues: &issues
      )
    }
    validateNumber(
      settings.initialKeyRepeatDelay,
      key: InputPreferenceKey.initialKeyRepeatDelay.rawValue,
      range: 1...300,
      issues: &issues
    )
    return issues
  }

  public func plan(
    _ desired: SettingsPayload,
    from snapshot: AdapterSnapshot,
    mode: ApplyMode
  ) async throws -> AdapterPlan {
    guard case .input(let desiredSettings) = desired else {
      return AdapterPlan(
        group: group,
        issues: await validate(desired, against: snapshot)
      )
    }
    guard case .input(let currentSettings)? = snapshot.payload else {
      return AdapterPlan(
        group: group,
        issues: [
          ValidationIssue(
            group: group,
            key: "snapshot",
            severity: .error,
            isFatal: true,
            message: "Current input preferences could not be read."
          )
        ]
      )
    }

    var operations: [PlannedOperation] = []
    var omissions: [PlanOmission] = []
    let selectsOff =
      desiredSettings.keyRepeatInterval.isIncluded
      && desiredSettings.keyRepeatInterval.value == KeyRepeatSpeed.off
    if selectsOff, !api.supportsRepeatOff {
      omissions.append(
        PlanOmission(
          group: group, key: InputPreferenceKey.keyRepeatInterval.rawValue, status: .skipped,
          reason: "Turning key repeat off is unavailable on this version of macOS."
        ))
    }
    if api.supportsRepeatOff
      && (selectsOff || currentSettings.keyRepeatInterval.value == KeyRepeatSpeed.off)
    {
      try planRepeatMode(
        desiredSettings, current: currentSettings, snapshot: snapshot,
        selectsOff: selectsOff, operations: &operations, omissions: &omissions
      )
      return AdapterPlan(
        group: group, operations: operations, omissions: omissions,
        issues: await validate(desired, against: snapshot)
      )
    }

    try appendPreferenceOperation(
      desired: desiredSettings.keyRepeatInterval,
      current: currentSettings.keyRepeatInterval.value,
      kind: .keyRepeatInterval,
      key: .keyRepeatInterval,
      label: "key repeat speed",
      range: KeyRepeatSpeed.enabledRange,
      snapshot: snapshot,
      operations: &operations,
      omissions: &omissions
    )
    try appendPreferenceOperation(
      desired: desiredSettings.initialKeyRepeatDelay,
      current: currentSettings.initialKeyRepeatDelay.value,
      kind: .initialKeyRepeatDelay,
      key: .initialKeyRepeatDelay,
      label: "repeat delay",
      range: 1...300,
      snapshot: snapshot,
      operations: &operations,
      omissions: &omissions
    )
    return AdapterPlan(
      group: group,
      operations: operations,
      omissions: omissions,
      issues: await validate(desired, against: snapshot)
    )
  }

  public func apply(_ operation: PlannedOperation) async -> OperationResult {
    do {
      if let write = try? decoder.decode(RepeatModeWrite.self, from: operation.payload) {
        guard isValidRepeatMode(write, for: operation), isValidRepeatModeTarget(write)
        else { throw CocoaError(.coderReadCorrupt) }
        if let interval = write.interval {
          try api.setValue(
            interval.persistedValue.map(InputPreferenceValue.number), for: interval.key)
          try api.setRuntimeNanoseconds(interval.runtimeNanoseconds, for: interval.key)
        }
        try api.setRuntimeNanoseconds(
          write.threshold.runtimeNanoseconds, for: .initialKeyRepeatDelay)
        return confirmedApply(
          operation, key: .keyRepeatInterval, state: write, confirmed: confirms(write))
      }
      let write = try decoder.decode(InputPreferenceWrite.self, from: operation.payload)
      guard isValidPreferenceWrite(write, for: operation) else {
        throw CocoaError(.coderReadCorrupt)
      }
      guard let persistedValue = write.persistedValue,
        write.runtimeNanoseconds == KeyboardRepeatTiming.nanoseconds(for: persistedValue)
      else { throw CocoaError(.coderReadCorrupt) }
      try api.setValue(write.persistedValue.map(InputPreferenceValue.number), for: write.key)
      try api.setRuntimeNanoseconds(write.runtimeNanoseconds, for: write.key)
      return confirmedApply(operation, key: write.key, state: write, confirmed: confirms(write))
    } catch {
      return OperationResult(
        operationID: operation.id,
        status: .failed,
        message: "The input preference could not be updated."
      )
    }
  }

  public func observeForUndo(_ operation: PlannedOperation) async -> ApplyUndoObservation {
    guard let oldData = operation.rollbackPayload else { return .unavailable }
    if let previous = try? decoder.decode(RepeatModeWrite.self, from: oldData) {
      guard isValidRepeatMode(previous, for: operation),
        let threshold = observePreference(.initialKeyRepeatDelay)
      else { return .unavailable }
      let interval = previous.interval.flatMap { observePreference($0.key) }
      guard previous.interval == nil || interval != nil,
        let current = try? encoder.encode(RepeatModeWrite(interval: interval, threshold: threshold))
      else { return .unavailable }
      return .state(current)
    }
    guard
      let previous = try? decoder.decode(InputPreferenceWrite.self, from: oldData),
      isValidPreferenceWrite(previous, for: operation),
      let current = observePreference(previous.key),
      let state = try? encoder.encode(current)
    else { return .unavailable }
    return .state(state)
  }

  private func observePreference(_ key: InputPreferenceKey) -> InputPreferenceWrite? {
    guard let runtime = api.runtimeNanoseconds(for: key) else { return nil }
    let persisted: Double?
    switch api.value(for: key) {
    case nil: persisted = nil
    case .number(let value) where value.isFinite: persisted = value
    default: return nil
    }
    return InputPreferenceWrite(key: key, persistedValue: persisted, runtimeNanoseconds: runtime)
  }

  public func rollback(_ operation: PlannedOperation) async -> OperationResult {
    do {
      guard let rollbackPayload = operation.rollbackPayload else {
        throw CocoaError(.coderReadCorrupt)
      }
      if let write = try? decoder.decode(RepeatModeWrite.self, from: rollbackPayload) {
        guard isValidRepeatMode(write, for: operation) else { throw CocoaError(.coderReadCorrupt) }
        let thresholdRestored = restore(write.threshold, restoresPreference: false)
        let intervalRestored = write.interval.map { restore($0) } ?? true
        return confirmedRollback(operation, confirmed: thresholdRestored && intervalRestored)
      }
      let write = try decoder.decode(InputPreferenceWrite.self, from: rollbackPayload)
      guard isValidPreferenceWrite(write, for: operation) else {
        throw CocoaError(.coderReadCorrupt)
      }
      return confirmedRollback(operation, confirmed: restore(write))
    } catch {
      return OperationResult(
        operationID: operation.id,
        status: .rollbackFailed,
        message: "The previous input preference could not be restored."
      )
    }
  }

  private func confirmedApply<State: Encodable>(
    _ operation: PlannedOperation, key: InputPreferenceKey, state: State, confirmed: Bool
  ) -> OperationResult {
    guard confirmed else {
      return OperationResult(
        operationID: operation.id, status: .failed,
        message: "The saved and active keyboard repeat values could not both be confirmed."
      )
    }
    return OperationResult(
      operationID: operation.id, status: .succeeded,
      message: "Updated the experimental \(key.rawValue) preference.",
      undoEvidence: try? encoder.encode(state)
    )
  }

  private func restore(
    _ write: InputPreferenceWrite, restoresPreference: Bool = true
  ) -> Bool {
    // Restore the two layers independently so a failed write cannot prevent the other restore.
    var restored = true
    if restoresPreference {
      do {
        try api.setValue(write.persistedValue.map(InputPreferenceValue.number), for: write.key)
      } catch { restored = false }
    }
    do {
      try api.setRuntimeNanoseconds(write.runtimeNanoseconds, for: write.key)
    } catch { restored = false }
    return restored && confirms(write)
  }

  private func confirmedRollback(_ operation: PlannedOperation, confirmed: Bool) -> OperationResult
  {
    OperationResult(
      operationID: operation.id, status: confirmed ? .rolledBack : .rollbackFailed,
      message: confirmed
        ? "Restored the previous experimental input preference."
        : "The previous saved and active keyboard repeat values could not both be restored."
    )
  }

  public func diagnostics() async -> [DiagnosticEntry] {
    var entries = [
      DiagnosticEntry(
        severity: .info,
        component: "adapter.input",
        code: "input.experimental-preferences",
        message: "Key-repeat preferences are isolated behind an experimental capability."
      )
    ]
    for key in [InputPreferenceKey.keyRepeatInterval, .initialKeyRepeatDelay] {
      guard let saved = api.value(for: key)?.numberValue,
        saved.isFinite, (1...300).contains(saved),
        let active = api.runtimeNanoseconds(for: key),
        active != KeyboardRepeatTiming.nanoseconds(for: saved)
      else { continue }
      if api.supportsRepeatOff, key == .initialKeyRepeatDelay, active == 0 { continue }
      entries.append(
        DiagnosticEntry(
          severity: .warning,
          component: "adapter.input",
          code: "input.runtime-mismatch",
          message: "The saved keyboard repeat preference differs from the active setting."
        ))
    }
    return entries
  }

  private func snapshotItem(
    _ key: InputPreferenceKey,
    valuePresent: Bool,
    label: String
  ) -> SnapshotItem {
    SnapshotItem(
      key: key.rawValue,
      label: label,
      state: valuePresent ? .storable : .unreadable,
      detail: valuePresent ? "Experimental global preference" : "No compatible value was found"
    )
  }

  private func validSnapshotNumber(
    _ value: Double?,
    range: ClosedRange<Double>
  ) -> Double? {
    guard let value, value.isFinite, range.contains(value) else { return nil }
    return value
  }

  private func validateNumber(
    _ option: SettingOption<Double?>,
    key: String,
    range: ClosedRange<Double>,
    issues: inout [ValidationIssue]
  ) {
    guard option.isIncluded else { return }
    guard let value = option.value, value.isFinite, range.contains(value) else {
      issues.append(
        ValidationIssue(
          group: group,
          key: key,
          severity: .error,
          isFatal: true,
          message: "The saved \(key) value is outside the safe range."
        )
      )
      return
    }
  }

  private func planRepeatMode(
    _ desired: InputProfileSettings,
    current: InputProfileSettings,
    snapshot: AdapterSnapshot,
    selectsOff: Bool,
    operations: inout [PlannedOperation],
    omissions: inout [PlanOmission]
  ) throws {
    let speedKey = InputPreferenceKey.keyRepeatInterval.rawValue
    let delayKey = InputPreferenceKey.initialKeyRepeatDelay.rawValue
    let isOff = current.keyRepeatInterval.value == KeyRepeatSpeed.off
    if selectsOff {
      if !isOff {
        if let currentSpeed = current.keyRepeatInterval.value,
          let threshold = snapshotPreference(.initialKeyRepeatDelay, from: snapshot),
          threshold.runtimeNanoseconds > 0
        {
          operations.append(
            try repeatModeOperation(
              current: currentSpeed, desired: KeyRepeatSpeed.off,
              before: RepeatModeWrite(interval: nil, threshold: threshold),
              after: RepeatModeWrite(
                interval: nil, threshold: threshold.replacingRuntime(with: 0))
            ))
        } else {
          omissions.append(unavailableOmission(key: speedKey, snapshot: snapshot))
        }
      }
      return
    }

    guard desired.keyRepeatInterval.isIncluded,
      let speed = desired.keyRepeatInterval.value, KeyRepeatSpeed.enabledRange.contains(speed)
    else {
      if desired.initialKeyRepeatDelay.isIncluded {
        omissions.append(
          PlanOmission(
            group: group, key: delayKey, status: .skipped,
            reason: "Repeat delay is skipped while key repeat is off."
          ))
      }
      return
    }
    let threshold = snapshotPreference(.initialKeyRepeatDelay, from: snapshot)
    let interval = snapshotPreference(.keyRepeatInterval, from: snapshot)
    guard let threshold, threshold.runtimeNanoseconds == 0, let interval else {
      omissions.append(unavailableOmission(key: speedKey, snapshot: snapshot))
      if desired.initialKeyRepeatDelay.isIncluded {
        omissions.append(unavailableOmission(key: delayKey, snapshot: snapshot))
      }
      return
    }
    if desired.initialKeyRepeatDelay.isIncluded,
      let delay = desired.initialKeyRepeatDelay.value, (1...300).contains(delay)
    {
      // The two rows stay separately selectable. A failed write restores both
      // operations, and each row owns independent undo evidence.
      operations.append(
        try preferenceOperation(
          key: .keyRepeatInterval, label: "key repeat speed", desired: speed,
          current: KeyRepeatSpeed.off, previous: interval.rollbackValue,
          undoGroup: .keyboardRepeatActivation
        ))
      operations.append(
        try preferenceOperation(
          key: .initialKeyRepeatDelay, label: "repeat delay", desired: delay,
          current: 0, previous: threshold.rollbackValue, undoGroup: .keyboardRepeatActivation
        ))
    } else if let delay = threshold.persistedValue {
      operations.append(
        try repeatModeOperation(
          current: KeyRepeatSpeed.off, desired: speed,
          before: RepeatModeWrite(interval: interval, threshold: threshold),
          after: RepeatModeWrite(
            interval: InputPreferenceWrite(
              key: .keyRepeatInterval, persistedValue: speed,
              runtimeNanoseconds: KeyboardRepeatTiming.nanoseconds(for: speed)),
            threshold: threshold.replacingRuntime(
              with: KeyboardRepeatTiming.nanoseconds(for: delay)))
        ))
    } else {
      omissions.append(
        PlanOmission(
          group: group, key: speedKey, status: .skipped,
          reason: "Choose a repeat delay to turn key repeat back on."
        ))
    }
  }

  private func snapshotPreference(
    _ key: InputPreferenceKey, from snapshot: AdapterSnapshot
  ) -> InputPreferenceWrite? {
    let kind: KeyboardControlKind =
      key == .keyRepeatInterval ? .keyRepeatInterval : .initialKeyRepeatDelay
    guard let record = snapshot.keyboardControlCatalog?.first(where: { $0.kind == kind }),
      record.canApply, let value = record.preferenceRollback
    else { return nil }
    let write = InputPreferenceWrite(
      key: key, persistedValue: value.persistedValue, runtimeNanoseconds: value.runtimeNanoseconds
    )
    return isValidPreferenceValue(write) ? write : nil
  }

  private func repeatModeOperation(
    current: Double, desired: Double, before: RepeatModeWrite, after: RepeatModeWrite
  ) throws -> PlannedOperation {
    PlannedOperation(
      group: group, key: InputPreferenceKey.keyRepeatInterval.rawValue,
      summary: "Change key repeat speed", risk: .moderate, isFatalOnFailure: false,
      preview: OperationPreview(
        previousValue: repeatPreviewValue(current), desiredValue: repeatPreviewValue(desired)
      ),
      payload: try encoder.encode(after), rollbackPayload: try encoder.encode(before)
    )
  }

  private func repeatPreviewValue(_ value: Double) -> String {
    value == KeyRepeatSpeed.off ? "Off" : previewValue(.number(value))
  }

  private func appendPreferenceOperation(
    desired: SettingOption<Double?>,
    current: Double?,
    kind: KeyboardControlKind,
    key: InputPreferenceKey,
    label: String,
    range: ClosedRange<Double>,
    snapshot: AdapterSnapshot,
    operations: inout [PlannedOperation],
    omissions: inout [PlanOmission]
  ) throws {
    guard desired.isIncluded else { return }
    guard let value = desired.value else {
      omissions.append(missingValueOmission(key: key.rawValue))
      return
    }
    guard value.isFinite, range.contains(value) else { return }
    guard let control = availableControl(kind, in: snapshot),
      let previous = control.preferenceRollback,
      let current
    else {
      omissions.append(unavailableOmission(key: key.rawValue, snapshot: snapshot))
      return
    }
    if previous.persistedValue == value,
      previous.runtimeNanoseconds == KeyboardRepeatTiming.nanoseconds(for: value)
    {
      return
    }
    operations.append(
      try preferenceOperation(
        key: key,
        label: label,
        desired: value,
        current: current,
        previous: previous
      )
    )
  }

  private func preferenceOperation(
    key: InputPreferenceKey,
    label: String,
    desired: Double,
    current: Double,
    previous: KeyboardPreferenceRollback,
    undoGroup: OperationUndoGroup? = nil
  ) throws -> PlannedOperation {
    PlannedOperation(
      group: group,
      key: key.rawValue,
      summary: "Change \(label)",
      risk: .moderate,
      isFatalOnFailure: undoGroup != nil,
      undoGroup: undoGroup,
      preview: OperationPreview(
        previousValue: repeatPreviewValue(current),
        desiredValue: previewValue(.number(desired))
      ),
      payload: try encoder.encode(
        InputPreferenceWrite(
          key: key, persistedValue: desired,
          runtimeNanoseconds: KeyboardRepeatTiming.nanoseconds(for: desired)
        )),
      rollbackPayload: try encoder.encode(
        InputPreferenceWrite(
          key: key, persistedValue: previous.persistedValue,
          runtimeNanoseconds: previous.runtimeNanoseconds
        ))
    )
  }

  private func availableControl(
    _ kind: KeyboardControlKind,
    in snapshot: AdapterSnapshot
  ) -> KeyboardControlCatalogEntry? {
    (snapshot.keyboardControlCatalog ?? []).first {
      guard $0.kind == kind, $0.canApply, let value = $0.currentValue, value.isFinite else {
        return false
      }
      guard let tolerance = $0.quantizationTolerance else { return true }
      return tolerance.isFinite && (0...0.5).contains(tolerance)
    }
  }

  private func isValidPreferenceWrite(
    _ write: InputPreferenceWrite,
    for operation: PlannedOperation
  ) -> Bool {
    operation.group == group && operation.key == write.key.rawValue && isValidPreferenceValue(write)
  }

  private func isValidPreferenceValue(_ write: InputPreferenceWrite) -> Bool {
    let range: ClosedRange<Double>
    switch write.key {
    case .keyRepeatInterval: range = KeyRepeatSpeed.enabledRange
    case .initialKeyRepeatDelay: range = 1...300
    case .pointerSpeed, .naturalScrolling, .standardFunctionKeys: return false
    }
    guard
      range.contains(KeyboardRepeatTiming.ticks(for: write.runtimeNanoseconds))
        || (api.supportsRepeatOff && write.key == .initialKeyRepeatDelay
          && write.runtimeNanoseconds == 0)
    else {
      return false
    }
    guard let value = write.persistedValue else { return true }
    return value.isFinite && range.contains(value)
  }

  private func isValidRepeatMode(_ write: RepeatModeWrite, for operation: PlannedOperation) -> Bool
  {
    guard api.supportsRepeatOff, operation.group == group,
      operation.key == InputPreferenceKey.keyRepeatInterval.rawValue,
      write.threshold.key == .initialKeyRepeatDelay, isValidPreferenceValue(write.threshold)
    else { return false }
    guard let interval = write.interval else { return true }
    return interval.key == .keyRepeatInterval && isValidPreferenceValue(interval)
  }

  private func isValidRepeatModeTarget(_ write: RepeatModeWrite) -> Bool {
    guard let interval = write.interval else { return write.threshold.runtimeNanoseconds == 0 }
    guard let speed = interval.persistedValue, let delay = write.threshold.persistedValue
    else { return false }
    return interval.runtimeNanoseconds == KeyboardRepeatTiming.nanoseconds(for: speed)
      && write.threshold.runtimeNanoseconds == KeyboardRepeatTiming.nanoseconds(for: delay)
  }

  private func rollbackState(
    for key: InputPreferenceKey,
    runtime: Int64?,
    range: ClosedRange<Double>
  ) -> KeyboardPreferenceRollback? {
    guard let runtime,
      range.contains(KeyboardRepeatTiming.ticks(for: runtime))
        || (api.supportsRepeatOff && key == .initialKeyRepeatDelay && runtime == 0)
    else { return nil }
    let persisted: Double?
    switch api.value(for: key) {
    case nil: persisted = nil
    case .number(let value) where value.isFinite && range.contains(value): persisted = value
    default: return nil
    }
    return KeyboardPreferenceRollback(persistedValue: persisted, runtimeNanoseconds: runtime)
  }

  private func confirms(_ write: InputPreferenceWrite) -> Bool {
    api.value(for: write.key) == write.persistedValue.map(InputPreferenceValue.number)
      && api.runtimeNanoseconds(for: write.key) == write.runtimeNanoseconds
  }

  private func confirms(_ write: RepeatModeWrite) -> Bool {
    confirms(write.threshold) && (write.interval.map { confirms($0) } ?? true)
  }

  private func unavailableOmission(
    key: String,
    snapshot: AdapterSnapshot
  ) -> PlanOmission {
    let state = snapshot.items.first(where: { $0.key == key })?.state
    let reason: String
    switch state {
    case .permissionRequired:
      reason = "The keyboard control requires permission before it can be changed."
    case .unsupported:
      reason = "This Mac does not expose a compatible keyboard control."
    default:
      reason = "The keyboard control has no readable rollback value."
    }
    return PlanOmission(group: group, key: key, status: .skipped, reason: reason)
  }

  private func previewValue(_ value: InputPreferenceValue) -> String {
    switch value {
    case .boolean(let enabled):
      return enabled ? "On" : "Off"
    case .number(let number):
      return String(format: "%.4g", locale: Locale(identifier: "en_US_POSIX"), number)
    }
  }

  private func missingValueOmission(key: String) -> PlanOmission {
    PlanOmission(
      group: group,
      key: key,
      status: .skipped,
      reason: "The saved keyboard setting has no value."
    )
  }
}
