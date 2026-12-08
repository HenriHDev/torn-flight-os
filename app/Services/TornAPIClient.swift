import Foundation

/// Thin async client for the Torn API (v1). All calls go straight from the
/// device to api.torn.com — there is no middleman server. Every request
/// carries `comment=FlightPlanner` so usage is auditable in your key log.
final class TornAPIClient {
    private let apiKey: String
    private static let base = "https://api.torn.com"
    /// Torn caches responses ~29 s and allows 100 calls/minute per user.
    private var lastRequestAt = Date.distantPast

    init(apiKey: String) {
        self.apiKey = apiKey
    }

    /// Every selection below is verified against the official Torn v1 docs.
    /// NOTE: there is no "points" selection — points come from the "money"
    /// selection. Torn rejects the WHOLE request if any selection name is
    /// wrong, so only confirmed names live here.
    static let profileSelections = ["profile", "travel", "bars", "networth", "education", "cooldowns", "money"]

    // MARK: - Public API

    /// Full account snapshot: identity, status, travel, bars, networth,
    /// education, cooldowns and points. Tries one combined call first; if the
    /// key is restricted and rejects a selection, falls back to small batches
    /// and merges whatever the key permits.
    func fullProfile() async throws -> PlayerProfile {
        do {
            let data = try await get(path: "/user/", selections: Self.profileSelections)
            return Self.parseProfile(data)
        } catch {
            let batches = [
                ["profile", "travel"],
                ["bars", "networth"],
                ["education", "cooldowns"],
                ["money"]
            ]
            var merged: [String: Any] = [:]
            var lastError: Error = error
            for batch in batches {
                do {
                    let part = try await get(path: "/user/", selections: batch)
                    merged.merge(part) { _, new in new }
                } catch let batchError {
                    lastError = batchError
                }
            }
            guard !merged.isEmpty else { throw lastError }
            return Self.parseProfile(merged)
        }
    }

    /// Lightweight ping used by "Save & test key" — proves the profile link
    /// actually works and shows who the key belongs to.
    func profilePing() async throws -> String {
        let data = try await get(path: "/user/", selections: ["profile"])
        let name = (data["name"] as? String) ?? "Unknown"
        let level = (data["level"] as? NSNumber)?.intValue ?? 0
        return "\(name) · LVL \(level)"
    }

    /// `torn/?selections=items` -> every item with live market value (public).
    func allItems() async throws -> [String: TornItem] {
        let data = try await get(path: "/torn/", selections: ["items"])
        guard let itemsData = data["items"] else { throw TornAPIError.badResponse }
        let reencoded = try JSONSerialization.data(withJSONObject: itemsData)
        return try JSONDecoder().decode([String: TornItem].self, from: reencoded)
    }

    /// `torn/?selections=education` -> course-id -> name map (best effort).
    func educationNames() async throws -> [Int: String] {
        let data = try await get(path: "/torn/", selections: ["education"])
        var map: [Int: String] = [:]
        if let edu = data["education"] {
            Self.collectNames(from: edu, into: &map)
        }
        return map
    }

    /// `key/?selections=info`. Torn returns `access_type` as the human label
    /// ("Full Access", "Custom", ...) and `access_level` as a NUMBER (0-4).
    func keyAccessLevel() async throws -> String {
        let data = try await get(path: "/key/", selections: ["info"])
        if let type = data["access_type"] as? String, !type.isEmpty {
            return type
        }
        if let level = Self.int(data["access_level"]) {
            switch level {
            case 0: return "Public Only"
            case 1: return "Minimal Access"
            case 2: return "Limited Access"
            case 3: return "Full Access"
            case 4: return "Custom"
            default: return "Level \(level)"
            }
        }
        return "Accepted"
    }

    // MARK: - Networking

    private func get(path: String, selections: [String]) async throws -> [String: Any] {
        // Gentle pacing so we never trip the rolling 100/min limit.
        let interval = Date().timeIntervalSince(lastRequestAt)
        if interval < 1.2 {
            try? await Task.sleep(nanoseconds: UInt64((1.2 - interval) * 1_000_000_000))
        }
        lastRequestAt = Date()

        var comps = URLComponents(string: Self.base + path)!
        comps.queryItems = [
            URLQueryItem(name: "selections", value: selections.joined(separator: ",")),
            URLQueryItem(name: "key", value: apiKey),
            URLQueryItem(name: "comment", value: "FlightPlanner")
        ]

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(from: comps.url!)
        } catch {
            throw TornAPIError.network(error.localizedDescription)
        }

        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw TornAPIError.badResponse
        }

        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw TornAPIError.badResponse
        }

        if let code = Self.int(json["code"]) {
            switch code {
            case 1, 2: throw TornAPIError.invalidKey
            case 5: throw TornAPIError.rateLimited
            case 16: throw TornAPIError.accessDenied(selection: selections.joined(separator: ","))
            default:
                throw TornAPIError.api(code: code, message: (json["error"] as? String) ?? "unknown")
            }
        }
        return json
    }

    // MARK: - Lenient parsing helpers

    private static func int(_ any: Any?) -> Int? {
        if let n = any as? NSNumber { return n.intValue }
        if let s = any as? String { return Int(s) }
        return nil
    }

    private static func dbl(_ any: Any?) -> Double? {
        if let n = any as? NSNumber { return n.doubleValue }
        if let s = any as? String { return Double(s) }
        return nil
    }

    private static func str(_ any: Any?) -> String? {
        any as? String
    }

    private static func date(_ unix: Int?) -> Date? {
        guard let u = unix, u > 0 else { return nil }
        return Date(timeIntervalSince1970: TimeInterval(u))
    }

    /// Cooldown values may be seconds remaining OR a unix timestamp — normalize
    /// to an absolute unix timestamp.
    private static func cooldownUnix(_ any: Any?) -> Int? {
        guard let v = int(any), v > 0 else { return nil }
        if v > 1_000_000_000 { return v }
        return Int(Date().addingTimeInterval(TimeInterval(v)).timeIntervalSince1970)
    }

    // MARK: - Profile parsing

    static func parseProfile(_ d: [String: Any]) -> PlayerProfile {
        var p = PlayerProfile()
        p.name = str(d["name"]) ?? "Unknown"
        p.playerID = int(d["player_id"])
        p.rank = str(d["rank"]) ?? ""
        p.level = int(d["level"]) ?? 0
        p.age = int(d["age"]) ?? 0
        p.gender = str(d["gender"]) ?? ""
        p.role = str(d["role"]) ?? ""
        p.donator = (int(d["donator"]) ?? 0) != 0
        p.signup = str(d["signup"]) ?? ""
        p.property = str(d["property"]) ?? ""
        p.awards = int(d["awards"])
        p.friends = int(d["friends"])
        p.enemies = int(d["enemies"])
        p.karma = int(d["karma"])

        if let status = d["status"] as? [String: Any] {
            p.statusText = str(status["description"]) ?? ""
        }
        if let job = d["job"] as? [String: Any] {
            p.jobTitle = str(job["position"]) ?? ""
            p.companyName = str(job["company_name"]) ?? ""
        }
        if let faction = d["faction"] as? [String: Any] {
            p.factionName = str(faction["faction_name"]) ?? ""
            p.factionPosition = str(faction["position"]) ?? ""
        }
        if let married = d["married"] as? [String: Any] {
            p.spouseName = str(married["spouse_name"]) ?? ""
        }
        if let last = d["last_action"] as? [String: Any] {
            p.lastAction = str(last["relative"]) ?? ""
        }

        // Bars: energy / nerve / happy / life. Field is "max" or "maximum"
        // depending on the endpoint era — accept both.
        if let bars = d["bars"] as? [String: Any] {
            for (key, value) in bars {
                guard let b = value as? [String: Any] else { continue }
                var gauge = BarGauge()
                gauge.current = int(b["current"]) ?? 0
                gauge.max = int(b["max"]) ?? int(b["maximum"]) ?? 100
                gauge.fulltime = date(int(b["fulltime"]))
                p.bars[key] = gauge
            }
        }

        // Points — there is no "points" user selection. Points arrive inside
        // the "money" selection; older shapes used top-level fields.
        if let dict = d["points"] as? [String: Any] {
            p.points = int(dict["points"]) ?? int(dict["amount"])
        } else if let n = int(d["points"]) {
            p.points = n
        }
        if p.points == nil, let money = d["money"] as? [String: Any] {
            p.points = int(money["points"])
        }

        // Education
        if let edu = d["education"] as? [String: Any] {
            p.educationCurrentID = int(edu["education_current"])
            p.educationTimeLeft = int(edu["education_timeleft"])
            if let completed = edu["education_completed"] as? [Any] {
                p.educationCompleted = completed.compactMap { int($0) }
            }
        }

        // Cooldowns — docs use "drug"/"medical"/"booster"; some eras used
        // "drug_cooldown" etc. Accept both, normalize to unix timestamps.
        if let cd = d["cooldowns"] as? [String: Any] {
            p.drugCooldown = cooldownUnix(cd["drug_cooldown"] ?? cd["drug"])
            p.medicalCooldown = cooldownUnix(cd["medical_cooldown"] ?? cd["medical"])
            p.boosterCooldown = cooldownUnix(cd["booster_cooldown"] ?? cd["booster"])
        }

        // Networth breakdown — take whatever categories arrive
        if let nw = d["networth"] as? [String: Any] {
            for (key, value) in nw {
                if let v = dbl(value) { p.networth[key] = v }
            }
        }

        // Travel — Torn returns a dict while flying, an empty array otherwise
        if let travel = d["travel"] as? [String: Any], !travel.isEmpty {
            var t = TravelInfo()
            t.destination = str(travel["destination"])
            t.departedAt = date(int(travel["departed"]))
            t.landsAt = date(int(travel["timestamp"]))
            t.fullTimeSeconds = int(travel["fulltime"])
            p.travel = t
        }
        return p
    }

    /// Recursively collect numeric-keyed { "name": ... } entries from the
    /// education tree.
    private static func collectNames(from any: Any, into map: inout [Int: String]) {
        if let dict = any as? [String: Any] {
            for (key, value) in dict {
                if let id = Int(key), let inner = value as? [String: Any], let name = inner["name"] as? String {
                    map[id] = name
                }
                collectNames(from: value, into: &map)
            }
        } else if let array = any as? [Any] {
            for value in array {
                collectNames(from: value, into: &map)
            }
        }
    }
}

// MARK: - Derived dates

extension PlayerProfile {
    var drugCooldownDate: Date? { Self.mxDate(drugCooldown) }
    var medicalCooldownDate: Date? { Self.mxDate(medicalCooldown) }
    var boosterCooldownDate: Date? { Self.mxDate(boosterCooldown) }

    var educationEndDate: Date? {
        guard let id = educationCurrentID, id >= 0, let t = educationTimeLeft, t > 0 else { return nil }
        return Date().addingTimeInterval(TimeInterval(t))
    }

    private static func mxDate(_ unix: Int?) -> Date? {
        guard let u = unix, u > 0 else { return nil }
        return Date(timeIntervalSince1970: TimeInterval(u))
    }
}
