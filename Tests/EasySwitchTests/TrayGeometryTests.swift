import CoreGraphics
import Testing

@testable import EasySwitch

@Suite("Tray geometry policy")
struct TrayGeometryTests {
  private let policy = TrayGeometry()
  private let primaryScreen = TrayScreenMetrics(
    visibleFrame: CGRect(x: 0, y: 0, width: 1_728, height: 1_080),
    backingScaleFactor: 2
  )

  @Test("zero, one, two, three, and overflow profile fixtures use deterministic policy sizes")
  func profileCountSizes() {
    let sizes = [0, 1, 2, 3, 10].map {
      policy.viewport(
        for: TrayGeometryContext(profileCount: $0),
        on: primaryScreen
      )
    }

    #expect(sizes.map(\.width) == Array(repeating: TrayGeometry.width, count: 5))
    #expect(sizes[0].height == TrayGeometry.compactHeight)
    #expect(sizes[1].height == TrayGeometry.singleProfileHeight)
    #expect(sizes[0] == sizes[1])
    #expect(sizes[2].height == TrayGeometry.twoProfileHeight)
    #expect(sizes[3].height == TrayGeometry.threeProfileHeight)
    #expect(sizes[4].height == TrayGeometry.maximumHeight)
  }

  @Test("two-profile standard fixture leaves no more than twenty-four points below cards")
  func twoProfileBottomGap() {
    // The fixture height is the deterministic root/card layout captured from
    // the standard two-profile synthetic state; it is not child-size feedback.
    let standardFixtureContentHeight: CGFloat = 294
    let viewport = policy.viewport(
      for: TrayGeometryContext(profileCount: 2),
      on: primaryScreen
    )

    #expect(viewport.height - standardFixtureContentHeight <= 24)
    #expect(viewport.height - standardFixtureContentHeight >= 0)
  }

  @Test("three standard profiles avoid a large empty tail")
  func threeProfileBottomGap() {
    // The installed report captured standard three-card content at roughly
    // 442 points. The policy keeps a small closing inset without jumping to
    // the maximum scroll viewport reserved for four or more cards.
    let standardFixtureContentHeight: CGFloat = 442
    let viewport = policy.viewport(
      for: TrayGeometryContext(profileCount: 3),
      on: primaryScreen
    )

    #expect(viewport.height - standardFixtureContentHeight <= 40)
    #expect(viewport.height - standardFixtureContentHeight >= 0)
  }

  @Test("native safe-area values never become a second root horizontal inset")
  func horizontalInsetOwnership() {
    let insets = policy.rootHorizontalInsets(
      nativeSafeArea: TraySafeAreaInsets(top: 4, leading: 13, bottom: 6, trailing: 1)
    )

    #expect(insets.leading == TrayGeometry.outerPadding)
    #expect(insets.trailing == TrayGeometry.outerPadding)
  }

  @Test("a pre-open fit removes count-bucket slack and rounds up without clipping")
  func fittedHeightOverridesBuckets() {
    for count in 1...3 {
      let viewport = policy.viewport(
        for: TrayGeometryContext(profileCount: count, fittedContentHeight: 403.25),
        on: primaryScreen
      )
      #expect(viewport.height == 404)
    }
    for invalid: CGFloat in [0, -1, .nan, .infinity] {
      #expect(
        policy.viewport(
          for: TrayGeometryContext(profileCount: 3, fittedContentHeight: invalid),
          on: primaryScreen
        ).height == TrayGeometry.threeProfileHeight)
    }
    #expect(
      policy.viewport(
        for: TrayGeometryContext(profileCount: 3, fittedContentHeight: 900), on: primaryScreen
      ).height == TrayGeometry.maximumHeight)
  }

  @Test("new measurements grow and shrink an open viewport and skip no-op fits")
  func openSessionFollowsMeasurements() {
    var session = TrayOpenSessionGeometry(policy: policy)
    let opened = session.open(
      context: TrayGeometryContext(profileCount: 3),
      screen: primaryScreen
    )

    let grown = session.fit(contentHeight: opened.height + 30.5, on: primaryScreen)
    #expect(grown == CGSize(width: opened.width, height: opened.height + 31))
    #expect(session.fit(contentHeight: opened.height + 30.75, on: primaryScreen) == nil)
    #expect(session.fit(contentHeight: .nan, on: primaryScreen) == nil)
    #expect(session.viewport == grown)
    #expect(session.fit(contentHeight: 275, on: primaryScreen)?.height == 275)
    session.close()
    #expect(session.fit(contentHeight: 450, on: primaryScreen) == nil)
  }

  @Test("small and secondary displays clamp in points without scale-factor drift")
  func screenClampAndScale() {
    let small = TrayScreenMetrics(
      visibleFrame: CGRect(x: -1_280, y: 140, width: 1_280, height: 360),
      backingScaleFactor: 1
    )
    let retina = TrayScreenMetrics(
      visibleFrame: small.visibleFrame,
      backingScaleFactor: 2
    )
    let context = TrayGeometryContext(profileCount: 10, usesLargeText: true)

    let oneX = policy.viewport(for: context, on: small)
    let twoX = policy.viewport(for: context, on: retina)

    #expect(oneX == twoX)
    #expect(oneX.height == small.visibleFrame.height - (TrayGeometry.screenMargin * 2))
    #expect(oneX.width == TrayGeometry.width)
  }

  @Test("an updated fit respects the current screen cap within the same session")
  func measurementsRespectCurrentScreen() {
    var session = TrayOpenSessionGeometry(policy: policy)
    let context = TrayGeometryContext(profileCount: 10)
    let first = session.open(context: context, screen: primaryScreen)
    let smaller = TrayScreenMetrics(
      visibleFrame: CGRect(x: 1_728, y: 0, width: 1_024, height: 420),
      backingScaleFactor: 1
    )

    let fitted = session.fit(contentHeight: 650, on: smaller)
    #expect(fitted?.height == smaller.visibleFrame.height - (TrayGeometry.screenMargin * 2))
    #expect(session.fit(contentHeight: 700, on: smaller) == nil)
    #expect(session.viewport == fitted)
    session.close()
    let reopened = session.open(context: context, screen: smaller)
    #expect(reopened.height < first.height)
    #expect(reopened.height == smaller.visibleFrame.height - (TrayGeometry.screenMargin * 2))
  }
}
