import SwiftUI

/// Three "which word is number N?" questions about a new phrase. A tick box
/// can be ticked without a backup; picking the words can't.
struct PhraseQuiz: Equatable {
    struct Question: Equatable {
        /// The word's place in the phrase, from 1.
        let position: Int
        let answer: String
        /// The answer among words that aren't in the phrase at all.
        let options: [String]
    }

    let questions: [Question]

    init(phrase: String, wordlist: [String] = Mnemonic.wordlist, questionCount: Int = 3, optionCount: Int = 4,
         using generator: inout some RandomNumberGenerator) {
        let words = phrase.split(separator: " ").map(String.init)
        let positions = Array(words.indices).shuffled(using: &generator).prefix(questionCount).sorted()
        let outsiders = wordlist.filter { !words.contains($0) }
        questions = positions.map { index in
            let decoys = outsiders.shuffled(using: &generator).prefix(optionCount - 1)
            return Question(position: index + 1, answer: words[index],
                            options: ([words[index]] + decoys).shuffled(using: &generator))
        }
    }

    init(phrase: String) {
        var generator = SystemRandomNumberGenerator()
        self.init(phrase: phrase, using: &generator)
    }
}

/// A small repeatable generator: the same questions on every run of a preview or a test.
struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

/// The step between seeing the phrase and owning the wallet: the wallet is
/// saved only after three of its words are picked correctly.
struct ConfirmPhraseView: View {
    let phrase: String

    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @Environment(\.isSceneCaptured) private var isCaptured
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var quiz: PhraseQuiz
    @State private var index = 0
    @State private var wrongPick: String?
    @State private var rightPick: String?
    @State private var misses = 0
    @State private var phase: Phase = .asking

    private enum Phase { case asking, saving, failed }

    init(phrase: String) {
        self.phrase = phrase
        if OnboardingPreview.state != nil {
            var generator = SeededGenerator(seed: 7)
            let quiz = PhraseQuiz(phrase: phrase, using: &generator)
            _quiz = State(initialValue: quiz)
            if OnboardingPreview.shows("confirm-wrong") {
                _wrongPick = State(initialValue: quiz.questions[0].options.first { $0 != quiz.questions[0].answer })
            }
            if OnboardingPreview.shows("confirm-saving") { _phase = State(initialValue: .saving) }
            if OnboardingPreview.shows("confirm-failed") { _phase = State(initialValue: .failed) }
        } else {
            _quiz = State(initialValue: PhraseQuiz(phrase: phrase))
        }
    }

    private var question: PhraseQuiz.Question { quiz.questions[min(index, quiz.questions.count - 1)] }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                switch phase {
                case .asking: asking
                case .saving: saving
                case .failed: failed
                }
            }
            .padding(24)
            .readableWidth()
        }
        .scrollBounceBehavior(.basedOnSize)
        .navigationTitle("Check your backup")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(phase == .saving)
    }

    // MARK: Asking

    @ViewBuilder
    private var asking: some View {
        progress
        VStack(spacing: 8) {
            Text("Word \(question.position)")
                .font(Theme.Typography.amount(40))
                .contentTransition(.numericText())
                .accessibilityAddTraits(.isHeader)
            Text("Tap the word you wrote down in this place.")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.top, 12)

        if isCaptured {
            CaptureHiddenNote()
        } else {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                ForEach(question.options, id: \.self) { word in
                    Button { pick(word) } label: {
                        Text(verbatim: word).lineLimit(1).minimumScaleFactor(0.7)
                    }
                    .buttonStyle(ChoiceButtonStyle(state: word == wrongPick ? .wrong : word == rightPick ? .right : .idle))
                    #if DEBUG
                    // For UI tests only: a release build doesn't mark the answer.
                    .accessibilityIdentifier(word == question.answer ? "confirm.answer" : "confirm.decoy")
                    #endif
                }
            }
            .modifier(Nudge(animatableData: reduceMotion ? 0 : CGFloat(misses)))
            .disabled(rightPick != nil)
        }

        if wrongPick != nil {
            NoticeBanner(Text("That isn't word \(question.position). Check what you wrote down."),
                         symbol: "xmark.octagon.fill", tint: Theme.Palette.danger)
            Button("Show the words again") { dismiss() }
                .buttonStyle(SecondaryButtonStyle())
        }
    }

    private var progress: some View {
        HStack(spacing: 6) {
            ForEach(quiz.questions.indices, id: \.self) { step in
                Capsule()
                    .fill(step < index || (step == index && rightPick != nil) ? Theme.Palette.accent
                        : step == index ? Theme.Palette.accent.opacity(0.4) : Color.primary.opacity(0.12))
                    .frame(height: 4)
            }
        }
        .frame(maxWidth: 160)
        .accessibilityElement()
        .accessibilityLabel("Question \(index + 1) of \(quiz.questions.count)")
    }

    private func pick(_ word: String) {
        guard word == question.answer else {
            Haptics.error()
            wrongPick = word
            withAnimation(.default) { misses += 1 }
            return
        }
        Haptics.tap()
        wrongPick = nil
        rightPick = word
        Task {
            // Long enough to see the tick land before the next question replaces it.
            try? await Task.sleep(for: .milliseconds(350))
            rightPick = nil
            if index + 1 < quiz.questions.count {
                withAnimation(.snappy) { index += 1 }
            } else {
                save()
            }
        }
    }

    // MARK: Saving

    @ViewBuilder
    private var saving: some View {
        StatusBadge(symbol: "checkmark", tint: Theme.Palette.accent, spinning: true).padding(.top, 40)
        Text("Saving your wallet…").font(.title2.bold())
        Text("All three words match.").foregroundStyle(.secondary)
    }

    @ViewBuilder
    private var failed: some View {
        StatusBadge(symbol: "exclamationmark.triangle.fill", tint: Theme.Palette.danger).padding(.top, 40)
        Text("The wallet wasn't saved").font(.title2.bold()).multilineTextAlignment(.center)
        Text("Couldn't save the wallet on this device. Your words are still valid: nothing was lost.")
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
        Button("Try again") { save() }
            .buttonStyle(PrimaryButtonStyle())
            .padding(.top, 8)
    }

    private func save() {
        withAnimation(.snappy) { phase = .saving }
        let phrase = phrase
        Task {
            let saved = await Task.detached(priority: .userInitiated) { (try? WalletVault.save(phrase)) != nil }.value
            guard saved else {
                Haptics.error()
                withAnimation(.snappy) { phase = .failed }
                return
            }
            Haptics.success()
            app.walletCreated()
        }
    }
}

/// One of the four words on offer: a capsule that turns red when it's the wrong one.
private struct ChoiceButtonStyle: ButtonStyle {
    enum State { case idle, wrong, right }
    let state: State

    func makeBody(configuration: Configuration) -> some View {
        let tint: Color? = switch state {
        case .idle: nil
        case .wrong: Theme.Palette.danger
        case .right: Theme.Palette.positive
        }
        return configuration.label
            .font(.title3.weight(.semibold))
            .foregroundStyle(tint ?? Theme.Palette.textPrimary)
            .frame(maxWidth: .infinity, minHeight: 58)
            .padding(.horizontal, Theme.Spacing.m)
            .surface(in: .capsule)
            .overlay { if let tint { Capsule().strokeBorder(tint, lineWidth: 1.5) } }
            .contentShape(.capsule)
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

/// A sideways shake for a wrong answer; each miss adds one to `animatableData`.
private struct Nudge: GeometryEffect {
    var animatableData: CGFloat
    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: 8 * sin(animatableData * .pi * 4), y: 0))
    }
}
