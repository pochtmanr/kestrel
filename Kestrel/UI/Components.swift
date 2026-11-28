import CoreImage.CIFilterBuiltins
import SwiftUI
import UIKit
import UniformTypeIdentifiers

enum Clipboard {
    /// Copies with an expiry and local-only flag, so a recovery phrase or
    /// address doesn't linger in the clipboard or sync via Handoff.
    static func copy(_ text: String, expiresIn seconds: TimeInterval = 120) {
        UIPasteboard.general.setItems(
            [[UTType.utf8PlainText.identifier: text]],
            options: [.localOnly: true, .expirationDate: Date().addingTimeInterval(seconds)]
        )
        Haptics.success()
    }

    static var string: String? { UIPasteboard.general.string }
}

enum Haptics {
    static func success() { UINotificationFeedbackGenerator().notificationOccurred(.success) }
    static func error() { UINotificationFeedbackGenerator().notificationOccurred(.error) }
    static func tap() { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
}

extension String {
    /// "TUEZSd…GWYdH"
    var shortAddress: String {
        count > 14 ? "\(prefix(6))…\(suffix(5))" : self
    }
}

struct QRCodeView: View {
    let text: String

    var body: some View {
        if let image = Self.render(text) {
            Image(uiImage: image)
                .interpolation(.none)
                .resizable()
                .scaledToFit()
                .accessibilityLabel("QR code of your wallet address")
        }
    }

    private static func render(_ text: String) -> UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: 12, y: 12)),
              let cgImage = CIContext().createCGImage(output, from: output.extent) else { return nil }
        return UIImage(cgImage: cgImage)
    }
}

/// Primary full-width button. Every call to action is a capsule, like the system's.
struct PrimaryButtonStyle: ButtonStyle {
    var tint: Color = Theme.Palette.accent
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 54)
            .padding(.horizontal, Theme.Spacing.l)
            .background(tint.opacity(isEnabled ? 1 : 0.35), in: .capsule)
            .contentShape(.capsule)
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.primary)
            .frame(maxWidth: .infinity, minHeight: 54)
            .padding(.horizontal, Theme.Spacing.l)
            .surface(in: .capsule)
            .contentShape(.capsule)
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

/// Numbered grid of recovery words. Hidden while the screen is recorded,
/// mirrored or shared, and a screenshot of it gets a warning: an image of the
/// phrase lands in Photos, and from there in backups and other apps.
struct RecoveryWordsGrid: View {
    let phrase: String

    @Environment(\.isSceneCaptured) private var isCaptured
    @State private var screenshotTaken = false

    var body: some View {
        Group {
            if isCaptured {
                CaptureHiddenNote()
            } else {
                grid
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.userDidTakeScreenshotNotification)) { _ in
            screenshotTaken = true
        }
        // Resolved with `tr`: a system alert follows the phone's language, not the one chosen in Settings.
        .alert(Text(verbatim: tr("Delete that screenshot")), isPresented: $screenshotTaken) {
            Button { } label: { Text(verbatim: tr("OK")) }
        } message: {
            Text(verbatim: tr("A picture of your recovery phrase is now in Photos, where other apps and backups can reach it. Delete it there and from Recently Deleted, and keep the words on paper."))
        }
    }

    private var grid: some View {
        let words = phrase.split(separator: " ").map(String.init)
        return LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
            ForEach(Array(words.enumerated()), id: \.offset) { index, word in
                HStack(spacing: 8) {
                    Text("\(index + 1)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                        // Grows with the text size: a fixed 20 pt wrapped "12" onto two lines.
                        .frame(minWidth: 20, alignment: .trailing)
                        .fixedSize()
                    Text(word).font(.body.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .surface(cornerRadius: Theme.Radius.s)
            }
        }
    }
}

/// Stands in for recovery words while the screen is recorded, mirrored or shared.
struct CaptureHiddenNote: View {
    var body: some View {
        Label("Hidden while the screen is being recorded or shared.", systemImage: "eye.slash.fill")
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, minHeight: 120)
            .padding()
            .surface(cornerRadius: Theme.Radius.s)
    }
}

/// A tinted note inside a screen: a warning to read, or what just went wrong.
struct NoticeBanner: View {
    let text: Text
    var symbol = "exclamationmark.triangle.fill"
    var tint = Theme.Palette.warning

    init(_ text: Text, symbol: String = "exclamationmark.triangle.fill", tint: Color = Theme.Palette.warning) {
        self.text = text
        self.symbol = symbol
        self.tint = tint
    }

    var body: some View {
        Label {
            text.foregroundStyle(Theme.Palette.textPrimary)
        } icon: {
            Image(systemName: symbol).foregroundStyle(tint)
        }
        .font(.subheadline)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(tint.opacity(0.1), in: .rect(cornerRadius: Theme.Radius.m))
    }
}

/// The big round symbol at the top of a result or a step: sent, ready, working.
struct StatusBadge: View {
    let symbol: String
    let tint: Color
    var spinning = false

    var body: some View {
        ZStack {
            Circle().fill(tint.opacity(0.14))
            if spinning {
                ProgressView().controlSize(.large).tint(tint)
            } else {
                Image(systemName: symbol)
                    .font(.system(size: 38, weight: .semibold))
                    .foregroundStyle(tint)
                    .symbolEffect(.bounce, value: symbol)
            }
        }
        .frame(width: 96, height: 96)
        .accessibilityHidden(true)
    }
}

/// A page title set in the content, where a long translation wraps. A large
/// navigation title truncates instead ("Восстановить коше…").
struct ScreenTitle: View {
    let title: LocalizedStringKey
    init(_ title: LocalizedStringKey) { self.title = title }

    var body: some View {
        Text(title)
            .font(.largeTitle.bold())
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }
}

/// A button's title, with a spinner beside it while its work runs.
struct BusyLabel: View {
    let title: LocalizedStringKey
    let busy: Bool

    var body: some View {
        HStack(spacing: 10) {
            if busy { ProgressView().tint(.white) }
            Text(title)
        }
    }
}

/// A centred step of first-run setup: badge, title and text up top, buttons pinned below.
struct StepLayout<Content: View, Actions: View>: View {
    @ViewBuilder let content: Content
    @ViewBuilder let actions: Actions

    var body: some View {
        ScrollView {
            VStack(spacing: 18) { content }
                .multilineTextAlignment(.center)
                .padding(.horizontal, Theme.Spacing.xl)
                .padding(.top, 56)
                .padding(.bottom, 24)
                .readableWidth()
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 10) { actions }
                .padding(.horizontal, Theme.Spacing.xl)
                .padding(.vertical, 8)
                .readableWidth()
                .background(Theme.Palette.background)
        }
        .frame(maxHeight: Theme.Layout.stepMaxHeight)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.Palette.background.ignoresSafeArea())
    }
}

/// Keeps forms and cards readable on iPad instead of stretching edge to edge.
struct ReadableWidth: ViewModifier {
    var maxWidth: CGFloat = Theme.Layout.readable
    func body(content: Content) -> some View {
        content.frame(maxWidth: maxWidth).frame(maxWidth: .infinity)
    }
}

extension View {
    func readableWidth(_ maxWidth: CGFloat = Theme.Layout.readable) -> some View { modifier(ReadableWidth(maxWidth: maxWidth)) }
}

/// Two columns side by side when the container is wide enough (iPad, an
/// unfolded iPhone), stacked otherwise. Decided by the space it actually
/// gets, not the size class: a sidebar or Split View can leave a "regular"
/// screen with phone-sized room.
struct AdaptiveColumns<Leading: View, Trailing: View>: View {
    var minWidth: CGFloat = Theme.Layout.twoColumnMinWidth
    var spacing: CGFloat = 14
    /// The leading column's share of the width when side by side.
    var leadingFraction: CGFloat = 0.5
    @ViewBuilder var leading: Leading
    @ViewBuilder var trailing: Trailing
    @State private var width: CGFloat = 0
    @State private var sideBySide = false

    var body: some View {
        Group {
            if sideBySide {
                let gap = Theme.Layout.columnGap
                let leadWidth = ((width - gap) * leadingFraction).rounded()
                HStack(alignment: .top, spacing: gap) {
                    // Each column keeps its own height: the shorter one mustn't stretch to match.
                    VStack(spacing: spacing) { leading }.fixedSize(horizontal: false, vertical: true).frame(width: leadWidth)
                    VStack(spacing: spacing) { trailing }.fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity)
                }
            } else {
                VStack(spacing: spacing) {
                    leading
                    trailing
                }
            }
        }
        .frame(maxWidth: .infinity)
        .environment(\.isSideBySide, sideBySide)
        .onGeometryChange(for: CGFloat.self) { $0.size.width.rounded() } action: { newWidth in
            width = newWidth
            // Hysteresis: a width that hovers at the threshold (charts and transitions
            // nudge it by fractions of a point) would otherwise flip layouts forever.
            if sideBySide, newWidth < minWidth - 32 { sideBySide = false }
            else if !sideBySide, newWidth >= minWidth { sideBySide = true }
        }
    }
}

extension EnvironmentValues {
    /// True inside the iPad / unfolded-iPhone shell (sidebar + detail), where
    /// Receive, Currencies and Settings are sidebar sections instead of pushes.
    @Entry var isSplitShell = false
    /// True for views inside an `AdaptiveColumns` that is showing its columns
    /// side by side. Read this instead of measuring the width again: a second
    /// measurement would disagree inside the component's hysteresis band.
    @Entry var isSideBySide = false
}

/// The app's look, chosen in Settings. System follows the phone.
enum Appearance: String, CaseIterable, Identifiable {
    case system, light, dark
    static let storageKey = "appearance"
    var id: String { rawValue }
    var title: String {
        switch self {
        case .system: tr("System")
        case .light: tr("Light")
        case .dark: tr("Dark")
        }
    }
    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

/// A grouped panel: a solid slate card. A hairline keeps its edge in both
/// modes; on light a soft shadow too, or white melts into the pale page.
struct Surface<S: InsettableShape>: ViewModifier {
    var shape: S
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        content.background {
            // Shadow on the panel shape only, so the text inside stays crisp.
            shape
                .fill(Theme.Palette.surface)
                .strokeBorder(Theme.Palette.separator, lineWidth: scheme == .light ? 0.5 : 1)
                .shadow(color: Color(red: 0.07, green: 0.10, blue: 0.16).opacity(scheme == .light ? 0.07 : 0), radius: 14, y: 6)
        }
    }
}

extension View {
    func surface(cornerRadius: CGFloat = Theme.Radius.card) -> some View {
        modifier(Surface(shape: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)))
    }

    /// The same panel in another shape: capsule buttons, mostly.
    func surface(in shape: some InsettableShape) -> some View { modifier(Surface(shape: shape)) }
}

/// Press feedback for big tappable cards: a gentle shrink, like a physical key.
struct CardPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(duration: 0.25, bounce: 0.3), value: configuration.isPressed)
    }
}

// MARK: Zoom transitions

/// A card grows into the screen it opens (iOS 18). Earlier systems get the
/// ordinary push or cover, so both helpers are no-ops there.
extension View {
    @ViewBuilder
    func zoomSource(id: some Hashable, in namespace: Namespace.ID) -> some View {
        if #available(iOS 18, *) {
            matchedTransitionSource(id: id, in: namespace) { $0.clipShape(.rect(cornerRadius: Theme.Radius.tile, style: .continuous)) }
        } else {
            self
        }
    }

    @ViewBuilder
    func zoomDestination(id: some Hashable, in namespace: Namespace.ID) -> some View {
        if #available(iOS 18, *) {
            navigationTransition(.zoom(sourceID: id, in: namespace))
        } else {
            self
        }
    }
}

extension View {
    /// iPad: a centred form-sized sheet (iOS 18+) instead of a full-width page sheet.
    @ViewBuilder
    func formSheetSizing() -> some View {
        if #available(iOS 18, *) {
            presentationSizing(.form)
        } else {
            self
        }
    }
}

/// A round glass icon button for screen chrome (settings, support).
struct GlassGlyph: View {
    let symbol: String
    let label: LocalizedStringKey
    let action: () -> Void

    var body: some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Theme.Palette.textPrimary)
                .frame(width: 44, height: 44)
                .modifier(RoundGlass())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

/// The support button: one look everywhere — a round headphones button.
struct SupportButton: View {
    /// In a toolbar iOS 26 draws its own glass circle, so draw only the icon there.
    var inToolbar = false
    let action: () -> Void

    var body: some View {
        if !SupportConfig.isChatConfigured {
            EmptyView()
        } else if inToolbar, #available(iOS 26, *) {
            Button {
                Haptics.tap()
                action()
            } label: {
                Image(systemName: "headphones")
            }
            .accessibilityLabel("Support")
        } else {
            circle
        }
    }

    private var circle: some View {
        GlassGlyph(symbol: "headphones", label: "Support", action: action)
    }
}

/// The system's glass circle on iOS 26 (same as toolbar buttons); a solid
/// slate circle before that.
private struct RoundGlass: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26, *) {
            content.glassEffect(.regular.interactive(), in: .circle)
        } else {
            content
                .background(Theme.Palette.surface, in: .circle)
                .overlay(Circle().strokeBorder(Theme.Palette.separator))
                .shadow(color: .black.opacity(0.08), radius: 6, y: 2)
        }
    }
}

/// `RoundGlass` for any shape: the system's interactive glass on iOS 26, a
/// solid slate surface before that. Used by header chrome that isn't a circle.
private struct ChromeGlass<S: Shape>: ViewModifier {
    let shape: S

    func body(content: Content) -> some View {
        if #available(iOS 26, *) {
            content.glassEffect(.regular.interactive(), in: shape)
        } else {
            content
                .background(Theme.Palette.surface, in: shape)
                .overlay(shape.stroke(Theme.Palette.separator))
                .shadow(color: .black.opacity(0.08), radius: 6, y: 2)
        }
    }
}

extension View {
    func chromeGlass(in shape: some Shape) -> some View { modifier(ChromeGlass(shape: shape)) }
}

/// Range pills (7D, 1M…): an accent capsule slides to the chosen one.
struct PillPicker<Option: Hashable>: View {
    @Binding var selection: Option
    let options: [Option]
    let title: (Option) -> LocalizedStringKey
    @Namespace private var namespace

    var body: some View {
        HStack(spacing: 0) {
            ForEach(options, id: \.self) { option in
                let selected = option == selection
                Button {
                    withAnimation(.snappy(duration: 0.3)) { selection = option }
                } label: {
                    Text(title(option))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(selected ? Color.white : Theme.Palette.textSecondary)
                        .frame(maxWidth: .infinity, minHeight: 34)
                        .background {
                            if selected {
                                Capsule()
                                    .fill(Theme.Palette.accent)
                                    .matchedGeometryEffect(id: "pill", in: namespace)
                            }
                        }
                        .contentShape(.capsule)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(3)
        .background(Theme.Palette.surfaceRaised, in: .capsule)
        .sensoryFeedback(.selection, trigger: selection)
    }
}

// MARK: Tab container backdrop

/// UIKit paints the tab container and each tab's hosting view `systemBackground`
/// (white in light mode) under our own screen background. It never shows on a
/// still screen, but it does while tabs slide past each other. This repaints
/// those containers in the theme's background.
private struct TabContainerBackdrop: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Controller { Controller() }
    func updateUIViewController(_ controller: Controller, context: Context) {}

    final class Controller: UIViewController {
        override func didMove(toParent parent: UIViewController?) {
            super.didMove(toParent: parent)
            paintContainers()
        }

        // The chain up to the tab controller may not be complete in `didMove`.
        override func viewWillAppear(_ animated: Bool) {
            super.viewWillAppear(animated)
            paintContainers()
        }

        private func paintContainers() {
            let background = UIColor(Theme.Palette.background)
            var ancestor = parent
            while let container = ancestor {
                container.view.backgroundColor = background
                if container is UITabBarController { break }
                ancestor = container.parent
            }
        }
    }
}

extension View {
    /// For the root of a tab: see `TabContainerBackdrop`.
    func tabContainerBackdrop() -> some View {
        background(TabContainerBackdrop())
    }
}
