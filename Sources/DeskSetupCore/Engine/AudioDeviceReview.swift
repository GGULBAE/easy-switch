import Foundation

public enum AudioDeviceReviewRole: CaseIterable, Hashable, Identifiable, Sendable {
  case input
  case output

  public var id: Self { self }

  public var operationKey: String {
    switch self {
    case .input: "defaultInput"
    case .output: "defaultOutput"
    }
  }

  public func savedUID(in profile: DeskProfile) -> String? {
    let settings = profile.settings.audio.value
    let option = self == .input ? settings.defaultInputUID : settings.defaultOutputUID
    guard option.isIncluded, let uid = option.value, !uid.isEmpty else { return nil }
    return uid
  }
}

/// A choice made in an apply review. The saved target anchors it to that profile version.
public struct AudioDeviceSubstitution: Equatable, Sendable {
  public let savedUID: String
  public let replacementUID: String

  public init(savedUID: String, replacementUID: String) {
    self.savedUID = savedUID
    self.replacementUID = replacementUID
  }
}

public struct AudioDeviceReview: Sendable {
  public let role: AudioDeviceReviewRole
  public let currentUID: String?
  public let candidates: [AudioDeviceCatalogEntry]
  public let savedDeviceIsUnavailable: Bool
  public let deviceCatalogIsKnown: Bool

  public func permitsReplacement(_ uid: String) -> Bool {
    candidates.contains { $0.uid == uid }
  }
}

extension ApplyPreparation {
  public func audioDeviceReview(for profile: DeskProfile, role: AudioDeviceReviewRole)
    -> AudioDeviceReview?
  {
    guard let savedUID = role.savedUID(in: profile) else { return nil }
    let snapshot = snapshots.first { $0.group == .audio }
    let catalog = snapshot?.audioDeviceCatalog
    let countsByUID = Dictionary(grouping: catalog ?? [], by: \.uid).mapValues(\.count)
    let candidates = (catalog ?? []).filter { entry in
      !entry.uid.isEmpty && countsByUID[entry.uid] == 1
        && (role == .input ? entry.supportsInput : entry.supportsOutput)
    }.sorted { ($0.name, $0.uid) < ($1.name, $1.uid) }

    let currentUID: String?
    if case .audio(let current)? = snapshot?.payload {
      currentUID = (role == .input ? current.defaultInputUID : current.defaultOutputUID).value
    } else {
      currentUID = nil
    }
    let unavailable =
      if catalog != nil {
        !candidates.contains { $0.uid == savedUID }
      } else {
        omissions.contains {
          $0.group == .audio
            && ($0.key == role.operationKey || $0.key == "capability"
              || $0.key == "snapshot")
        }
      }
    return AudioDeviceReview(
      role: role,
      currentUID: currentUID,
      candidates: candidates,
      savedDeviceIsUnavailable: unavailable,
      deviceCatalogIsKnown: catalog != nil
    )
  }
}

extension DeskProfile {
  /// Builds a value for the planner. Callers keep the original profile for persistence.
  public func replacingAudioDevices(
    _ substitutions: [AudioDeviceReviewRole: AudioDeviceSubstitution]
  )
    -> DeskProfile
  {
    var projected = self
    for (role, choice) in substitutions where role.savedUID(in: self) == choice.savedUID {
      switch role {
      case .input:
        projected.settings.audio.value.defaultInputUID.value = choice.replacementUID
      case .output:
        projected.settings.audio.value.defaultOutputUID.value = choice.replacementUID
      }
    }
    return projected
  }
}
