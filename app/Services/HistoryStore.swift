import Foundation

// MARK: - Local history (prices + networth) for the graphs.
// Everything stays on the phone — no cloud, no accounts.

struct PricePoint: Codable, Identifiable, Hashable {
    var date: Date
    var value: Double
    var id: Date { date }
}

struct ItemPriceHistory: Codable, Hashable {
    var item: String
    var points: [PricePoint]
}

struct HistoryFile: Codable {
    var networth: [PricePoint] = []
    var items: [ItemPriceHistory] = []
}

final class HistoryStore {
    static let shared = HistoryStore()

    private let url: URL
    private(set) var data = HistoryFile()
    private let maxPoints = 150

    private init() {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        url = dir.appendingPathComponent("history.json")
        if let raw = try? Data(contentsOf: url),
           let decoded = try? JSONDecoder().decode(HistoryFile.self, from: raw) {
            data = decoded
        }
    }

    private func save() {
        try? JSONEncoder().encode(data).write(to: url)
    }

    /// Record one price snapshot for every tracked (catalog) item.
    func recordMarket(_ market: [String: TornItem], trackedNames: [String]) {
        let now = Date()
        for name in Set(trackedNames) {
            guard let item = FlightCalculator.lookup(name, in: market),
                  let value = item.market_value else { continue }
            let point = PricePoint(date: now, value: Double(value))
            if let idx = data.items.firstIndex(where: { $0.item == name }) {
                data.items[idx].points.append(point)
                if data.items[idx].points.count > maxPoints {
                    data.items[idx].points.removeFirst(data.items[idx].points.count - maxPoints)
                }
            } else {
                data.items.append(ItemPriceHistory(item: name, points: [point]))
            }
        }
        save()
    }

    func recordNetworth(_ total: Double) {
        let now = Date()
        if let last = data.networth.last, now.timeIntervalSince(last.date) < 600 {
            return // one sample per 10 minutes is plenty
        }
        data.networth.append(PricePoint(date: now, value: total))
        if data.networth.count > 200 {
            data.networth.removeFirst(data.networth.count - 200)
        }
        save()
    }

    func history(for item: String) -> [PricePoint] {
        data.items.first { $0.item == item }?.points ?? []
    }

    func clear() {
        data = HistoryFile()
        save()
    }
}
