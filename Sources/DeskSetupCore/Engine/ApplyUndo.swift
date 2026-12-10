import Foundation

/// Reads the exact current state and checks that the original restore target is still available.
public protocol ApplyUndoSupporting: SystemSettingsAdapter {
  func observeForUndo(_ operation: PlannedOperation) async -> ApplyUndoObservation
}

public enum ApplyUndoObservation: Equatable, Sendable {
  case state(Data)
  case changed
  case unavailable
}

public enum ApplyUndoExclusion: Equatable, Sendable {
  case unverified
  case changed
  case unavailable
  case relatedChange
}

public struct ApplyUndoItem: Identifiable, Equatable, Sendable {
  public var id: UUID { operation.id }
  public let operation: PlannedOperation
  public let exclusion: ApplyUndoExclusion?
}

public struct ApplyUndoPlan: Equatable, Sendable {
  public let recordID: UUID
  public let items: [ApplyUndoItem]

  public var canExecute: Bool { items.contains { $0.exclusion == nil } }
}

public enum ApplyUndoItemOutcome: Equatable, Sendable {
  case restored
  case excluded(ApplyUndoExclusion)
  case failed
  case unconfirmed
}

public struct ApplyUndoResultItem: Identifiable, Equatable, Sendable {
  public var id: UUID { operation.id }
  public let operation: PlannedOperation
  public let outcome: ApplyUndoItemOutcome
}

public enum ApplyUndoExecution: Equatable, Sendable {
  case needsReview(ApplyUndoPlan)
  case finished([ApplyUndoResultItem])
  case unavailable
}

struct ApplyUndoChange: Sendable {
  let operation: PlannedOperation
  let evidence: Data?
}

struct ApplyUndoRecord: Sendable {
  let id = UUID()
  let units: [[ApplyUndoChange]]

  init(operations: [PlannedOperation], evidence: [UUID: Data], verifiedIDs: Set<UUID>) {
    let changedDeviceKeys = Set(operations.filter { $0.group == .audio }.map(\.key))
    var units: [[ApplyUndoChange]] = []
    var indexByUnit: [String: Int] = [:]
    for operation in operations {
      let state = verifiedIDs.contains(operation.id) ? evidence[operation.id] : nil
      let change = ApplyUndoChange(operation: operation, evidence: state)
      let unitKey =
        operation.undoGroup?.rawValue
        ?? Self.audioDeviceKey(for: operation).flatMap { changedDeviceKeys.contains($0) ? $0 : nil }
      if let unitKey {
        if let index = indexByUnit[unitKey] {
          units[index].append(change)
        } else {
          indexByUnit[unitKey] = units.count
          units.append([change])
        }
      } else {
        units.append([change])
      }
    }
    self.units = units
  }

  private static func audioDeviceKey(for operation: PlannedOperation) -> String? {
    guard operation.group == .audio else { return nil }
    switch operation.key {
    case "defaultInput", "inputVolume": return "defaultInput"
    case "defaultOutput", "outputVolume", "outputMute": return "defaultOutput"
    default: return nil
    }
  }
}
