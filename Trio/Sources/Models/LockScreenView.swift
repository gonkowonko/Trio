import Foundation

enum LockScreenView: String, JSON, CaseIterable, Identifiable, Codable, Hashable {
    var id: String { rawValue }
    case simple
    case detailed
    case custom

    /// Styles offered for the Watch / CarPlay Smart Stack. CARPLAY-CUSTOM: `custom`
    /// there is its own small-family layout (`LiveActivity/Views/CarPlay/`), not
    /// the iPhone lock-screen one.
    static var smartStackCases: [LockScreenView] { [.simple, .detailed, .custom] }

    var displayName: String {
        switch self {
        case .simple:
            return String(localized: "Simple", comment: "")
        case .detailed:
            return String(localized: "Detailed", comment: "")
        case .custom:
            return String(localized: "Custom", comment: "")
        }
    }
}
