import Foundation
import Testing

@testable import DeskSetupCore

@Suite("Legacy linked profile compatibility")
struct SettingPresetTests {
  @Test("independent duplication keeps resolved values and the legacy library atomically")
  func independentDuplication() async throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(
      "Standalone-\(UUID())", isDirectory: true)
    defer { try? FileManager.default.removeItem(at: directory) }
    let store = ProfileStore(directoryURL: directory)
    _ = try await store.load()
    let preset = SettingPreset(name: "Synthetic output", kind: .soundOutput, settings: values)
    let legacy = DeskProfile(
      name: "Synthetic legacy", settings: values, settingPresetIDs: [preset.id])
    try await store.replaceAll(with: ProfileDocument(profiles: [legacy], settingPresets: [preset]))
    let before = await store.currentDocument()
    let original = try #require(before.profiles.first)
    let duplicate = try await store.duplicateProfile(id: original.id, independentSettings: true)
    #expect(duplicate.settingPresetIDs == nil)
    #expect(duplicate.settings == original.settings)
    #expect(duplicate.settings.audio.value.outputMuted.value == true)
    #expect(!duplicate.settings.audio.value.outputMuted.isIncluded)
    let after = await store.currentDocument()
    #expect(after.settingPresets == before.settingPresets)
    #expect(after.profiles.first { $0.id == original.id } == original)
    let bytes = try Data(contentsOf: store.locations.primaryURL)
    let failing = ProfileStore(
      directoryURL: directory,
      fileOperations: .init(privateFileWriter: { data, url in
        if url.lastPathComponent == "profiles.json" { throw ProfileStorageError.io }
        try PrivateAtomicFileWriter().write(data, to: url)
      }))
    _ = try await failing.load()
    let beforeFailedDuplication = await failing.currentDocument()
    do {
      _ = try await failing.duplicateProfile(id: original.id, independentSettings: true)
      Issue.record("Accepted a failed independent duplication")
    } catch {}
    #expect(await failing.currentDocument() == beforeFailedDuplication)
    #expect(try Data(contentsOf: store.locations.primaryURL) == bytes)
  }

  private var values: ProfileSettings {
    var settings = ProfileSettings()
    settings.audio.value.outputVolume = .init(value: 0.4)
    settings.audio.value.outputMuted = .init(isIncluded: false, value: true)
    settings.audio.value.inputVolume = .init(value: 0.2)
    settings.input.value.keyRepeatInterval = .init(value: 2)
    return ProfileApplicabilityNormalizer().normalize(settings)
  }

  @Test(
    "category extraction preserves exclusions and excludes unrelated values",
    arguments: SettingPresetKind.allCases)
  func extraction(_ kind: SettingPresetKind) {
    let extracted = kind.extracting(values)
    #expect(ProfileSettingList.includedItems(in: extracted).allSatisfy(kind.items.contains))
    #expect(kind.extracting(extracted) == extracted)
    if kind == .soundOutput {
      #expect(extracted.audio.value.outputMuted.value == true)
      #expect(!extracted.audio.value.outputMuted.isIncluded)
      #expect(extracted.input.value.keyRepeatInterval.value == nil)
    }
  }

  @Test("resolving a legacy profile replaces only its linked categories")
  func composition() throws {
    let output = SettingPreset(name: "Synthetic output", kind: .soundOutput, settings: values)
    let keyboard = SettingPreset(name: "Synthetic keyboard", kind: .keyboard, settings: values)
    var inline = values
    inline.audio.value.outputVolume.value = 0.8
    let profile = DeskProfile(
      name: "Synthetic composed", settings: inline, settingPresetIDs: [output.id, keyboard.id])
    let resolved = try ProfileComposition.resolve(profile, presets: [output, keyboard])
    #expect(resolved.settings.audio.value.outputVolume.value == 0.4)
    #expect(resolved.settings.audio.value.outputMuted.value == true)
    #expect(!resolved.settings.audio.value.outputMuted.isIncluded)
    #expect(resolved.settings.audio.value.inputVolume == inline.audio.value.inputVolume)
    #expect(resolved.settings.input.value.keyRepeatInterval.value == 2)
  }

  @Test(
    "import rejects dangling, duplicate and conflicting links instead of trusting cached values")
  func invalidReferences() throws {
    let a = SettingPreset(name: "Synthetic A", kind: .soundOutput, settings: values)
    let b = SettingPreset(name: "Synthetic B", kind: .soundOutput, settings: values)
    for links in [[UUID()], [a.id, a.id], [a.id, b.id]] {
      let document = ProfileDocument(
        profiles: [DeskProfile(name: "Synthetic", settingPresetIDs: links)], settingPresets: [a, b])
      #expect(throws: ProfileValidationError.self) { try ProfileJSONCodec().encode(document) }
    }
  }

  @Test("import validates names, category isolation, duplicate IDs, count and value ranges")
  func invalidPresets() throws {
    let good = SettingPreset(name: "Synthetic", kind: .soundOutput, settings: values)
    var blank = good
    blank.name = " "
    var tooLong = good
    tooLong.name = String(repeating: "x", count: 1025)
    var outside = good
    outside.settings.input.value.keyRepeatInterval = .init(value: 2)
    var badValue = good
    badValue.settings.audio.value.outputVolume.value = 5
    for presets in [
      [blank], [tooLong], [outside], [badValue], [good, good], Array(repeating: good, count: 1501),
    ] {
      #expect(throws: ProfileValidationError.self) {
        try ProfileJSONCodec().encode(ProfileDocument(settingPresets: presets))
      }
    }
  }

  @Test("round trip resolves authoritative settings and retains shared identities")
  func roundTrip() throws {
    let preset = SettingPreset(name: "Synthetic output", kind: .soundOutput, settings: values)
    let profile = DeskProfile(name: "Synthetic stale cache", settingPresetIDs: [preset.id])
    let document = ProfileDocument(profiles: [profile], settingPresets: [preset])
    let decoded = try ProfileJSONCodec().decode(ProfileJSONCodec().encode(document)).document
    #expect(decoded.settingPresets == [preset])
    #expect(decoded.profiles[0].settingPresetIDs == [preset.id])
    #expect(decoded.profiles[0].settings.audio.value.outputVolume.value == 0.4)
  }

  @Test("schema one upgrades without changing legacy profile values or metadata")
  func migration() throws {
    let codec = ProfileJSONCodec()
    let document = ProfileDocument(profiles: [
      DeskProfile(
        name: "Synthetic legacy", settings: values,
        createdAt: Date(timeIntervalSince1970: 1_700_000_000),
        updatedAt: Date(timeIntervalSince1970: 1_700_000_000))
    ])
    var object = try #require(
      JSONSerialization.jsonObject(with: codec.encode(document)) as? [String: Any])
    object["schemaVersion"] = 1
    object.removeValue(forKey: "savedSettings")
    let decoded = try codec.decode(JSONSerialization.data(withJSONObject: object))
    #expect(decoded.originalSchemaVersion == 1 && decoded.wasMigrated)
    #expect(decoded.document.profiles == document.profiles)
    #expect(decoded.document.settingPresets.isEmpty)
  }
}
