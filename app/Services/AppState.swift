import Foundation
import SwiftUI
import LocalAuthentication

/// Central app state: settings, catalog, market prices, profile, reminders,
/// history, and the biometric lock. Everything persists locally on the phone.
@MainActor
final class AppState: ObservableObject {

    /// Course-id -> name map learned opportunistically from the API.
    nonisolated(unsafe) static var educationNames: [Int: String] = [:]

    @Published var settings: AppSettings {
        didSet { persistSettings() }
    }
    @Published var catalog: [CountryCatalog] = []
    @Published var trips: [TripSchedule] = []
    @Published var customReminders: [CustomReminder] = []
    @Published var market: [String: TornItem] = [:]
    @Published var marketLoadedAt: Date?
    @Published var profile: PlayerProfile?
    @Published var isRefreshing = false
    @Published var errorMessage: String?
    @Published var keyStatus: String?
    @Published var hasAPIKey = false
    @Published var isLocked = false
    @Published var lockStatus: String = "BIOMETRIC SCAN REQUIRED"

    // MARK: - Init / persistence

    init() {
        var loaded = AppSettings()
        if let data = UserDefaults.standard.data(forKey: "app_settings"),
           let decoded = try? JSONDecoder().decode(AppSettings.self, from: data) {
            loaded = decoded
        }
        settings = loaded
        isLocked = loaded.appLockEnabled

        if let data = UserDefaults.standard.data(forKey: "trips"),
           let decoded = try? JSONDecoder().decode([TripSchedule].self, from: data) {
            trips = decoded.sorted { $0.departure < $1.departure }
        }
        if let data = UserDefaults.standard.data(forKey: "custom_reminders"),
           let decoded = try? JSONDecoder().decode([CustomReminder].self, from: data) {
            customReminders = decoded.sorted { $0.fireAt < $1.fireAt }
        }

        hasAPIKey = KeychainStore.load() != nil
        loadCatalog()
        loadMarketCache()
    }

    private func persistSettings() {
        if let data = try? JSONEncoder().encode(settings) {
            UserDefaults.standard.set(data, forKey: "app_settings")
        }
    }

    private func persistTrips() {
        if let data = try? JSONEncoder().encode(trips) {
            UserDefaults.standard.set(data, forKey: "trips")
        }
    }

    private func persistCustomReminders() {
        if let data = try? JSONEncoder().encode(customReminders) {
            UserDefaults.standard.set(data, forKey: "custom_reminders")
        }
    }

    private var documentsURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    private var catalogURL: URL { documentsURL.appendingPathComponent("catalog.json") }
    private var marketCacheURL: URL { documentsURL.appendingPathComponent("market_cache.json") }

    // MARK: - App lock (Face ID is the standard way in)

    private var authContext: LAContext?

    /// Face ID fires automatically — no button press needed.
    func authenticate() {
        let context = LAContext()
        authContext = context // keep alive until the reply fires
        var evalError: NSError?
        if context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &evalError) {
            lockStatus = "SCANNING FACE..."
            context.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, localizedReason: "Unlock FlightOS with Face ID") { [weak self] success, authError in
                Task { @MainActor in
                    self?.authContext = nil
                    if success {
                        self?.isLocked = false
                    } else {
                        self?.lockStatus = Self.biometricMessage(authError) + " — TAP TO RETRY"
                    }
                }
            }
        } else {
            // Biometrics unavailable — say exactly why, then fall back.
            lockStatus = Self.biometricMessage(evalError) + " — USING PASSCODE"
            authenticateWithPasscode()
        }
    }

    /// Fallback entry: the device passcode.
    func authenticateWithPasscode() {
        let context = LAContext()
        authContext = context
        var error: NSError?
        if context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) {
            lockStatus = "ENTER DEVICE PASSCODE..."
            context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Unlock FlightOS with device passcode") { [weak self] success, _ in
                Task { @MainActor in
                    self?.authContext = nil
                    if success {
                        self?.isLocked = false
                    } else {
                        self?.lockStatus = "VERIFICATION FAILED — TRY AGAIN"
                    }
                }
            }
        } else {
            isLocked = false // device has no lock at all — don't lock the user out
        }
    }

    /// Translate LAError codes into plain Matrix-speak so the lock screen
    /// always tells the user what is really going on.
    private static func biometricMessage(_ error: Error?) -> String {
        guard let laError = error as? LAError else { return "BIOMETRICS UNAVAILABLE" }
        switch laError.code {
        case .biometryNotEnrolled:
            return "FACE ID NOT SET UP — ENROLL IN IOS SETTINGS"
        case .biometryLockout:
            return "FACE ID LOCKED OUT (TOO MANY TRIES)"
        case .biometryNotAvailable:
            return "NO FACE ID ON THIS DEVICE"
        case .passcodeNotSet:
            return "NO DEVICE PASSCODE SET IN IOS"
        case .userCancel, .appCancel, .systemCancel:
            return "SCAN CANCELLED"
        default:
            return "BIOMETRIC SCAN FAILED (CHECK IOS: FACE ID & PASSCODE)"
        }
    }

    func lock() {
        if settings.appLockEnabled {
            isLocked = true
            lockStatus = "BIOMETRIC SCAN REQUIRED"
        }
    }

    // MARK: - Catalog

    private var seedMarkerURL: URL { documentsURL.appendingPathComponent("catalog_seed.txt") }

    private func loadCatalog() {
        let saved: CatalogFile? = (try? Data(contentsOf: catalogURL)).flatMap { data in
            try? JSONDecoder().decode(CatalogFile.self, from: data)
        }
        let starter: CatalogFile? = Bundle.main.url(forResource: "starter_catalog", withExtension: "json")
            .flatMap { try? Data(contentsOf: $0) }
            .flatMap { data in try? JSONDecoder().decode(CatalogFile.self, from: data) }

        if let saved, !saved.countries.isEmpty, let starter {
            let savedTotal = saved.countries.reduce(0) { $0 + $1.items.count }
            let starterTotal = starter.countries.reduce(0) { $0 + $1.items.count }
            let marker = (try? String(contentsOf: seedMarkerURL, encoding: .utf8))?
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let untouched = (marker != nil && marker == String(savedTotal))
                || (marker == nil && savedTotal * 2 < starterTotal)
            if starterTotal > savedTotal, untouched {
                // Auto-upgrade a stale catalog (e.g. 21 -> 222 items) while
                // preserving edited buy prices and custom items.
                var upgraded = starter.countries
                for ci in upgraded.indices {
                    guard let old = saved.countries.first(where: { $0.country == upgraded[ci].country }) else { continue }
                    for ii in upgraded[ci].items.indices {
                        if let match = old.items.first(where: { $0.name == upgraded[ci].items[ii].name }) {
                            upgraded[ci].items[ii].buyPrice = match.buyPrice ?? upgraded[ci].items[ii].buyPrice
                            upgraded[ci].items[ii].type = match.type
                        }
                    }
                    let extras = old.items.filter { oldItem in
                        oldItem.isCustom && !upgraded[ci].items.contains { $0.name == oldItem.name }
                    }
                    upgraded[ci].items.append(contentsOf: extras)
                }
                catalog = upgraded
                saveCatalog()
                try? String(starterTotal).write(to: seedMarkerURL, atomically: true, encoding: .utf8)
                return
            }
            catalog = saved.countries
            return
        }
        if let saved, !saved.countries.isEmpty {
            catalog = saved.countries
            return
        }
        if let starter {
            catalog = starter.countries
            saveCatalog()
            try? String(starter.countries.reduce(0) { $0 + $1.items.count })
                .write(to: seedMarkerURL, atomically: true, encoding: .utf8)
        }
    }

    private func saveCatalog() {
        try? JSONEncoder().encode(CatalogFile(countries: catalog)).write(to: catalogURL)
    }

    func resetCatalog() {
        try? FileManager.default.removeItem(at: catalogURL)
        try? FileManager.default.removeItem(at: seedMarkerURL)
        loadCatalog()
        let items = catalog.reduce(0) { $0 + $1.items.count }
        if items >= 100 {
            errorMessage = "CATALOG RESET :: \(items) ITEMS ACROSS \(catalog.count) COUNTRIES LOADED."
        } else {
            errorMessage = "CATALOG RESET :: ONLY \(items) ITEMS LOADED — THIS BUILD HAS AN OLD CATALOG BAKED IN. INSTALL THE LATEST IPA (222 ITEMS), THEN RESET AGAIN."
        }
    }

    func addItem(country: String, name: String, type: String, buyPrice: Int?) {
        guard let idx = catalog.firstIndex(where: { $0.country == country }) else { return }
        let item = CatalogItem(name: name, type: type, buyPrice: buyPrice, isCustom: true)
        catalog[idx].items.removeAll { $0.name.lowercased() == name.lowercased() }
        catalog[idx].items.append(item)
        saveCatalog()
    }

    func updateItem(country: String, originalName: String, name: String, type: String, buyPrice: Int?) {
        guard let idx = catalog.firstIndex(where: { $0.country == country }) else { return }
        if let i = catalog[idx].items.firstIndex(where: { $0.name == originalName }) {
            catalog[idx].items[i].name = name
            catalog[idx].items[i].type = type
            catalog[idx].items[i].buyPrice = buyPrice
        }
        saveCatalog()
    }

    func deleteItem(country: String, itemName: String) {
        guard let idx = catalog.firstIndex(where: { $0.country == country }) else { return }
        catalog[idx].items.removeAll { $0.name == itemName }
        saveCatalog()
    }

    var trackedItemNames: [String] {
        catalog.flatMap { $0.items.map { $0.name } }
    }

    // MARK: - Market prices

    private struct MarketCache: Codable {
        var loadedAt: Date
        var items: [String: TornItem]
    }

    private func loadMarketCache() {
        if let data = try? Data(contentsOf: marketCacheURL),
           let cache = try? JSONDecoder().decode(MarketCache.self, from: data) {
            market = cache.items
            marketLoadedAt = cache.loadedAt
        }
    }

    private func saveMarketCache() {
        guard let loadedAt = marketLoadedAt else { return }
        try? JSONEncoder().encode(MarketCache(loadedAt: loadedAt, items: market)).write(to: marketCacheURL)
    }

    func refreshMarket() async {
        guard let key = KeychainStore.load() else {
            errorMessage = TornAPIError.notConfigured.errorDescription
            return
        }
        do {
            market = try await TornAPIClient(apiKey: key).allItems()
            marketLoadedAt = Date()
            saveMarketCache()
            HistoryStore.shared.recordMarket(market, trackedNames: trackedItemNames)
        } catch {
            // A cancelled request (view teardown / tab switch) is not a failure.
            if !Self.isCancellation(error) {
                self.errorMessage = Self.describe(error)
            }
        }
    }

    // MARK: - Account refresh

    /// `silent: true` = background auto-refresh — never nag the user with alerts.
    func refresh(silent: Bool = false) async {
        guard let key = KeychainStore.load() else {
            if !silent { errorMessage = TornAPIError.notConfigured.errorDescription }
            return
        }
        isRefreshing = true
        defer { isRefreshing = false }
        do {
            let client = TornAPIClient(apiKey: key)
            profile = try await client.fullProfile()
            if let total = profile?.networthTotal {
                HistoryStore.shared.recordNetworth(total)
            }
            if market.isEmpty || marketLoadedAt == nil || Date().timeIntervalSince(marketLoadedAt!) > 1800 {
                market = try await client.allItems()
                marketLoadedAt = Date()
                saveMarketCache()
                HistoryStore.shared.recordMarket(market, trackedNames: trackedItemNames)
            }
            if Self.educationNames.isEmpty {
                Self.educationNames = (try? await client.educationNames()) ?? [:]
            }
            rescheduleDynamicReminders()
        } catch {
            if !silent && !Self.isCancellation(error) {
                self.errorMessage = Self.describe(error)
            }
        }
    }

    // MARK: - API key

    func saveAPIKey(_ key: String) {
        KeychainStore.save(apiKey: key)
        hasAPIKey = true
    }

    func clearAPIKey() {
        KeychainStore.delete()
        hasAPIKey = false
        keyStatus = nil
        profile = nil
    }

    /// One-tap connect used from the home screen and CONFIG: cleans the key,
    /// stores it in the Keychain, tests it, and refreshes the dashboard.
    func saveAndTestKey(_ rawKey: String) async {
        let key = rawKey
            .components(separatedBy: .whitespacesAndNewlines)
            .joined()
        guard !key.isEmpty else {
            errorMessage = "Paste your Torn API key first (torn.com -> Preferences -> API). Your Torn password is never needed."
            return
        }
        saveAPIKey(key)
        await testKey(key)
        if keyStatus?.contains("KEY OK") == true {
            await refresh()
        }
    }

    func testKey(_ key: String) async {
        let client = TornAPIClient(apiKey: key)
        do {
            let level = try await client.keyAccessLevel()
            var line = "KEY OK :: ACCESS = \(level.uppercased())"
            do {
                let who = try await client.profilePing()
                line += "\nPROFILE LINK: OK :: \(who.uppercased())"
            } catch {
                line += "\nPROFILE LINK FAILED: \((error as? TornAPIError)?.errorDescription ?? error.localizedDescription)"
            }
            keyStatus = line
        } catch {
            keyStatus = Self.describe(error)
        }
    }

    /// A cancelled request (tab switch, view teardown, app backgrounding) is
    /// never a real failure — never surface it to the user.
    private static func isCancellation(_ error: Error) -> Bool {
        if error is CancellationError { return true }
        if let urlError = error as? URLError { return urlError.code == .cancelled }
        let nsError = error as NSError
        return nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled
    }

    private static func describe(_ error: Error) -> String {
        (error as? TornAPIError)?.errorDescription ?? error.localizedDescription
    }

    // MARK: - Trips

    var upcomingTrips: [TripSchedule] {
        trips.filter { $0.returnLanding > Date() }
    }

    func scheduleTrip(country: CountryCatalog, departure: Date, leadMinutes: Int) async {
        let oneWay = FlightCalculator.oneWayMinutes(
            base: country.baseMinutes,
            travel: settings.travelClass,
            hasBook: settings.hasBook
        )
        let landing = departure.addingTimeInterval(oneWay * 60)
        let returnLanding = landing.addingTimeInterval(oneWay * 60)
        let load = FlightCalculator.bestLoad(
            for: country,
            market: market,
            feePercent: settings.marketFeePercent,
            capacity: settings.capacity
        )
        let trip = TripSchedule(
            country: country.country,
            city: country.city,
            departure: departure,
            landing: landing,
            returnLanding: returnLanding,
            plannedItems: load.map { $0.item.name },
            leadMinutes: leadMinutes
        )
        trips.append(trip)
        trips.sort { $0.departure < $1.departure }
        persistTrips()
        await NotificationManager.shared.scheduleTrip(trip)
    }

    func removeTrip(id: UUID) {
        if let trip = trips.first(where: { $0.id == id }) {
            NotificationManager.shared.cancelTrip(trip)
        }
        trips.removeAll { $0.id == id }
        persistTrips()
    }

    // MARK: - Restock reminders

    func setRestockReminder(itemName: String, minuteOfHour: Int) async {
        settings.restockReminders[itemName] = minuteOfHour
        await NotificationManager.shared.scheduleRestock(
            name: itemName,
            minuteOfHour: minuteOfHour,
            at: FlightCalculator.nextQuarterHourTick()
        )
    }

    func clearRestockReminder(itemName: String) {
        settings.restockReminders.removeValue(forKey: itemName)
        NotificationManager.shared.cancelRestock(name: itemName)
    }

    // MARK: - Cooldown / education reminders

    func cooldownDate(for key: String) -> Date? {
        switch key {
        case "drug": return profile?.drugCooldownDate
        case "medical": return profile?.medicalCooldownDate
        case "booster": return profile?.boosterCooldownDate
        default: return nil
        }
    }

    func toggleCooldownReminder(_ key: String) async {
        if settings.cooldownReminders.contains(key) {
            settings.cooldownReminders.remove(key)
            NotificationManager.shared.cancelCooldown(key: key)
        } else {
            settings.cooldownReminders.insert(key)
            if let date = cooldownDate(for: key), date > Date() {
                await NotificationManager.shared.scheduleCooldown(key: key, label: key.capitalized, fireAt: date)
            } else {
                errorMessage = "No active \(key) cooldown right now. The reminder arms automatically once one starts."
            }
        }
    }

    func setEducationReminder(_ on: Bool) async {
        settings.educationReminderOn = on
        if on {
            if let end = profile?.educationEndDate, end > Date() {
                await NotificationManager.shared.scheduleEducation(fireAt: end, courseName: profile?.educationName ?? "Course")
            }
        } else {
            NotificationManager.shared.cancelEducation()
        }
    }

    /// Keep cooldown/education reminders in sync with the latest profile data.
    private func rescheduleDynamicReminders() {
        guard let p = profile else { return }
        if settings.educationReminderOn, let end = p.educationEndDate, end > Date() {
            Task { await NotificationManager.shared.scheduleEducation(fireAt: end, courseName: p.educationName) }
        }
        for key in settings.cooldownReminders {
            if let date = cooldownDate(for: key), date > Date() {
                Task { await NotificationManager.shared.scheduleCooldown(key: key, label: key.capitalized, fireAt: date) }
            }
        }
    }

    // MARK: - Custom reminders

    func addCustomReminder(_ reminder: CustomReminder) async {
        customReminders.append(reminder)
        customReminders.sort { $0.fireAt < $1.fireAt }
        persistCustomReminders()
        await NotificationManager.shared.scheduleCustom(reminder)
    }

    func removeCustomReminder(id: UUID) {
        if let reminder = customReminders.first(where: { $0.id == id }) {
            NotificationManager.shared.cancelCustom(reminder)
        }
        customReminders.removeAll { $0.id == id }
        persistCustomReminders()
    }

    // MARK: - Merged upcoming alerts (for the dashboard + alerts screen)

    struct UpcomingAlert: Identifiable {
        let id: String
        let date: Date
        let title: String
        let subtitle: String
    }

    var nextAlerts: [UpcomingAlert] {
        var list: [UpcomingAlert] = []
        for trip in upcomingTrips {
            list.append(.init(id: "trip-\(trip.id)", date: trip.departure, title: "FLY: \(trip.country)", subtitle: "Departure"))
        }
        for reminder in customReminders where reminder.fireAt > Date() {
            list.append(.init(id: "custom-\(reminder.id)", date: reminder.fireAt, title: reminder.title.uppercased(), subtitle: reminder.note))
        }
        if let p = profile {
            if settings.cooldownReminders.contains("drug"), let d = p.drugCooldownDate, d > Date() {
                list.append(.init(id: "cd-drug", date: d, title: "DRUG COOLDOWN", subtitle: "Xanax ready"))
            }
            if settings.cooldownReminders.contains("medical"), let d = p.medicalCooldownDate, d > Date() {
                list.append(.init(id: "cd-medical", date: d, title: "MEDICAL COOLDOWN", subtitle: "Morphine ready"))
            }
            if settings.cooldownReminders.contains("booster"), let d = p.boosterCooldownDate, d > Date() {
                list.append(.init(id: "cd-booster", date: d, title: "BOOSTER COOLDOWN", subtitle: "Booster ready"))
            }
            if settings.educationReminderOn, let d = p.educationEndDate, d > Date() {
                list.append(.init(id: "edu", date: d, title: "EDUCATION COMPLETE", subtitle: p.educationName))
            }
        }
        return list.sorted { $0.date < $1.date }
    }

    // MARK: - Nuclear option

    func clearAllData() {
        KeychainStore.delete()
        profile = nil
        hasAPIKey = false
        keyStatus = nil
        trips = []
        customReminders = []
        market = [:]
        marketLoadedAt = nil
        UserDefaults.standard.removeObject(forKey: "app_settings")
        UserDefaults.standard.removeObject(forKey: "trips")
        UserDefaults.standard.removeObject(forKey: "custom_reminders")
        try? FileManager.default.removeItem(at: catalogURL)
        try? FileManager.default.removeItem(at: marketCacheURL)
        HistoryStore.shared.clear()
        settings = AppSettings()
        loadCatalog()
    }

    // MARK: - Derived

    var ranks: [CountryRank] {
        FlightCalculator.rankCountries(catalog: catalog, market: market, settings: settings)
    }
}
