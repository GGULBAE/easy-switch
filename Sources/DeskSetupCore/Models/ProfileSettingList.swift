import Foundation

/// The editable list is a projection of schema-v1 inclusion flags, not a second
/// collection of settings. Excluding an item always retains its saved value.
public enum ProfileSettingList {
  public static let order: [VisibleSettingKind] = [
    .audioDefaultOutput, .audioOutputVolume, .audioOutputMute,
    .audioDefaultInput, .audioInputVolume, .keyboardKeyRepeatSpeed, .keyboardRepeatDelay,
  ]

  public static func includedItems(in settings: ProfileSettings) -> [VisibleSettingKind] {
    order.filter { state($0, in: settings).included }
  }

  public static func canAdd(
    _ item: VisibleSettingKind, to settings: ProfileSettings,
    available: Set<VisibleSettingKind>
  ) -> Bool {
    let saved = state(item, in: settings)
    return !saved.included && (saved.hasValue || available.contains(item))
  }

  /// A saved value takes precedence over a read-only suggestion. Availability
  /// permits an empty device row so the user can explicitly choose a device.
  @discardableResult
  public static func add(
    _ item: VisibleSettingKind, to settings: inout ProfileSettings,
    suggestedValues: ProfileSettings, available: Set<VisibleSettingKind>
  ) -> Bool {
    guard canAdd(item, to: settings, available: available) else { return false }
    update(item, in: &settings, included: true, suggestedValues: suggestedValues)
    return true
  }

  public static func exclude(_ item: VisibleSettingKind, from settings: inout ProfileSettings) {
    update(item, in: &settings, included: false, suggestedValues: .init())
  }

  private static func state(
    _ item: VisibleSettingKind, in settings: ProfileSettings
  ) -> (included: Bool, hasValue: Bool) {
    func valueState<T>(_ option: SettingOption<T?>) -> (Bool, Bool) {
      (option.isIncluded, option.value != nil)
    }
    switch item {
    case .audioDefaultOutput: return valueState(settings.audio.value.defaultOutputUID)
    case .audioOutputVolume: return valueState(settings.audio.value.outputVolume)
    case .audioOutputMute: return valueState(settings.audio.value.outputMuted)
    case .audioDefaultInput: return valueState(settings.audio.value.defaultInputUID)
    case .audioInputVolume: return valueState(settings.audio.value.inputVolume)
    case .keyboardKeyRepeatSpeed: return valueState(settings.input.value.keyRepeatInterval)
    case .keyboardRepeatDelay: return valueState(settings.input.value.initialKeyRepeatDelay)
    }
  }

  private static func update(
    _ item: VisibleSettingKind, in settings: inout ProfileSettings,
    included: Bool, suggestedValues: ProfileSettings
  ) {
    func select<T>(_ option: inout SettingOption<T?>, suggestion: T?) {
      if included, option.value == nil { option.value = suggestion }
      option.isIncluded = included
    }
    switch item {
    case .audioDefaultOutput:
      select(
        &settings.audio.value.defaultOutputUID,
        suggestion: suggestedValues.audio.value.defaultOutputUID.value)
    case .audioOutputVolume:
      select(
        &settings.audio.value.outputVolume,
        suggestion: suggestedValues.audio.value.outputVolume.value)
    case .audioOutputMute:
      select(
        &settings.audio.value.outputMuted, suggestion: suggestedValues.audio.value.outputMuted.value
      )
    case .audioDefaultInput:
      select(
        &settings.audio.value.defaultInputUID,
        suggestion: suggestedValues.audio.value.defaultInputUID.value)
    case .audioInputVolume:
      select(
        &settings.audio.value.inputVolume, suggestion: suggestedValues.audio.value.inputVolume.value
      )
    case .keyboardKeyRepeatSpeed:
      select(
        &settings.input.value.keyRepeatInterval,
        suggestion: suggestedValues.input.value.keyRepeatInterval.value)
    case .keyboardRepeatDelay:
      select(
        &settings.input.value.initialKeyRepeatDelay,
        suggestion: suggestedValues.input.value.initialKeyRepeatDelay.value)
    }
    settings = ProfileApplicabilityNormalizer().normalize(settings)
  }
}
