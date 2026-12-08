import Foundation

// MARK: - Profit + schedule math (pure functions)

struct ItemProfit: Identifiable, Hashable {
    var id: String { country + "|" + item.name }
    let item: CatalogItem
    let country: String
    let marketValue: Int?

    /// Sale proceeds after the market fee.
    func netProceeds(feePercent: Double) -> Double? {
        guard let marketValue else { return nil }
        return Double(marketValue) * (1.0 - feePercent / 100.0)
    }

    func profitEach(feePercent: Double) -> Double? {
        guard let buy = item.buyPrice, let net = netProceeds(feePercent: feePercent) else { return nil }
        return net - Double(buy)
    }
}

struct CountryRank: Identifiable {
    var id: String { country.country }
    let country: CountryCatalog
    let oneWayMin: Double
    let roundTripMin: Double
    let load: [ItemProfit]
    let totalProfit: Double
    let cashNeeded: Double
    let profitPerHour: Double
}

enum FlightCalculator {

    /// One-way flight time in minutes for the player's speed setup.
    /// Note: Torn adds up to +/-3% variance in game, so treat these as approximate.
    static func oneWayMinutes(base: Int, travel: TravelClass, hasBook: Bool) -> Double {
        var minutes = Double(base) * travel.multiplier
        if hasBook { minutes *= 0.75 } // "Mailing Yourself Abroad" book ≈ -25%
        return minutes
    }

    static func roundTripMinutes(base: Int, travel: TravelClass, hasBook: Bool) -> Double {
        oneWayMinutes(base: base, travel: travel, hasBook: hasBook) * 2.0
    }

    static func profitTable(for country: CountryCatalog, market: [String: TornItem], feePercent: Double) -> [ItemProfit] {
        country.items.map { item in
            let live = lookup(item.name, in: market)
            return ItemProfit(item: item, country: country.country, marketValue: live?.market_value)
        }
    }

    /// Greedy "best load": fill every slot with the highest profit-per-item item
    /// — the way real runs work (e.g. 5x XANAX). When nothing turns a profit,
    /// show the distinct top items so the losses stay visible.
    static func bestLoad(for country: CountryCatalog, market: [String: TornItem], feePercent: Double, capacity: Int) -> [ItemProfit] {
        let table = profitTable(for: country, market: market, feePercent: feePercent)
        let sorted = table.sorted { a, b in
            (a.profitEach(feePercent: feePercent) ?? -1) > (b.profitEach(feePercent: feePercent) ?? -1)
        }
        let slots = max(1, capacity)
        if let best = sorted.first, (best.profitEach(feePercent: feePercent) ?? 0) > 0 {
            return Array(repeating: best, count: slots)
        }
        return Array(sorted.prefix(slots))
    }

    /// Group a slot-level load into "N x ITEM" display lines.
    static func groupedLoad(_ load: [ItemProfit]) -> [(item: ItemProfit, units: Int)] {
        var result: [(item: ItemProfit, units: Int)] = []
        for p in load {
            if let last = result.last, last.item.item.name == p.item.name {
                result[result.count - 1].units += 1
            } else {
                result.append((item: p, units: 1))
            }
        }
        return result
    }

    static func rankCountries(catalog: [CountryCatalog], market: [String: TornItem], settings: AppSettings) -> [CountryRank] {
        let ranks: [CountryRank] = catalog.map { country in
            let oneWay = oneWayMinutes(base: country.baseMinutes, travel: settings.travelClass, hasBook: settings.hasBook)
            let roundTrip = oneWay * 2.0
            let load = bestLoad(for: country, market: market, feePercent: settings.marketFeePercent, capacity: settings.capacity)
            let total = load.reduce(0.0) { sum, p in
                sum + max(0, p.profitEach(feePercent: settings.marketFeePercent) ?? 0)
            }
            let cash = load.reduce(0.0) { sum, p in sum + Double(p.item.buyPrice ?? 0) }
            let hours = max(roundTrip / 60.0, 0.01)
            return CountryRank(
                country: country,
                oneWayMin: oneWay,
                roundTripMin: roundTrip,
                load: load,
                totalProfit: total,
                cashNeeded: cash,
                profitPerHour: total / hours
            )
        }
        return ranks.sorted { $0.profitPerHour > $1.profitPerHour }
    }

    /// Name-based lookup with light normalization (Torn item names are stable,
    /// but guard against stray casing/whitespace in custom entries).
    static func lookup(_ name: String, in market: [String: TornItem]) -> TornItem? {
        if let exact = market[name] { return exact }
        let lowered = name.lowercased().trimmingCharacters(in: .whitespaces)
        return market.values.first { $0.name.lowercased().trimmingCharacters(in: .whitespaces) == lowered }
    }

    // MARK: Restock ticks
    // Torn shop restocks land on 15-minute ticks (city shops refill 1,000 units,
    // abroad shops ~2,500) once stock has been cleared out.

    static func nextQuarterHourTick(from date: Date = Date()) -> Date {
        let cal = Calendar.current
        let comps = cal.dateComponents([.minute, .second], from: date)
        let m = comps.minute ?? 0
        let s = comps.second ?? 0
        let secondsToTick = (15 - (m % 15)) * 60 - s
        return date.addingTimeInterval(TimeInterval(secondsToTick))
    }

    /// The quarter-hour (0/15/30/45) a date falls in — used for daily restock reminders.
    static func quarterHourMinute(of date: Date = Date()) -> Int {
        ((Calendar.current.component(.minute, from: date)) / 15) * 15
    }
}
