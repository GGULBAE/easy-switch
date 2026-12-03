import SwiftUI

#if canImport(DeskSetupCore)
  import DeskSetupCore
#endif
#if canImport(DeskSetupPresentation)
  import DeskSetupPresentation
#endif

enum TrayDeletionProgressCopy {
  static let title = "Deleting Profile…"
  static let detail =
    "Saving the deletion to local storage. It cannot be cancelled after it starts."
}

enum TrayProfileCardPolicy {
  static let applyLabelKey = "tray.profile.action.review"
  static let availableApplyLabelKey = "Review Available Settings"
  static let applySystemImage = "chevron.right"
  static let editLabelKey = "tray.profile.action.edit"
  static let currentStatusLabelKey = "tray.profile.status.current"
  static let currentStatusSystemImage = "checkmark.seal.fill"

  static func isCurrentProfile(_ action: PrimaryApplyActionState) -> Bool {
    action.disabledReason == .alreadyMatches
  }

  static func visibleDisabledReason(
    _ reason: PrimaryApplyDisabledReason?
  ) -> PrimaryApplyDisabledReason? {
    switch reason {
    case nil, .alreadyMatches, .noAvailableOperations: nil
    default: reason
    }
  }

  static func applyAction(profileID: UUID, state: PrimaryApplyActionState) -> TrayAction {
    .openApplyPreview(profileID, state.mode)
  }

  static func deleteAction(profileID: UUID) -> TrayAction {
    .requestDelete(profileID)
  }
}

struct TrayProfileListView: View {
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize
  @EnvironmentObject private var model: ApplicationModel
  @EnvironmentObject private var profileEditor: ProfileEditorModel

  let profiles: [DeskProfile]
  @ObservedObject var presentation: TrayPresentationModel
  let router: TrayActionRouter
  var focusedControl: FocusState<TrayFocusTarget?>.Binding

  var body: some View {
    let matching = profiles.filter { isCurrent($0) }
    let others = profiles.filter { !isCurrent($0) }
    VStack(alignment: .leading, spacing: 10) {
      if !matching.isEmpty {
        Text(appLocalized("Matches Current Mac")).font(.caption).foregroundStyle(.secondary)
        ForEach(matching) { profile in profileCard(profile).id(profile.id) }
      }
      if !others.isEmpty {
        if !matching.isEmpty { Divider().padding(.vertical, 4) }
        Text(appLocalized(matching.isEmpty ? "Profiles" : "Other Profiles"))
          .font(.caption).foregroundStyle(.secondary)
        ForEach(others) { profile in
          profileCard(profile).id(profile.id)
          Divider()
        }
      }
    }
    .padding(.trailing, 2)
  }

  private func isCurrent(_ profile: DeskProfile) -> Bool {
    TrayProfileCardPolicy.isCurrentProfile(
      primaryApplyActionState(profile, readiness: model.readiness(for: profile)))
  }

  private func profileCard(_ profile: DeskProfile) -> some View {
    let readiness = model.readiness(for: profile)
    let action = primaryApplyActionState(profile, readiness: readiness)
    let current = TrayProfileCardPolicy.isCurrentProfile(action)
    return VStack(alignment: .leading, spacing: 6) {
      HStack(alignment: .top, spacing: 8) {
        profileTitle(profile).font(.body.weight(.medium))
          .uiAuditLayoutAnchor("tray.\(profile.id).title")
        Spacer(minLength: 0)
        HStack(spacing: 4) {
          editButton(profile)
            .uiAuditLayoutAnchor("tray.\(profile.id).edit")
          deleteButton(profile)
            .focused(focusedControl, equals: .delete(profile.id))
            .uiAuditLayoutAnchor("tray.\(profile.id).delete")
        }
        .fixedSize()
      }
      Text(appSettingSummary(profile.settings, snapshot: model.lastSnapshot))
        .font(.caption).foregroundStyle(.secondary)
        .lineLimit(2).fixedSize(horizontal: false, vertical: true)
        .help(appSettingSummary(profile.settings, snapshot: model.lastSnapshot))
        .uiAuditLayoutAnchor("tray.\(profile.id).summary")
      ForEach(model.unavailableAudioRolesByProfile[profile.id] ?? []) { role in
        Label(
          appLocalized(
            role == .input ? "Check the saved input device" : "Check the saved output device"),
          systemImage: "exclamationmark.circle"
        )
        .font(.caption)
        .foregroundStyle(.secondary)
      }
      if dynamicTypeSize.isAccessibilitySize {
        if current || readiness != .ready { readinessLabel(readiness, isCurrentProfile: current) }
        if !current { reviewButton(profile, action: action) }
      } else {
        HStack(spacing: 8) {
          if current || readiness != .ready { readinessLabel(readiness, isCurrentProfile: current) }
          Spacer(minLength: 0)
          if !current { reviewButton(profile, action: action) }
        }
      }
      if let reason = TrayProfileCardPolicy.visibleDisabledReason(action.disabledReason) {
        Label(appLocalizedRuntime(reason.defaultMessage), systemImage: reason.symbolName)
          .font(.caption).foregroundStyle(.secondary)
      }
      if presentation.deletion.isPending(profileID: profile.id) { deletionConfirmation(profile) }
    }
    .padding(current ? 12 : 6)
    .background {
      if current { RoundedRectangle(cornerRadius: 9).fill(Color.accentColor.opacity(0.10)) }
    }
    .overlay {
      if current {
        RoundedRectangle(cornerRadius: 9).stroke(Color.accentColor.opacity(0.7), lineWidth: 1)
      }
    }
    .uiAuditLayoutAnchor("tray.\(profile.id).card")
    .accessibilityElement(children: .contain)
  }

  private func reviewButton(_ profile: DeskProfile, action: PrimaryApplyActionState) -> some View {
    applyButton(profile, action: action)
      .buttonStyle(.borderless)
      .uiAuditLayoutAnchor("tray.\(profile.id).apply")
  }

  private func profileTitle(_ profile: DeskProfile) -> some View {
    Label(profile.name, systemImage: appResolvedProfileSymbolName(profile.symbolName))
      .lineLimit(3)
      .fixedSize(horizontal: false, vertical: true)
      .layoutPriority(1)
  }

  private func readinessLabel(
    _ readiness: ProfileReadiness,
    isCurrentProfile: Bool
  ) -> some View {
    let title =
      isCurrentProfile
      ? appLocalizedRuntime(TrayProfileCardPolicy.currentStatusLabelKey)
      : appReadinessTitle(readiness)
    let systemImage =
      isCurrentProfile
      ? TrayProfileCardPolicy.currentStatusSystemImage
      : readinessSymbol(readiness)

    return Label(title, systemImage: systemImage)
      .font(isCurrentProfile ? .caption.bold() : .caption)
      .foregroundStyle(isCurrentProfile ? Color.accentColor : Color.secondary)
      .lineLimit(2)
      .fixedSize(horizontal: false, vertical: true)
      .accessibilityLabel(
        isCurrentProfile
          ? appLocalized("Current Mac matches this profile")
          : appLocalized("Profile status: \(appReadinessTitle(readiness))")
      )
  }

  private func editButton(_ profile: DeskProfile) -> some View {
    Button {
      route(.editProfile(profile.id))
    } label: {
      Label(appLocalizedRuntime(TrayProfileCardPolicy.editLabelKey), systemImage: "pencil")
        .labelStyle(.iconOnly)
        .frame(width: 28, height: 28)
        .uiAuditLayoutAnchor("tray.\(profile.id).edit.label")
    }
    .buttonStyle(.borderless)
    .disabled(model.isProfileMutationLocked || profileEditor.activity.isBusy)
    .accessibilityLabel(appLocalized("Edit \(profile.name)"))
    .help(appLocalized("Edit Profile"))
  }

  private func deleteButton(_ profile: DeskProfile) -> some View {
    Button(role: .destructive) {
      route(TrayProfileCardPolicy.deleteAction(profileID: profile.id))
    } label: {
      Label(appLocalized("Delete Profile"), systemImage: "trash")
        .labelStyle(.iconOnly)
        .frame(minWidth: 28, minHeight: 28)
        .contentShape(Rectangle())
        .uiAuditLayoutAnchor("tray.\(profile.id).delete.label")
    }
    .buttonStyle(.borderless)
    .disabled(
      model.isProfileMutationLocked || profileEditor.activity.isBusy
        || profileEditor.session.pendingSelection != nil
        || presentation.deletionInFlightProfileID != nil
    )
    .accessibilityLabel(appLocalized("Delete \(profile.name)"))
    .accessibilityIdentifier("tray-profile-delete-\(profile.id)")
    .help(appLocalized("Delete Profile"))
  }

  private func deletionConfirmation(_ profile: DeskProfile) -> some View {
    let isDeleting = presentation.isDeletionInFlight(profileID: profile.id)

    return VStack(alignment: .leading, spacing: 8) {
      Divider()
      if isDeleting {
        HStack(spacing: 8) {
          ProgressView()
            .controlSize(.small)
            .accessibilityHidden(true)
          Label(
            appLocalizedRuntime(TrayDeletionProgressCopy.title),
            systemImage: "hourglass"
          )
          .font(.caption.bold())
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(appLocalizedRuntime(TrayDeletionProgressCopy.title))
        Text(appLocalizedRuntime(TrayDeletionProgressCopy.detail))
          .font(.caption2)
          .foregroundStyle(.secondary)
      } else {
        Label(appLocalized("Delete this profile?"), systemImage: "trash")
          .font(.caption.bold())
          .foregroundStyle(.red)
        Text(deletionMessage(profile))
          .font(.caption2)
          .foregroundStyle(.secondary)
      }

      HStack {
        Button(appLocalized("Cancel"), role: .cancel) {
          route(.cancelDelete(profile.id))
        }
        .keyboardShortcut(.cancelAction)
        .disabled(isDeleting)
        .focused(focusedControl, equals: .cancelDelete(profile.id))

        Spacer()

        Button(appLocalized("Delete Profile"), role: .destructive) {
          route(.confirmDelete(profile.id))
        }
        .buttonStyle(.borderedProminent)
        .tint(.red)
        .disabled(isDeleting)
        .accessibilityLabel(appLocalized("Delete \(profile.name)"))
        .help(
          isDeleting
            ? appLocalizedRuntime(TrayDeletionProgressCopy.detail)
            : appLocalized("Delete \(profile.name)")
        )
      }
    }
    .accessibilityElement(children: .contain)
  }

  private func deletionMessage(_ profile: DeskProfile) -> String {
    ProfileDeletionConfirmationCopy.message(
      profileName: profile.name,
      discardsUnsavedChanges:
        profileEditor.isDirty && profileEditor.selectedProfileID == profile.id
    )
  }

  private func applyButton(
    _ profile: DeskProfile,
    action: PrimaryApplyActionState
  ) -> some View {
    let hasUnavailableDevice = !(model.unavailableAudioRolesByProfile[profile.id] ?? []).isEmpty
    return Button {
      route(TrayProfileCardPolicy.applyAction(profileID: profile.id, state: action))
    } label: {
      Label(
        appLocalizedRuntime(
          action.kind == .availableItems && !hasUnavailableDevice
            ? TrayProfileCardPolicy.availableApplyLabelKey : TrayProfileCardPolicy.applyLabelKey),
        systemImage: TrayProfileCardPolicy.applySystemImage
      )
      .lineLimit(1)
      .fixedSize()
      .uiAuditLayoutAnchor("tray.\(profile.id).apply.label")
    }
    .disabled(!action.isEnabled)
    .focused(focusedControl, equals: .profile(profile.id))
    .accessibilityLabel(
      "\(appLocalized(action.kind == .availableItems && !hasUnavailableDevice ? "Review Available Settings" : "Review")): \(profile.name)"
    )
    .help(
      action.disabledReason.map { appLocalizedRuntime($0.defaultMessage) }
        ?? (hasUnavailableDevice
          ? appLocalized("Review the saved audio devices before applying.")
          : (action.kind == .availableItems
            ? appLocalized("Preview and apply only the currently available settings.")
            : appLocalized("Preview and apply this complete profile.")))
    )
  }

  private func primaryApplyActionState(
    _ profile: DeskProfile,
    readiness: ProfileReadiness
  ) -> PrimaryApplyActionState {
    PrimaryApplyActionState(
      profile: profile,
      readiness: readiness,
      normalOperationCount: model.operationCountByProfile[profile.id] ?? 0,
      availableOperationCount: model.forceOperationCountByProfile[profile.id] ?? 0,
      isPreparing: model.isPreparingApply(for: profile),
      isRefreshing: model.isReadinessRefreshInProgress,
      hasUsableCachedReadiness: model.readinessByProfile[profile.id] != nil,
      isTransactionLocked:
        model.isApplyTransactionInProgress || model.isProfileStoreMutationInProgress,
      isSafetyConfirmationPending: model.safetyConfirmation != nil,
      canReviewUnavailableAudio: !(model.unavailableAudioRolesByProfile[profile.id] ?? []).isEmpty
    )
  }

  private func readinessSymbol(_ readiness: ProfileReadiness) -> String {
    switch readiness {
    case .ready: "checkmark.circle"
    case .partial: "exclamationmark.circle"
    case .unavailable: "xmark.circle"
    case .applying: "hourglass"
    case .applied: "checkmark.seal"
    case .failed: "exclamationmark.triangle"
    }
  }

  private func route(_ action: TrayAction) {
    guard let generation = presentation.activeSessionGeneration else { return }
    Task { await router.route(action, sessionGeneration: generation) }
  }
}
