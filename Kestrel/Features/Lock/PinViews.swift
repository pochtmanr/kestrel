import SwiftUI

struct PinDots: View {
    let filled: Int
    var isError = false

    var body: some View {
        HStack(spacing: 18) {
            ForEach(0 ..< PinStore.length, id: \.self) { i in
                Circle()
                    .fill(i < filled ? (isError ? Theme.Palette.danger : Theme.Palette.accent) : Color.primary.opacity(0.15))
                    .frame(width: 14, height: 14)
            }
        }
        .modifier(Shake(animatableData: isError ? 1 : 0))
        .animation(.default, value: isError)
        .accessibilityElement()
        .accessibilityLabel("\(filled) of \(PinStore.length) digits entered")
    }
}

private struct Shake: GeometryEffect {
    var animatableData: CGFloat
    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: 10 * sin(animatableData * .pi * 4), y: 0))
    }
}

struct PinPad: View {
    var biometricSymbol: String?
    let onDigit: (String) -> Void
    let onDelete: () -> Void
    var onBiometric: () -> Void = {}

    var body: some View {
        Grid(horizontalSpacing: 28, verticalSpacing: 18) {
            ForEach([["1", "2", "3"], ["4", "5", "6"], ["7", "8", "9"]], id: \.self) { row in
                GridRow { ForEach(row, id: \.self) { digitKey($0) } }
            }
            GridRow {
                if let biometricSymbol {
                    key { onBiometric() } label: { Image(systemName: biometricSymbol).font(.title2) }
                        .accessibilityLabel("Unlock with \(Biometrics.label)")
                } else {
                    Color.clear.frame(width: 76, height: 76)
                }
                digitKey("0")
                key { onDelete() } label: { Image(systemName: "delete.left").font(.title2) }
                    .accessibilityLabel("Delete")
            }
        }
    }

    private func digitKey(_ digit: String) -> some View {
        key { onDigit(digit) } label: { Text(digit).font(Theme.Typography.amount(30, weight: .medium)) }
            .background(Theme.Palette.surface, in: .circle)
    }

    private func key<Label: View>(action: @escaping () -> Void, @ViewBuilder label: () -> Label) -> some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            label().frame(width: 76, height: 76).contentShape(.circle)
        }
        .buttonStyle(.plain)
        .foregroundStyle(.primary)
    }
}

/// Choosing a PIN and typing it a second time: a new wallet's first PIN, or a
/// replacement for one the current PIN has just opened.
struct PinSetupView: View {
    enum Purpose {
        case first
        /// `current`: the phrase the current PIN released, to seal under the new one.
        case change(current: String)

        var isChange: Bool { if case .change = self { true } else { false } }
    }

    var purpose: Purpose = .first
    /// The PIN is saved. Receives the phrase it now protects (for turning Face ID on).
    var onSaved: (String) -> Void
    var onCancel: () -> Void = {}

    @State private var first = ""
    @State private var entry = ""
    @State private var confirming = false
    @State private var mismatch = false
    @State private var failed = false
    @State private var saving = false
    /// Change PIN only: the new PIN is in place, shown for a moment before closing.
    @State private var changed = false

    init(purpose: Purpose = .first, onSaved: @escaping (String) -> Void, onCancel: @escaping () -> Void = {}) {
        self.purpose = purpose
        self.onSaved = onSaved
        self.onCancel = onCancel
        guard let state = OnboardingPreview.state else { return }
        if ["pin-confirm", "pin-saving"].contains(state) { _confirming = State(initialValue: true) }
        if state == "pin-confirm" { _entry = State(initialValue: "135") }
        if state == "pin-saving" { _entry = State(initialValue: "135790"); _saving = State(initialValue: true) }
        if state == "pin-mismatch" { _mismatch = State(initialValue: true) }
        if state == "pin-failed" { _failed = State(initialValue: true) }
        if state == "change-pin-done" { _changed = State(initialValue: true) }
    }

    private var title: LocalizedStringKey {
        if changed { return "PIN changed" }
        if purpose.isChange { return confirming ? "Confirm new PIN" : "New PIN" }
        return confirming ? "Confirm your PIN" : "Create a PIN"
    }

    private var subtitle: LocalizedStringKey {
        if changed { return "Use your new PIN from now on." }
        if saving { return purpose.isChange ? "Saving your new PIN…" : "Encrypting your wallet…" }
        if failed { return "Couldn't save the PIN. Try again." }
        if mismatch { return "PINs didn't match. Start again." }
        if confirming { return "Enter the same 6 digits again." }
        return purpose.isChange ? "Choose a new 6-digit PIN." : "You'll use it to open \(Brand.name)."
    }

    var body: some View {
        VStack(spacing: 0) {
            if purpose.isChange {
                HStack {
                    Spacer()
                    Button("Cancel") { onCancel() }
                        .disabled(saving)
                        .opacity(changed ? 0 : 1)
                }
            }
            Spacer()
            Group {
                if changed {
                    StatusBadge(symbol: "checkmark", tint: Theme.Palette.positive)
                } else {
                    Image(systemName: "lock.shield.fill")
                        .font(.system(size: 44))
                        .foregroundStyle(Theme.Palette.accent)
                        .frame(height: 96)
                }
            }
            Text(title).font(.title.bold()).padding(.top, 16)
            Text(subtitle)
                .foregroundStyle(mismatch || failed ? Theme.Palette.danger : .secondary)
                .padding(.top, 6)
                .accessibilityIdentifier("pin.subtitle")
            // The sealing takes about a second: the dots give way to a spinner,
            // so the pause reads as work and not as a frozen keypad.
            ZStack {
                PinDots(filled: entry.count, isError: mismatch || failed).opacity(saving || changed ? 0 : 1)
                if saving { ProgressView().controlSize(.large) }
            }
            .frame(minHeight: 40)
            .padding(.top, 30)
            Spacer()
            PinPad(onDigit: add, onDelete: { if !entry.isEmpty { entry.removeLast() } })
                .disabled(saving || changed)
                .opacity(changed ? 0 : saving ? 0.35 : 1)
                .padding(.bottom, 24)
        }
        .multilineTextAlignment(.center)
        .padding()
        .fitOrScroll()
        .animation(.snappy, value: saving)
        .animation(.snappy, value: changed)
    }

    private func add(_ digit: String) {
        guard entry.count < PinStore.length, !saving else { return }
        mismatch = false
        failed = false
        entry += digit
        guard entry.count == PinStore.length else { return }

        if !confirming {
            first = entry
            Task {
                // Let the sixth dot land before the screen asks again.
                try? await Task.sleep(for: .milliseconds(150))
                entry = ""
                confirming = true
            }
        } else if entry == first {
            save(entry)
        } else {
            Haptics.error()
            mismatch = true
            Task {
                try? await Task.sleep(for: .milliseconds(600))
                restart()
                mismatch = true
            }
        }
    }

    private func save(_ pin: String) {
        saving = true
        let purpose = purpose
        Task {
            // Key derivation is slow by design: keep it off the main thread.
            let saved: String? = await Task.detached(priority: .userInitiated) {
                switch purpose {
                case .first: return try? WalletVault.createPIN(pin)
                case .change(let current): return (try? WalletVault.changePIN(phrase: current, to: pin)) != nil ? current : nil
                }
            }.value
            saving = false
            guard let saved else {
                Haptics.error()
                restart()
                failed = true
                return
            }
            Haptics.success()
            PinThrottle.reset()
            guard purpose.isChange else { return onSaved(saved) }
            changed = true
            AccessibilityNotification.Announcement(tr("PIN changed")).post()
            try? await Task.sleep(for: .milliseconds(1300))
            onSaved(saved)
        }
    }

    private func restart() {
        first = ""
        entry = ""
        confirming = false
    }
}

/// The digits typed so far and the check of a full PIN, shared by the lock
/// screen and the confirmation sheet. Wrong attempts are counted in the
/// Keychain (`PinThrottle`), so the wait survives a relaunch and both screens share it.
@MainActor
@Observable
final class PinEntry {
    private(set) var entry = ""
    private(set) var wrong = false
    private(set) var verifying = false
    private(set) var lockedUntil: Date? = PinThrottle.lockedUntil()

    func delete() {
        if !entry.isEmpty, !verifying { entry.removeLast() }
    }

    func add(_ digit: String, onPhrase: @escaping @MainActor (String) -> Void) {
        guard entry.count < PinStore.length, !verifying, lockedUntil == nil else { return }
        wrong = false
        entry += digit
        guard entry.count == PinStore.length else { return }
        let pin = entry
        verifying = true
        Task {
            let outcome = await PinGate.submit(pin)
            verifying = false
            switch outcome {
            case .phrase(let phrase):
                entry = ""
                onPhrase(phrase)
            case .wrong(let until):
                Haptics.error()
                wrong = true
                lockedUntil = until
                try? await Task.sleep(for: .milliseconds(600))
                entry = ""
            case .locked(let until):
                lockedUntil = until
                entry = ""
            }
        }
    }

    /// Run from `.task(id: lockedUntil)`: lifts the lock when its time comes.
    func waitOutLock() async {
        guard let until = lockedUntil else { return }
        let wait = until.timeIntervalSinceNow
        if wait > 0 { try? await Task.sleep(for: .seconds(wait)) }
        guard !Task.isCancelled else { return }
        lockedUntil = PinThrottle.lockedUntil()
    }
}

/// "Wrong PIN", the wait after too many of them, or the screen's own prompt.
private struct PinPrompt: View {
    let pin: PinEntry
    let idle: LocalizedStringKey

    var body: some View {
        Group {
            if let until = pin.lockedUntil {
                Text("Too many attempts. Try again in \(Text(until, style: .timer)).").monospacedDigit()
            } else if pin.wrong {
                Text("Wrong PIN")
            } else {
                Text(idle)
            }
        }
        .multilineTextAlignment(.center)
        .foregroundStyle(pin.wrong || pin.lockedUntil != nil ? Theme.Palette.danger : .secondary)
    }
}

struct LockView: View {
    @Environment(AppModel.self) private var app
    @State private var pin = PinEntry()

    var body: some View {
        VStack(spacing: 0) {
            Spacer()
            Image("Logo")
                .resizable()
                .frame(width: 72, height: 72)
                .clipShape(.rect(cornerRadius: Theme.Radius.xl))
            Text("Enter PIN").font(.title.bold()).padding(.top, 18)
            PinPrompt(pin: pin, idle: "Welcome back").padding(.top, 6)
            PinDots(filled: pin.entry.count, isError: pin.wrong).padding(.top, 36)
            Spacer()
            PinPad(
                biometricSymbol: Biometrics.isEnabled ? Biometrics.symbol : nil,
                onDigit: { pin.add($0) { _ in app.unlock() } },
                onDelete: pin.delete,
                onBiometric: biometric
            )
            .disabled(pin.lockedUntil != nil || pin.verifying)
            .padding(.bottom, 24)
        }
        .padding()
        .fitOrScroll()
        .task { if Biometrics.isEnabled { biometric() } }
        .task(id: pin.lockedUntil) { await pin.waitOutLock() }
    }

    /// Opens only if iOS releases the phrase's biometric copy: a face enrolled
    /// after Face ID was turned on here doesn't get in.
    private func biometric() {
        Task {
            if await Biometrics.unlockPhrase(reason: tr("Unlock \(Brand.name)")) != nil { app.unlock() }
        }
    }
}

/// The PIN before a sensitive action: showing the recovery phrase, sending
/// funds, changing the PIN. The right PIN decrypts the phrase, which is handed on.
struct ConfirmWithPINSheet: View {
    let title: LocalizedStringKey
    let onSuccess: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var pin = PinEntry()

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }
            }
            Spacer()
            Text(title).font(.title2.bold())
            PinPrompt(pin: pin, idle: "Enter your PIN to continue").padding(.top, 6)
            PinDots(filled: pin.entry.count, isError: pin.wrong).padding(.top, 30)
            Spacer()
            PinPad(
                onDigit: { digit in
                    pin.add(digit) { phrase in
                        dismiss()
                        onSuccess(phrase)
                    }
                },
                onDelete: pin.delete
            )
            .disabled(pin.lockedUntil != nil || pin.verifying)
            .padding(.bottom, 16)
        }
        .padding()
        .fitOrScroll()
        .presentationDetents([.large])
        .task(id: pin.lockedUntil) { await pin.waitOutLock() }
    }
}

/// Full-height layouts (PIN pad, lock) that scroll only when the window is too
/// short for them, as in a small Stage Manager window or landscape on an iPad.
private struct FitOrScroll: ViewModifier {
    func body(content: Content) -> some View {
        ViewThatFits(in: .vertical) {
            content.frame(maxHeight: Theme.Layout.stepMaxHeight)
            ScrollView { content }.scrollBounceBehavior(.basedOnSize)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

extension View {
    func fitOrScroll() -> some View { modifier(FitOrScroll()) }
}
