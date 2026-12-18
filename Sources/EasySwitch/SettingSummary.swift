import Foundation

#if canImport(DeskSetupCore)
  import DeskSetupCore
#endif
#if canImport(DeskSetupSystem)
  import DeskSetupSystem
#endif

/// Only included supported settings are summarized. Runtime device names are
/// used when available; persistent raw device identifiers never become UI copy.
func appSettingSummary(_ settings: ProfileSettings, snapshot: SystemSnapshotResult?) -> String {
  let audio = settings.audio.value
  var parts: [String] = []
  func device(_ uid: String?, fallback: String) -> String {
    snapshot?.audioDeviceCatalog.first { $0.uid == uid }?.name ?? appLocalizedRuntime(fallback)
  }
  if audio.defaultOutputUID.isIncluded {
    parts.append(device(audio.defaultOutputUID.value, fallback: "Saved output device"))
  }
  if audio.outputVolume.isIncluded, let volume = audio.outputVolume.value, volume.isFinite,
    (0...1).contains(volume)
  {
    parts.append(
      String.localizedStringWithFormat(
        appLocalized("Output volume %@"), OperationPreview.volumePercentage(volume)))
  }
  if audio.outputMuted.isIncluded, let muted = audio.outputMuted.value {
    parts.append(appLocalized(muted ? "Output muted" : "Output unmuted"))
  }
  for (option, isDelay) in [
    (settings.input.value.keyRepeatInterval, false),
    (settings.input.value.initialKeyRepeatDelay, true),
  ] where option.isIncluded {
    parts.append(appKeyboardTargetSummary(option.value, isDelay: isDelay))
  }
  if audio.defaultInputUID.isIncluded {
    parts.append(device(audio.defaultInputUID.value, fallback: "Saved input device"))
  }
  if audio.inputVolume.isIncluded, let volume = audio.inputVolume.value, volume.isFinite,
    (0...1).contains(volume)
  {
    parts.append(
      String.localizedStringWithFormat(
        appLocalized("Input volume %@"), OperationPreview.volumePercentage(volume)))
  }
  return parts.isEmpty ? appLocalized("No settings added") : parts.joined(separator: " · ")
}

func appKeyboardTargetSummary(
  _ value: Double?, isDelay: Bool, languageCode: String? = nil
) -> String {
  func localized(_ key: String) -> String {
    if let languageCode { return appLocalizedRuntime(key, languageCode: languageCode) }
    return appLocalizedRuntime(key)
  }
  if !isDelay, value == KeyRepeatSpeed.off {
    return localized("Key repeat off")
  }
  guard let value, value.isFinite, (1...(isDelay ? 300.0 : 120.0)).contains(value) else {
    return localized(isDelay ? "Repeat delay" : "Key repeat speed")
  }
  // Match the adapter's experimental 60 Hz scale without snapping custom targets.
  let milliseconds = Int64((value * 1000 / 60).rounded())
  return String(
    format:
      localized(isDelay ? "Repeat delay %lld ms" : "Key repeat %lld ms"),
    milliseconds)
}
