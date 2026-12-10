import DeskSetupCore
import Testing

@Suite("Profile setting list")
struct ProfileSettingListTests {
  @Test("restoring an output device restores only its controls that are still selected")
  func oneTimeSelectionPreservesExplicitChoices() {
    let profile = DeskProfile(name: "Synthetic review selection", settings: values)
    var selection = ApplySettingSelection(
      excludedSettings: [.audioDefaultOutput, .audioOutputMute, .keyboardKeyRepeatSpeed])
    let scoped = selection.project(profile).settings
    #expect(
      selection.exclusions(in: profile.settings)[.audioOutputMute]
        == .requiredDevice(.audioDefaultOutput))
    #expect(
      ProfileSettingList.includedItems(in: scoped) == [
        .audioDefaultInput, .audioInputVolume, .keyboardRepeatDelay,
      ])
    #expect(
      scoped.audio.value.outputVolume.value == profile.settings.audio.value.outputVolume.value)

    selection.excludedSettings.remove(.audioDefaultOutput)
    #expect(selection.exclusions(in: profile.settings)[.audioOutputMute] == .user)
    #expect(
      ProfileSettingList.includedItems(in: selection.project(profile).settings) == [
        .audioDefaultOutput, .audioOutputVolume, .audioDefaultInput, .audioInputVolume,
        .keyboardRepeatDelay,
      ])
    #expect(profile.settings == values)
  }

  @Test("adding one item never opts in its neighbours", arguments: ProfileSettingList.order)
  func addsOnlyRequestedItem(_ item: VisibleSettingKind) {
    var settings = ProfileSettings()
    #expect(
      ProfileSettingList.add(
        item, to: &settings, suggestedValues: values,
        available: Set(ProfileSettingList.order)))
    #expect(ProfileSettingList.includedItems(in: settings) == [item])
    #expect(
      settings.audio.isIncluded
        == [
          .audioDefaultOutput, .audioOutputVolume,
          .audioOutputMute, .audioDefaultInput, .audioInputVolume,
        ].contains(item))
    #expect(
      settings.input.isIncluded == [.keyboardKeyRepeatSpeed, .keyboardRepeatDelay].contains(item))
    let once = settings
    #expect(!ProfileSettingList.add(item, to: &settings, suggestedValues: .init(), available: []))
    #expect(settings == once)
  }

  @Test(
    "exclude and restore retain exact saved values even without runtime availability",
    arguments: ProfileSettingList.order)
  func retainsSavedValue(_ item: VisibleSettingKind) {
    var settings = values
    ProfileSettingList.exclude(item, from: &settings)
    #expect(!ProfileSettingList.includedItems(in: settings).contains(item))
    #expect(ProfileSettingList.canAdd(item, to: settings, available: []))
    #expect(ProfileSettingList.add(item, to: &settings, suggestedValues: .init(), available: []))
    #expect(settings == values)
  }

  @Test(
    "an unavailable empty item is rejected without changing the draft",
    arguments: ProfileSettingList.order)
  func rejectsUnavailableEmptyItem(_ item: VisibleSettingKind) {
    var settings = ProfileSettings()
    let before = settings
    #expect(!ProfileSettingList.canAdd(item, to: settings, available: []))
    #expect(!ProfileSettingList.add(item, to: &settings, suggestedValues: values, available: []))
    #expect(settings == before)
  }

  @Test("included missing values remain visible for validation and removal")
  func keepsInvalidItemVisible() {
    var settings = ProfileSettings()
    settings.audio.value.defaultOutputUID.isIncluded = true
    settings.input.value.keyRepeatInterval.isIncluded = true
    #expect(
      ProfileSettingList.includedItems(in: settings) == [
        .audioDefaultOutput, .keyboardKeyRepeatSpeed,
      ])
    ProfileSettingList.exclude(.audioDefaultOutput, from: &settings)
    ProfileSettingList.exclude(.keyboardKeyRepeatSpeed, from: &settings)
    #expect(ProfileSettingList.includedItems(in: settings).isEmpty)
    #expect(!settings.audio.isIncluded && !settings.input.isIncluded)
  }

  @Test("empty profiles have no implicit list entries; a device can await explicit choice")
  func emptyAndDeviceChoice() {
    var settings = ProfileSettings()
    #expect(ProfileSettingList.includedItems(in: settings).isEmpty)
    #expect(
      ProfileSettingList.add(
        .audioDefaultOutput, to: &settings,
        suggestedValues: .init(), available: [.audioDefaultOutput]))
    #expect(ProfileSettingList.includedItems(in: settings) == [.audioDefaultOutput])
    #expect(settings.audio.value.defaultOutputUID.value == nil)
  }

  @Test("existing selected items survive current-schema encode and decode")
  func roundTrip() throws {
    var settings = values
    for item in [.audioOutputMute, .audioDefaultInput, .audioInputVolume, .keyboardRepeatDelay]
      as [VisibleSettingKind]
    {
      ProfileSettingList.exclude(item, from: &settings)
    }
    let document = ProfileDocument(profiles: [
      DeskProfile(name: "Synthetic selective profile", settings: settings)
    ])
    let decoded = try ProfileJSONCodec().decode(ProfileJSONCodec().encode(document)).document
    #expect(decoded.schemaVersion == ProfileDocument.currentSchemaVersion)
    #expect(decoded.profiles[0].settings == settings)
    #expect(
      ProfileSettingList.includedItems(in: decoded.profiles[0].settings) == [
        .audioDefaultOutput, .audioOutputVolume, .keyboardKeyRepeatSpeed,
      ])
  }

  private var values: ProfileSettings {
    ProfileApplicabilityNormalizer().normalize(
      ProfileSettings(
        audio: .init(
          value: .init(
            defaultInputUID: .init(value: "synthetic-input"),
            defaultOutputUID: .init(value: "synthetic-output"),
            inputVolume: .init(value: 0.44), outputVolume: .init(value: 0.72),
            outputMuted: .init(value: false))),
        input: .init(
          value: .init(keyRepeatInterval: .init(value: 24), initialKeyRepeatDelay: .init(value: 90))
        )))
  }
}
