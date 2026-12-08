import SwiftUI
import UserNotifications

struct SettingsView: View {
    @EnvironmentObject var state: AppState

    @State private var keyDraft = ""
    @State private var feeDraft = "5"
    @State private var notifStatus: UNAuthorizationStatus = .notDetermined
    @State private var confirmWipe = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    SecureField("16-CHARACTER TORN API KEY", text: $keyDraft)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                        .foregroundStyle(Color.mxGreen)
                    Button {
                        Task { await state.saveAndTestKey(keyDraft) }
                    } label: {
                        Text("> SAVE & TEST KEY")
                            .font(.mono(12, .bold))
                            .foregroundStyle(Color.black)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                            .background(Color.mxGreen, in: RoundedRectangle(cornerRadius: 6))
                    }
                    if let status = state.keyStatus {
                        Text(status)
                            .font(.mono(9))
                            .foregroundStyle(status.contains("OK") ? Color.mxGreen : Color.mxDanger)
                    }
                } header: {
                    TerminalHeader(text: "torn api key")
                } footer: {
                    Text("USE A FULL ACCESS KEY — THE CONSOLE READS YOUR ENTIRE PROFILE (BARS, NETWORTH, EDUCATION, COOLDOWN, POINTS). THE KEY IS STORED IN YOUR IPHONE'S KEYCHAIN AND SENT ONLY TO API.TORN.COM (COMMENT=FLIGHTPLANNER).")
                        .font(.mono(8))
                }

                Section {
                    Picker("SPEED CLASS", selection: $state.settings.travelClass) {
                        ForEach(TravelClass.allCases) { cls in
                            Text(cls.label).tag(cls)
                        }
                    }
                    .tint(Color.mxGreen)
                    Toggle("MAILING YOURSELF ABROAD BOOK (-25%)", isOn: $state.settings.hasBook)
                        .tint(Color.mxGreen)
                    Stepper("CARRY CAPACITY: \(state.settings.capacity)", value: $state.settings.capacity, in: 1...25)
                        .foregroundStyle(Color.mxGreen)
                    HStack {
                        Text("ITEM MARKET FEE")
                            .font(.mono(11))
                            .foregroundStyle(Color.mxGreen)
                        Spacer()
                        TextField("0", text: $feeDraft)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 55)
                            .foregroundStyle(Color.mxGreen)
                            .onChange(of: feeDraft) { newValue in
                                // Accept "0", "0.5", "5" — clamp to 0...100.
                                let cleaned = newValue.replacingOccurrences(of: ",", with: ".")
                                let value = Double(cleaned) ?? 0
                                state.settings.marketFeePercent = min(100, max(0, value))
                            }
                        Text("%").foregroundStyle(Color.mxGreenDim).font(.mono(11))
                    }
                } header: {
                    TerminalHeader(text: "travel setup")
                } footer: {
                    Text("0% IS VALID (NO FEE). TAP DONE ABOVE THE KEYBOARD WHEN FINISHED.")
                        .font(.mono(8))
                }

                Section {
                    Stepper("REMIND \(state.settings.leadMinutes) MIN BEFORE EVENTS", value: $state.settings.leadMinutes, in: 0...30)
                        .foregroundStyle(Color.mxGreen)
                    HStack {
                        Text("NOTIFICATIONS")
                            .font(.mono(11))
                            .foregroundStyle(Color.mxGreen)
                        Spacer()
                        Text(statusText)
                            .font(.mono(9))
                            .foregroundStyle(notifStatus == .denied ? Color.mxDanger : Color.mxGreenDim)
                    }
                    if notifStatus != .authorized {
                        Button("ENABLE NOTIFICATIONS") {
                            Task {
                                await NotificationManager.shared.requestAuth()
                                await refreshNotifStatus()
                            }
                        }
                        .font(.mono(11, .bold))
                        .foregroundStyle(Color.mxGreen)
                    }
                } header: {
                    TerminalHeader(text: "reminders")
                }

                Section {
                    Toggle("FACE ID ENTRY (AUTO-SCAN ON LAUNCH)", isOn: $state.settings.appLockEnabled)
                        .tint(Color.mxGreen)
                } header: {
                    TerminalHeader(text: "security")
                } footer: {
                    Text("FACE ID IS THE STANDARD WAY IN — THE SCAN FIRES AUTOMATICALLY ON EVERY LAUNCH AND EVERY RETURN FROM THE BACKGROUND (PASSCODE FALLBACK). ALL DATA STAYS ON THIS PHONE — KEYCHAIN + LOCAL FILES. NO CLOUD, NO ACCOUNTS, NO TELEMETRY.")
                        .font(.mono(8))
                }

                Section {
                    HStack {
                        Text("ITEMS IN CATALOG")
                            .font(.mono(11))
                            .foregroundStyle(Color.mxGreen)
                        Spacer()
                        Text("\(state.catalog.reduce(0) { $0 + $1.items.count }) ITEMS · \(state.catalog.count) COUNTRIES")
                            .font(.mono(9))
                            .foregroundStyle(Color.mxGreenDim)
                    }
                    HStack {
                        Text("MARKET PRICES")
                            .font(.mono(11))
                            .foregroundStyle(Color.mxGreen)
                        Spacer()
                        Text(state.marketLoadedAt.map { "LOADED " + formatDateTime($0) } ?? "NOT LOADED")
                            .font(.mono(9))
                            .foregroundStyle(Color.mxGreenDim)
                    }
                    Button("REFRESH MARKET PRICES NOW") {
                        Task { await state.refreshMarket() }
                    }
                    .font(.mono(11, .bold))
                    .foregroundStyle(Color.mxGreen)
                    Button("RESET CATALOG TO WIKI DEFAULTS") {
                        state.resetCatalog()
                    }
                    .font(.mono(11, .bold))
                    .foregroundStyle(Color.mxWarn)
                    Button("PURGE ALL LOCAL DATA", role: .destructive) {
                        confirmWipe = true
                    }
                    .font(.mono(11, .bold))
                } header: {
                    TerminalHeader(text: "data")
                } footer: {
                    Text("PRICE + NETWORTH HISTORY IS LOGGED LOCALLY FOR THE GRAPHS (CAPPED AT 150 SAMPLES PER ITEM). RESET CATALOG RESTORES THE 220+ WIKI ITEMS WITH DEFAULT PRICES. PURGING WIPES EVERYTHING INCLUDING THE API KEY.")
                        .font(.mono(8))
                }

                Section {
                    Text("FLIGHT//OS \(AppVersion.display) :: TORN FLIGHT & REMINDER CONSOLE\nUNOFFICIAL FAN TOOL. NOT AFFILIATED WITH TORN CITY.\nITEM + FLIGHT DATA: TORN WIKI / TRAVEL FEEDS (DEC 2026). RESTOCKS: 15-MIN TICKS.")
                        .font(.mono(8))
                        .foregroundStyle(Color.mxGreenDim)
                }
            }
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .matrixKeyboardToolbar()
            .background(Color.black.ignoresSafeArea())
            .navigationTitle("CONFIG")
            .confirmationDialog("PURGE ALL LOCAL DATA?", isPresented: $confirmWipe, titleVisibility: .visible) {
                Button("PURGE EVERYTHING", role: .destructive) {
                    state.clearAllData()
                    keyDraft = ""
                }
                Button("ABORT", role: .cancel) {}
            } message: {
                Text("THIS DELETES THE API KEY, CATALOG EDITS, TRIPS, REMINDERS AND HISTORY FROM THIS PHONE.")
            }
            .onAppear {
                keyDraft = KeychainStore.load() ?? ""
                if feeDraft == "5" {
                    let fee = state.settings.marketFeePercent
                    feeDraft = fee == fee.rounded() ? String(Int(fee)) : String(fee)
                }
                Task { await refreshNotifStatus() }
            }
        }
    }

    private var statusText: String {
        switch notifStatus {
        case .authorized, .provisional, .ephemeral: return "ONLINE"
        case .denied: return "OFFLINE — ENABLE IN IOS SETTINGS"
        default: return "NOT SET"
        }
    }

    private func refreshNotifStatus() async {
        notifStatus = await NotificationManager.shared.authorizationStatus()
    }
}
