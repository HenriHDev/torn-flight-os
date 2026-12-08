import Foundation

// MARK: - Torn API payloads

/// An item from `torn/?selections=items` (public access level).
struct TornItem: Codable {
    let name: String
    let type: String?
    let buy_price: Int?
    let sell_price: Int?
    let market_value: Int?
}

/// Energy / nerve / happy / life gauge from `user/?selections=bars`.
struct BarGauge {
    var current: Int = 0
    var max: Int = 100
    var fulltime: Date?

    var fraction: Double {
        max > 0 ? min(1, Double(current) / Double(max)) : 0
    }
}

struct TravelInfo {
    var destination: String?
    var departedAt: Date?
    var landsAt: Date?
    var fullTimeSeconds: Int?
}

/// The player's full profile — everything is parsed leniently so Torn's
/// occasional shape changes never crash the app.
struct PlayerProfile {
    var name: String = "Unknown"
    var playerID: Int?
    var rank: String = ""
    var level: Int = 0
    var age: Int = 0
    var gender: String = ""
    var role: String = ""
    var donator: Bool = false
    var signup: String = ""
    var statusText: String = ""
    var property: String = ""
    var jobTitle: String = ""
    var companyName: String = ""
    var factionName: String = ""
    var factionPosition: String = ""
    var spouseName: String = ""
    var lastAction: String = ""
    var awards: Int?
    var friends: Int?
    var enemies: Int?
    var karma: Int?
    var points: Int?
    var bars: [String: BarGauge] = [:]
    var educationCurrentID: Int?
    var educationTimeLeft: Int?
    var educationCompleted: [Int] = []
    /// Seconds (or unix timestamp — parsed leniently) of each cooldown.
    var drugCooldown: Int?
    var medicalCooldown: Int?
    var boosterCooldown: Int?
    /// Networth breakdown keyed by category ("total" included when present).
    var networth: [String: Double] = [:]
    var travel: TravelInfo?

    var isTraveling: Bool { travel?.destination != nil }

    var networthTotal: Double? {
        if let t = networth["total"] { return t }
        let categories = networth.filter { $0.key != "loans" }
        return categories.isEmpty ? nil : categories.values.reduce(0, +)
    }

    var educationName: String {
        guard let id = educationCurrentID, id >= 0 else { return "None" }
        return AppState.educationNames[id] ?? "Course #\(id)"
    }
}

// MARK: - Errors

enum TornAPIError: LocalizedError {
    case notConfigured
    case invalidKey
    case rateLimited
    case accessDenied(selection: String)
    case api(code: Int, message: String)
    case network(String)
    case badResponse

    var errorDescription: String? {
        switch self {
        case .notConfigured:
            return "No API key set. Add your Torn API key in Settings."
        case .invalidKey:
            return "Torn rejected this API key. Check it in Settings (error 1/2)."
        case .rateLimited:
            return "Too many Torn API requests. Wait a minute and try again (error 5)."
        case .accessDenied(let selection):
            return "Your API key can't read \"\(selection)\". Use a FULL ACCESS key — the app reads your whole profile (error 16)."
        case .api(let code, let message):
            return "Torn API error \(code): \(message)"
        case .network(let message):
            return "Network error: \(message)"
        case .badResponse:
            return "Unexpected response from the Torn API."
        }
    }
}
