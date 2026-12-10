import Foundation

/// A profile may link one reusable setting per category. Values are resolved
/// before planning; saving a preset never performs system mutations.
public enum SettingPresetKind: String, Codable, CaseIterable, Hashable, Sendable {
  case soundOutput, soundInput, keyboard

  public var items: [VisibleSettingKind] {
    switch self {
    case .soundOutput: [.audioDefaultOutput, .audioOutputVolume, .audioOutputMute]
    case .soundInput: [.audioDefaultInput, .audioInputVolume]
    case .keyboard: [.keyboardKeyRepeatSpeed, .keyboardRepeatDelay]
    }
  }

  public func extracting(_ settings: ProfileSettings) -> ProfileSettings {
    replacing(in: ProfileSettings(), with: settings)
  }

  public func replacing(in target: ProfileSettings, with source: ProfileSettings) -> ProfileSettings
  {
    var result = target
    switch self {
    case .soundOutput:
      result.audio.value.defaultOutputUID = source.audio.value.defaultOutputUID
      result.audio.value.outputVolume = source.audio.value.outputVolume
      result.audio.value.outputMuted = source.audio.value.outputMuted
    case .soundInput:
      result.audio.value.defaultInputUID = source.audio.value.defaultInputUID
      result.audio.value.inputVolume = source.audio.value.inputVolume
    case .keyboard:
      result.input.value.keyRepeatInterval = source.input.value.keyRepeatInterval
      result.input.value.initialKeyRepeatDelay = source.input.value.initialKeyRepeatDelay
    }
    return ProfileApplicabilityNormalizer().normalize(result)
  }
}

public struct SettingPreset: Codable, Hashable, Sendable, Identifiable {
  public var id: UUID
  public var name: String
  public var kind: SettingPresetKind
  public var settings: ProfileSettings

  public init(id: UUID = UUID(), name: String, kind: SettingPresetKind, settings: ProfileSettings) {
    self.id = id
    self.name = name
    self.kind = kind
    self.settings = kind.extracting(settings)
  }
}

public enum SettingPresetError: Error, Equatable, Sendable {
  case missing
  case duplicate
  case conflictingCategory
}

public enum ProfileComposition {
  /// A linked category is authoritative; inline settings remain for legacy
  /// profiles and for categories not yet converted to reusable settings.
  public static func resolve(_ profile: DeskProfile, presets: [SettingPreset]) throws -> DeskProfile
  {
    guard let links = profile.settingPresetIDs else { return profile }
    guard links.count <= SettingPresetKind.allCases.count else {
      throw SettingPresetError.conflictingCategory
    }
    var result = profile
    var categories = Set<SettingPresetKind>()
    var identifiers = Set<UUID>()
    for id in links {
      guard identifiers.insert(id).inserted else { throw SettingPresetError.duplicate }
      guard let preset = presets.first(where: { $0.id == id }) else {
        throw SettingPresetError.missing
      }
      guard categories.insert(preset.kind).inserted else {
        throw SettingPresetError.conflictingCategory
      }
      result.settings = preset.kind.replacing(in: result.settings, with: preset.settings)
    }
    return ProfileApplicabilityNormalizer().normalize(result)
  }

  public static func resolving(_ document: ProfileDocument) throws -> ProfileDocument {
    var result = document
    result.profiles = try document.profiles.map {
      try resolve($0, presets: document.settingPresets)
    }
    return result
  }
}
