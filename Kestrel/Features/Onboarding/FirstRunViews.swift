import SwiftUI

/// After the wallet is saved: its PIN, the Face ID offer, and a moment that
/// says the wallet exists before the home screen takes over.
struct FirstRunSecurityView: View {
    @Environment(AppModel.self) private var app
    @State private var step: Step
    /// Held between the PIN and the Face ID offer, which stores a copy of it.
    @State private var phrase: String?

    private enum Step { case pin, biometrics, ready }

    init() {
        if OnboardingPreview.startsWith("faceid") {
            _step = State(initialValue: .biometrics)
        } else if OnboardingPreview.shows("ready") {
            _step = State(initialValue: .ready)
        } else {
            _step = State(initialValue: .pin)
        }
    }

    var body: some View {
        ZStack {
            switch step {
            case .pin:
                PinSetupView(onSaved: { saved in
                    phrase = saved
                    step = Biometrics.kind != .none ? .biometrics : .ready
                })
                .transition(.opacity)
            case .biometrics:
                BiometricOfferView(phrase: phrase ?? "") {
                    phrase = nil
                    step = .ready
                }
                .transition(.opacity)
            case .ready:
                WalletReadyView(address: app.address ?? "") { receive in
                    app.pinCreated(opening: receive ? .receive : nil)
                }
                .transition(.opacity)
            }
        }
        .animation(.smooth(duration: 0.35), value: step)
        .onDisappear { phrase = nil }
    }
}

/// Face ID (or Touch ID, Optic ID) as a step of its own, so a declined or
/// failed scan can say so. A system alert can't, and ignores the in-app language.
struct BiometricOfferView: View {
    let phrase: String
    let onDone: () -> Void

    @State private var working = false
    @State private var failed = OnboardingPreview.shows("faceid-declined")

    /// A simulator with no face enrolled has no name for it: previews call it Face ID.
    private var label: String { Biometrics.kind == .none ? "Face ID" : Biometrics.label }

    var body: some View {
        StepLayout {
            StatusBadge(symbol: Biometrics.symbol, tint: Theme.Palette.accent)
            Text("Use \(label)?").font(.title.bold())
            Text("Unlock \(Brand.name) and confirm transfers with \(label) instead of typing your PIN.")
                .foregroundStyle(.secondary)
            if failed {
                NoticeBanner(Text("\(label) wasn't turned on. You can try again, or enable it later in Settings, under Security."),
                             symbol: "exclamationmark.circle.fill")
                    .multilineTextAlignment(.leading)
                    .padding(.top, 6)
            }
        } actions: {
            Button { enable() } label: {
                if failed { Text("Try again") } else { Text("Enable \(label)") }
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(working)
            .accessibilityIdentifier("faceid.enable")
            Button("Not now") { onDone() }
                .buttonStyle(SecondaryButtonStyle())
                .disabled(working)
                .accessibilityIdentifier("faceid.skip")
        }
    }

    private func enable() {
        working = true
        Task {
            let passed = await Biometrics.authenticate(reason: tr("Enable \(Biometrics.label) for \(Brand.name)"))
            let enabled = passed && (try? WalletVault.enableBiometrics(phrase: phrase)) != nil
            working = false
            if enabled {
                Haptics.success()
                onDone()
            } else {
                Haptics.error()
                withAnimation(.snappy) { failed = true }
            }
        }
    }
}

/// The wallet exists and is locked: say so, show its address, and offer the
/// one thing an empty wallet is for.
struct WalletReadyView: View {
    let address: String
    /// `true`: open the home on Receive.
    let onDone: (Bool) -> Void

    var body: some View {
        StepLayout {
            StatusBadge(symbol: "checkmark", tint: Theme.Palette.positive)
            Text("Your wallet is ready").font(.title.bold())
            Text("It lives only on this device, locked with your PIN. Your recovery phrase is its only backup.")
                .foregroundStyle(.secondary)
            if !address.isEmpty {
                VStack(spacing: 4) {
                    Text("Your address").font(.footnote).foregroundStyle(.secondary)
                    Text(verbatim: address.shortAddress).font(.body.monospaced().weight(.medium))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .surface(cornerRadius: Theme.Radius.card)
                .padding(.top, 10)
                .accessibilityElement(children: .combine)
            }
        } actions: {
            Button("Receive USDT") { onDone(true) }
                .buttonStyle(PrimaryButtonStyle())
            Button("Go to wallet") { onDone(false) }
                .buttonStyle(SecondaryButtonStyle())
                .accessibilityIdentifier("ready.home")
        }
        .onAppear {
            Haptics.success()
            AccessibilityNotification.Announcement(tr("Your wallet is ready")).post()
        }
    }
}

/// First launch of an install that finds a wallet already in the Keychain: iOS
/// keeps Keychain items when an app is deleted. The wallet is still behind its
/// PIN; this asks whether it should be here at all.
struct EarlierWalletView: View {
    @Environment(AppModel.self) private var app
    @State private var confirmingRemoval = OnboardingPreview.shows("reinstall-remove")

    var body: some View {
        StepLayout {
            StatusBadge(symbol: confirmingRemoval ? "trash.fill" : "wallet.bifold.fill",
                        tint: confirmingRemoval ? Theme.Palette.danger : Theme.Palette.accent)
            if confirmingRemoval {
                Text("Remove wallet?").font(.title.bold())
                Text("Without your recovery phrase the funds can never be recovered. Make sure you've written it down.")
                    .foregroundStyle(.secondary)
            } else {
                Text("A wallet is already on this device").font(.title.bold())
                Text("It was saved by an earlier install of \(Brand.name) and is still locked with its PIN.")
                    .foregroundStyle(.secondary)
                if let address = app.address {
                    Text(verbatim: address.shortAddress)
                        .font(.body.monospaced().weight(.medium))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .surface(cornerRadius: Theme.Radius.card)
                        .padding(.top, 10)
                }
            }
        } actions: {
            if confirmingRemoval {
                Button("Remove wallet") { app.resolveEarlierWallet(keep: false) }
                    .buttonStyle(PrimaryButtonStyle(tint: Theme.Palette.danger))
                Button("Cancel") { withAnimation(.snappy) { confirmingRemoval = false } }
                    .buttonStyle(SecondaryButtonStyle())
            } else {
                Button("Keep this wallet") { app.resolveEarlierWallet(keep: true) }
                    .buttonStyle(PrimaryButtonStyle())
                    .accessibilityIdentifier("earlier.keep")
                Button("Remove it") { withAnimation(.snappy) { confirmingRemoval = true } }
                    .buttonStyle(SecondaryButtonStyle())
            }
        }
    }
}
