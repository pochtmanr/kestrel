import XCTest
@testable import Kestrel

/// The logic behind first-run setup: what's wrong with a typed phrase, how the
/// restore field reads its text, and the three backup questions.
final class OnboardingTests: XCTestCase {
    private let phrase = "legal winner thank year wave sausage worth useful legal winner thank yellow"

    // MARK: Mnemonic.check

    func testCheckNamesWhatIsWrong() {
        XCTAssertEqual(Mnemonic.check(phrase), .valid)
        XCTAssertEqual(Mnemonic.check("  LEGAL winner\nthank year wave sausage worth useful legal winner thank yellow "), .valid)
        XCTAssertEqual(Mnemonic.check(""), .wrongCount(0))
        XCTAssertEqual(Mnemonic.check("legal winner thank"), .wrongCount(3))
        // Right words, two of them swapped: only the checksum can tell.
        XCTAssertEqual(Mnemonic.check("legal winner thank year wave sausage worth useful legal winner yellow thank"), .badChecksum)
        // A misspelling is reported before the count, with its place.
        XCTAssertEqual(Mnemonic.check("legal winer thank year wave sausige"),
                       .unknownWords([.init(position: 2, word: "winer"), .init(position: 6, word: "sausige")]))
    }

    func testCheckAgreesWithIsValid() throws {
        for _ in 0 ..< 20 {
            let generated = try Mnemonic.generate()
            XCTAssertEqual(Mnemonic.check(generated), .valid)
            XCTAssertTrue(Mnemonic.isValid(generated))
        }
        XCTAssertFalse(Mnemonic.isValid("not a real phrase"))
    }

    func testCompletions() {
        XCTAssertEqual(Mnemonic.completions(of: "wor"), ["word", "work", "world", "worry"])
        XCTAssertEqual(Mnemonic.completions(of: "zzz"), [])
        XCTAssertEqual(Mnemonic.completions(of: ""), [])
        XCTAssertTrue(Mnemonic.isWord("yellow"))
        XCTAssertFalse(Mnemonic.isWord("yelow"))
    }

    // MARK: RecoveryEntry

    func testPastedNumberingAndPunctuationAreDropped() {
        XCTAssertEqual(RecoveryEntry.sanitize("1. Legal, 2. WINNER\n3) thank"), "legal winner thank")
        XCTAssertEqual(RecoveryEntry.sanitize("  legal   winner "), "legal winner ")
        XCTAssertEqual(RecoveryEntry.sanitize("12 34"), "")
    }

    func testEntryTracksTheWordBeingTyped() {
        let typing = RecoveryEntry("legal winner wor")
        XCTAssertEqual(typing.words.count, 3)
        XCTAssertEqual(typing.fragment, "wor")
        XCTAssertEqual(typing.suggestions, ["word", "work", "world", "worry"])
        XCTAssertTrue(typing.unknown.isEmpty, "a word still being typed isn't wrong yet")
        XCTAssertEqual(typing.target, 12)
        XCTAssertFalse(typing.isComplete)
        XCTAssertEqual(typing.completing(with: "world"), "legal winner world ")

        let finished = RecoveryEntry("legal winner ")
        XCTAssertNil(finished.fragment)
        XCTAssertTrue(finished.suggestions.isEmpty)
    }

    func testEntryFlagsWordsThatCannotBeRecoveryWords() {
        XCTAssertEqual(RecoveryEntry("legal winer thank ").unknown, [.init(position: 2, word: "winer")])
        // No list word starts this way, so it's flagged before the space.
        XCTAssertEqual(RecoveryEntry("legal zzq").unknown, [.init(position: 2, word: "zzq")])
    }

    func testEntryCompleteness() {
        XCTAssertTrue(RecoveryEntry(phrase).isComplete)
        // The last word is a prefix of list words, but not a word itself.
        XCTAssertFalse(RecoveryEntry(String(phrase.dropLast(3))).isComplete)
        XCTAssertEqual(RecoveryEntry(phrase + " legal").target, 15)
        let tooLong = Array(repeating: "legal", count: 25).joined(separator: " ")
        XCTAssertNil(RecoveryEntry(tooLong).target)
        XCTAssertFalse(RecoveryEntry(tooLong).isComplete)
    }

    // MARK: PhraseQuiz

    func testQuizAsksThreeDistinctPlacesWithTheAnswerAmongOutsiders() {
        let words = phrase.split(separator: " ").map(String.init)
        for seed in 0 ..< 50 {
            var generator = SeededGenerator(seed: UInt64(seed))
            let quiz = PhraseQuiz(phrase: phrase, using: &generator)
            XCTAssertEqual(quiz.questions.count, 3)
            XCTAssertEqual(Set(quiz.questions.map(\.position)).count, 3)
            XCTAssertEqual(quiz.questions.map(\.position), quiz.questions.map(\.position).sorted())
            for question in quiz.questions {
                XCTAssertEqual(words[question.position - 1], question.answer)
                XCTAssertEqual(question.options.count, 4)
                XCTAssertEqual(Set(question.options).count, 4)
                XCTAssertEqual(question.options.filter { words.contains($0) }, [question.answer],
                               "no other word of the phrase may be offered: it would make two right-looking answers")
            }
        }
    }

    func testQuizIsRepeatableForAGivenSeed() {
        var a = SeededGenerator(seed: 7), b = SeededGenerator(seed: 7)
        XCTAssertEqual(PhraseQuiz(phrase: phrase, using: &a), PhraseQuiz(phrase: phrase, using: &b))
    }
}
