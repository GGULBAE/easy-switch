import Foundation

/// A review-only choice. Saved device inclusion determines whether its controls
/// are tied to that device or were configured for the current default.
public struct ApplySettingSelection: Equatable, Sendable {
  public enum Exclusion: Equatable, Sendable {
    case user
    case requiredDevice(VisibleSettingKind)
  }

  public var excludedSettings: Set<VisibleSettingKind>

  public init(excludedSettings: Set<VisibleSettingKind> = []) {
    self.excludedSettings = excludedSettings
  }

  public func exclusions(in settings: ProfileSettings) -> [VisibleSettingKind: Exclusion] {
    let included = Set(ProfileSettingList.includedItems(in: settings))
    let explicitlyExcluded = included.intersection(excludedSettings)
    var exclusions = Dictionary(
      uniqueKeysWithValues: explicitlyExcluded.map { ($0, Exclusion.user) })

    let dependencies: [(VisibleSettingKind, [VisibleSettingKind])] = [
      (.audioDefaultInput, [.audioInputVolume]),
      (.audioDefaultOutput, [.audioOutputVolume, .audioOutputMute]),
    ]
    for (device, controls) in dependencies where explicitlyExcluded.contains(device) {
      for control in controls where included.contains(control) {
        exclusions[control] = .requiredDevice(device)
      }
    }
    return exclusions
  }

  /// Project selection before snapshot/validation/planning. Removing existing
  /// operations would keep their original control targets and rollback values.
  public func project(_ profile: DeskProfile) -> DeskProfile {
    var projected = profile
    for kind in exclusions(in: profile.settings).keys {
      ProfileSettingList.exclude(kind, from: &projected.settings)
    }
    return projected
  }
}

extension VisibleSettingKind {
  public init?(operation: PlannedOperation) {
    guard
      let contract = VisibleSettingRegistry.contracts.first(where: {
        $0.group == operation.group && $0.operationKeyPrefix == operation.key
      })
    else { return nil }
    self = contract.kind
  }
}
