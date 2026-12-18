import SwiftUI

struct ProfileIconChoice: Identifiable, Sendable {
  let symbolName: String
  let title: String

  var id: String { symbolName }

  static let all: [Self] = [
    .init(symbolName: "display.2", title: "Displays"),
    .init(symbolName: "laptopcomputer.and.iphone", title: "Devices"),
    .init(symbolName: "house", title: "Home"),
    .init(symbolName: "building.2", title: "Office"),
    .init(symbolName: "gamecontroller", title: "Gaming"),
    .init(symbolName: "headphones", title: "Audio"),
    .init(symbolName: "video", title: "Video calls"),
    .init(symbolName: "keyboard", title: "Mouse & Keyboard"),
  ]

  static func matching(_ symbolName: String) -> Self? {
    all.first { $0.symbolName == symbolName }
  }
}

struct ProfileIconButton: View {
  static let side: CGFloat = 34

  @Binding var symbolName: String
  @State private var isPresented = false
  @State private var isHovered = false

  var body: some View {
    Button {
      isPresented = true
    } label: {
      Image(systemName: appResolvedProfileSymbolName(symbolName))
        .font(.title3)
        .frame(width: Self.side, height: Self.side)
        .background(
          Color.accentColor.opacity(isPresented || isHovered ? 0.18 : 0.08),
          in: RoundedRectangle(cornerRadius: 8)
        )
        .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .onHover { isHovered = $0 }
    .onKeyPress(.return) {
      isPresented = true
      return .handled
    }
    .help(appLocalized("Choose a profile icon"))
    .accessibilityLabel(appLocalized("Choose a profile icon"))
    .accessibilityValue(
      appLocalizedRuntime(ProfileIconChoice.matching(symbolName)?.title ?? "Imported icon")
    )
    .accessibilityIdentifier("profile.identity.icon")
    .uiAuditLayoutAnchor("profile.identity.icon")
    .popover(isPresented: $isPresented, arrowEdge: .top) {
      ProfileIconPicker(selection: $symbolName)
    }
  }
}

struct ProfileIconPicker: View {
  @Binding var selection: String
  @Environment(\.dismiss) private var dismiss
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize
  @FocusState private var focusedSymbol: String?
  @State private var hoveredSymbol: String?

  var body: some View {
    VStack(alignment: .leading, spacing: 2) {
      Text(appLocalized("Profile icon"))
        .font(.caption.weight(.semibold))
        .foregroundStyle(.secondary)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .accessibilityAddTraits(.isHeader)
      ForEach(ProfileIconChoice.all) { choice in
        row(choice)
      }
    }
    .padding(8)
    .frame(width: dynamicTypeSize.isAccessibilitySize ? 280 : 224)
    .defaultFocus($focusedSymbol, ProfileIconChoice.matching(selection)?.symbolName)
    .onMoveCommand { direction in
      guard direction == .up || direction == .down else { return }
      let choices = ProfileIconChoice.all
      let current = choices.firstIndex { $0.symbolName == focusedSymbol }
      let next = direction == .down ? (current ?? -1) + 1 : (current ?? choices.count) - 1
      if choices.indices.contains(next) { focusedSymbol = choices[next].symbolName }
    }
    .onExitCommand { dismiss() }
  }

  private func row(_ choice: ProfileIconChoice) -> some View {
    let selected = selection == choice.symbolName
    let label = appLocalizedRuntime(choice.title)
    let identifier = "profile.icon." + choice.symbolName
    return Button {
      choose(choice)
    } label: {
      HStack(spacing: 10) {
        Image(systemName: choice.symbolName)
          .frame(width: 24)
          .accessibilityHidden(true)
          .uiAuditLayoutAnchor(identifier + ".image")
        Text(label)
          .fixedSize(horizontal: false, vertical: true)
          .uiAuditLayoutAnchor(identifier + ".title")
        Spacer(minLength: 4)
        if selected {
          Image(systemName: "checkmark")
            .fontWeight(.semibold)
            .foregroundStyle(Color.accentColor)
            .accessibilityHidden(true)
            .uiAuditLayoutAnchor(identifier + ".selected")
        }
      }
      .padding(.horizontal, 10)
      .frame(minHeight: 30)
      .background(
        Color.primary.opacity(hoveredSymbol == choice.symbolName ? 0.08 : 0),
        in: RoundedRectangle(cornerRadius: 6)
      )
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .focused($focusedSymbol, equals: choice.symbolName)
    .onHover { hovering in
      if hovering {
        hoveredSymbol = choice.symbolName
      } else if hoveredSymbol == choice.symbolName {
        hoveredSymbol = nil
      }
    }
    .onKeyPress(.return) {
      choose(choice)
      return .handled
    }
    .accessibilityIdentifier(identifier)
    .accessibilityLabel(label)
    .accessibilityAddTraits(selected ? .isSelected : [])
  }

  private func choose(_ choice: ProfileIconChoice) {
    if selection != choice.symbolName { selection = choice.symbolName }
    dismiss()
  }
}
