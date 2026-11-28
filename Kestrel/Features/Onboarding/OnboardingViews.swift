import SwiftUI

struct OnboardingView: View {
    enum Route: Hashable { case create, restore }
    @Environment(AppModel.self) private var app
    @State private var path: [Route] = {
        if OnboardingPreview.startsWith("create") || OnboardingPreview.startsWith("confirm") { return [.create] }
        if OnboardingPreview.startsWith("restor") { return [.restore] }
        return []
    }()

    var body: some View {
        NavigationStack(path: $path) {
            WelcomeView(create: { path.append(.create) }, restore: { path.append(.restore) })
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(for: Route.self) { route in
                    Group {
                        switch route {
                        case .create: CreateWalletView()
                        case .restore: RestoreWalletView()
                        }
                    }
                    .background(Theme.Palette.background.ignoresSafeArea())
                }
        }
        // Only the welcome screen is the always-dark brand screen; the steps
        // after it follow the appearance the rest of the app uses.
        .onChange(of: path, initial: true) { app.onWelcomeScreen = path.isEmpty }
    }
}

/// The first screen: the brand photo across the top with the figure's lit
/// visor in clear view, fading into night where the promise and the two ways
/// in sit.
private struct WelcomeView: View {
    let create: () -> Void
    let restore: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared = false

    /// Landscape iPad or an unfolded iPhone: the photo on the left, the words on the right.
    @State private var size: CGSize = .zero
    private var isLandscape: Bool { size.width > size.height * 1.1 }

    var body: some View {
        ZStack {
            Theme.Palette.brandNight.ignoresSafeArea()
            if isLandscape {
                HStack(spacing: 0) {
                    BrandBackdrop()
                        .frame(width: size.width * 0.55)
                        // Fades into the night where the words begin.
                        .mask(LinearGradient(stops: [.init(color: .black, location: 0.7), .init(color: .clear, location: 1)],
                                             startPoint: .leading, endPoint: .trailing))
                    Spacer(minLength: 0)
                }
                .ignoresSafeArea()
                HStack {
                    Spacer(minLength: size.width * 0.5)
                    copy
                        .frame(maxWidth: 460)
                        .padding(.vertical, 32)
                    Spacer(minLength: 32)
                }
            } else {
                BrandBackdrop(heightFraction: 0.74)
                scrim

                copy
                    .padding(.horizontal, 24)
                    .padding(.top, 12)
                    .padding(.bottom, 8)
                    .readableWidth()
            }
        }
        .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
        .environment(\.colorScheme, .dark)
        // Each piece animates itself in (see `stagger`), after the splash clears.
        .onAppear { appeared = true }
    }

    private var copy: some View {
        VStack(alignment: .leading, spacing: 0) {
            wordmark
                .stagger(appeared, step: 0, reduceMotion: reduceMotion)
            Spacer(minLength: 24)

            Text(verbatim: "> self-custody · USDT · TRON_")
                .font(.system(size: 12, weight: .medium, design: .monospaced))
                .foregroundStyle(Theme.Palette.brandSky.opacity(0.75))
                .accessibilityHidden(true)
                .stagger(appeared, step: 1, reduceMotion: reduceMotion)

            Text("Your dollars.\nYour keys.")
                .font(.system(size: 44, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .lineSpacing(-2)
                .minimumScaleFactor(0.7)
                .padding(.top, 12)
                .accessibilityAddTraits(.isHeader)
                .stagger(appeared, step: 1, reduceMotion: reduceMotion)

            Text("A USDT wallet that lives only on this phone. No account, no sign-up. Nobody else can move your money.")
                .font(.body)
                .foregroundStyle(.white.opacity(0.72))
                .padding(.top, 12)
                .fixedSize(horizontal: false, vertical: true)
                .stagger(appeared, step: 2, reduceMotion: reduceMotion)

            VStack(spacing: 12) {
                Button("Create a new wallet", action: create)
                    .buttonStyle(SkyButtonStyle())
                Button("I already have a wallet", action: restore)
                    .buttonStyle(GlassOutlineButtonStyle())
                    .accessibilityHint("Restore with your recovery phrase")
            }
            .padding(.top, 28)
            .stagger(appeared, step: 3, reduceMotion: reduceMotion)

            // The only point where the terms are accepted: there is no account
            // and no sign-up, so creating or restoring a wallet is the agreement.
            Text("By continuing you agree to the [Terms of Use](https://kastrel.xyz/terms/) and [Privacy Policy](https://kastrel.xyz/privacy/), and confirm that you are 18 or older.")
                .font(.footnote)
                .foregroundStyle(.white.opacity(0.6))
                .tint(Theme.Palette.brandSky)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 16)
                .stagger(appeared, step: 3, reduceMotion: reduceMotion)
        }
    }

    private var wordmark: some View {
        HStack(spacing: 10) {
            Image("LogoGlyph")
                .resizable()
                .scaledToFit()
                .frame(height: 26)
                .foregroundStyle(Theme.Palette.brandSky)
            Text(verbatim: Brand.name)
                .font(.system(size: 22, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: Brand.name))
    }

    /// Clear sky in the middle, night at the bottom for the text, a little
    /// shade at the top for the status bar and wordmark.
    private var scrim: some View {
        LinearGradient(stops: [
            .init(color: Theme.Palette.brandNight.opacity(0.55), location: 0),
            .init(color: Theme.Palette.brandNight.opacity(0), location: 0.18),
            .init(color: Theme.Palette.brandNight.opacity(0), location: 0.42),
            .init(color: Theme.Palette.brandNight.opacity(0.85), location: 0.66),
            .init(color: Theme.Palette.brandNight, location: 0.78),
        ], startPoint: .top, endPoint: .bottom)
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

/// The welcome screen's main action: the logo's sky blue, night-navy text.
private struct SkyButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(Theme.Palette.brandNight)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(Theme.Palette.brandSky, in: .capsule)
            .contentShape(.capsule)
            .shadow(color: Theme.Palette.brandSky.opacity(0.3), radius: 18, y: 6)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.snappy(duration: 0.15), value: configuration.isPressed)
    }
}

/// The quieter action over the photo: frosted glass with a hairline.
private struct GlassOutlineButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(.ultraThinMaterial, in: .capsule)
            .overlay(Capsule().strokeBorder(.white.opacity(0.16)))
            .contentShape(.capsule)
            .opacity(configuration.isPressed ? 0.75 : 1)
    }
}

private extension View {
    /// Rise-and-fade entrance, staggered by `step`; a plain fade with Reduce Motion.
    func stagger(_ shown: Bool, step: Int, reduceMotion: Bool) -> some View {
        self
            .opacity(shown ? 1 : 0)
            .offset(y: shown || reduceMotion ? 0 : 18)
            .animation(.smooth(duration: 0.7).delay(0.35 + Double(step) * 0.08), value: shown)
    }
}

/// A new wallet's twelve words. Nothing is saved yet: the phrase stays in this
/// screen's memory until the next step confirms it was written down.
struct CreateWalletView: View {
    @State private var phrase = OnboardingPreview.state == nil || OnboardingPreview.shows("create-loading", "create-failed") ? "" : OnboardingPreview.phrase
    @State private var failed = OnboardingPreview.shows("create-failed")
    @State private var confirming = OnboardingPreview.startsWith("confirm")

    /// Twelve blanks the size of real words, while the phrase is being made.
    private static let blanks = Array(repeating: "xxxxxx", count: 12).joined(separator: " ")

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                ScreenTitle("Recovery phrase")
                Text("Write down these 12 words in order. They're the only way to restore your wallet if you lose this phone.")
                    .foregroundStyle(.secondary)

                if failed {
                    NoticeBanner(Text("Couldn't create a wallet on this device."), symbol: "xmark.octagon.fill", tint: Theme.Palette.danger)
                    Button("Try again") { generate() }
                        .buttonStyle(SecondaryButtonStyle())
                } else if phrase.isEmpty {
                    RecoveryWordsGrid(phrase: Self.blanks)
                        .redacted(reason: .placeholder)
                        .accessibilityHidden(true)
                        .overlay { ProgressView().controlSize(.large) }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("Creating your wallet…")
                } else {
                    RecoveryWordsGrid(phrase: phrase)
                }

                NoticeBanner(Text("Never share these words. \(Brand.name) support will never ask for them, and we can't recover them for you."))
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
            .readableWidth()
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 8) {
                Button("I've written them down") { confirming = true }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(phrase.isEmpty)
                    .accessibilityIdentifier("onboarding.written")
                Text("Next, you'll confirm three of the words.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 8)
            .readableWidth()
            .background(Theme.Palette.background)
        }
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(isPresented: $confirming) {
            ConfirmPhraseView(phrase: phrase)
                .background(Theme.Palette.background.ignoresSafeArea())
        }
        .task { if phrase.isEmpty, !failed, !OnboardingPreview.shows("create-loading") { generate() } }
    }

    private func generate() {
        do {
            phrase = try Mnemonic.generate()
            failed = false
        } catch {
            failed = true
        }
    }
}
