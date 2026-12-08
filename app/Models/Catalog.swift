import Foundation

// MARK: - Item catalog (abroad shops)

struct CatalogItem: Codable, Identifiable, Hashable {
    var name: String
    var type: String
    /// Price to buy the item abroad. `nil` means "not sure — set it manually".
    var buyPrice: Int?
    var isCustom: Bool = false

    var id: String { name }
}

// Lenient decoding so starter JSON without optional fields still loads.
// (In an extension so the memberwise init stays available.)
extension CatalogItem {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = try c.decode(String.self, forKey: .name)
        type = try c.decodeIfPresent(String.self, forKey: .type) ?? "Other"
        buyPrice = try c.decodeIfPresent(Int.self, forKey: .buyPrice)
        isCustom = try c.decodeIfPresent(Bool.self, forKey: .isCustom) ?? false
    }
}

struct CountryCatalog: Codable, Identifiable, Hashable {
    var country: String
    var city: String
    /// One-way standard flight time in minutes (Torn wiki; in-game variance up to +/-3%).
    var baseMinutes: Int
    /// Standard one-way ticket cost.
    var ticketCost: Int
    var items: [CatalogItem]

    var id: String { country }
}

struct CatalogFile: Codable {
    var countries: [CountryCatalog]
}

// MARK: - Trip scheduling

struct TripSchedule: Codable, Identifiable, Hashable {
    var id: UUID = UUID()
    var country: String
    var city: String
    var departure: Date
    var landing: Date
    var returnLanding: Date
    var plannedItems: [String]
    var leadMinutes: Int
    var createdAt: Date = Date()
}

// MARK: - Custom reminders

enum RepeatRule: String, Codable, CaseIterable, Identifiable {
    case none, daily, weekly
    var id: String { rawValue }
    var label: String {
        switch self {
        case .none: return "Never"
        case .daily: return "Daily"
        case .weekly: return "Weekly"
        }
    }
}

struct CustomReminder: Codable, Identifiable, Hashable {
    var id: UUID = UUID()
    var title: String
    var note: String
    var fireAt: Date
    var repeatRule: RepeatRule = .none
    var createdAt: Date = Date()
}

// MARK: - App settings

enum TravelClass: String, CaseIterable, Codable, Identifiable {
    case standard
    case airstrip
    case wlt
    case business

    var id: String { rawValue }

    var label: String {
        switch self {
        case .standard: return "STANDARD"
        case .airstrip: return "AIRSTRIP (-30%)"
        case .wlt: return "WLT BENEFIT (-50%)"
        case .business: return "BUSINESS CLASS (-70%)"
        }
    }

    /// Multiplier applied to the standard one-way flight time.
    var multiplier: Double {
        switch self {
        case .standard: return 1.0
        case .airstrip: return 0.7
        case .wlt: return 0.5
        case .business: return 0.3
        }
    }
}

struct AppSettings: Codable {
    var travelClass: TravelClass = .standard
    /// "Mailing Yourself Abroad" book: reduces travel time by ~25%.
    var hasBook: Bool = false
    /// How many items you can bring back (base 5 + suitcases).
    var capacity: Int = 5
    /// Item market sale fee in percent (standard listing = 5%).
    var marketFeePercent: Double = 5.0
    /// Minutes before an event to fire the reminder.
    var leadMinutes: Int = 5
    /// item name -> minute-of-hour (0/15/30/45) for daily restock reminders
    var restockReminders: [String: Int] = [:]
    /// Cooldown keys ("drug", "medical", "booster") the user wants reminded about.
    var cooldownReminders: Set<String> = []
    /// Fire a reminder when education completes.
    var educationReminderOn: Bool = true
    /// Require Face ID / passcode on launch.
    var appLockEnabled: Bool = true
}
