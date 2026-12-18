import SwiftUI

#if canImport(DeskSetupCore)
  import DeskSetupCore
#endif
#if canImport(DeskSetupPresentation)
  import DeskSetupPresentation
#endif
#if canImport(DeskSetupSystem)
  import DeskSetupSystem
#endif

enum ProfileWorkspaceLayoutPolicy {
  static let sidebarWidth: CGFloat = 210
  static let minimumEditorWidth: CGFloat = 390
  static let dividerWidth: CGFloat = 1
  static let sidebarActionInset: CGFloat = 12
  static let formBottomInset: CGFloat = 16
  static let minimumContentWidth = sidebarWidth + dividerWidth + minimumEditorWidth
}

struct ProfileEditorCatalogSession: Equatable, Sendable {
  private(set) var generation: UInt64?
  private(set) var snapshot: SystemSnapshotResult?
  private(set) var isAwaitingRefresh = false
  private(set) var hasConsumedRefresh = false

  mutating func beginPresentation(
    generation: UInt64,
    snapshot: SystemSnapshotResult?,
    isRefreshInProgress: Bool
  ) {
    guard self.generation != generation else {
      if isRefreshInProgress {
        beginRefresh()
      } else {
        observe(snapshot: snapshot)
      }
      return
    }
    self.generation = generation
    self.snapshot = snapshot
    isAwaitingRefresh = isRefreshInProgress
    hasConsumedRefresh = false
  }

  mutating func beginRefresh() {
    guard !hasConsumedRefresh else { return }
    isAwaitingRefresh = true
  }

  mutating func observe(snapshot: SystemSnapshotResult?) {
    guard let snapshot else { return }
    if self.snapshot == nil {
      self.snapshot = snapshot
      if isAwaitingRefresh {
        isAwaitingRefresh = false
        hasConsumedRefresh = true
      }
      return
    }
    guard isAwaitingRefresh, !hasConsumedRefresh else { return }
    self.snapshot = snapshot
    isAwaitingRefresh = false
    hasConsumedRefresh = true
  }

  mutating func finishRefresh(snapshot: SystemSnapshotResult?) {
    guard isAwaitingRefresh, !hasConsumedRefresh else {
      isAwaitingRefresh = false
      return
    }
    if let snapshot {
      self.snapshot = snapshot
    }
    isAwaitingRefresh = false
    hasConsumedRefresh = true
  }
}

enum ProfileEditorSavePolicy {
  static func canAttemptSave(hasDraft: Bool, isDirty: Bool, isBusy: Bool) -> Bool {
    hasDraft && isDirty && !isBusy
  }
}

enum UnsavedPromptValidationAction: Equatable, Sendable {
  case none
  case cancelDeferredActionAndDismiss
  case focusAndShowValidationSummary(DraftFieldIdentifier)
}

struct UnsavedPromptValidationHandoff: Equatable, Sendable {
  private var pendingFocus: DraftFieldIdentifier?

  mutating func rejectInvalidSave(
    firstInvalidField: DraftFieldIdentifier?
  ) -> UnsavedPromptValidationAction {
    pendingFocus = firstInvalidField
    return .cancelDeferredActionAndDismiss
  }

  mutating func presentationChanged(
    isPresented: Bool
  ) -> UnsavedPromptValidationAction {
    guard !isPresented, let pendingFocus else { return .none }
    self.pendingFocus = nil
    return .focusAndShowValidationSummary(pendingFocus)
  }
}

enum ProfileEditorSurfacePolicy {
  static let visibleGroups: Set<SettingGroup> = [.audio, .input]
  static let showsActivationControl = false
  static let showsUnsupportedControls = false
  static let showsDescription = false
  static let showsConditions = false
  static let showsCurrentSettingsDraftRefresh = false
}

enum ProfileEditorStepPolicy {
  static let orderedGroups: [SettingGroup] = [.audio, .input]

  static func group(for fieldID: DraftFieldIdentifier) -> SettingGroup? {
    let rawValue = fieldID.rawValue
    if rawValue.hasPrefix("settings.audio") { return .audio }
    if rawValue.hasPrefix("settings.input") { return .input }
    return nil
  }

}

enum ProfileEditorNetworkSelectionPolicy {
  static func identity(
    for fieldID: DraftFieldIdentifier,
    in targets: [NetworkServiceIPv4Settings]
  ) -> NetworkServiceIdentity? {
    targets.indices.first { index in
      fieldID.rawValue.hasPrefix("settings.network.serviceIPv4.\(index).")
    }.map { targets[$0].identity }
  }

  static func updatingInclusion(
    in targets: [NetworkServiceIPv4Settings],
    selectedIdentity: NetworkServiceIdentity,
    isIncluded: Bool,
    runtimeChoices: [NetworkServiceIPv4Settings]
  ) -> [NetworkServiceIPv4Settings] {
    var updated = targets
    if let index = updated.firstIndex(where: { $0.identity == selectedIdentity }) {
      updated[index].configuration.isIncluded = isIncluded
      if isIncluded, updated[index].configuration.value == nil {
        updated[index].configuration.value = .dhcp
      }
    } else if isIncluded,
      var runtime = runtimeChoices.first(where: { $0.identity == selectedIdentity })
    {
      runtime.configuration.isIncluded = true
      runtime.configuration.value = runtime.configuration.value ?? .dhcp
      updated.append(runtime)
    }
    return updated
  }
}

enum ProfileManagementAction: Hashable, Sendable {
  case create
  case duplicate
  case delete
  case moveUp
  case moveDown
  case importProfiles
  case exportSavedProfiles
}

extension ProfileManagementAction {
  var titleKey: String {
    switch self {
    case .create: "New Profile"
    case .duplicate: "Duplicate Profile"
    case .delete: "Delete Profile"
    case .moveUp: "Move Up"
    case .moveDown: "Move Down"
    case .importProfiles: "Import…"
    case .exportSavedProfiles: ProfileExportScopePolicy.actionTitle
    }
  }
}

enum ProfileManagementActionPolicy {
  static let primaryActions: [ProfileManagementAction] = [.create]
  static let secondaryActionGroups: [[ProfileManagementAction]] = [
    [.duplicate, .delete],
    [.moveUp, .moveDown],
    [.importProfiles, .exportSavedProfiles],
  ]
  static let toolbarGroups: [[ProfileManagementAction]] = [
    [.create, .duplicate, .delete], [.moveUp, .moveDown], [.importProfiles, .exportSavedProfiles],
  ]
}

enum ProfileExportScopePolicy {
  static let actionTitle = "Export Saved Profiles…"
  static let unsavedDraftNotice =
    "Export uses saved profiles only. Unsaved changes are not included."
  static let accessibilityHint =
    "Exports all saved profiles to a local JSON file; the unsaved draft is not included"
}

enum ProfileStorageFooterPolicy {
  static func showsStorageStatus(
    hasGlobalStorageFailure: Bool,
    editorOwnsCurrentError: Bool
  ) -> Bool {
    !hasGlobalStorageFailure && !editorOwnsCurrentError
  }

  static func showsFooter(showsStorageStatus: Bool) -> Bool {
    showsStorageStatus
  }
}

enum ProfileEditorErrorVisibilityPolicy {
  static func showsEditorError(hasGlobalStorageFailure: Bool) -> Bool {
    !hasGlobalStorageFailure
  }
}

enum ProfileWorkspaceInteractionPolicy {
  static func isDisabled(
    isMutationLocked: Bool,
    hasGlobalStorageFailure: Bool
  ) -> Bool {
    isMutationLocked || hasGlobalStorageFailure
  }
}

enum ProfileStorageFailureAccessibilityPolicy {
  static let movesFocusToHeadingOnPresentation = true
}

private struct ProfileStorageFailureOwnershipModifier: ViewModifier {
  @ObservedObject var model: ApplicationModel
  @ObservedObject var profileEditor: ProfileEditorModel

  func body(content: Content) -> some View {
    content
      .onChange(of: model.profileStorageFailure) { _, failure in
        if failure != nil {
          profileEditor.clearTransientFeedback()
        }
      }
      .onChange(of: profileEditor.activity) {
        if model.profileStorageFailure != nil {
          profileEditor.clearTransientFeedback()
        }
      }
  }
}

enum ProfileSettingLayoutPolicy {
  static let formHorizontalInset: CGFloat = 18
  static let optionContentInset: CGFloat = 10
}

enum ProfileSettingRowStylePolicy {
  static let contentLeadingInset: CGFloat = 4
  static let cornerRadius: CGFloat = 8

  static func backgroundOpacity(increasedContrast: Bool) -> Double {
    increasedContrast ? 0.5 : 0.24
  }

  static func borderOpacity(increasedContrast: Bool) -> Double {
    increasedContrast ? 0.34 : 0.06
  }

  static func borderWidth(increasedContrast: Bool) -> CGFloat {
    increasedContrast ? 1.5 : 1
  }

  static func warningBorderOpacity(increasedContrast: Bool) -> Double {
    increasedContrast ? 0.7 : 0.35
  }
}

enum ProfileEditorEmptyStateCopy {
  static let noProfilesDescription =
    "Capture from the tray, or choose + to create a blank profile."
  static let noSelectionDescription =
    "Select a profile, or choose + to create one."
}

enum ProfileDeletionConfirmationCopy {
  static let standardFormat =
    "This removes %@ from local profile storage. This action cannot be undone."
  static let unsavedChangesFormat =
    "This permanently removes %@ and discards its unsaved changes. This action cannot be undone."

  static func format(discardsUnsavedChanges: Bool) -> String {
    discardsUnsavedChanges ? unsavedChangesFormat : standardFormat
  }

  static func message(
    profileName: String,
    discardsUnsavedChanges: Bool
  ) -> String {
    String.localizedStringWithFormat(
      appLocalizedRuntime(format(discardsUnsavedChanges: discardsUnsavedChanges)),
      profileName
    )
  }
}

struct ProfileEditorAudioVolumeCapability: Equatable, Sendable {
  let isWritable: Bool
  let suggestedValue: Double?
}

enum ProfileEditorAudioVolumeCapabilityResolver {
  static func resolve(
    role: AudioVolumeCatalogRole,
    selectedDevice: SettingOption<String?>,
    currentDeviceUID: String?,
    catalog: [AudioVolumeControlCatalogEntry]
  ) -> ProfileEditorAudioVolumeCapability {
    let targetDeviceUID = selectedDevice.isIncluded ? selectedDevice.value : currentDeviceUID
    guard
      let targetDeviceUID,
      let entry = catalog.first(where: {
        $0.role == role && $0.deviceUID == targetDeviceUID
      })
    else {
      return ProfileEditorAudioVolumeCapability(isWritable: false, suggestedValue: nil)
    }
    return ProfileEditorAudioVolumeCapability(
      isWritable: entry.canApply && entry.currentValue != nil,
      suggestedValue: entry.currentValue
    )
  }
}

struct ProfileEditorAudioMuteCapability: Equatable, Sendable {
  let isWritable: Bool
  let suggestedValue: Bool?
}

enum ProfileEditorAudioMuteCapabilityResolver {
  static func resolve(
    selectedDevice: SettingOption<String?>,
    currentDeviceUID: String?,
    catalog: [AudioMuteControlCatalogEntry]
  ) -> ProfileEditorAudioMuteCapability {
    let targetDeviceUID = selectedDevice.isIncluded ? selectedDevice.value : currentDeviceUID
    guard
      let targetDeviceUID,
      let entry = catalog.first(where: { $0.deviceUID == targetDeviceUID })
    else {
      return ProfileEditorAudioMuteCapability(isWritable: false, suggestedValue: nil)
    }
    return ProfileEditorAudioMuteCapability(
      isWritable: entry.canApply && entry.currentValue != nil,
      suggestedValue: entry.currentValue
    )
  }
}

enum ProfileEditorUnavailableIncludedSettingPolicy {
  static func showsRepairControl(
    isIncluded: Bool,
    isRuntimeAvailable: Bool,
    hasRuntimeEvidence: Bool
  ) -> Bool {
    isIncluded && hasRuntimeEvidence && !isRuntimeAvailable
  }

  static func unavailableNetworkServiceIndices(
    in targets: [NetworkServiceIPv4Settings],
    kind: NetworkServiceKind,
    availableIdentities: Set<NetworkServiceIdentity>
  ) -> [Int] {
    targets.indices.filter { index in
      let target = targets[index]
      return target.identity.kind == kind
        && target.configuration.isIncluded
        && !availableIdentities.contains(target.identity)
    }
  }
}

enum ProfileEditorKeyboardOptionPolicy {
  enum Scale: Equatable, Sendable {
    case keyRepeatSpeed
    case repeatDelay
  }

  // Match the Settings slider's order, with Off before the slowest enabled step.
  static let keyRepeatSteps: [Double] = [KeyRepeatSpeed.off, 120, 90, 60, 30, 12, 5, 2]
  static let repeatDelaySteps: [Double] = [120, 94, 68, 30, 25, 15]

  static func effectiveValue(
    _ option: SettingOption<Double?>,
    suggestedValue: Double?
  ) -> Double? {
    option.value ?? suggestedValue
  }

  static func updating(
    _ option: SettingOption<Double?>,
    to value: Double?
  ) -> SettingOption<Double?> {
    var updated = option
    updated.isIncluded = true
    updated.value = value
    return updated
  }

  static func sliderRange(for scale: Scale) -> ClosedRange<Double> {
    switch scale {
    case .keyRepeatSpeed:
      1...Double(keyRepeatSteps.count)
    case .repeatDelay:
      1...Double(repeatDelaySteps.count)
    }
  }

  static func sliderValue(fromStoredValue value: Double, scale: Scale) -> Double {
    switch scale {
    case .keyRepeatSpeed:
      // Off is a distinct mode, never the nearest speed for a positive interval.
      value == KeyRepeatSpeed.off
        ? 1 : nearestSliderStep(for: value, values: Array(keyRepeatSteps.dropFirst())) + 1
    case .repeatDelay:
      nearestSliderStep(for: value, values: repeatDelaySteps)
    }
  }

  static func storedValue(fromSliderValue value: Double, scale: Scale) -> Double {
    switch scale {
    case .keyRepeatSpeed:
      storedStepValue(at: value, values: keyRepeatSteps)
    case .repeatDelay:
      storedStepValue(at: value, values: repeatDelaySteps)
    }
  }

  private static func nearestSliderStep(for value: Double, values: [Double]) -> Double {
    guard
      let index = values.indices.min(by: {
        abs(values[$0] - value) < abs(values[$1] - value)
      })
    else { return 1 }
    return Double(index + 1)
  }

  private static func storedStepValue(at step: Double, values: [Double]) -> Double {
    guard !values.isEmpty else { return step }
    let index = min(
      max(Int(step.rounded()) - 1, values.startIndex), values.index(before: values.endIndex))
    return values[index]
  }
}

struct ProfilesSettingsView: View {
  @Environment(\.uiAuditConfiguration) private var uiAuditConfiguration
  @EnvironmentObject private var model: ApplicationModel
  @EnvironmentObject private var profileEditor: ProfileEditorModel
  @State private var profilePendingDeletion: DeskProfile?
  @State private var deferredAction: DeferredProfileAction?
  @State private var isUnsavedPromptPresented = false
  @State private var isResolvingUnsavedPrompt = false
  @State private var requestedValidationFocus: DraftFieldIdentifier?
  @State private var unsavedPromptValidationHandoff = UnsavedPromptValidationHandoff()
  @State private var catalogSession = ProfileEditorCatalogSession()
  @AccessibilityFocusState private var isStorageFailureHeadingFocused: Bool
  let presentationGeneration: UInt64

  init(presentationGeneration: UInt64 = 0) {
    self.presentationGeneration = presentationGeneration
  }

  var body: some View {
    VStack(spacing: 12) {
      if let failure = model.profileStorageFailure {
        profileStorageFailureCard(failure)
      }

      profileWorkspace
        .disabled(isProfileWorkspaceDisabled)

      if showsStorageFooter {
        Divider()
        storageFooter
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    .background(Color(nsColor: .windowBackgroundColor))
    .modifier(
      ProfileStorageFailureOwnershipModifier(
        model: model,
        profileEditor: profileEditor
      )
    )
    .onAppear {
      profileEditor.initialize(
        profiles: model.profiles,
        preferredProfileID: model.selectedProfileID
      )
      catalogSession.beginPresentation(
        generation: presentationGeneration,
        snapshot: model.lastSnapshot,
        isRefreshInProgress: model.isReadinessRefreshInProgress
      )
      if profileEditor.session.pendingSelection != nil {
        isUnsavedPromptPresented = true
      }
      if model.profileStorageFailure != nil {
        profileEditor.clearTransientFeedback()
      }
      #if DEBUG
        if uiAuditConfiguration.isEnabled,
          uiAuditConfiguration.variant == .editorPolish
        {
          profileEditor.finishWithMessage(appLocalized("Profile saved."))
        }
      #endif
    }
    .onChange(of: model.profiles) {
      synchronizeEditor()
    }
    .onChange(of: model.selectedProfileID) {
      synchronizeEditor()
    }
    .onChange(of: model.lastSnapshot) { _, snapshot in
      catalogSession.observe(snapshot: snapshot)
    }
    .onChange(of: model.isReadinessRefreshInProgress) { _, isRefreshing in
      if isRefreshing {
        catalogSession.beginRefresh()
      } else {
        catalogSession.finishRefresh(snapshot: model.lastSnapshot)
      }
    }
    .onChange(of: presentationGeneration) { _, generation in
      catalogSession.beginPresentation(
        generation: generation,
        snapshot: model.lastSnapshot,
        isRefreshInProgress: model.isReadinessRefreshInProgress
      )
    }
    .onChange(of: profileEditor.session.pendingSelection) {
      if profileEditor.session.pendingSelection != nil {
        isUnsavedPromptPresented = true
      }
    }
    .confirmationDialog(
      "Save changes before continuing?",
      isPresented: $isUnsavedPromptPresented
    ) {
      Button("Save and Continue") {
        guard draftCanBePersisted else {
          rejectInvalidSaveAndReturnToEditor()
          return
        }
        isResolvingUnsavedPrompt = true
        Task {
          await saveAndContinue()
          isResolvingUnsavedPrompt = false
          if profileEditor.session.pendingSelection != nil || deferredAction != nil {
            isUnsavedPromptPresented = true
          }
        }
      }
      .disabled(!canSaveDraft)
      Button("Discard Changes", role: .destructive) {
        isResolvingUnsavedPrompt = true
        discardAndContinue()
        isResolvingUnsavedPrompt = false
      }
      Button("Cancel", role: .cancel) {
        cancelDeferredAction()
      }
    } message: {
      Text("This profile has changes that have not been saved.")
    }
    .onChange(of: isUnsavedPromptPresented) { _, isPresented in
      if case .focusAndShowValidationSummary(let fieldID) =
        unsavedPromptValidationHandoff.presentationChanged(isPresented: isPresented)
      {
        Task { @MainActor in
          // Let SwiftUI complete the native dialog-dismissal transition before
          // routing focus back into the editor. The form performs one further
          // run-loop yield before assigning its FocusState.
          await Task.yield()
          requestedValidationFocus = fieldID
        }
      }
      if !isPresented, !isResolvingUnsavedPrompt,
        profileEditor.session.pendingSelection != nil || deferredAction != nil
      {
        cancelDeferredAction()
      }
    }
    .confirmationDialog(
      "Delete this profile?",
      isPresented: profileDeletionPresentationBinding,
      presenting: profilePendingDeletion
    ) { profile in
      Button(appLocalized("Delete \(profile.name)"), role: .destructive) {
        Task { await deleteConfirmedProfile(profile) }
      }
      Button("Cancel", role: .cancel) {
        profilePendingDeletion = nil
      }
    } message: { profile in
      Text(
        ProfileDeletionConfirmationCopy.message(
          profileName: profile.name,
          discardsUnsavedChanges:
            profileEditor.isDirty && profileEditor.selectedProfileID == profile.id
        )
      )
    }
    .alert(
      appLocalized("Replace all local profiles and saved settings?"),
      isPresented: pendingImportPresentationBinding,
      presenting: model.pendingImport
    ) { request in
      Button("Cancel", role: .cancel) { model.cancelImportReplacement() }
      Button(
        appLocalized("Replace with \(request.imported.document.profiles.count) Profiles"),
        role: .destructive
      ) {
        model.confirmImportReplacement()
      }
    } message: { request in
      Text(
        appLocalized(
          "The import contains \(request.imported.document.profiles.count) profiles and will replace all \(request.existingProfileCount) local profiles. A last-known-good backup is kept."
        ) + "\n\n"
          + appLocalized(
            "Saved settings are also replaced by the imported library. Older files contain no saved settings."
          )
      )
    }
  }

  private var isProfileWorkspaceDisabled: Bool {
    ProfileWorkspaceInteractionPolicy.isDisabled(
      isMutationLocked: model.isProfileMutationLocked,
      hasGlobalStorageFailure: model.profileStorageFailure != nil
    )
  }

  private var pendingImportPresentationBinding: Binding<Bool> {
    Binding(
      get: { model.pendingImport != nil },
      set: { if !$0 { model.cancelImportReplacement() } }
    )
  }

  private var profileDeletionPresentationBinding: Binding<Bool> {
    Binding(
      get: { profilePendingDeletion != nil },
      set: { if !$0 { profilePendingDeletion = nil } }
    )
  }

  private var profileWorkspace: some View {
    HStack(spacing: 0) {
      sidebar
        .frame(width: ProfileWorkspaceLayoutPolicy.sidebarWidth)
      Divider()
      editor
        .frame(
          minWidth: ProfileWorkspaceLayoutPolicy.minimumEditorWidth,
          maxWidth: .infinity,
          maxHeight: .infinity
        )
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
  }

  private var sidebar: some View {
    VStack(spacing: 8) {
      List(selection: selectionBinding) {
        ForEach(model.profiles) { profile in
          HStack {
            Image(systemName: appResolvedProfileSymbolName(profile.symbolName))
              .frame(width: 20)
              .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
              Text(profile.name)
            }
          }
          .tag(Optional(profile.id))
          .accessibilityElement(children: .ignore)
          .accessibilityLabel(profile.name)
          .accessibilityIdentifier("profile-row")
        }
      }
      .overlay {
        if model.profiles.isEmpty {
          ContentUnavailableView(
            "No Profiles",
            systemImage: "rectangle.stack.badge.plus",
            description: Text(
              appLocalizedRuntime(ProfileEditorEmptyStateCopy.noProfilesDescription)
            )
          )
        }
      }

      HStack(spacing: 4) {
        ForEach(ProfileManagementActionPolicy.toolbarGroups.indices, id: \.self) { groupIndex in
          if groupIndex > 0 {
            Divider().frame(height: 16)
              .accessibilityHidden(true)
              .uiAuditLayoutAnchor("sidebar.separator.\(groupIndex)")
          }
          HStack(spacing: 0) {
            ForEach(ProfileManagementActionPolicy.toolbarGroups[groupIndex], id: \.self) { action in
              profileManagementAction(action)
                .labelStyle(.iconOnly)
                .help(
                  action == .exportSavedProfiles
                    ? appLocalizedRuntime(ProfileExportScopePolicy.unsavedDraftNotice)
                    : appLocalizedRuntime(action.titleKey)
                )
                .uiAuditLayoutAnchor("sidebar.action.\(action)")
            }
          }
          .accessibilityElement(children: .contain)
        }
      }
      .buttonStyle(.borderless)
      .padding(ProfileWorkspaceLayoutPolicy.sidebarActionInset)
      .uiAuditLayoutAnchor("sidebar.actions")
      .accessibilityIdentifier("profile-sidebar-actions")
    }
  }

  @ViewBuilder
  private var editor: some View {
    VStack(spacing: 0) {
      if profileEditor.draft != nil {
        ProfileEditorForm(
          profile: draftBinding,
          systemSnapshot: catalogSession.snapshot,
          validation: currentDraftValidation,
          requestedValidationFocus: $requestedValidationFocus,
          presentationGeneration: presentationGeneration
        )
        .disabled(profileEditor.activity.isBusy)
        Divider()
        editorActionBar
      } else {
        ContentUnavailableView(
          "Select a Profile",
          systemImage: "sidebar.left",
          description: Text(
            appLocalizedRuntime(ProfileEditorEmptyStateCopy.noSelectionDescription)
          )
        )
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
  }

  private var draftBinding: Binding<DeskProfile> {
    Binding(
      get: { profileEditor.draft ?? DeskProfile(name: "") },
      set: { profileEditor.replaceDraft($0) }
    )
  }

  private var selectedProfile: DeskProfile? {
    guard let selection = profileEditor.selectedProfileID else { return nil }
    return model.profiles.first { $0.id == selection }
  }

  private var storageFooter: some View {
    storageStatusLabel
      .frame(maxWidth: .infinity, alignment: .leading)
  }

  private var showsStorageStatus: Bool {
    ProfileStorageFooterPolicy.showsStorageStatus(
      hasGlobalStorageFailure: model.profileStorageFailure != nil,
      editorOwnsCurrentError: editorActivityIsError
    )
  }

  private var showsStorageFooter: Bool {
    ProfileStorageFooterPolicy.showsFooter(showsStorageStatus: showsStorageStatus)
  }

  private var storageStatusLabel: some View {
    Label(
      model.isProfileMutationLocked
        ? appLocalized("Profile editing is locked until the current operation is safely recorded.")
        : model.storageStatus,
      systemImage: model.isProfileMutationLocked ? "lock" : "externaldrive"
    )
    .font(.caption)
    .foregroundStyle(.secondary)
    .lineLimit(1)
    .truncationMode(.tail)
    .help(
      model.isProfileMutationLocked
        ? appLocalized("Profile editing is locked until the current operation is safely recorded.")
        : model.storageStatus
    )
    .accessibilityLabel(
      model.isProfileMutationLocked
        ? appLocalized("Profile editing is locked until the current operation is safely recorded.")
        : appLocalized("Profile storage status: \(model.storageStatus)"))
  }

  private func profileStorageFailureCard(
    _ failure: ProfileStorageFailurePresentation
  ) -> some View {
    VStack(alignment: .leading, spacing: 10) {
      Label(appLocalized("Profile Storage Error"), systemImage: "exclamationmark.triangle.fill")
        .font(.headline)
        .foregroundStyle(.red)
        .accessibilityAddTraits(.isHeader)
        .accessibilityLabel(
          "\(appLocalized("Profile Storage Error")): \(failure.message)"
        )
        .accessibilityFocused($isStorageFailureHeadingFocused)

      Text(failure.message)
        .fixedSize(horizontal: false, vertical: true)

      HStack {
        Spacer()
        switch failure.recovery {
        case .retryLoading:
          Button(appLocalized("Retry Loading")) {
            model.retryProfileStorageLoad()
          }
          .buttonStyle(.borderedProminent)
          .disabled(model.isProfileMutationLocked)
          .accessibilityHint(
            appLocalized("Attempts to load the local profile storage again")
          )
        case .dismiss:
          Button(appLocalized("Dismiss Error")) {
            model.dismissProfileStorageFailure()
          }
          .accessibilityHint(
            appLocalized("Closes this error without repeating the failed action")
          )
        }
      }
    }
    .padding(12)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(Color.red.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
    .overlay {
      RoundedRectangle(cornerRadius: 10)
        .stroke(Color.red.opacity(0.45))
    }
    .accessibilityElement(children: .contain)
    .accessibilityIdentifier("profile-storage-error")
    .onAppear {
      guard ProfileStorageFailureAccessibilityPolicy.movesFocusToHeadingOnPresentation else {
        return
      }
      Task { @MainActor in
        await Task.yield()
        isStorageFailureHeadingFocused = true
      }
    }
    .onDisappear {
      isStorageFailureHeadingFocused = false
    }
  }

  @ViewBuilder
  private func profileManagementAction(_ action: ProfileManagementAction) -> some View {
    switch action {
    case .create:
      Button {
        requestDeferredAction(.create)
      } label: {
        Label(appLocalized("New Profile"), systemImage: "plus")
          .uiAuditLayoutAnchor("sidebar.new.label")
          .frame(width: 24, height: 28)
          .contentShape(Rectangle())
      }
      .accessibilityLabel(appLocalized("Create profile"))
      .uiAuditLayoutAnchor("sidebar.new.button")
    case .duplicate:
      Button {
        if let selection = profileEditor.selectedProfileID {
          requestDeferredAction(.duplicate(selection))
        }
      } label: {
        Label(appLocalized("Duplicate Profile"), systemImage: "plus.square.on.square")
          .frame(width: 24, height: 28)
          .contentShape(Rectangle())
      }
      .disabled(profileEditor.selectedProfileID == nil)
      .accessibilityHint(appLocalized("Creates a copy of the selected saved profile"))
    case .delete:
      Button(role: .destructive) {
        if let profile = selectedProfile {
          requestDeferredAction(.delete(profile))
        }
      } label: {
        Label(appLocalized("Delete Profile"), systemImage: "trash")
          .frame(width: 24, height: 28)
          .contentShape(Rectangle())
      }
      .disabled(profileEditor.selectedProfileID == nil)
      .accessibilityHint(appLocalized("Requests permanent deletion of the selected profile"))
    case .moveUp:
      Button {
        if let selection = profileEditor.selectedProfileID {
          model.moveProfile(id: selection, by: -1)
        }
      } label: {
        Label(appLocalized("Move Up"), systemImage: "chevron.up")
          .frame(width: 24, height: 28)
          .contentShape(Rectangle())
      }
      .disabled(!canMove(by: -1))
    case .moveDown:
      Button {
        if let selection = profileEditor.selectedProfileID {
          model.moveProfile(id: selection, by: 1)
        }
      } label: {
        Label(appLocalized("Move Down"), systemImage: "chevron.down")
          .frame(width: 24, height: 28)
          .contentShape(Rectangle())
      }
      .disabled(!canMove(by: 1))
    case .importProfiles:
      Button {
        requestDeferredAction(.importProfiles)
      } label: {
        Label(appLocalized("Import…"), systemImage: "square.and.arrow.down")
          .frame(width: 24, height: 28)
          .contentShape(Rectangle())
      }
      .disabled(model.isProfileMutationLocked)
      .accessibilityHint(appLocalized("Selects and validates a local profile JSON file"))
    case .exportSavedProfiles:
      Button {
        model.exportProfiles()
      } label: {
        Label(
          appLocalizedRuntime(ProfileExportScopePolicy.actionTitle),
          systemImage: "square.and.arrow.up"
        )
        .frame(width: 24, height: 28)
        .contentShape(Rectangle())
      }
      .disabled(model.profiles.isEmpty || model.isProfileMutationLocked)
      .accessibilityHint(
        appLocalizedRuntime(ProfileExportScopePolicy.accessibilityHint)
      )
    }
  }

  private func canMove(by offset: Int) -> Bool {
    guard let selection = profileEditor.selectedProfileID,
      let index = model.profiles.firstIndex(where: { $0.id == selection })
    else { return false }
    return model.profiles.indices.contains(index + offset)
  }

  private var selectionBinding: Binding<UUID?> {
    Binding(
      get: { profileEditor.selectedProfileID },
      set: { requestedID in
        let requestedProfile = requestedID.flatMap { id in
          model.profiles.first { $0.id == id }
        }
        switch profileEditor.requestSelection(requestedProfile) {
        case .selected(let target):
          persistSelection(target)
        case .requiresDecision:
          isUnsavedPromptPresented = true
        case .unchanged:
          break
        }
      }
    )
  }

  private var editorActionBar: some View {
    HStack(spacing: 10) {
      if let activityStatus = editorActivityStatus {
        Label(activityStatus.title, systemImage: activityStatus.symbol)
          .font(.caption)
          .foregroundStyle(editorActivityIsError ? .red : .secondary)
          .lineLimit(1)
          .truncationMode(.tail)
          .help(activityStatus.title)
          .accessibilityLabel(
            appLocalized("Profile editor status: \(activityStatus.title)")
          )
          .uiAuditLayoutAnchor("profile.editor.status")
      }
      Spacer(minLength: 8)
      revertDraftButton
      saveDraftButton
    }
    .padding(.horizontal, 16)
    .frame(height: 52)
    .background(.bar)
    .uiAuditLayoutAnchor("profile.editor.actions")
  }

  private var revertDraftButton: some View {
    Button(appLocalized("Revert Changes")) {
      profileEditor.revertDraft()
    }
    .disabled(!profileEditor.isDirty || profileEditor.activity.isBusy)
  }

  private var saveDraftButton: some View {
    Button(appLocalized("Save Profile")) {
      Task { await saveCurrentDraft() }
    }
    .keyboardShortcut("s")
    .buttonStyle(.borderedProminent)
    .disabled(!canSaveDraft)
  }

  private var canSaveDraft: Bool {
    ProfileEditorSavePolicy.canAttemptSave(
      hasDraft: profileEditor.draft != nil,
      isDirty: profileEditor.isDirty,
      isBusy: profileEditor.activity.isBusy
    )
  }

  private var currentDraftValidation: ProfileDraftValidation {
    guard let draft = profileEditor.draft else {
      return ProfileDraftValidation(issues: [])
    }
    return ProfileDraftValidator().validate(draft)
  }

  private var draftNameIsValid: Bool {
    profileEditor.draft != nil
      && currentDraftValidation.issue(for: .profileName) == nil
  }

  private var draftCanBePersisted: Bool {
    profileEditor.draft != nil && draftNameIsValid && currentDraftValidation.isValid
  }

  private var editorActivityIsError: Bool {
    if case .error = profileEditor.activity { return true }
    return false
  }

  private var editorActivityStatus: (title: String, symbol: String)? {
    switch profileEditor.activity {
    case .saved:
      nil
    case .changed:
      (appLocalized("Unsaved changes"), "pencil.circle")
    case .saving:
      (appLocalized("Saving profile…"), "hourglass")
    case .capturing:
      (appLocalized("Reading current settings…"), "hourglass")
    case .message(let message):
      (message, "info.circle")
    case .error(let message):
      ProfileEditorErrorVisibilityPolicy.showsEditorError(
        hasGlobalStorageFailure: model.profileStorageFailure != nil
      )
        ? (message, "exclamationmark.triangle") : nil
    }
  }

  private func synchronizeEditor() {
    profileEditor.synchronize(
      profiles: model.profiles,
      preferredProfileID: model.selectedProfileID
    )
  }

  private func requestDeferredAction(_ action: DeferredProfileAction) {
    if case .delete = action {
      // Deleting the profile also deletes its unsaved draft. Keep that draft
      // intact until the final confirmation has persisted successfully.
      performDeferredAction(action)
      return
    }
    guard profileEditor.isDirty else {
      performDeferredAction(action)
      return
    }
    deferredAction = action
    isUnsavedPromptPresented = true
  }

  private func cancelDeferredAction() {
    if profileEditor.session.pendingSelection != nil {
      profileEditor.resolvePendingSelection(.cancel)
    }
    deferredAction = nil
    isUnsavedPromptPresented = false
  }

  private func rejectInvalidSaveAndReturnToEditor() {
    let action = unsavedPromptValidationHandoff.rejectInvalidSave(
      firstInvalidField: currentDraftValidation.firstInvalidField
    )
    AccessibilityNotification.Announcement(
      appLocalized("Fix the highlighted fields before saving.")
    )
    .post()
    guard action == .cancelDeferredActionAndDismiss else { return }
    // Returning to the editor cancels the pending selection/import action. The
    // user can request it again after correcting the draft.
    cancelDeferredAction()
  }

  private func discardAndContinue() {
    if profileEditor.session.pendingSelection != nil {
      if case .selected(let target) = profileEditor.resolvePendingSelection(.discard) {
        persistSelection(target)
      }
      return
    }

    let action = deferredAction
    deferredAction = nil
    profileEditor.revertDraft()
    if let action {
      performDeferredAction(action)
    }
  }

  private func saveAndContinue() async {
    guard validateDraftBeforeSaving() else { return }

    if profileEditor.session.pendingSelection != nil {
      guard
        case .saveRequired(let candidate, _) =
          profileEditor.resolvePendingSelection(.save)
      else { return }
      profileEditor.beginSaving()
      switch await model.updateProfile(candidate) {
      case .saved(let persisted):
        switch profileEditor.completeSave(with: persisted) {
        case .savedAndSelected(let target):
          persistSelection(target)
        case .saved:
          profileEditor.finishWithError(
            appLocalized("The pending profile selection was no longer available."))
        case .rejected:
          profileEditor.finishWithError(
            appLocalized("The saved profile did not match the active draft."))
        }
      case .rejected(let message):
        profileEditor.finishWithError(message)
      }
      return
    }

    guard let action = deferredAction else { return }
    deferredAction = nil
    guard await saveCurrentDraft() else {
      deferredAction = action
      return
    }
    performDeferredAction(action)
  }

  @discardableResult
  private func saveCurrentDraft() async -> Bool {
    guard validateDraftBeforeSaving() else { return false }
    guard let candidate = profileEditor.session.saveCandidate() else { return false }
    profileEditor.beginSaving()
    switch await model.updateProfile(candidate) {
    case .saved(let persisted):
      switch profileEditor.completeSave(with: persisted) {
      case .saved:
        return true
      case .savedAndSelected(let target):
        persistSelection(target)
        return true
      case .rejected:
        profileEditor.finishWithError(
          appLocalized("The saved profile did not match the active draft."))
        return false
      }
    case .rejected(let message):
      profileEditor.finishWithError(message)
      return false
    }
  }

  @discardableResult
  private func validateDraftBeforeSaving() -> Bool {
    guard draftCanBePersisted else {
      requestedValidationFocus =
        currentDraftValidation.firstInvalidField
      AccessibilityNotification.Announcement(
        appLocalized("Fix the highlighted fields before saving.")
      )
      .post()
      return false
    }
    return true
  }

  private func persistSelection(_ target: ProfileSelectionTarget) {
    model.selectProfile(id: target.profileID)
  }

  private func performDeferredAction(_ action: DeferredProfileAction) {
    switch action {
    case .create:
      model.createProfile()
    case .duplicate(let id):
      model.duplicateProfile(id: id)
    case .delete(let profile):
      profilePendingDeletion = model.profiles.first(where: { $0.id == profile.id }) ?? profile
    case .importProfiles:
      model.importProfiles()
    }
  }

  private func deleteConfirmedProfile(_ profile: DeskProfile) async {
    switch await model.deleteProfile(id: profile.id) {
    case .deleted:
      if profileEditor.selectedProfileID == profile.id {
        profileEditor.revertDraft()
      }
      profilePendingDeletion = nil
      synchronizeEditor()

    case .rejected(let message):
      profilePendingDeletion = nil
      profileEditor.finishWithError(message)
    }
  }
}

private enum DeferredProfileAction: Identifiable {
  case create
  case duplicate(UUID)
  case delete(DeskProfile)
  case importProfiles

  var id: String {
    switch self {
    case .create: "create"
    case .duplicate(let id): "duplicate-\(id.uuidString)"
    case .delete(let profile): "delete-\(profile.id.uuidString)"
    case .importProfiles: "import"
    }
  }
}

private struct ProfileEditorForm: View {
  @EnvironmentObject private var model: ApplicationModel
  @Environment(\.uiAuditConfiguration) private var uiAuditConfiguration
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize
  @Environment(\.colorSchemeContrast) private var colorSchemeContrast
  @Binding var profile: DeskProfile
  let systemSnapshot: SystemSnapshotResult?
  let validation: ProfileDraftValidation
  @Binding var requestedValidationFocus: DraftFieldIdentifier?
  let presentationGeneration: UInt64
  @FocusState private var focusedField: DraftFieldIdentifier?
  @State private var showsValidationSummary = false
  @State private var showsImportedIconTechnicalInformation = false
  @State private var requestedItemScroll: VisibleSettingKind?
  @State private var selectedNetworkIdentity: NetworkServiceIdentity?
  @AccessibilityFocusState private var addSettingAccessibilityFocused: Bool

  var body: some View {
    editorScrollView
  }

  private var editorScrollView: some View {
    ScrollViewReader { proxy in
      ScrollView {
        VStack(alignment: .leading, spacing: 12) {
          profileDetailsCard

          if showsValidationSummary, !validation.isValid {
            validationSummary
          }

          settingsSections
        }
        .padding(.horizontal, ProfileSettingLayoutPolicy.formHorizontalInset)
        .padding(.top, 12)
        .padding(.bottom, ProfileWorkspaceLayoutPolicy.formBottomInset)
        .frame(maxWidth: 860)
        .frame(maxWidth: .infinity, alignment: .top)
        .uiAuditLayoutAnchor("profile.form.content")
      }
      .id(
        ProfileEditorScrollIdentity(
          profileID: profile.id,
          presentationGeneration: presentationGeneration
        )
      )
      .defaultScrollAnchor(initialScrollAnchor)
      .scrollBounceBehavior(.basedOnSize)
      .uiAuditLayoutAnchor("profile.form.viewport")
      .background(Color(nsColor: .windowBackgroundColor))
      .onChange(of: profile.id) {
        focusedField = nil
        requestedValidationFocus = nil
        requestedItemScroll = nil
        showsValidationSummary = false
        showsImportedIconTechnicalInformation = false
        selectedNetworkIdentity = nil
      }
      .onChange(of: presentationGeneration) {
        focusedField = nil
        requestedValidationFocus = nil
        requestedItemScroll = nil
        showsValidationSummary = false
        showsImportedIconTechnicalInformation = false
        selectedNetworkIdentity = nil
      }
      .onChange(of: requestedValidationFocus) {
        guard let fieldID = requestedValidationFocus else { return }
        showsValidationSummary = true
        revealAndFocus(fieldID)
      }
      .onChange(of: requestedItemScroll) { _, item in
        guard let item else { return }
        withAnimation { proxy.scrollTo(item, anchor: .center) }
        Task { @MainActor in
          await Task.yield()
          if requestedItemScroll == item { requestedItemScroll = nil }
        }
      }
      .onAppear {
        configureSyntheticAuditState()
      }
    }
  }

  private var initialScrollAnchor: UnitPoint {
    guard uiAuditConfiguration.isEnabled else { return .top }
    switch uiAuditConfiguration.variant {
    case .editorAudio, .editorAudioUnsupported:
      return .top
    case .editorKeyboard:
      return .bottom
    default:
      return .top
    }
  }

  private var profileDetailsCard: some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack(alignment: .top, spacing: 12) {
        if !dynamicTypeSize.isAccessibilitySize {
          Image(systemName: appResolvedProfileSymbolName(profile.symbolName))
            .font(.title3)
            .frame(width: 32, height: 32)
            .background(
              Color.accentColor.opacity(0.08), in: RoundedRectangle(cornerRadius: 8)
            )
            .padding(.top, 14)
            .accessibilityHidden(true)
        }
        ViewThatFits(in: .horizontal) {
          HStack(alignment: .bottom, spacing: 12) {
            profileNameEntry
            profileIconEntry
          }
          VStack(alignment: .leading, spacing: 10) {
            profileNameEntry
            profileIconEntry
          }
        }
      }
      if let issue = validation.issue(for: .profileName) {
        inlineValidationMessage(
          validationMessage(for: issue),
          fieldID: .profileName
        )
      }
      if !profileIconChoices.contains(where: { $0.symbolName == profile.symbolName }) {
        AccessibleDisclosureGroup(
          appLocalized("Technical Information"),
          accessibilityIdentifier: "profile-imported-icon-technical-information",
          isExpanded: $showsImportedIconTechnicalInformation
        ) {
          LabeledContent(appLocalized("Imported symbol name")) {
            Text(profile.symbolName)
              .font(.caption.monospaced())
              .textSelection(.enabled)
          }
        }
      }
    }
    .accessibilityElement(children: .contain)
    .accessibilityLabel(appLocalized("Profile"))
    .uiAuditLayoutAnchor("profile.identity")
  }

  private var profileNameEntry: some View {
    VStack(alignment: .leading, spacing: 4) {
      Text(appLocalized("Profile name"))
        .font(.caption)
        .foregroundStyle(.secondary)
        .accessibilityHidden(true)
      profileNameField
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  private var profileIconEntry: some View {
    profileIconPicker
  }

  private var profileNameField: some View {
    TextField(appLocalized("Name"), text: $profile.name)
      .textFieldStyle(.roundedBorder)
      .accessibilityLabel(appLocalized("Profile name"))
      .accessibilityIdentifier("profile-name-field")
      .focused($focusedField, equals: .profileName)
      .accessibilityHint(validationAccessibilityHint(for: .profileName))
      .accessibilityInvalid(validation.issue(for: .profileName) != nil)
      .frame(minWidth: 220)
      .uiAuditLayoutAnchor("profile.identity.name")
  }

  private var profileIconPicker: some View {
    Menu {
      ForEach(iconChoices, id: \.symbolName) { choice in
        Button {
          profile.symbolName = choice.symbolName
        } label: {
          Label(appLocalizedRuntime(choice.title), systemImage: choice.symbolName)
        }
      }
    } label: {
      Image(systemName: "square.grid.2x2")
        .frame(width: 24, height: 24)
    }
    .menuIndicator(.hidden)
    .fixedSize()
    .accessibilityLabel(appLocalized("Profile icon"))
    .accessibilityValue(
      appLocalizedRuntime(
        iconChoices.first { $0.symbolName == profile.symbolName }?.title ?? "Imported icon")
    )
    .help(appLocalized("Profile icon"))
    .uiAuditLayoutAnchor("profile.identity.icon")
  }

  private var includedItems: [VisibleSettingKind] {
    ProfileSettingList.includedItems(in: profile.settings)
  }

  private var settingSections:
    [(id: String, title: String.LocalizationValue, items: [VisibleSettingKind])]
  {
    [
      ("output", "Output", [.audioDefaultOutput, .audioOutputVolume, .audioOutputMute]),
      ("input", "Input", [.audioDefaultInput, .audioInputVolume]),
      ("keyboard", "Keyboard", [.keyboardKeyRepeatSpeed, .keyboardRepeatDelay]),
    ]
  }

  private var settingsSections: some View {
    VStack(alignment: .leading, spacing: 12) {
      VStack(alignment: .leading, spacing: 4) {
        Text(
          appLocalized("Settings this profile changes")
        )
        .font(.headline)
        .accessibilityAddTraits(.isHeader)
        Text(appLocalized("Settings not listed here stay unchanged."))
          .font(.caption)
          .foregroundStyle(.secondary)
          .fixedSize(horizontal: false, vertical: true)
      }
      .uiAuditLayoutAnchor("profile.inclusion-instructions")

      if includedItems.isEmpty {
        Text(appLocalized("No settings added. Add only what you want this profile to change."))
          .foregroundStyle(.secondary)
          .fixedSize(horizontal: false, vertical: true)
          .padding(.vertical, 12)
          .uiAuditLayoutAnchor("profile.settings.empty")
      } else {
        VStack(alignment: .leading, spacing: 10) {
          ForEach(settingSections.indices, id: \.self) { index in
            let section = settingSections[index]
            let items = section.items.filter(includedItems.contains)
            if !items.isEmpty {
              VStack(alignment: .leading, spacing: 0) {
                Text(appLocalized(section.title))
                  .font(.subheadline.weight(.semibold))
                  .accessibilityAddTraits(.isHeader)
                  .padding(.top, 8)
                  .padding(.bottom, 2)
                ForEach(items, id: \.self) { item in
                  if item != items.first { Divider() }
                  settingItem(item)
                    .id(item)
                    .uiAuditLayoutAnchor("profile.setting.\(item.rawValue)")
                }
              }
              .padding(.horizontal, 12)
              .padding(.bottom, 3)
              .frame(maxWidth: .infinity, alignment: .leading)
              .background(.quaternary.opacity(0.28), in: RoundedRectangle(cornerRadius: 9))
              .uiAuditLayoutAnchor("profile.settings.section.\(section.id)")
            }
          }
        }
        .uiAuditLayoutAnchor("profile.settings.list")
      }
      addSettingMenu
    }
    .padding(.top, 8)
    .accessibilityIdentifier("profile-workspace-sections")
  }

  private var addSettingMenu: some View {
    let remaining = ProfileSettingList.order.filter {
      !includedItems.contains($0)
    }
    return Menu {
      ForEach(settingSections.indices, id: \.self) { index in
        let section = settingSections[index]
        let items = section.items.filter(remaining.contains)
        if !items.isEmpty {
          Section(appLocalized(section.title)) {
            ForEach(items, id: \.self) { item in
              addSettingButton(item)
            }
          }
        }
      }
    } label: {
      Label(appLocalized("Add Setting"), systemImage: "plus")
    }
    .fixedSize()
    .disabled(remaining.isEmpty)
    .focused($focusedField, equals: "profile.add-setting")
    .accessibilityFocused($addSettingAccessibilityFocused)
    .accessibilityHint(appLocalized("Add a setting to change when this profile is applied"))
    .accessibilityIdentifier("profile.add-setting")
    .uiAuditLayoutAnchor("profile.add-setting")
  }

  private func addSettingButton(_ item: VisibleSettingKind) -> some View {
    let canAdd = ProfileSettingList.canAdd(item, to: profile.settings, available: addableSettings)
    return Button {
      let suggestions = suggestedSettingValues
      let available = addableSettings
      var settings = profile.settings
      if ProfileSettingList.add(
        item, to: &settings, suggestedValues: suggestions, available: available)
      {
        profile.settings = settings
        focusAddedSetting(item)
      }
    } label: {
      Label(
        canAdd
          ? appProfileSettingTitle(item)
          : "\(appProfileSettingTitle(item)) — \(appLocalized("Unavailable"))",
        systemImage: settingSymbol(item))
    }
    .disabled(!canAdd)
  }

  private func settingActions(_ item: VisibleSettingKind) -> some View {
    Button {
      var settings = profile.settings
      ProfileSettingList.exclude(item, from: &settings)
      profile.settings = settings
      Task { @MainActor in
        await Task.yield()
        focusedField = "profile.add-setting"
        addSettingAccessibilityFocused = true
      }
    } label: {
      Label(appLocalized("Remove from Profile"), systemImage: "minus.circle")
        .labelStyle(.iconOnly)
        .frame(width: 28, height: 28)
    }
    .buttonStyle(.borderless)
    .fixedSize()
    .accessibilityLabel("\(appLocalized("Remove from Profile")): \(appProfileSettingTitle(item))")
    .help(appLocalized("Remove from Profile"))
    .accessibilityHint(
      appLocalized("Remove this setting from the profile while keeping its saved value")
    )
    .accessibilityIdentifier("profile.setting.\(item.rawValue).actions")
    .uiAuditLayoutAnchor("profile.setting.\(item.rawValue).actions")
  }

  private var addableSettings: Set<VisibleSettingKind> {
    var kinds = Set(visibleSettingFields.map { $0.contract.kind })
    if !audioDeviceChoices.contains(where: { $0.scopes.contains(.output) }) {
      kinds.remove(.audioDefaultOutput)
    }
    if !audioDeviceChoices.contains(where: { $0.scopes.contains(.input) }) {
      kinds.remove(.audioDefaultInput)
    }
    if audioVolumeCapability(role: .output).isWritable {
      kinds.insert(.audioOutputVolume)
    } else {
      kinds.remove(.audioOutputVolume)
    }
    if audioVolumeCapability(role: .input).isWritable {
      kinds.insert(.audioInputVolume)
    } else {
      kinds.remove(.audioInputVolume)
    }
    if audioMuteCapability.isWritable {
      kinds.insert(.audioOutputMute)
    } else {
      kinds.remove(.audioOutputMute)
    }
    if canEditDelayWhileRepeatIsOff { kinds.insert(.keyboardRepeatDelay) }
    return kinds
  }

  private var suggestedSettingValues: ProfileSettings {
    var values = systemSnapshot?.profileSettings ?? .init()
    values.audio.value.outputVolume.value = audioVolumeCapability(role: .output).suggestedValue
    values.audio.value.inputVolume.value = audioVolumeCapability(role: .input).suggestedValue
    values.audio.value.outputMuted.value = audioMuteCapability.suggestedValue
    values.input.value.initialKeyRepeatDelay.value = suggestedRepeatDelay
    return values
  }

  private var suggestedRepeatDelay: Double? {
    systemSnapshot?.result(for: .input)?.snapshot?.keyboardControlCatalog?
      .first { $0.kind == .initialKeyRepeatDelay }?.currentValue
      ?? systemSnapshot?.profileSettings.input.value.initialKeyRepeatDelay.value
  }

  private var canEditDelayWhileRepeatIsOff: Bool {
    guard systemSnapshot?.profileSettings.input.value.keyRepeatInterval.value == KeyRepeatSpeed.off
    else { return false }
    return systemSnapshot?.result(for: .input)?.snapshot?.keyboardControlCatalog?
      .contains { $0.kind == .initialKeyRepeatDelay && $0.canApply } ?? false
  }

  private func settingSymbol(_ item: VisibleSettingKind) -> String {
    switch item {
    case .audioDefaultOutput, .audioOutputVolume: "speaker.wave.2"
    case .audioOutputMute: "speaker.slash"
    case .audioDefaultInput, .audioInputVolume: "mic"
    case .keyboardKeyRepeatSpeed, .keyboardRepeatDelay: "keyboard"
    }
  }

  private func fieldIdentifier(_ item: VisibleSettingKind) -> DraftFieldIdentifier {
    switch item {
    case .audioDefaultOutput: .audio(.defaultOutputDevice)
    case .audioOutputVolume: .audio(.outputVolume)
    case .audioOutputMute: .audio(.outputMute)
    case .audioDefaultInput: .audio(.defaultInputDevice)
    case .audioInputVolume: .audio(.inputVolume)
    case .keyboardKeyRepeatSpeed: .input(.keyRepeatInterval)
    case .keyboardRepeatDelay: .input(.initialKeyRepeatDelay)
    }
  }

  private var availableGroups: [SettingGroup] {
    orderedVisibleGroups.filter(groupIsAvailable)
  }

  private func groupIsAvailable(_ group: SettingGroup) -> Bool {
    switch group {
    case .display:
      false
    case .audio:
      ProfileEditorSurfacePolicy.visibleGroups.contains(.audio)
        && (hasVisibleAudioFields || profile.settings.audio.value.hasIncludedOption
          || profile.settings.audio.value.defaultOutputUID.value != nil
          || profile.settings.audio.value.defaultInputUID.value != nil
          || profile.settings.audio.value.outputVolume.value != nil
          || profile.settings.audio.value.inputVolume.value != nil
          || profile.settings.audio.value.outputMuted.value != nil)
    case .network:
      ProfileEditorSurfacePolicy.visibleGroups.contains(.network)
        && (hasVisibleNetworkFields || hasIncludedUnavailableNetworkFields)
    case .input:
      ProfileEditorSurfacePolicy.visibleGroups.contains(.input)
        && (hasVisibleInputFields || profile.settings.input.value.hasIncludedOption
          || profile.settings.input.value.keyRepeatInterval.value != nil
          || profile.settings.input.value.initialKeyRepeatDelay.value != nil)
    }
  }

  private func stepTitle(_ group: SettingGroup) -> String {
    switch group {
    case .display: appLocalized("Display")
    case .audio: appLocalized("Sound")
    case .network: appLocalized("Network")
    case .input: appLocalized("Keyboard")
    }
  }

  private func stepSystemImage(_ group: SettingGroup) -> String {
    switch group {
    case .display: "display"
    case .audio: "speaker.wave.2"
    case .network: "network"
    case .input: "keyboard"
    }
  }

  private var validationSummary: some View {
    GroupBox {
      VStack(alignment: .leading, spacing: 10) {
        Label(
          appLocalized("Fix the highlighted fields before saving."),
          systemImage: "exclamationmark.triangle.fill"
        )
        .foregroundStyle(.red)
        .accessibilityLabel(appLocalized("Profile validation failed"))
        .accessibilityHint(
          appLocalized("Review the first issue or choose a highlighted field")
        )

        if let item = firstValidationItem {
          Button {
            revealAndFocus(item.fieldID)
          } label: {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
              Text(item.message)
                .multilineTextAlignment(.leading)
              Spacer(minLength: 8)
              Image(systemName: "arrow.forward.circle")
                .accessibilityHidden(true)
            }
          }
          .buttonStyle(.plain)
          .accessibilityLabel(
            "\(appLocalized("First validation issue")): \(item.message)"
          )
          .accessibilityHint(appLocalized("Moves keyboard focus to the invalid field"))
        }
      }
      .padding(8)
    } label: {
      Text(appLocalized("Review Before Saving"))
        .font(.headline)
        .accessibilityAddTraits(.isHeader)
    }
  }

  private var firstValidationItem: EditorValidationItem? {
    guard let issue = validation.issues.first else { return nil }
    return EditorValidationItem(
      fieldID: issue.fieldID,
      message: validationMessage(for: issue)
    )
  }

  @ViewBuilder
  private func settingItem(_ item: VisibleSettingKind) -> some View {
    switch item {
    case .audioDefaultOutput:
      audioDeviceOption(
        "Output device", option: $profile.settings.audio.value.defaultOutputUID,
        scope: .output, fieldID: .audio(.defaultOutputDevice)
      )
      .uiAuditLayoutAnchor("audio-output.device")
    case .audioOutputVolume:
      audioVolumeOption(
        "Output volume", role: .output, option: $profile.settings.audio.value.outputVolume,
        fieldID: .audio(.outputVolume)
      )
      .uiAuditLayoutAnchor("audio-output.volume")
    case .audioOutputMute:
      audioMuteOption(
        option: $profile.settings.audio.value.outputMuted, fieldID: .audio(.outputMute)
      )
      .uiAuditLayoutAnchor("audio-output.mute")
    case .audioDefaultInput:
      audioDeviceOption(
        "Input device", option: $profile.settings.audio.value.defaultInputUID,
        scope: .input, fieldID: .audio(.defaultInputDevice)
      )
      .uiAuditLayoutAnchor("audio-input.device")
    case .audioInputVolume:
      audioVolumeOption(
        "Input volume", role: .input, option: $profile.settings.audio.value.inputVolume,
        fieldID: .audio(.inputVolume)
      )
      .uiAuditLayoutAnchor("audio-input.volume")
    case .keyboardKeyRepeatSpeed:
      keyboardSliderOption(
        "Key repeat speed", option: $profile.settings.input.value.keyRepeatInterval,
        suggestedValue: systemSnapshot?.profileSettings.input.value.keyRepeatInterval.value,
        visibleKind: item, fallback: 60, scale: .keyRepeatSpeed,
        leadingLabel: "Off", trailingLabel: "Fast",
        accessibilityHint: "Set key repeat speed or turn it off",
        fieldID: .input(.keyRepeatInterval), identifier: "keyboard.key-repeat-speed")
    case .keyboardRepeatDelay:
      VStack(alignment: .leading, spacing: 0) {
        keyboardSliderOption(
          "Repeat delay", option: $profile.settings.input.value.initialKeyRepeatDelay,
          suggestedValue: suggestedRepeatDelay,
          visibleKind: item, fallback: 68, scale: .repeatDelay,
          leadingLabel: "Long", trailingLabel: "Short",
          accessibilityHint: "Set the delay before a held key begins repeating",
          fieldID: .input(.initialKeyRepeatDelay), identifier: "keyboard.repeat-delay")
        if profile.settings.input.value.keyRepeatInterval.isIncluded
          && profile.settings.input.value.keyRepeatInterval.value == KeyRepeatSpeed.off
        {
          Text(appLocalized("Repeat delay is skipped while key repeat is off."))
            .font(.caption)
            .foregroundStyle(.secondary)
            .padding(.bottom, 5)
            .uiAuditLayoutAnchor("keyboard.repeat-delay.off-note")
        }
      }
    }
  }

  @ViewBuilder
  private func keyboardSliderOption(
    _ title: String.LocalizationValue,
    option: Binding<SettingOption<Double?>>,
    suggestedValue: Double?,
    visibleKind: VisibleSettingKind,
    fallback: Double,
    scale: ProfileEditorKeyboardOptionPolicy.Scale,
    leadingLabel: String.LocalizationValue,
    trailingLabel: String.LocalizationValue,
    accessibilityHint: LocalizedStringKey,
    fieldID: DraftFieldIdentifier,
    identifier: String
  ) -> some View {
    let isRuntimeAvailable =
      isVisible(visibleKind)
      || (visibleKind == .keyboardRepeatDelay && canEditDelayWhileRepeatIsOff)
    if isRuntimeAvailable {
      let effectiveValue = keyboardEffectiveValue(
        option.wrappedValue,
        suggestedValue: suggestedValue
      )
      optionEditor(
        title,
        item: visibleKind,
        validationFields: [fieldID]
      ) {
        if effectiveValue == nil {
          chooseSuggestedValueButton(fieldID: fieldID) {
            setKeyboardValue(
              suggestedValue ?? fallback,
              option: option
            )
          }
        } else {
          VStack(spacing: 4) {
            VStack(spacing: 0) {
              Slider(
                value: keyboardSliderBinding(
                  option,
                  suggestedValue: suggestedValue,
                  fallback: fallback,
                  scale: scale
                ),
                in: ProfileEditorKeyboardOptionPolicy.sliderRange(for: scale),
                step: 1
              ) {
                Text(appLocalized(title))
              }
            }
            .labelsHidden()
            .focused($focusedField, equals: fieldID)
            .accessibilityLabel(appLocalized(title))
            .accessibilityValue(
              keyboardValueDescription(
                effectiveValue,
                scale: scale
              )
            )
            .accessibilityHint(
              validationAccessibilityHint(for: fieldID, fallback: accessibilityHint)
            )
            .accessibilityInvalid(validation.issue(for: fieldID) != nil)
            .accessibilityIdentifier("\(identifier).slider")
            .uiAuditLayoutAnchor("\(identifier).slider")

            HStack {
              Text(appLocalized(leadingLabel))
                .uiAuditLayoutAnchor("\(identifier).scale.leading")
              if scale == .keyRepeatSpeed {
                Text(appLocalized("Slow"))
              }
              Spacer(minLength: 12)
              Text(appLocalized(trailingLabel))
                .uiAuditLayoutAnchor("\(identifier).scale.trailing")
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .accessibilityHidden(true)
            .uiAuditLayoutAnchor("\(identifier).scale")
          }
          .frame(maxWidth: .infinity, alignment: .leading)
        }
      }
      .uiAuditLayoutAnchor(identifier)
    } else {
      unavailableSavedOption(
        appLocalized(title),
        item: visibleKind,
        validationFields: [fieldID],
        warning: appLocalized(
          "This saved keyboard setting cannot be changed on this Mac right now. Review available settings before applying."
        )
      )
      .uiAuditLayoutAnchor(identifier)
    }
  }

  @ViewBuilder
  private var networkSimpleOptions: some View {
    let choices = simpleNetworkServiceChoices
    VStack(alignment: .leading, spacing: 14) {
      if !choices.isEmpty {
        simpleControlRow("Connection") {
          Picker(appLocalized("Connection"), selection: simpleNetworkSelectionBinding) {
            ForEach(choices, id: \.identity) { target in
              Label(
                target.identity.serviceName,
                systemImage: target.identity.kind == .ethernet ? "cable.connector" : "wifi"
              )
              .tag(Optional(target.identity))
            }
          }
          .labelsHidden()
          .frame(maxWidth: 280)
          .accessibilityLabel(appLocalized("Network connection"))
          .accessibilityHint(
            appLocalized("Choose the network service whose IPv4 settings this profile applies")
          )
        }
        .simpleSettingsSurface()

        if let selectedIdentity = simpleNetworkSelectedIdentity {
          serviceIPv4Section(identity: selectedIdentity)
        }
      }

      ForEach(NetworkServiceKind.allCases, id: \.self) { kind in
        ForEach(unavailableIncludedNetworkServiceIndices(kind: kind), id: \.self) { index in
          let target = profile.settings.network.value.serviceIPv4[index]
          unavailableSavedOption(
            "\(target.identity.serviceName) · \(appLocalized("IPv4 configuration"))",
            validationFields: networkValidationFields(for: target.identity),
            warning: appLocalized(
              "The included IPv4 setting for \(target.identity.serviceName) is unavailable in the current network configuration. Turn off Include to apply other available settings normally."
            )
          )
        }
      }
    }
  }

  @ViewBuilder
  private func serviceIPv4Section(identity: NetworkServiceIdentity) -> some View {
    let option = networkServiceConfigurationBinding(identity: identity)
    let validationFields = networkValidationFields(for: identity)
    let ipv4Field = validationFields[0]
    let addressField = validationFields[1]
    let subnetField = validationFields[2]
    let routerField = validationFields[3]
    optionEditor(
      "IPv4 configuration",
      validationFields: validationFields
    ) {
      Picker(
        appLocalized("IPv4 mode"),
        selection: ipv4ModeBinding(option.value)
      ) {
        ForEach(NetworkIPv4Mode.allCases, id: \.self) { mode in
          Text(mode.title).tag(mode)
        }
      }
      .accessibilityLabel(appLocalized("IPv4 configuration method"))
      .accessibilityValue(ipv4Mode(option.wrappedValue.value).title)
      .accessibilityHint(appLocalized("Choose DHCP or enter a manual IPv4 configuration"))
      .focused($focusedField, equals: ipv4Field)

      if case .manual = option.wrappedValue.value {
        manualIPv4Field(
          title: appLocalized("IP address"),
          accessibilityLabel: appLocalized("Manual IPv4 address"),
          text: manualIPv4AddressBinding(option.value),
          fieldID: addressField,
          fallbackHint: "Enter the IPv4 address for this service"
        )
        manualIPv4Field(
          title: appLocalized("Subnet mask"),
          accessibilityLabel: appLocalized("Manual IPv4 subnet mask"),
          text: manualIPv4SubnetMaskBinding(option.value),
          fieldID: subnetField,
          fallbackHint: "Enter a contiguous IPv4 subnet mask"
        )
        manualIPv4Field(
          title: appLocalized("Router (optional)"),
          accessibilityLabel: appLocalized("Manual IPv4 router"),
          text: manualIPv4RouterBinding(option.value),
          fieldID: routerField,
          fallbackHint: "Enter the optional IPv4 router address"
        )
      }
    }
  }

  private func manualIPv4Field(
    title: String,
    accessibilityLabel: String,
    text: Binding<String>,
    fieldID: DraftFieldIdentifier,
    fallbackHint: LocalizedStringKey
  ) -> some View {
    LabeledContent(title) {
      TextField(text: text) {
        Text(accessibilityLabel)
      }
      .labelsHidden()
      .textFieldStyle(.roundedBorder)
      .accessibilityLabel(accessibilityLabel)
      .accessibilityHint(
        validationAccessibilityHint(for: fieldID, fallback: fallbackHint)
      )
      .focused($focusedField, equals: fieldID)
      .accessibilityInvalid(validation.issue(for: fieldID) != nil)
    }
  }

  private func ipv4Mode(_ configuration: IPv4Configuration?) -> NetworkIPv4Mode {
    guard case .manual = configuration else { return .dhcp }
    return .manual
  }

  @ViewBuilder
  private func simpleControlRow<Content: View>(
    _ title: String.LocalizationValue,
    @ViewBuilder content: () -> Content
  ) -> some View {
    let localizedTitle = appLocalized(title)
    if dynamicTypeSize.isAccessibilitySize {
      VStack(alignment: .leading, spacing: 8) {
        Text(localizedTitle)
          .fontWeight(.medium)
        content()
          .frame(maxWidth: .infinity, alignment: .leading)
      }
      .padding(.horizontal, 14)
      .padding(.vertical, 12)
    } else {
      ViewThatFits(in: .horizontal) {
        HStack(spacing: 18) {
          Text(localizedTitle)
            .fontWeight(.medium)
          Spacer(minLength: 12)
          content()
        }
        VStack(alignment: .leading, spacing: 8) {
          Text(localizedTitle)
            .fontWeight(.medium)
          content()
            .frame(maxWidth: .infinity, alignment: .leading)
        }
      }
      .padding(.horizontal, 14)
      .padding(.vertical, 12)
    }
  }

  private var simpleNetworkServiceChoices: [NetworkServiceIPv4Settings] {
    NetworkServiceKind.allCases.flatMap(availableNetworkServices(kind:))
  }

  private var simpleNetworkSelectedIdentity: NetworkServiceIdentity? {
    let availableIdentities = Set(simpleNetworkServiceChoices.map(\.identity))
    if let selectedNetworkIdentity,
      availableIdentities.contains(selectedNetworkIdentity)
    {
      return selectedNetworkIdentity
    }
    return profile.settings.network.value.serviceIPv4.first {
      $0.configuration.isIncluded && availableIdentities.contains($0.identity)
    }?.identity ?? simpleNetworkServiceChoices.first?.identity
  }

  private var simpleNetworkSelectionBinding: Binding<NetworkServiceIdentity?> {
    Binding(
      get: { simpleNetworkSelectedIdentity },
      set: { selectedIdentity in
        selectedNetworkIdentity = selectedIdentity
      }
    )
  }

  private var networkIncludedBinding: Binding<Bool> {
    Binding(
      get: {
        guard let selectedIdentity = simpleNetworkSelectedIdentity else { return false }
        return profile.settings.network.value.serviceIPv4.first {
          $0.identity == selectedIdentity
        }?.configuration.isIncluded ?? false
      },
      set: { isIncluded in
        guard let selectedIdentity = simpleNetworkSelectedIdentity else { return }
        profile.settings.network.value.serviceIPv4 =
          ProfileEditorNetworkSelectionPolicy.updatingInclusion(
            in: profile.settings.network.value.serviceIPv4,
            selectedIdentity: selectedIdentity,
            isIncluded: isIncluded,
            runtimeChoices: simpleNetworkServiceChoices
          )
      }
    )
  }

  private var orderedVisibleGroups: [SettingGroup] {
    ProfileEditorStepPolicy.orderedGroups
  }

  @ViewBuilder
  private func optionEditor<Content: View>(
    _ title: String.LocalizationValue,
    embeddedTitle: String.LocalizationValue? = nil,
    item: VisibleSettingKind? = nil,
    validationFields: [DraftFieldIdentifier] = [],
    @ViewBuilder content: () -> Content
  ) -> some View {
    VStack(alignment: .leading, spacing: 6) {
      HStack(alignment: .center, spacing: 12) {
        let rowLayout =
          dynamicTypeSize.isAccessibilitySize
          ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
          : AnyLayout(HStackLayout(alignment: .center, spacing: 12))
        rowLayout {
          Group {
            if let item {
              Label(appLocalized(title), systemImage: settingSymbol(item))
                .labelStyle(.titleAndIcon)
            } else {
              optionTitle(
                embeddedTitle.map { appLocalized($0) } ?? appLocalized(title),
                validationFields: validationFields)
            }
          }
          .frame(width: dynamicTypeSize.isAccessibilitySize ? nil : 160, alignment: .leading)
          VStack(alignment: .leading, spacing: 6, content: content)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        if let item { settingActions(item) }
      }
      ForEach(validationIssues(for: validationFields)) { issue in
        inlineValidationMessage(validationMessage(for: issue), fieldID: issue.fieldID)
      }
    }
    .padding(.vertical, 6)
  }

  private func unavailableSavedOption(
    _ title: String,
    embeddedTitle: String.LocalizationValue? = nil,
    item: VisibleSettingKind? = nil,
    validationFields: [DraftFieldIdentifier] = [],
    warning: String
  ) -> some View {
    VStack(alignment: .leading, spacing: 8) {
      HStack(alignment: .firstTextBaseline) {
        if let item {
          Label(title, systemImage: settingSymbol(item))
        } else {
          optionTitle(
            embeddedTitle.map { appLocalized($0) } ?? title, validationFields: validationFields)
        }
        Spacer()
        if let item { settingActions(item) }
      }
      Label(warning, systemImage: "exclamationmark.triangle.fill")
        .font(.caption)
        .foregroundStyle(.secondary)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
      ForEach(validationIssues(for: validationFields)) { issue in
        inlineValidationMessage(validationMessage(for: issue), fieldID: issue.fieldID)
      }
    }
    .padding(.vertical, 8)
  }

  private func optionTitle(
    _ title: String,
    validationFields: [DraftFieldIdentifier]
  ) -> some View {
    Text(title)
      .fontWeight(.medium)
      .lineLimit(2)
      .multilineTextAlignment(.leading)
      .accessibilityAddTraits(.isHeader)
      .frame(maxWidth: .infinity, alignment: .leading)
      .layoutPriority(1)
      .accessibilityInvalid(!validationIssues(for: validationFields).isEmpty)
  }

  @ViewBuilder
  private func audioDeviceOption(
    _ title: String.LocalizationValue,
    option: Binding<SettingOption<String?>>,
    scope: AudioDeviceScope,
    fieldID: DraftFieldIdentifier
  ) -> some View {
    let rawChoices = audioDeviceChoices.filter { $0.scopes.contains(scope) }
    let labels = FriendlyNameDisambiguator().labels(
      for: rawChoices.map { (id: $0.uid, name: $0.name) }
    )
    let choices = rawChoices.map { choice in
      AudioDeviceChoice(
        uid: choice.uid,
        name: labels[choice.uid] ?? choice.name,
        scopes: choice.scopes
      )
    }
    if option.wrappedValue.isIncluded || !choices.isEmpty || option.wrappedValue.value != nil {
      optionEditor(
        title,
        item: scope == .input ? .audioDefaultInput : .audioDefaultOutput,
        validationFields: [fieldID]
      ) {
        Picker(appLocalized("Device"), selection: option.value) {
          Text(appLocalized("Choose a device")).tag(Optional<String>.none)
          ForEach(choices) { choice in
            Text(choice.name).tag(Optional(choice.uid))
          }
          if let savedUID = option.wrappedValue.value,
            !choices.contains(where: { $0.uid == savedUID })
          {
            Text(appLocalized("Saved device — currently disconnected"))
              .tag(Optional(savedUID))
          }
        }
        .pickerStyle(.menu)
        .labelsHidden()
        .frame(maxWidth: .infinity, alignment: .leading)
        .focused($focusedField, equals: fieldID)
        .accessibilityLabel(
          appLocalized(scope == .input ? "Default input device" : "Default output device")
        )
        .accessibilityValue(audioDeviceSummary(option.wrappedValue.value, choices: choices))
        .accessibilityHint(
          validationAccessibilityHint(
            for: fieldID,
            fallback: scope == .input
              ? "Choose the default input device" : "Choose the default output device"
          )
        )
        .accessibilityInvalid(validation.issue(for: fieldID) != nil)
      }
    }
  }

  @ViewBuilder
  private func audioVolumeOption(
    _ title: String.LocalizationValue,
    role: AudioVolumeCatalogRole,
    option: Binding<SettingOption<Double?>>,
    fieldID: DraftFieldIdentifier
  ) -> some View {
    let capability = audioVolumeCapability(role: role)
    if capability.isWritable {
      optionEditor(
        title,
        item: role == .input ? .audioInputVolume : .audioOutputVolume,
        validationFields: [fieldID]
      ) {
        if option.wrappedValue.value == nil {
          chooseSuggestedValueButton(fieldID: fieldID) {
            option.wrappedValue.value = capability.suggestedValue
          }
        } else {
          HStack(spacing: 10) {
            Slider(
              value: percentageSliderBinding(option.value),
              in: 0...100
            ) {
              Text(appLocalized("Volume percent"))
            }
            .labelsHidden()
            .accessibilityLabel(appLocalized(title))
            TextField(
              appLocalized("Volume percent"),
              value: percentageBinding(option.value),
              format: .number.precision(.fractionLength(0...1))
            )
            .frame(width: 58)
            .monospacedDigit()
            .multilineTextAlignment(.trailing)
            .focused($focusedField, equals: fieldID)
            .accessibilityLabel(appLocalized(title))
            .accessibilityHint(
              validationAccessibilityHint(
                for: fieldID,
                fallback: "Set volume from 0 to 100 percent"
              )
            )
            Text("%")
              .foregroundStyle(.secondary)
          }
          .accessibilityInvalid(validation.issue(for: fieldID) != nil)
        }
      }
    } else {
      unavailableSavedOption(
        appLocalized(title),
        item: role == .input ? .audioInputVolume : .audioOutputVolume,
        validationFields: [fieldID],
        warning: appLocalized(
          "Volume cannot be changed for this device right now. Choose another device or review available settings before applying."
        )
      )
    }
  }

  private func audioVolumeCapability(
    role: AudioVolumeCatalogRole
  ) -> ProfileEditorAudioVolumeCapability {
    let selectedDevice: SettingOption<String?>
    let currentDeviceUID: String?
    switch role {
    case .input:
      selectedDevice = profile.settings.audio.value.defaultInputUID
      currentDeviceUID = systemSnapshot?.profileSettings.audio.value.defaultInputUID.value
    case .output:
      selectedDevice = profile.settings.audio.value.defaultOutputUID
      currentDeviceUID = systemSnapshot?.profileSettings.audio.value.defaultOutputUID.value
    }
    return ProfileEditorAudioVolumeCapabilityResolver.resolve(
      role: role,
      selectedDevice: selectedDevice,
      currentDeviceUID: currentDeviceUID,
      catalog: systemSnapshot?.audioVolumeControlCatalog ?? []
    )
  }

  @ViewBuilder
  private func audioMuteOption(
    option: Binding<SettingOption<Bool?>>,
    fieldID: DraftFieldIdentifier
  ) -> some View {
    let capability = audioMuteCapability
    if capability.isWritable {
      optionEditor(
        "Output mute",
        item: .audioOutputMute,
        validationFields: [fieldID]
      ) {
        if option.wrappedValue.value == nil {
          chooseSuggestedValueButton(fieldID: fieldID) {
            option.wrappedValue.value = capability.suggestedValue
          }
        } else {
          HStack(spacing: 12) {
            Text(appLocalized(option.wrappedValue.value == true ? "On" : "Off"))
              .foregroundStyle(.secondary)
              .accessibilityHidden(true)
            Spacer(minLength: 12)
            Toggle(
              appLocalized("Output mute"),
              isOn: optionalBoolBinding(
                option.value,
                defaultValue: capability.suggestedValue ?? false
              )
            )
            .labelsHidden()
            .toggleStyle(.switch)
            .focused($focusedField, equals: fieldID)
            .accessibilityLabel(appLocalized("Output mute"))
            .accessibilityValue(
              appLocalized(option.wrappedValue.value == true ? "On" : "Off")
            )
            .accessibilityHint(
              validationAccessibilityHint(
                for: fieldID,
                fallback: "Turn sound off or on for the selected output device"
              )
            )
            .accessibilityInvalid(validation.issue(for: fieldID) != nil)
            .uiAuditLayoutAnchor("audio-output.mute.switch")
          }
        }
      }
    } else {
      unavailableSavedOption(
        appLocalized("Output mute"),
        item: .audioOutputMute,
        validationFields: [fieldID],
        warning: appLocalized(
          "Mute cannot be changed for this output device right now. Choose another device or review available settings before applying."
        )
      )
    }
  }

  private var audioMuteCapability: ProfileEditorAudioMuteCapability {
    ProfileEditorAudioMuteCapabilityResolver.resolve(
      selectedDevice: profile.settings.audio.value.defaultOutputUID,
      currentDeviceUID: systemSnapshot?.profileSettings.audio.value.defaultOutputUID.value,
      catalog: systemSnapshot?.audioMuteControlCatalog ?? []
    )
  }

  private func chooseSuggestedValueButton(
    fieldID: DraftFieldIdentifier,
    action: @escaping () -> Void
  ) -> some View {
    HStack {
      Label("Choose a value.", systemImage: "questionmark.circle")
        .foregroundStyle(.secondary)
      Spacer()
      Button("Use Suggested Value", action: action)
        .focused($focusedField, equals: fieldID)
        .accessibilityHint(validationAccessibilityHint(for: fieldID))
        .accessibilityInvalid(validation.issue(for: fieldID) != nil)
    }
  }

  private func validationIssues(
    for fields: [DraftFieldIdentifier]
  ) -> [DraftValidationIssue] {
    fields.compactMap { validation.issue(for: $0) }
  }

  private func firstValidationIssue(in group: SettingGroup) -> DraftValidationIssue? {
    validation.issues.first { $0.group == group }
  }

  private func validationMessage(for issue: DraftValidationIssue) -> String {
    appLocalizedDraftValidationMessage(issue.message)
  }

  private func validationAccessibilityHint(for fieldID: DraftFieldIdentifier) -> Text {
    guard let issue = validation.issue(for: fieldID) else { return Text(verbatim: "") }
    return Text(
      "\(appLocalized("Invalid value.")) \(validationMessage(for: issue))"
    )
  }

  private func validationAccessibilityHint(
    for fieldID: DraftFieldIdentifier,
    fallback: LocalizedStringKey
  ) -> Text {
    guard let issue = validation.issue(for: fieldID) else { return Text(fallback) }
    return Text(
      "\(appLocalized("Invalid value.")) \(validationMessage(for: issue))"
    )
  }

  private func inlineValidationMessage(
    _ message: String,
    fieldID: DraftFieldIdentifier
  ) -> some View {
    Button {
      revealAndFocus(fieldID)
    } label: {
      Label(message, systemImage: "exclamationmark.circle.fill")
        .font(.caption)
        .multilineTextAlignment(.leading)
    }
    .buttonStyle(.plain)
    .foregroundStyle(.red)
    .accessibilityLabel("\(appLocalized("Validation error")): \(message)")
    .accessibilityHint("Moves keyboard focus to the invalid field")
  }

  private func focusAddedSetting(_ item: VisibleSettingKind) {
    let field = fieldIdentifier(item)
    requestedItemScroll = item
    Task { @MainActor in
      await Task.yield()
      focusedField = field
    }
  }

  private func revealAndFocus(_ fieldID: DraftFieldIdentifier) {
    if let group = ProfileEditorStepPolicy.group(for: fieldID) {
      requestedItemScroll =
        ProfileSettingList.order.first { fieldIdentifier($0) == fieldID }
        ?? includedItems.first { ProfileEditorStepPolicy.group(for: fieldIdentifier($0)) == group }
      if group == .network,
        let identity = ProfileEditorNetworkSelectionPolicy.identity(
          for: fieldID, in: profile.settings.network.value.serviceIPv4
        )
      {
        selectedNetworkIdentity = identity
      }
    }
    let focusTarget = focusTarget(for: fieldID)
    Task { @MainActor in
      await Task.yield()
      await Task.yield()
      focusedField = focusTarget
      requestedValidationFocus = nil
    }
  }

  private func configureSyntheticAuditState() {
    guard uiAuditConfiguration.isEnabled,
      uiAuditConfiguration.variant == .validation,
      firstValidationItem != nil
    else { return }
    showsValidationSummary = true
  }

  private func focusTarget(
    for fieldID: DraftFieldIdentifier
  ) -> DraftFieldIdentifier {
    return fieldID
  }

  private var hasVisibleAudioFields: Bool {
    visibleSettingFields.contains { $0.contract.group == .audio }
  }

  private var hasVisibleNetworkFields: Bool {
    visibleSettingFields.contains { $0.contract.group == .network }
  }

  private var hasVisibleInputFields: Bool {
    visibleSettingFields.contains { $0.contract.group == .input }
  }

  private var hasIncludedUnavailableNetworkFields: Bool {
    NetworkServiceKind.allCases.contains { kind in
      !unavailableIncludedNetworkServiceIndices(kind: kind).isEmpty
    }
  }

  private var visibleSettingFields: [VisibleSettingField] {
    VisibleSettingRegistry().fields(
      snapshots: systemSnapshot?.groups.compactMap(\.snapshot) ?? []
    )
  }

  private func isVisible(_ kind: VisibleSettingKind) -> Bool {
    visibleSettingFields.contains { $0.contract.kind == kind }
  }

  private func availableNetworkServices(
    kind: NetworkServiceKind
  ) -> [NetworkServiceIPv4Settings] {
    let rollbackCatalog =
      systemSnapshot?.result(for: .network)?.snapshot?.networkIPv4RollbackCatalog ?? []
    let identityCounts = Dictionary(grouping: rollbackCatalog, by: \.identity).mapValues(\.count)
    var seen = Set<NetworkServiceIdentity>()
    return (systemSnapshot?.profileSettings.network.value.serviceIPv4 ?? [])
      .filter {
        $0.identity.kind == kind
          && identityCounts[$0.identity] == 1
          && seen.insert($0.identity).inserted
      }
      .sorted {
        $0.identity.serviceName.localizedCaseInsensitiveCompare(
          $1.identity.serviceName
        ) == .orderedAscending
      }
  }

  private func unavailableIncludedNetworkServiceIndices(
    kind: NetworkServiceKind
  ) -> [Int] {
    guard systemSnapshot != nil else { return [] }
    let availableIdentities = Set(availableNetworkServices(kind: kind).map(\.identity))
    return ProfileEditorUnavailableIncludedSettingPolicy.unavailableNetworkServiceIndices(
      in: profile.settings.network.value.serviceIPv4,
      kind: kind,
      availableIdentities: availableIdentities
    )
  }

  private func networkServiceConfigurationBinding(
    identity: NetworkServiceIdentity
  ) -> Binding<SettingOption<IPv4Configuration?>> {
    Binding(
      get: {
        profile.settings.network.value.serviceIPv4.first {
          $0.identity == identity
        }?.configuration
          ?? availableNetworkServices(kind: identity.kind).first {
            $0.identity == identity
          }?.configuration
          ?? .init(isIncluded: false, value: nil)
      },
      set: { updated in
        if let index = profile.settings.network.value.serviceIPv4.firstIndex(where: {
          $0.identity == identity
        }) {
          profile.settings.network.value.serviceIPv4[index].configuration = updated
        } else {
          profile.settings.network.value.serviceIPv4.append(
            NetworkServiceIPv4Settings(
              identity: identity,
              configuration: updated
            )
          )
        }
      }
    )
  }

  private func networkValidationFields(
    for identity: NetworkServiceIdentity
  ) -> [DraftFieldIdentifier] {
    let index = profile.settings.network.value.serviceIPv4.firstIndex(where: {
      $0.identity == identity
    })
    return [
      index.map { .networkService(at: $0, .ipv4) } ?? .network(.ipv4),
      index.map { .networkService(at: $0, .ipv4Address) } ?? .network(.ipv4Address),
      index.map { .networkService(at: $0, .ipv4SubnetMask) } ?? .network(.ipv4SubnetMask),
      index.map { .networkService(at: $0, .ipv4Router) } ?? .network(.ipv4Router),
    ]
  }

  private func ipv4ModeBinding(
    _ configuration: Binding<IPv4Configuration?>
  ) -> Binding<NetworkIPv4Mode> {
    Binding(
      get: { ipv4Mode(configuration.wrappedValue) },
      set: { mode in
        switch mode {
        case .dhcp:
          configuration.wrappedValue = .dhcp
        case .manual:
          if case .manual = configuration.wrappedValue { return }
          configuration.wrappedValue = .manual(
            address: "",
            subnetMask: "",
            router: nil
          )
        }
      }
    )
  }

  private func manualIPv4AddressBinding(
    _ configuration: Binding<IPv4Configuration?>
  ) -> Binding<String> {
    Binding(
      get: {
        guard case .manual(let address, _, _) = configuration.wrappedValue else { return "" }
        return address
      },
      set: { value in updateManualIPv4(configuration, address: value) }
    )
  }

  private func manualIPv4SubnetMaskBinding(
    _ configuration: Binding<IPv4Configuration?>
  ) -> Binding<String> {
    Binding(
      get: {
        guard case .manual(_, let subnetMask, _) = configuration.wrappedValue else { return "" }
        return subnetMask
      },
      set: { value in updateManualIPv4(configuration, subnetMask: value) }
    )
  }

  private func manualIPv4RouterBinding(
    _ configuration: Binding<IPv4Configuration?>
  ) -> Binding<String> {
    Binding(
      get: {
        guard case .manual(_, _, let router) = configuration.wrappedValue else { return "" }
        return router ?? ""
      },
      set: { value in
        updateManualIPv4(configuration, router: value.isEmpty ? .some(nil) : .some(value))
      }
    )
  }

  private func updateManualIPv4(
    _ configuration: Binding<IPv4Configuration?>,
    address: String? = nil,
    subnetMask: String? = nil,
    router: String?? = nil
  ) {
    let currentAddress: String
    let currentMask: String
    let currentRouter: String?
    if case .manual(let savedAddress, let savedMask, let savedRouter) =
      configuration.wrappedValue
    {
      currentAddress = savedAddress
      currentMask = savedMask
      currentRouter = savedRouter
    } else {
      currentAddress = ""
      currentMask = ""
      currentRouter = nil
    }
    configuration.wrappedValue = .manual(
      address: address ?? currentAddress,
      subnetMask: subnetMask ?? currentMask,
      router: router ?? currentRouter
    )
  }

  private func audioDeviceSummary(
    _ uid: String?,
    choices: [AudioDeviceChoice]
  ) -> String {
    guard let uid, !uid.isEmpty else { return appLocalized("Choose a device") }
    return choices.first(where: { $0.uid == uid })?.name
      ?? appLocalized("Saved device — currently disconnected")
  }

  private var audioDeviceChoices: [AudioDeviceChoice] {
    var choicesByUID: [String: AudioDeviceChoice] = [:]
    for item in systemSnapshot?.audioDeviceCatalog ?? [] {
      var scopes = Set<AudioDeviceScope>()
      if item.supportsInput { scopes.insert(.input) }
      if item.supportsOutput { scopes.insert(.output) }
      choicesByUID[item.uid] = AudioDeviceChoice(
        uid: item.uid,
        name: item.name,
        scopes: scopes
      )
    }

    return choicesByUID.values
      .sorted {
        let nameOrder = $0.name.localizedCaseInsensitiveCompare($1.name)
        return nameOrder == .orderedSame ? $0.uid < $1.uid : nameOrder == .orderedAscending
      }
  }

  private func percentageBinding(_ value: Binding<Double?>) -> Binding<Double?> {
    Binding(
      get: { value.wrappedValue.map(AudioVolumePresentation.percent) },
      set: { value.wrappedValue = $0.map(AudioVolumePresentation.scalar) }
    )
  }

  private func percentageSliderBinding(_ value: Binding<Double?>) -> Binding<Double> {
    Binding(
      get: {
        min(
          max(AudioVolumePresentation.percent(fromScalar: value.wrappedValue ?? 0), 0),
          100
        )
      },
      set: { value.wrappedValue = AudioVolumePresentation.scalar(fromPercent: $0) }
    )
  }

  private func keyboardEffectiveValue(
    _ option: SettingOption<Double?>,
    suggestedValue: Double?
  ) -> Double? {
    ProfileEditorKeyboardOptionPolicy.effectiveValue(
      option,
      suggestedValue: suggestedValue
    )
  }

  private func setKeyboardValue(
    _ value: Double?,
    option: Binding<SettingOption<Double?>>
  ) {
    option.wrappedValue = ProfileEditorKeyboardOptionPolicy.updating(
      option.wrappedValue,
      to: value
    )
  }

  private func keyboardSliderBinding(
    _ option: Binding<SettingOption<Double?>>,
    suggestedValue: Double?,
    fallback: Double,
    scale: ProfileEditorKeyboardOptionPolicy.Scale
  ) -> Binding<Double> {
    Binding(
      get: {
        let storedValue =
          keyboardEffectiveValue(
            option.wrappedValue,
            suggestedValue: suggestedValue
          ) ?? fallback
        return ProfileEditorKeyboardOptionPolicy.sliderValue(
          fromStoredValue: storedValue,
          scale: scale
        )
      },
      set: { displayedValue in
        setKeyboardValue(
          ProfileEditorKeyboardOptionPolicy.storedValue(
            fromSliderValue: displayedValue,
            scale: scale
          ),
          option: option
        )
      }
    )
  }

  private func keyboardValueDescription(
    _ value: Double?,
    scale: ProfileEditorKeyboardOptionPolicy.Scale
  ) -> String {
    guard let value else { return appLocalized("Value unavailable") }
    if scale == .keyRepeatSpeed, value == KeyRepeatSpeed.off {
      return appLocalized("Off")
    }
    let sliderValue = ProfileEditorKeyboardOptionPolicy.sliderValue(
      fromStoredValue: value,
      scale: scale
    )
    switch scale {
    case .keyRepeatSpeed:
      return String.localizedStringWithFormat(
        appLocalized("Slow to fast, level %lld of %lld"),
        max(1, Int64(sliderValue) - 1),
        Int64(ProfileEditorKeyboardOptionPolicy.keyRepeatSteps.count - 1)
      )
    case .repeatDelay:
      return String.localizedStringWithFormat(
        appLocalized("Long to short, level %lld of %lld"),
        Int64(sliderValue),
        Int64(ProfileEditorKeyboardOptionPolicy.repeatDelaySteps.count)
      )
    }
  }

  private func optionalBoolBinding(
    _ value: Binding<Bool?>,
    defaultValue: Bool
  ) -> Binding<Bool> {
    Binding(
      get: { value.wrappedValue ?? defaultValue },
      set: { value.wrappedValue = $0 }
    )
  }

  private var iconChoices: [ProfileIconChoice] {
    profileIconChoices
  }
}

private enum AudioDeviceScope: Hashable {
  case input
  case output
}

private enum DisplayOutputMode: String, CaseIterable {
  case extended
  case mirrored

  var title: String {
    switch self {
    case .extended: appLocalized("Extended desktop")
    case .mirrored: appLocalized("Mirror displays")
    }
  }
}

private enum NetworkIPv4Mode: String, CaseIterable {
  case dhcp
  case manual

  var title: String {
    switch self {
    case .dhcp: appLocalized("DHCP")
    case .manual: appLocalized("Manual IPv4")
    }
  }
}

private struct AudioDeviceChoice: Identifiable {
  let uid: String
  let name: String
  let scopes: Set<AudioDeviceScope>

  var id: String { uid }
}

private struct EditorValidationItem {
  let fieldID: DraftFieldIdentifier
  let message: String
}

private let invalidPrimaryDisplaySelectionID = UUID(
  uuidString: "00000000-0000-0000-0000-000000000000"
)!

extension View {
  fileprivate func simpleSettingsSurface() -> some View {
    background(
      Color(nsColor: .controlBackgroundColor).opacity(0.32),
      in: RoundedRectangle(cornerRadius: 10)
    )
    .overlay {
      RoundedRectangle(cornerRadius: 10)
        .stroke(Color.secondary.opacity(0.12))
    }
  }

  /// SwiftUI has no dedicated macOS invalid-field modifier. Expose the same
  /// semantic as custom accessibility content while keeping one modifier
  /// hierarchy as validation changes, so a text field retains focus/caret.
  /// Empty content is intended to remain silent for valid controls; native
  /// VoiceOver confirmation remains part of the manual accessibility pass.
  /// The inline hint supplies the localized corrective message for invalid
  /// controls.
  fileprivate func accessibilityInvalid(_ isInvalid: Bool) -> some View {
    accessibilityCustomContent(
      Text(verbatim: isInvalid ? appLocalized("Validation status") : ""),
      Text(verbatim: isInvalid ? appLocalized("Invalid") : ""),
      importance: isInvalid ? .high : .default
    )
  }
}

private struct ProfileEditorScrollIdentity: Hashable {
  let profileID: UUID
  let presentationGeneration: UInt64
}

private struct ProfileIconChoice {
  let symbolName: String
  let title: String
}

private let profileIconChoices: [ProfileIconChoice] = [
  .init(symbolName: "display.2", title: "Displays"),
  .init(symbolName: "laptopcomputer.and.iphone", title: "Devices"),
  .init(symbolName: "house", title: "Home"),
  .init(symbolName: "building.2", title: "Office"),
  .init(symbolName: "gamecontroller", title: "Gaming"),
  .init(symbolName: "headphones", title: "Audio"),
  .init(symbolName: "video", title: "Video calls"),
  .init(symbolName: "keyboard", title: "Mouse & Keyboard"),
]
