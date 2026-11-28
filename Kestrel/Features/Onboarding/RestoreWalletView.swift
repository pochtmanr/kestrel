import SwiftUI

/// What has been typed or pasted into the restore field, read as recovery words.
struct RecoveryEntry: Equatable {
    /// Lowercase words separated by single spaces; a trailing space means the last word is finished.
    let text: String
    let words: [String]
    /// The word still being typed, if the text doesn't end in a space.
    let fragment: String?
    /// Finished words that aren't in the list, and a fragment no list word starts with.
    let unknown: [Mnemonic.UnknownWord]
    /// List words the fragment could become.
    let suggestions: [String]

    init(_ raw: String) {
        text = Self.sanitize(raw)
        words = text.split(separator: " ").map(String.init)
        let typing = !text.isEmpty && !text.hasSuffix(" ")
        fragment = typing ? words.last : nil
        let completions = fragment.map { Mnemonic.completions(of: $0) } ?? []
        // An exact word with nothing longer behind it needs no suggestion.
        suggestions = completions == [fragment ?? ""] ? [] : completions
        var unknown = [Mnemonic.UnknownWord]()
        for (index, word) in words.enumerated() {
            let unfinished = typing && index == words.count - 1
            if unfinished ? completions.isEmpty : !Mnemonic.isWord(word) {
                unknown.append(.init(position: index + 1, word: word))
            }
        }
        self.unknown = unknown
    }

    /// Letters only: a pasted "1. Apple, 2. Banana" becomes "apple banana". The
    /// English list is plain a–z, so anything else can only be numbering or punctuation.
    static func sanitize(_ raw: String) -> String {
        var result = ""
        for character in raw.lowercased() {
            if character.isASCII, character.isLetter {
                result.append(character)
            } else if !result.isEmpty, !result.hasSuffix(" ") {
                result.append(" ")
            }
        }
        return result
    }

    /// The length the phrase is heading for: the next one BIP-39 allows. nil when it's already too long.
    var target: Int? { Mnemonic.wordCounts.first { $0 >= words.count } }

    /// Every word is a list word and there's an allowed number of them. The checksum is checked on submit.
    var isComplete: Bool {
        unknown.isEmpty && Mnemonic.wordCounts.contains(words.count) && words.allSatisfy(Mnemonic.isWord)
    }

    /// The text with the word being typed replaced by `word`, ready for the next one.
    func completing(with word: String) -> String {
        guard fragment != nil else { return text + word + " " }
        return (words.dropLast() + [word]).joined(separator: " ") + " "
    }
}

struct RestoreWalletView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.isSceneCaptured) private var isCaptured
    @State private var input = ""
    @State private var problem: Problem?
    @State private var restoring = false
    @FocusState private var focused: Bool

    /// Shown after "Restore wallet" is tapped; cleared by the next edit.
    private enum Problem { case checksum, notSaved }

    private var entry: RecoveryEntry { RecoveryEntry(input) }

    init() {
        let samples: [String: String] = [
            "restore-partial": "legal winner thank year wave sausage wor",
            "restore-unknown": "legal winer thank year wave sausige worth ",
            "restore-count": Array(repeating: "legal winner thank year wave", count: 5).joined(separator: " ") + " ",
            "restore-ready": OnboardingPreview.phrase,
            "restore-checksum": "legal winner thank year wave sausage worth useful legal winner yellow thank",
            "restore-failed": OnboardingPreview.phrase,
            "restoring": OnboardingPreview.phrase,
        ]
        guard let state = OnboardingPreview.state, let sample = samples[state] else { return }
        _input = State(initialValue: sample)
        if state == "restore-checksum" { _problem = State(initialValue: .checksum) }
        if state == "restore-failed" { _problem = State(initialValue: .notSaved) }
        if state == "restoring" { _restoring = State(initialValue: true) }
    }

    var body: some View {
        let entry = entry
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                ScreenTitle("Restore wallet").padding(.bottom, 6)
                Text("Enter the recovery phrase of the wallet you want to bring back, in order. It's usually 12 words.")
                    .foregroundStyle(.secondary)
                    .padding(.bottom, 6)

                if isCaptured {
                    CaptureHiddenNote()
                } else {
                    field(entry)
                    if focused, !entry.suggestions.isEmpty { suggestions(entry) }
                }
                status(entry)

                NoticeBanner(Text("Only type your phrase here if you're restoring your own wallet. \(Brand.name) will never ask for it anywhere else."),
                             symbol: "lock.shield.fill", tint: Theme.Palette.accent)
                    .padding(.top, 6)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
            .readableWidth()
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) {
            Button { restore(entry) } label: {
                BusyLabel(title: restoring ? "Restoring…" : "Restore wallet", busy: restoring)
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(!entry.isComplete || restoring)
            .accessibilityIdentifier("restore.submit")
            .padding(.horizontal, 24)
            .padding(.vertical, 8)
            .readableWidth()
            .background(Theme.Palette.background)
        }
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { if OnboardingPreview.state == nil || OnboardingPreview.shows("restore-partial") { focused = true } }
        .onChange(of: input) { _, new in
            let clean = RecoveryEntry.sanitize(new)
            if clean != new { input = clean }
            problem = nil
        }
    }

    // MARK: Field

    private func field(_ entry: RecoveryEntry) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            TextField("word1 word2 word3…", text: $input, axis: .vertical)
                .lineLimit(4 ... 10)
                .font(.body.monospaced())
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                // Plain Latin keys: no emoji or handwriting input for a phrase.
                .keyboardType(.asciiCapable)
                .focused($focused)
                .disabled(restoring)
                .accessibilityLabel("Recovery phrase")
                .accessibilityIdentifier("restore.field")

            HStack(spacing: 10) {
                if let target = entry.target, !entry.words.isEmpty {
                    Text("Words: \(entry.words.count) of \(target)")
                        .font(.footnote.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .contentTransition(.numericText())
                }
                Spacer(minLength: 0)
                if !input.isEmpty {
                    Button { input = "" } label: {
                        Image(systemName: "xmark.circle.fill").font(.title3).foregroundStyle(Theme.Palette.textTertiary)
                    }
                    .accessibilityLabel("Clear")
                }
                Button { paste() } label: {
                    Label("Paste", systemImage: "doc.on.clipboard")
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                        .fixedSize()
                        .padding(.horizontal, 14)
                        .frame(minHeight: 36)
                        .background(Theme.Palette.accent.opacity(0.12), in: .capsule)
                        .foregroundStyle(Theme.Palette.accentText)
                }
            }
            .buttonStyle(.plain)
            .disabled(restoring)
        }
        .padding(16)
        .surface(cornerRadius: Theme.Radius.card)
        .overlay {
            if hasProblem(entry) {
                RoundedRectangle(cornerRadius: Theme.Radius.card).strokeBorder(Theme.Palette.danger, lineWidth: 1.5)
            }
        }
        .contentShape(.rect)
        .onTapGesture { focused = true }
    }

    /// List words the one being typed could become. BIP-39 words differ within
    /// their first four letters, so a tap usually finishes the word.
    private func suggestions(_ entry: RecoveryEntry) -> some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(entry.suggestions, id: \.self) { word in
                    Button {
                        Haptics.tap()
                        input = entry.completing(with: word)
                    } label: {
                        Text(verbatim: word)
                            .font(.subheadline.weight(.medium).monospaced())
                            .padding(.horizontal, 14)
                            .frame(minHeight: 40)
                            .surface(in: .capsule)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .scrollIndicators(.hidden)
        .accessibilityLabel("Suggested words")
    }

    // MARK: Status

    private func hasProblem(_ entry: RecoveryEntry) -> Bool {
        problem != nil || !entry.unknown.isEmpty || entry.target == nil
    }

    @ViewBuilder
    private func status(_ entry: RecoveryEntry) -> some View {
        if problem == .notSaved {
            line("Couldn't save the wallet on this device. Try again.", "xmark.octagon.fill", Theme.Palette.danger)
        } else if problem == .checksum {
            line("These words don't make a valid phrase. Check their order, and look for a word swapped with a similar one.",
                 "xmark.octagon.fill", Theme.Palette.danger)
        } else if !entry.unknown.isEmpty {
            let list = entry.unknown.prefix(4).map { "\($0.word) (\($0.position))" }.joined(separator: ", ")
            line("Not in the recovery word list: \(list)", "exclamationmark.circle.fill", Theme.Palette.danger)
        } else if entry.target == nil {
            line("That's \(entry.words.count) words. A recovery phrase has 24 at most.", "exclamationmark.circle.fill", Theme.Palette.danger)
        } else if entry.words.isEmpty {
            line("Separate the words with spaces. Phrases of 12, 15, 18, 21 and 24 words work.", "info.circle", Theme.Palette.textSecondary)
        } else if entry.isComplete, Mnemonic.check(entry.text) == .valid {
            line("All words check out. Ready to restore.", "checkmark.circle.fill", Theme.Palette.positive)
        }
    }

    private func line(_ text: LocalizedStringKey, _ symbol: String, _ color: Color) -> some View {
        Label(text, systemImage: symbol)
            .font(.footnote)
            .foregroundStyle(color)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityIdentifier("restore.status")
    }

    // MARK: Actions

    private func paste() {
        guard let pasted = Clipboard.string else { return }
        let clean = RecoveryEntry.sanitize(pasted)
        guard !clean.isEmpty else { return }
        Haptics.tap()
        // A whole phrase replaces the field; a single word joins what is there.
        let whole = clean.split(separator: " ").count > 1
        input = whole ? clean : RecoveryEntry(input).completing(with: clean.trimmingCharacters(in: .whitespaces))
    }

    private func restore(_ entry: RecoveryEntry) {
        guard Mnemonic.check(entry.text) == .valid else {
            Haptics.error()
            problem = .checksum
            return
        }
        restoring = true
        focused = false
        let phrase = entry.text
        Task {
            let saved = await Task.detached(priority: .userInitiated) { (try? WalletVault.save(phrase)) != nil }.value
            guard saved else {
                Haptics.error()
                restoring = false
                problem = .notSaved
                return
            }
            Haptics.success()
            app.walletCreated()
        }
    }
}
