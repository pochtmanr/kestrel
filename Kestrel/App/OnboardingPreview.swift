import Foundation

/// `-welcome -onboarding <state>` (debug builds): opens first-run setup on one
/// of its states, for screenshots and UI checks. Always nil in release builds.
enum OnboardingPreview {
    /// A published BIP-39 test vector: never a real wallet.
    static let phrase = "legal winner thank year wave sausage worth useful legal winner thank yellow"

    static let state: String? = {
        #if DEBUG
        let args = CommandLine.arguments
        guard args.contains("-welcome"), let index = args.firstIndex(of: "-onboarding"), args.indices.contains(index + 1) else { return nil }
        return args[index + 1]
        #else
        return nil
        #endif
    }()

    static func shows(_ states: String...) -> Bool {
        guard let state else { return false }
        return states.contains(state)
    }

    static func startsWith(_ prefix: String) -> Bool { state?.hasPrefix(prefix) ?? false }
}
