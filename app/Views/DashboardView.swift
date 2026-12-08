import SwiftUI

struct DashboardView: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    header
                    if !state.hasAPIKey {
                        setupCard
                    }
                    if let p = state.profile {
                        if p.isTraveling, let travel = p.travel {
                            flightCard(p, travel: travel)
                        } else {
                            groundCard(p)
                        }
                        barsCard(p)
                        tilesCard(p)
                    } else if state.hasAPIKey {
                        MatrixCard {
                            Text("NO PROFILE DATA — PULLING FROM TORN API...")
                                .font(.mono(11))
                                .foregroundStyle(Color.mxGreenDim)
                            Button("> REFRESH NOW") {
                                Task { await state.refresh() }
                            }
                            .font(.mono(13, .bold))
                            .foregroundStyle(Color.mxGreen)
                        }
                    }
                    alertsCard
                    topPickCard
                    tipCard
                }
                .padding()
            }
            .background(Color.black.ignoresSafeArea())
            .navigationTitle("FLIGHT//OS")
            .toolbar {
                Button {
                    Task { await state.refresh() }
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .foregroundStyle(Color.mxGreen)
                }
            }
            .task {
                await state.refresh()
                while !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: 90_000_000_000)
                    await state.refresh()
                }
            }
        }
    }

    // MARK: - Cards

    private var header: some View {
        HStack(spacing: 6) {
            (Text("> STATUS ").font(.mono(12, .bold)) + Text(":: ONLINE").font(.mono(12)))
                .foregroundStyle(Color.mxGreenDim)
            BlinkingCursor()
            Spacer()
            if state.isRefreshing {
                Text("SYNCING...").font(.mono(9)).foregroundStyle(Color.mxGreen)
            }
        }
    }

    private var setupCard: some View {
        MatrixCard {
            TerminalHeader(text: "setup required")
            Text("ADD YOUR TORN API KEY IN CONFIG TO BRING THE CONSOLE ONLINE.")
                .font(.mono(11))
                .foregroundStyle(Color.mxGreenDim)
        }
    }

    private func groundCard(_ p: PlayerProfile) -> some View {
        MatrixCard {
            TerminalHeader(text: "operator")
            Text(p.name.uppercased())
                .font(.mono(22, .bold))
                .foregroundStyle(Color.mxGreen)
                .glow(0.45)
            Text("\(p.rank.isEmpty ? "" : p.rank.uppercased() + " · ")LEVEL \(p.level) · \(p.statusText.uppercased())")
                .font(.mono(10))
                .foregroundStyle(Color.mxGreenDim)
            Divider().overlay(Color.mxFaint)
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("PROPERTY: \(p.property.isEmpty ? "—" : p.property.uppercased())")
                    Text("JOB: \(p.companyName.isEmpty ? "—" : p.companyName.uppercased())")
                    Text("FACTION: \(p.factionName.isEmpty ? "—" : p.factionName.uppercased())")
                }
                .font(.mono(9))
                .foregroundStyle(Color.mxGreenDim)
                Spacer()
            }
        }
    }

    private func flightCard(_ p: PlayerProfile, travel: TravelInfo) -> some View {
        MatrixCard {
            TerminalHeader(text: "in transit")
            Text("→ \(travel.destination?.uppercased() ?? "UNKNOWN")")
                .font(.mono(22, .bold))
                .foregroundStyle(Color.mxGreen)
                .glow(0.45)
            if let lands = travel.landsAt {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("LANDS IN").font(.mono(9, .bold)).foregroundStyle(Color.mxGreenDim)
                        CountdownText(target: lands)
                            .font(.mono(18, .bold))
                            .foregroundStyle(Color.mxGreen)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("TOUCHDOWN").font(.mono(9, .bold)).foregroundStyle(Color.mxGreenDim)
                        Text(formatDateTime(lands))
                            .font(.mono(14, .bold))
                            .foregroundStyle(Color.mxGreen)
                    }
                }
                if let departed = travel.departedAt, let full = travel.fullTimeSeconds, full > 0 {
                    let progress = min(1, max(0, Date().timeIntervalSince(departed) / Double(full)))
                    VStack(alignment: .leading, spacing: 4) {
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Color.mxFaint.opacity(0.45))
                                Capsule().fill(Color.mxGreen)
                                    .frame(width: max(6, geo.size.width * progress))
                                    .glow(0.35)
                            }
                        }
                        .frame(height: 7)
                        Text("\(Int(progress * 100))% OF \(formatDuration(minutes: Double(full) / 60)) COMPLETE")
                            .font(.mono(8))
                            .foregroundStyle(Color.mxGreenDim)
                    }
                }
            }
        }
    }

    private func barsCard(_ p: PlayerProfile) -> some View {
        MatrixCard {
            TerminalHeader(text: "vitals")
            let order = ["energy", "nerve", "happy", "life"]
            ForEach(order, id: \.self) { key in
                if let gauge = p.bars[key] {
                    MatrixGauge(title: key, gauge: gauge)
                }
            }
        }
    }

    private func tilesCard(_ p: PlayerProfile) -> some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                StatTile(title: "Networth", value: p.networthTotal.map { formatMoney($0) } ?? "—")
                StatTile(title: "Points", value: p.points.map { "\($0)" } ?? "—")
            }
            HStack(spacing: 8) {
                StatTile(title: "Age", value: "\(p.age)d")
                StatTile(title: "Next tick", value: "")
                    .overlay(NextTickCountdown().font(.mono(14, .bold)))
            }
        }
    }

    private var alertsCard: some View {
        MatrixCard {
            TerminalHeader(text: "upcoming alerts")
            let alerts = state.nextAlerts
            if alerts.isEmpty {
                Text("NO ACTIVE ALERTS. SCHEDULE TRIPS, RESTOCKS OR CUSTOM REMINDERS.")
                    .font(.mono(10))
                    .foregroundStyle(Color.mxGreenDim)
            } else {
                ForEach(alerts.prefix(4)) { alert in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(alert.title).font(.mono(11, .bold)).foregroundStyle(Color.mxGreen)
                            if !alert.subtitle.isEmpty {
                                Text(alert.subtitle).font(.mono(9)).foregroundStyle(Color.mxGreenDim)
                            }
                        }
                        Spacer()
                        CountdownChip(date: alert.date)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var topPickCard: some View {
        if let best = state.ranks.first {
            MatrixCard {
                TerminalHeader(text: "top pick right now")
                Text(best.country.country.uppercased())
                    .font(.mono(18, .bold))
                    .foregroundStyle(Color.mxGreen)
                    .glow(0.4)
                HStack(spacing: 8) {
                    StatTile(title: "Profit", value: formatMoney(best.totalProfit))
                    StatTile(title: "Per hour", value: formatMoney(best.profitPerHour))
                    StatTile(title: "One way", value: formatDuration(minutes: best.oneWayMin))
                }
                Text("LOAD: " + (best.load.map { $0.item.name }.joined(separator: ", ")).uppercased())
                    .font(.mono(9))
                    .foregroundStyle(Color.mxGreenDim)
            }
        }
    }

    private var tipCard: some View {
        MatrixCard {
            TerminalHeader(text: "hint of the hour")
            let tip = TipsData.tips[Calendar.current.component(.hour, from: Date()) % TipsData.tips.count]
            Text(tip.0.uppercased())
                .font(.mono(11, .bold))
                .foregroundStyle(Color.mxGreen)
            Text(tip.1)
                .font(.mono(10))
                .foregroundStyle(Color.mxGreenDim)
        }
    }
}
