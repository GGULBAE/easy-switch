import AppKit
import SwiftUI

#if canImport(DeskSetupCore)
  import DeskSetupCore
#endif
#if canImport(DeskSetupPresentation)
  import DeskSetupPresentation
#endif

private struct TrayContentSizingKey: EnvironmentKey {
  static let defaultValue = false
}

extension EnvironmentValues {
  var trayMeasuresContent: Bool {
    get { self[TrayContentSizingKey.self] }
    set { self[TrayContentSizingKey.self] = newValue }
  }
}

@MainActor
enum TrayContentMeasurement {
  static func height<Content: View>(of content: Content, width: CGFloat) -> CGFloat {
    // Detached, non-interactive layout of the same content at the real width.
    // No scroll/focus tasks run and no attached-frame feedback is installed.
    let host = NSHostingController(
      rootView:
        content
        .environment(\.trayMeasuresContent, true)
        .frame(width: width)
    )
    return host.sizeThatFits(in: CGSize(width: width, height: TrayGeometry.maximumHeight)).height
  }
}

struct TrayContentHeight: Equatable, Sendable {
  var generation: UInt64?
  var header: CGFloat?
  var body: CGFloat?
  var minimumHeight: CGFloat = 0

  var fittedHeight: CGFloat? {
    guard let header, header > 0, header.isFinite,
      let body, body > 0, body.isFinite
    else { return nil }
    return max(
      minimumHeight,
      header + body + TrayGeometry.sectionGap + 2 * TrayGeometry.outerPadding
    )
  }
}

struct TrayContentHeightPreference: PreferenceKey {
  static let defaultValue = TrayContentHeight()

  static func reduce(value: inout TrayContentHeight, nextValue: () -> TrayContentHeight) {
    let next = nextValue()
    value.header = next.header ?? value.header
    value.body = next.body ?? value.body
  }
}

enum TrayAccessibilityCopy {
  static let captureLabel = "Capture Current Settings"
  static let captureHelp = "Reads current settings without changing the Mac and creates a profile."
  static let settingsLabel = "Manage Profiles"
  static let settingsHelp = "Opens Manage Profiles without changing the Mac."
  static let quitLabel = "Quit Easy Switch"
  static let quitHelp = "Quit Easy Switch"
}

enum TraySurfaceStylePolicy {
  /// NSPopover owns the only full-surface material/chrome layer.
  static let swiftUIFullSurfaceBackgroundLayerCount = 0
}

enum TrayHeaderIconPolicy {
  static let settingsSystemImage = "gearshape"

  /// A close glyph suggests dismissing the popover, while this action quits the app.
  static let quitSystemImage = "power"
}

enum TrayAdaptiveLayoutPolicy {
  /// The tray has a deliberately fixed width. At accessibility sizes, moving
  /// actions below the title prevents the trailing controls from being
  /// compressed outside that viewport.
  static func usesStackedHeader(for dynamicTypeSize: DynamicTypeSize) -> Bool {
    dynamicTypeSize.isAccessibilitySize
  }

  static func usesStackedProfileCard(for dynamicTypeSize: DynamicTypeSize) -> Bool {
    dynamicTypeSize.isAccessibilitySize
  }
}

enum TrayCaptureAffordancePlacement: String, Equatable, Sendable {
  case compactFooter = "compact-footer"
  case emptyStatePrimary = "empty-state-primary"

  var showsCompactFooter: Bool { self == .compactFooter }
  var showsEmptyStatePrimary: Bool { self == .emptyStatePrimary }

  /// Every state owns exactly one Capture affordance. Keeping this derived
  /// count here makes a future accidental header/body duplication testable.
  var visibleActionCount: Int {
    [showsCompactFooter, showsEmptyStatePrimary].filter { $0 }.count
  }

  var focusTarget: TrayFocusTarget {
    switch self {
    case .compactFooter:
      .capture
    case .emptyStatePrimary:
      .emptyState
    }
  }
}

enum TrayCaptureAffordancePolicy {
  static func placement(
    profileCount: Int,
    capturePhase: TrayCapturePhase,
    hasCaptureSummary: Bool,
    hasHandoffError: Bool
  ) -> TrayCaptureAffordancePlacement {
    guard profileCount == 0,
      !hasCaptureSummary,
      !hasHandoffError
    else { return .compactFooter }

    if case .idle = capturePhase {
      return .emptyStatePrimary
    }
    return .compactFooter
  }
}

enum TrayCaptureStatusPresentationPolicy {
  static func showsStatusBanner(
    for phase: TrayCapturePhase,
    hasCaptureSummary: Bool
  ) -> Bool {
    switch phase {
    case .idle:
      false
    case .running, .success:
      true
    case .partial, .failure:
      !hasCaptureSummary
    }
  }
}

enum TrayBodyPresentationPolicy {
  static func usesStaticEmptyBody(
    profileCount: Int,
    hasCaptureSummary: Bool,
    hasHandoffError: Bool,
    capturePhase: TrayCapturePhase,
    usesAccessibilityTextSize: Bool
  ) -> Bool {
    guard profileCount == 0,
      !hasCaptureSummary,
      !hasHandoffError,
      !usesAccessibilityTextSize
    else { return false }
    if case .idle = capturePhase {
      return true
    }
    return false
  }
}

struct TrayRootView: View {
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize
  @Environment(\.trayMeasuresContent) private var measuresContent
  @EnvironmentObject private var model: ApplicationModel
  @EnvironmentObject private var profileEditor: ProfileEditorModel
  @ObservedObject var presentation: TrayPresentationModel
  let router: TrayActionRouter

  @State private var showsHeaderFocus = false
  @FocusState private var focusedControl: TrayFocusTarget?

  var body: some View {
    VStack(alignment: .leading, spacing: TrayGeometry.sectionGap) {
      VStack(alignment: .leading, spacing: TrayGeometry.sectionGap) {
        header
        Divider()
      }
      .background { measureHeight(\.header) }
      if measuresContent {
        bodyContent
      } else if usesStaticEmptyBody {
        profileContent
          .fixedSize(horizontal: false, vertical: true)
          .background { measureHeight(\.body) }
          .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
      } else {
        scrollableBody
      }
    }
    .padding(TrayGeometry.outerPadding)
    .frame(
      maxWidth: .infinity, maxHeight: measuresContent ? nil : .infinity,
      alignment: .topLeading
    )
    .transformPreference(TrayContentHeightPreference.self) { value in
      value.generation = presentation.activeSessionGeneration
      value.minimumHeight = usesStaticEmptyBody ? TrayGeometry.compactHeight : 0
    }
    .onChange(of: presentation.activeSessionGeneration) {
      showsHeaderFocus = false
    }
    .onKeyPress(.tab) {
      showsHeaderFocus = true
      return .ignored
    }
    .onExitCommand {
      presentation.requestEscape()
    }
  }

  @ViewBuilder
  private func measureHeight(_ section: WritableKeyPath<TrayContentHeight, CGFloat?>) -> some View {
    if !measuresContent {
      GeometryReader { proxy in
        Color.clear.preference(
          key: TrayContentHeightPreference.self,
          value: measuredHeight(proxy.size.height, section: section)
        )
      }
    }
  }

  private func measuredHeight(
    _ height: CGFloat, section: WritableKeyPath<TrayContentHeight, CGFloat?>
  ) -> TrayContentHeight {
    var measurement = TrayContentHeight()
    measurement[keyPath: section] = height
    return measurement
  }

  @ViewBuilder
  private var header: some View {
    if TrayAdaptiveLayoutPolicy.usesStackedHeader(for: dynamicTypeSize) {
      VStack(alignment: .leading, spacing: 8) {
        headerTitle
        HStack(spacing: 8) {
          Spacer(minLength: 0)
          headerActions
        }
      }
      .frame(minHeight: TrayGeometry.headerHeight)
    } else {
      HStack(spacing: 8) {
        headerTitle
        Spacer(minLength: 8)
        headerActions
      }
      .frame(minHeight: TrayGeometry.headerHeight)
    }
  }

  private var headerTitle: some View {
    Label(appLocalized("Easy Switch"), systemImage: "switch.2")
      .font(.headline)
      .lineLimit(
        TrayAdaptiveLayoutPolicy.usesStackedHeader(for: dynamicTypeSize) ? 2 : 1
      )
      .truncationMode(.tail)
      .fixedSize(horizontal: false, vertical: true)
      .layoutPriority(1)
      .accessibilityAddTraits(.isHeader)
  }

  private var headerActions: some View {
    HStack(spacing: 6) {
      Button {
        route(.openSettings)
      } label: {
        Label(
          appLocalizedRuntime(TrayAccessibilityCopy.settingsLabel),
          systemImage: TrayHeaderIconPolicy.settingsSystemImage
        )
        .labelStyle(.iconOnly)
        .frame(width: 28, height: 28)
      }
      // The popover gives its first button focus on open. Keep it in the
      // key loop and show the system focus ring for keyboard traversal.
      .focusEffectDisabled(!showsHeaderFocus)
      .keyboardShortcut(",", modifiers: .command)
      .help(appLocalizedRuntime(TrayAccessibilityCopy.settingsHelp))
      .uiAuditLayoutAnchor("tray.header.settings")
      Button {
        route(.quit)
      } label: {
        Label(
          appLocalizedRuntime(TrayAccessibilityCopy.quitLabel),
          systemImage: TrayHeaderIconPolicy.quitSystemImage
        )
        .labelStyle(.iconOnly)
        .frame(width: 28, height: 28)
      }
      .keyboardShortcut("q", modifiers: .command)
      .help(appLocalizedRuntime(TrayAccessibilityCopy.quitHelp))
      .uiAuditLayoutAnchor("tray.header.quit")
    }
    .buttonStyle(.borderless)
    .foregroundStyle(.primary)
    .fixedSize()
  }

  private var captureAffordancePlacement: TrayCaptureAffordancePlacement {
    TrayCaptureAffordancePolicy.placement(
      profileCount: model.profiles.count,
      capturePhase: presentation.capturePhase,
      hasCaptureSummary: model.lastCaptureSummary != nil,
      hasHandoffError: presentation.handoffError != nil
    )
  }

  private var isCaptureDisabled: Bool {
    model.isProfileMutationLocked || profileEditor.session.pendingSelection != nil
      || presentation.hasCaptureTask
  }

  private var usesStaticEmptyBody: Bool {
    TrayBodyPresentationPolicy.usesStaticEmptyBody(
      profileCount: model.profiles.count,
      hasCaptureSummary: model.lastCaptureSummary != nil,
      hasHandoffError: presentation.handoffError != nil,
      capturePhase: presentation.capturePhase,
      usesAccessibilityTextSize: dynamicTypeSize.isAccessibilitySize
    )
  }

  private var scrollableBody: some View {
    ScrollViewReader { proxy in
      ScrollView {
        bodyContent
          .background { measureHeight(\.body) }
      }
      .id(presentation.activeSessionGeneration)
      .defaultScrollAnchor(.top)
      .scrollBounceBehavior(.basedOnSize)
      .scrollIndicators(.automatic)
      .contentMargins(.vertical, 0, for: .scrollContent)
      .task(id: presentation.scrollResetRequest) {
        guard let request = presentation.scrollResetRequest else { return }
        await Task.yield()
        switch request.anchor {
        case .top:
          proxy.scrollTo(TrayScrollAnchor.top, anchor: .top)
        case .handoffError:
          proxy.scrollTo(TrayScrollAnchor.handoffError, anchor: .top)
        }
      }
      .task(id: presentation.focusRequest) {
        await Task.yield()
        let target = presentation.focusRequest.target
        focusedControl = target
        guard let profileID = target?.scrollProfileID else { return }
        proxy.scrollTo(profileID, anchor: .center)
      }
    }
  }

  private var bodyContent: some View {
    VStack(alignment: .leading, spacing: TrayGeometry.sectionGap) {
      handoffError
      profileContent
        .id(TrayScrollAnchor.top)
      captureStatus
      captureSummary
      if captureAffordancePlacement.showsCompactFooter {
        Button {
          route(presentation.captureAction)
        } label: {
          Label(appLocalized("Create Profile from Current Settings"), systemImage: "plus")
            .frame(maxWidth: .infinity)
            .fixedSize(horizontal: false, vertical: true)
        }
        .buttonStyle(.bordered)
        .disabled(isCaptureDisabled)
        .focused($focusedControl, equals: .capture)
        .accessibilityLabel(appLocalizedRuntime(TrayAccessibilityCopy.captureLabel))
        .help(appLocalizedRuntime(TrayAccessibilityCopy.captureHelp))
        .uiAuditLayoutAnchor("tray.capture.button")
        Text(appLocalized("Review changes before applying."))
          .font(.caption).foregroundStyle(.secondary)
          .frame(maxWidth: .infinity)
      }
    }
    .frame(maxWidth: .infinity, alignment: .topLeading)
    .padding(.bottom, 2)
  }

  @ViewBuilder
  private var profileContent: some View {
    if model.profiles.isEmpty {
      VStack(spacing: 8) {
        VStack(spacing: 8) {
          Image(systemName: "rectangle.stack.badge.plus")
            .font(.system(size: 30, weight: .medium))
            .foregroundStyle(.secondary)
            .accessibilityHidden(true)
          Text(appLocalized("No Profiles"))
            .font(.headline)
          Text(appLocalized("Capture the current Mac to create your first editable profile."))
            .font(.caption)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: 260)
        }
        .accessibilityElement(children: .combine)

        if captureAffordancePlacement.showsEmptyStatePrimary {
          Button {
            route(presentation.captureAction)
          } label: {
            Label(
              appLocalizedRuntime(TrayAccessibilityCopy.captureLabel),
              systemImage: "camera.metering.center.weighted"
            )
          }
          .buttonStyle(.borderedProminent)
          .controlSize(.large)
          .disabled(isCaptureDisabled)
          .focused($focusedControl, equals: captureAffordancePlacement.focusTarget)
          .keyboardShortcut(.defaultAction)
          .accessibilityLabel(appLocalizedRuntime(TrayAccessibilityCopy.captureLabel))
          .help(appLocalizedRuntime(TrayAccessibilityCopy.captureHelp))
        }
      }
      .frame(maxWidth: .infinity, alignment: .center)
      .padding(.vertical, 8)
      .accessibilityElement(children: .contain)
      .id(TrayFocusTarget.emptyState)
    } else {
      TrayProfileListView(
        profiles: model.profiles,
        presentation: presentation,
        router: router,
        focusedControl: $focusedControl
      )
    }
  }

  @ViewBuilder
  private var captureStatus: some View {
    if TrayCaptureStatusPresentationPolicy.showsStatusBanner(
      for: presentation.capturePhase,
      hasCaptureSummary: model.lastCaptureSummary != nil
    ) {
      switch presentation.capturePhase {
      case .idle:
        EmptyView()
      case .running:
        statusBanner(
          appLocalized("Reading current settings without changing them…"),
          systemImage: "camera.metering.center.weighted",
          tint: .blue,
          includesProgress: true
        )
      case .success(let message):
        statusBanner(message, systemImage: "checkmark.circle", tint: .green)
      case .partial(let message):
        statusBanner(message, systemImage: "exclamationmark.circle", tint: .orange)
      case .failure(let message):
        statusBanner(message, systemImage: "xmark.octagon", tint: .red)
      }
    }
  }

  @ViewBuilder
  private var captureSummary: some View {
    if let summary = model.lastCaptureSummary, summary.status != .complete {
      let permissionPresentation =
        TrayCapturePermissionPresentationPolicy.presentation(for: summary)
      VStack(alignment: .leading, spacing: 7) {
        HStack(alignment: .firstTextBaseline) {
          Label(
            capturePermissionTitle(permissionPresentation.title),
            systemImage: permissionPresentation.systemImage
          )
          .font(.caption.bold())
          Spacer()
          Button {
            route(.dismissCaptureBanner)
          } label: {
            Label(appLocalized("Dismiss Capture Result"), systemImage: "xmark")
              .labelStyle(.iconOnly)
          }
          .buttonStyle(.plain)
          .frame(minWidth: 28, minHeight: 28)
          .accessibilityLabel(appLocalized("Dismiss Capture Result"))
          .help(appLocalized("Dismiss Capture Result"))
        }
        Text(appLocalized("\(summary.applicableCount) applicable settings saved."))
          .font(.caption)
          .foregroundStyle(.secondary)
        if permissionPresentation.showsLocationReviewAction {
          Button(appLocalized("Review Location Permission")) {
            route(.openPermissionWorkflow(.systemSettings))
          }
          .buttonStyle(.bordered)
          .controlSize(.small)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(TrayGeometry.cardPadding)
      .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 9))
      .accessibilityElement(children: .contain)
    }
  }

  private func capturePermissionTitle(_ title: TrayCapturePermissionTitle) -> String {
    switch title {
    case .captureFailed:
      appLocalized("Capture Failed")
    case .captureIncomplete:
      appLocalized("Capture Incomplete")
    case .locationAccess:
      appLocalized("Location Access Needed")
    case .multiplePermissions:
      appLocalized("Permissions Needed")
    }
  }

  @ViewBuilder
  private var handoffError: some View {
    if let message = presentation.handoffError {
      VStack(alignment: .leading, spacing: 7) {
        Label(presentation.handoffErrorTitle, systemImage: "exclamationmark.triangle")
          .font(.caption.bold())
        Text(message)
          .font(.caption)
        HStack {
          Button(appLocalized("Dismiss")) {
            presentation.dismissHandoffError()
          }
          .controlSize(.small)
          .focused($focusedControl, equals: .handoffError)

          if let retryAction = presentation.handoffRetryAction {
            Button(appLocalized("Try Again")) {
              presentation.dismissHandoffError()
              route(retryAction)
            }
            .controlSize(.small)
            .buttonStyle(.borderedProminent)
          }
        }
      }
      .padding(TrayGeometry.cardPadding)
      .frame(maxWidth: .infinity, alignment: .leading)
      .background(Color.red.opacity(0.12), in: RoundedRectangle(cornerRadius: 9))
      .accessibilityElement(children: .contain)
      .id(TrayScrollAnchor.handoffError)
    }
  }

  private func route(_ action: TrayAction) {
    guard let generation = presentation.activeSessionGeneration else { return }
    Task { await router.route(action, sessionGeneration: generation) }
  }

  private func iconButton(
    action: TrayAction,
    title: String,
    help: String,
    systemImage: String,
    isDisabled: Bool = false
  ) -> some View {
    Button {
      route(action)
    } label: {
      Label(appLocalizedRuntime(title), systemImage: systemImage)
        .labelStyle(.iconOnly)
        .frame(width: 20, height: 20)
    }
    .buttonStyle(.bordered)
    .controlSize(.regular)
    .frame(minWidth: 32, minHeight: 32)
    .disabled(isDisabled)
    .accessibilityLabel(appLocalizedRuntime(title))
    .help(appLocalizedRuntime(help))
  }

  private func statusBanner(
    _ message: String,
    systemImage: String,
    tint: Color,
    includesProgress: Bool = false
  ) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: 8) {
      if includesProgress {
        ProgressView()
          .controlSize(.small)
          .accessibilityHidden(true)
      } else {
        Image(systemName: systemImage)
          .accessibilityHidden(true)
      }
      Text(message)
        .font(.caption)
      Spacer(minLength: 0)
    }
    .padding(10)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(tint.opacity(0.10), in: RoundedRectangle(cornerRadius: 9))
    .accessibilityElement(children: .combine)
  }

  private func applyResultStatusSymbol(_ status: ApplyResultOverallStatus) -> String {
    switch status {
    case .success: "checkmark.circle"
    case .partial: "exclamationmark.circle"
    case .failure: "xmark.octagon"
    case .rolledBack: "arrow.uturn.backward.circle"
    case .rollbackFailed: "exclamationmark.arrow.triangle.2.circlepath"
    case .notVerified: "questionmark.circle"
    }
  }
}

extension TrayFocusTarget {
  fileprivate var scrollProfileID: UUID? {
    switch self {
    case .delete(let profileID), .cancelDelete(let profileID), .profile(let profileID):
      profileID
    case .capture, .emptyState:
      nil
    case .handoffError:
      nil
    }
  }
}
