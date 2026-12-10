import Foundation
import XCTest

@testable import DeskSetupCore

final class MigrationTests: XCTestCase {
  func testSequentialMigrationFromSchemaZero() throws {
    let date = Date(timeIntervalSince1970: 1_700_000_000)
    let original = ProfileDocument(
      profiles: [DeskProfile(name: "Desk", createdAt: date, updatedAt: date)],
      updatedAt: date
    )
    let schemaZeroData = try dataByChangingSchema(in: ProfileJSONCodec().encode(original), to: 0)

    let decoded = try ProfileJSONCodec().decode(schemaZeroData)

    XCTAssertEqual(decoded.originalSchemaVersion, 0)
    XCTAssertTrue(decoded.wasMigrated)
    XCTAssertEqual(decoded.document, original)
  }

  func testMissingSchemaVersionIsRejected() throws {
    let original = ProfileDocument(updatedAt: Date(timeIntervalSince1970: 1_700_000_000))
    let currentData = try ProfileJSONCodec().encode(original)
    var object = try XCTUnwrap(
      try JSONSerialization.jsonObject(with: currentData) as? [String: Any])
    object.removeValue(forKey: "schemaVersion")

    let data = try JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])

    XCTAssertThrowsError(try ProfileDocumentMigrator().migrate(data)) { error in
      XCTAssertEqual(error as? ProfileStorageError, .invalidJSON)
    }
  }

  func testBooleanSchemaVersionsAreRejected() throws {
    let currentData = try ProfileJSONCodec().encode(ProfileDocument())

    for value in [false, true] {
      let data = try dataByChangingSchema(in: currentData, to: value)
      XCTAssertThrowsError(try ProfileDocumentMigrator().migrate(data)) { error in
        XCTAssertEqual(error as? ProfileStorageError, .invalidJSON)
      }
    }
  }

  func testFractionalSchemaVersionIsRejected() throws {
    let data = try dataByChangingSchema(
      in: ProfileJSONCodec().encode(ProfileDocument()),
      to: 0.5
    )

    XCTAssertThrowsError(try ProfileDocumentMigrator().migrate(data)) { error in
      XCTAssertEqual(error as? ProfileStorageError, .invalidJSON)
    }
  }

  func testCurrentSchemaDoesNotMigrate() throws {
    let document = ProfileDocument(updatedAt: Date(timeIntervalSince1970: 1_700_000_000))
    let decoded = try ProfileJSONCodec().decode(ProfileJSONCodec().encode(document))
    XCTAssertFalse(decoded.wasMigrated)
    XCTAssertEqual(decoded.document, document)
  }

  func testMissingAdditiveSettingsKeysDecodeAsDormant() throws {
    let encoder = JSONEncoder()
    let decoder = JSONDecoder()

    var audioObject = try XCTUnwrap(
      JSONSerialization.jsonObject(with: encoder.encode(AudioProfileSettings()))
        as? [String: Any]
    )
    audioObject.removeValue(forKey: "inputVolume")
    let audio = try decoder.decode(
      AudioProfileSettings.self,
      from: JSONSerialization.data(withJSONObject: audioObject)
    )

    var networkObject = try XCTUnwrap(
      JSONSerialization.jsonObject(with: encoder.encode(NetworkProfileSettings()))
        as? [String: Any]
    )
    networkObject.removeValue(forKey: "serviceIPv4")
    let network = try decoder.decode(
      NetworkProfileSettings.self,
      from: JSONSerialization.data(withJSONObject: networkObject)
    )

    var inputObject = try XCTUnwrap(
      JSONSerialization.jsonObject(with: encoder.encode(InputProfileSettings()))
        as? [String: Any]
    )
    inputObject.removeValue(forKey: "keyboardBrightness")
    let input = try decoder.decode(
      InputProfileSettings.self,
      from: JSONSerialization.data(withJSONObject: inputObject)
    )

    XCTAssertNil(audio.inputVolume.value)
    XCTAssertFalse(audio.inputVolume.isIncluded)
    XCTAssertTrue(network.serviceIPv4.isEmpty)
    XCTAssertNil(input.keyboardBrightness.value)
    XCTAssertFalse(input.keyboardBrightness.isIncluded)
    XCTAssertEqual(
      try decoder.decode(InputProfileSettings.self, from: encoder.encode(input)),
      input
    )
  }

  func testSchemaOneProfileWithoutKeyboardBrightnessDecodesAndRoundTrips() throws {
    let date = Date(timeIntervalSince1970: 1_700_000_000)
    let codec = ProfileJSONCodec()
    let original = ProfileDocument(
      profiles: [DeskProfile(name: "Existing profile", createdAt: date, updatedAt: date)],
      updatedAt: date
    )
    var object = try XCTUnwrap(
      JSONSerialization.jsonObject(with: codec.encode(original)) as? [String: Any]
    )
    object["schemaVersion"] = 1
    XCTAssertEqual(object["schemaVersion"] as? Int, 1)
    var profiles = try XCTUnwrap(object["profiles"] as? [[String: Any]])
    var profile = try XCTUnwrap(profiles.first)
    var settings = try XCTUnwrap(profile["settings"] as? [String: Any])
    var input = try XCTUnwrap(settings["input"] as? [String: Any])
    var inputValue = try XCTUnwrap(input["value"] as? [String: Any])
    inputValue.removeValue(forKey: "keyboardBrightness")
    input["value"] = inputValue
    settings["input"] = input
    profile["settings"] = settings
    profiles[0] = profile
    object["profiles"] = profiles

    let decoded = try codec.decode(JSONSerialization.data(withJSONObject: object))
    let decodedInput = try XCTUnwrap(decoded.document.profiles.first).settings.input.value

    XCTAssertEqual(decoded.originalSchemaVersion, 1)
    XCTAssertTrue(decoded.wasMigrated)
    XCTAssertEqual(decodedInput.keyboardBrightness, .init(isIncluded: false, value: nil))
    XCTAssertEqual(
      try codec.decode(codec.encode(decoded.document)).document,
      decoded.document
    )
  }

  func testLegacyKeyboardBrightnessValueRoundTripsDormantWithoutActivatingInput() throws {
    let codec = ProfileJSONCodec()
    let profile = DeskProfile(
      name: "Legacy keyboard profile",
      settings: ProfileSettings(
        input: .init(
          isIncluded: true,
          value: .init(
            keyboardBrightness: .init(isIncluded: true, value: 0.65)
          )
        )
      )
    )

    let decoded = try codec.decode(codec.encode(ProfileDocument(profiles: [profile])))
    let input = try XCTUnwrap(decoded.document.profiles.first).settings.input

    XCTAssertFalse(input.isIncluded)
    XCTAssertFalse(input.value.keyboardBrightness.isIncluded)
    XCTAssertEqual(input.value.keyboardBrightness.value, 0.65)
    XCTAssertEqual(
      try codec.decode(codec.encode(decoded.document)).document,
      decoded.document
    )
  }

  func testCurrentSchemaApplicabilityNormalizationPreservesValuesAndIsIdempotent() throws {
    let document = unsupportedSnapshotDocument()
    let codec = ProfileJSONCodec()

    let decoded = try codec.decode(codec.encode(document))
    let profile = try XCTUnwrap(decoded.document.profiles.first)
    let display = try XCTUnwrap(profile.settings.display.value.displays.first)

    XCTAssertFalse(decoded.wasMigrated)
    XCTAssertTrue(decoded.wasNormalized)
    XCTAssertTrue(decoded.requiresPersistence)
    XCTAssertEqual(display.rotationDegrees.value, 180)
    XCTAssertFalse(display.rotationDegrees.isIncluded)
    XCTAssertFalse(display.isActive.value)
    XCTAssertFalse(display.isActive.isIncluded)
    XCTAssertEqual(profile.settings.network.value.ipv4.value, .dhcp)
    XCTAssertFalse(profile.settings.network.value.ipv4.isIncluded)
    XCTAssertEqual(profile.settings.network.value.dnsServers.value, ["192.0.2.53"])
    XCTAssertFalse(profile.settings.network.value.dnsServers.isIncluded)
    XCTAssertFalse(profile.settings.display.isIncluded)
    XCTAssertFalse(display.isPrimary.isIncluded)
    XCTAssertFalse(display.mode.isIncluded)
    XCTAssertFalse(profile.settings.network.isIncluded)

    let decodedAgain = try codec.decode(codec.encode(decoded.document))
    XCTAssertFalse(decodedAgain.wasNormalized)
    XCTAssertFalse(decodedAgain.requiresPersistence)
    XCTAssertEqual(decodedAgain.document, decoded.document)
  }

  func testNormalizationDoesNotBypassImportedValueValidation() throws {
    let codec = ProfileJSONCodec()
    let data = try codec.encode(unsupportedSnapshotDocument())
    let json = try XCTUnwrap(String(data: data, encoding: .utf8))
    let invalidJSON = json.replacingOccurrences(
      of: "192.0.2.53",
      with: "not-an-address"
    )
    XCTAssertNotEqual(invalidJSON, json)

    XCTAssertThrowsError(try codec.decode(Data(invalidJSON.utf8))) { error in
      guard let validation = error as? ProfileValidationError else {
        return XCTFail("Expected ProfileValidationError, got \(error)")
      }
      XCTAssertTrue(
        validation.issues.contains { issue in
          guard case .invalidValue(let path, let reason) = issue else { return false }
          return path.hasSuffix(".dnsServers[0]") && reason == .malformedIPAddress
        }
      )
    }
  }

  func testFutureSchemaIsRejectedWithoutMigration() throws {
    let data = try dataByChangingSchema(
      in: ProfileJSONCodec().encode(ProfileDocument()),
      to: ProfileDocument.currentSchemaVersion + 1
    )

    XCTAssertThrowsError(try ProfileJSONCodec().decode(data)) { error in
      XCTAssertEqual(
        error as? ProfileStorageError,
        .unsupportedSchema(
          found: ProfileDocument.currentSchemaVersion + 1,
          current: ProfileDocument.currentSchemaVersion)
      )
    }
  }

  func testMissingSequentialStepFailsExplicitly() throws {
    let data = try dataByChangingSchema(
      in: ProfileJSONCodec().encode(ProfileDocument()),
      to: 0
    )
    let migrator = ProfileDocumentMigrator(steps: [])

    XCTAssertThrowsError(try migrator.migrate(data)) { error in
      XCTAssertEqual(error as? ProfileStorageError, .missingMigration(fromVersion: 0))
    }
  }

  private func dataByChangingSchema(in data: Data, to version: Any) throws -> Data {
    var object = try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [String: Any])
    object["schemaVersion"] = version
    return try JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])
  }

  private func unsupportedSnapshotDocument() -> ProfileDocument {
    let display = DisplayTargetSettings(
      identity: DisplayIdentity(productName: "Synthetic Panel"),
      isPrimary: .init(isIncluded: false, value: false),
      origin: .init(isIncluded: false, value: DisplayPoint(x: 0, y: 0)),
      mirroring: .init(isIncluded: false, value: .extended),
      mode: .init(
        isIncluded: false,
        value: DisplayMode(width: 1_920, height: 1_080, refreshRate: 60)
      ),
      rotationDegrees: .init(value: 180),
      isActive: .init(value: false)
    )
    var settings = ProfileSettings()
    settings.display = .init(isIncluded: true, value: .init(displays: [display]))
    settings.network = .init(
      isIncluded: true,
      value: .init(
        ipv4: .init(value: .dhcp),
        dnsServers: .init(value: ["192.0.2.53"]),
        webProxy: .init(value: .init(enabled: true, host: "proxy.invalid", port: 8_080))
      )
    )
    let timestamp = Date(timeIntervalSince1970: 1_700_000_000)
    return ProfileDocument(
      profiles: [
        DeskProfile(
          name: "Synthetic",
          settings: settings,
          createdAt: timestamp,
          updatedAt: timestamp
        )
      ],
      updatedAt: timestamp
    )
  }
}
