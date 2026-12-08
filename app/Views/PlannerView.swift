import SwiftUI

// MARK: - Planner (ranked destinations + chart)

struct PlannerView: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    if state.market.isEmpty {
                        emptyState
                    } else {
                        chartCard
                        rankList
                    }
                }
                .padding()
            }
            .background(Color.black.ignoresSafeArea())
            .navigationTitle("TRIP PLANNER")
        }
    }

    private var chartCard: some View {
        MatrixCard {
            TerminalHeader(text: "profit per hour // top destinations")
            ProfitBarChart(ranks: state.ranks)
            Text("FILLED TO YOUR \(state.settings.capacity)-ITEM CAPACITY · FEE \(Int(state.settings.marketFeePercent))% · \(state.settings.travelClass.label)")
                .font(.mono(8))
                .foregroundStyle(Color.mxGreenDim)
        }
    }

    private var rankList: some View {
        VStack(spacing: 8) {
            ForEach(Array(state.ranks.enumerated()), id: \.element.id) { index, rank in
                NavigationLink(destination: CountryDetailView(country: rank.country)) {
                    rankRow(rank, position: index + 1)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func rankRow(_ rank: CountryRank, position: Int) -> some View {
        HStack(spacing: 12) {
            Text(String(format: "%02d", position))
                .font(.mono(15, .bold))
                .foregroundStyle(position <= 3 ? Color.black : Color.mxGreen)
                .frame(width: 36, height: 36)
                .background(
                    RoundedRectangle(cornerRadius: 6)
                        .fill(position <= 3 ? Color.mxGreen : Color.mxCard)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(Color.mxFaint, lineWidth: 1)
                )
            VStack(alignment: .leading, spacing: 2) {
                Text(rank.country.country.uppercased())
                    .font(.mono(13, .bold))
                    .foregroundStyle(Color.mxGreen)
                Text("1-WAY \(formatDuration(minutes: rank.oneWayMin)) · RT \(formatDuration(minutes: rank.roundTripMin))")
                    .font(.mono(9))
                    .foregroundStyle(Color.mxGreenDim)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(formatMoney(rank.profitPerHour) + "/H")
                    .font(.mono(12, .bold))
                    .foregroundStyle(rank.profitPerHour > 0 ? Color.mxGreen : Color.mxGreenDim)
                Text(formatMoney(rank.totalProfit))
                    .font(.mono(9))
                    .foregroundStyle(Color.mxGreenDim)
            }
        }
        .padding(10)
        .background(Color.mxCard, in: RoundedRectangle(cornerRadius: 8))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.mxFaint.opacity(0.8), lineWidth: 1)
        )
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Text("[ NO MARKET DATA ]")
                .font(.mono(16, .bold))
                .foregroundStyle(Color.mxGreen)
            Text("LOAD LIVE PRICES FROM THE TORN API\nTO RANK DESTINATIONS BY PROFIT.")
                .font(.mono(11))
                .foregroundStyle(Color.mxGreenDim)
                .multilineTextAlignment(.center)
            Button("> LOAD MARKET PRICES") {
                Task { await state.refreshMarket() }
            }
            .font(.mono(13, .bold))
            .foregroundStyle(Color.black)
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
            .background(Color.mxGreen, in: RoundedRectangle(cornerRadius: 6))
            .glow(0.5)
        }
        .padding(50)
    }
}

// MARK: - Country detail

struct CountryDetailView: View {
    @EnvironmentObject var state: AppState
    let country: CountryCatalog

    @State private var showTripSheet = false
    @State private var detailItem: CatalogItem?
    @State private var showAddItem = false

    private var table: [ItemProfit] {
        FlightCalculator.profitTable(for: country, market: state.market, feePercent: state.settings.marketFeePercent)
            .sorted { a, b in
                (a.profitEach(feePercent: state.settings.marketFeePercent) ?? -1)
                    > (b.profitEach(feePercent: state.settings.marketFeePercent) ?? -1)
            }
    }

    private var bestLoad: [ItemProfit] {
        FlightCalculator.bestLoad(for: country, market: state.market, feePercent: state.settings.marketFeePercent, capacity: state.settings.capacity)
    }

    private var oneWay: Double {
        FlightCalculator.oneWayMinutes(base: country.baseMinutes, travel: state.settings.travelClass, hasBook: state.settings.hasBook)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                MatrixCard {
                    TerminalHeader(text: "flight profile")
                    HStack(spacing: 8) {
                        StatTile(title: "One way", value: "≈" + formatDuration(minutes: oneWay))
                        StatTile(title: "Round trip", value: "≈" + formatDuration(minutes: oneWay * 2))
                        StatTile(title: "Tickets", value: formatMoney(country.ticketCost * 2))
                    }
                    Text("\(country.country.uppercased()) · \(country.city.uppercased()) · BASE \(country.baseMinutes)MIN ±3%")
                        .font(.mono(9))
                        .foregroundStyle(Color.mxGreenDim)
                }

                MatrixCard {
                    TerminalHeader(text: "suggested load // \(state.settings.capacity) items")
                    ForEach(Array(FlightCalculator.groupedLoad(bestLoad).enumerated()), id: \.offset) { _, line in
                        profitRow(line.item, units: line.units)
                    }
                    Divider().overlay(Color.mxFaint)
                    HStack {
                        Text("ESTIMATED TOTAL").font(.mono(11, .bold)).foregroundStyle(Color.mxGreenDim)
                        Spacer()
                        Text(formatMoney(bestLoad.reduce(0.0) { $0 + max(0, $1.profitEach(feePercent: state.settings.marketFeePercent) ?? 0) }))
                            .font(.mono(14, .bold))
                            .foregroundStyle(Color.mxGreen)
                    }
                }

                MatrixCard {
                    TerminalHeader(text: "all items // tap to inspect")
                    ForEach(table) { p in
                        Button {
                            detailItem = p.item
                        } label: {
                            profitRow(p)
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button(role: .destructive) {
                                state.deleteItem(country: country.country, itemName: p.item.name)
                            } label: {
                                Label("Delete item", systemImage: "trash")
                            }
                        }
                    }
                    Button {
                        showAddItem = true
                    } label: {
                        Label("+ ADD ITEM TO \(country.country.uppercased())", systemImage: "plus")
                            .font(.mono(11, .bold))
                            .foregroundStyle(Color.mxGreen)
                    }
                }

                Button {
                    showTripSheet = true
                } label: {
                    Text("> PLAN TRIP + REMINDERS")
                        .font(.mono(15, .bold))
                        .foregroundStyle(Color.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Color.mxGreen, in: RoundedRectangle(cornerRadius: 8))
                }
                .glow(0.5)
            }
            .padding()
        }
        .background(Color.black.ignoresSafeArea())
        .navigationTitle(country.country.uppercased())
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showTripSheet) {
            TripPlannerSheet(country: country)
        }
        .sheet(isPresented: $showAddItem) {
            ItemDetailSheet(country: country.country, item: nil)
        }
        .sheet(item: $detailItem) { item in
            ItemDetailSheet(country: country.country, item: item)
        }
    }

    private func profitRow(_ p: ItemProfit, units: Int = 1) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(units > 1 ? "\(units)× \(p.item.name.uppercased())" : p.item.name.uppercased())
                    .font(.mono(11, .bold))
                    .foregroundStyle(Color.mxGreen)
                Text("\(p.item.type.uppercased())\(p.item.buyPrice == nil ? " · TAP TO SET BUY PRICE" : "")")
                    .font(.mono(8))
                    .foregroundStyle(p.item.buyPrice == nil ? Color.mxWarn : Color.mxGreenDim)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                if let profit = p.profitEach(feePercent: state.settings.marketFeePercent) {
                    Text((profit >= 0 ? "+ " : "- ") + formatMoney(abs(profit) * Double(units)))
                        .font(.mono(11, .bold))
                        .foregroundStyle(profit > 0 ? Color.mxGreen : Color.mxDanger)
                    if units > 1 {
                        Text("\(formatMoney(abs(profit))) EA")
                            .font(.mono(8))
                            .foregroundStyle(Color.mxGreenDim)
                    }
                } else {
                    Text("SET PRICE")
                        .font(.mono(9, .bold))
                        .foregroundStyle(Color.mxWarn)
                }
                Text("MKT " + (p.marketValue.map { formatMoney($0) } ?? "?"))
                    .font(.mono(8))
                    .foregroundStyle(Color.mxGreenDim)
            }
        }
        .padding(.vertical, 2)
    }
}

// MARK: - Trip planner sheet

struct TripPlannerSheet: View {
    @EnvironmentObject var state: AppState
    @Environment(\.dismiss) private var dismiss
    let country: CountryCatalog

    @State private var departure = Date().addingTimeInterval(120)
    @State private var lead = 5

    private var oneWay: Double {
        FlightCalculator.oneWayMinutes(base: country.baseMinutes, travel: state.settings.travelClass, hasBook: state.settings.hasBook)
    }

    private var plannedItems: [String] {
        FlightCalculator.groupedLoad(
            FlightCalculator.bestLoad(for: country, market: state.market, feePercent: state.settings.marketFeePercent, capacity: state.settings.capacity)
        ).map { "\($0.units)× \($0.item.item.name)" }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("DEPARTURE WINDOW") {
                    DatePicker("Depart at", selection: $departure, in: Date.now...)
                        .foregroundStyle(Color.mxGreen)
                    Stepper("Remind me \(lead) min before", value: $lead, in: 0...30)
                        .foregroundStyle(Color.mxGreen)
                }
                Section("COMPUTED SCHEDULE") {
                    LabeledContent("Land abroad") {
                        Text(formatDateTime(departure.addingTimeInterval(oneWay * 60)))
                    }
                    LabeledContent("Land home") {
                        Text(formatDateTime(departure.addingTimeInterval(oneWay * 120)))
                    }
                    LabeledContent("Round trip") {
                        Text("≈ " + formatDuration(minutes: oneWay * 2))
                    }
                }
                Section("PLANNED BUYS") {
                    Text(plannedItems.isEmpty ? "LOAD MARKET PRICES FIRST" : plannedItems.joined(separator: ", ").uppercased())
                        .font(.mono(10))
                }
                Section {
                    Button {
                        let dep = departure
                        let l = lead
                        Task {
                            await state.scheduleTrip(country: country, departure: dep, leadMinutes: l)
                            dismiss()
                        }
                    } label: {
                        Text("> SCHEDULE TRIP + REMINDERS")
                            .font(.mono(13, .bold))
                            .foregroundStyle(Color.black)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                            .background(Color.mxGreen, in: RoundedRectangle(cornerRadius: 6))
                    }
                } footer: {
                    Text("3 LOCAL NOTIFICATIONS: TIME TO FLY / LANDING ABROAD / LANDING HOME. NO INTERNET NEEDED FOR REMINDERS.")
                        .font(.mono(8))
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.black.ignoresSafeArea())
            .navigationTitle("PLAN: \(country.country.uppercased())")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("CANCEL") { dismiss() }
                        .foregroundStyle(Color.mxGreen)
                }
            }
            .onAppear { lead = state.settings.leadMinutes }
        }
    }
}

// MARK: - Item detail sheet (price graph + editor)

struct ItemDetailSheet: View {
    @EnvironmentObject var state: AppState
    @Environment(\.dismiss) private var dismiss

    let country: String
    /// `nil` = adding a new item.
    let item: CatalogItem?

    @State private var name = ""
    @State private var type = "Other"
    @State private var priceText = ""

    private var livePrice: Int? {
        FlightCalculator.lookup(name, in: state.market)?.market_value
    }

    private var profitEach: Double? {
        guard let buy = Int(priceText.trimmingCharacters(in: .whitespaces)),
              let market = livePrice else { return nil }
        return Double(market) * (1 - state.settings.marketFeePercent / 100) - Double(buy)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("LIVE MARKET") {
                    LabeledContent("Market value") {
                        Text(livePrice.map { formatMoney($0) } ?? "—")
                            .foregroundStyle(Color.mxGreen)
                    }
                    if let profit = profitEach {
                        LabeledContent("Est. profit each") {
                            Text((profit >= 0 ? "+ " : "") + formatMoney(profit))
                                .foregroundStyle(profit >= 0 ? Color.mxGreen : Color.mxDanger)
                        }
                    }
                }

                if item != nil {
                    Section("PRICE HISTORY (LOCAL)") {
                        HistoryChart(points: HistoryStore.shared.history(for: item?.name ?? ""), label: "Market value")
                            .listRowBackground(Color.clear)
                    }
                }

                Section {
                    TextField("Name (exact Torn item name)", text: $name)
                        .autocorrectionDisabled()
                        .foregroundStyle(Color.mxGreen)
                    TextField("Type", text: $type)
                        .foregroundStyle(Color.mxGreen)
                    TextField("Abroad buy price", text: $priceText)
                        .keyboardType(.numberPad)
                        .foregroundStyle(Color.mxGreen)
                } header: {
                    Text("EDIT")
                } footer: {
                    Text("UNPRICED ITEMS ARE SKIPPED BY THE LOAD OPTIMIZER — SET A BUY PRICE TO INCLUDE THEM IN PROFIT RANKINGS. TAP DONE ABOVE THE KEYBOARD WHEN FINISHED.")
                        .font(.mono(8))
                }

                Section {
                    Button {
                        let price = Int(priceText.trimmingCharacters(in: .whitespaces))
                        if let item {
                            state.updateItem(country: country, originalName: item.name, name: name, type: type, buyPrice: price)
                        } else {
                            state.addItem(country: country, name: name, type: type, buyPrice: price)
                        }
                        dismiss()
                    } label: {
                        Text("> SAVE")
                            .font(.mono(13, .bold))
                            .foregroundStyle(Color.black)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                            .background(Color.mxGreen, in: RoundedRectangle(cornerRadius: 6))
                    }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .matrixKeyboardToolbar()
            .background(Color.black.ignoresSafeArea())
            .navigationTitle(item == nil ? "ADD ITEM" : item!.name.uppercased())
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("CANCEL") { dismiss() }
                        .foregroundStyle(Color.mxGreen)
                }
            }
            .onAppear {
                if let item {
                    name = item.name
                    type = item.type
                    priceText = item.buyPrice.map { String($0) } ?? ""
                }
            }
        }
    }
}
