import SwiftUI

struct ProfileView: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        NavigationStack {
            ScrollView {
                if let p = state.profile {
                    VStack(spacing: 14) {
                        identityCard(p)
                        activityCard(p)
                        orgCard(p)
                        financeCard(p)
                        networthHistoryCard
                        networthBreakdownCard(p)
                        educationCard(p)
                        cooldownsCard(p)
                    }
                    .padding()
                } else {
                    Text("[ NO PROFILE DATA ]\nPULL THE LEVER IN STATUS OR CONFIG.")
                        .font(.mono(12))
                        .foregroundStyle(Color.mxGreenDim)
                        .multilineTextAlignment(.center)
                        .padding(60)
                }
            }
            .background(Color.black.ignoresSafeArea())
            .navigationTitle("OPERATOR FILE")
        }
    }

    // MARK: - Cards

    private func identityCard(_ p: PlayerProfile) -> some View {
        MatrixCard {
            TerminalHeader(text: "identity")
            Text(p.name.uppercased())
                .font(.mono(22, .bold))
                .foregroundStyle(Color.mxGreen)
                .glow(0.45)
            Text(p.rank.uppercased())
                .font(.mono(11))
                .foregroundStyle(Color.mxGreenDim)
            Divider().overlay(Color.mxFaint)
            VStack(alignment: .leading, spacing: 4) {
                infoRow("LEVEL", "\(p.level)")
                infoRow("AGE", "\(p.age) DAYS")
                infoRow("GENDER", p.gender.uppercased())
                infoRow("PLAYER ID", p.playerID.map { "\($0)" } ?? "—")
                infoRow("DONATOR", p.donator ? "YES" : "NO")
                infoRow("ROLE", p.role.uppercased())
                infoRow("SIGNED UP", p.signup.uppercased())
                infoRow("PROPERTY", p.property.uppercased())
            }
        }
    }

    private func activityCard(_ p: PlayerProfile) -> some View {
        MatrixCard {
            TerminalHeader(text: "activity")
            infoRow("STATUS", p.statusText.uppercased())
            infoRow("LAST ACTION", p.lastAction.uppercased())
            infoRow("AWARDS", p.awards.map { "\($0)" } ?? "—")
            infoRow("FRIENDS", p.friends.map { "\($0)" } ?? "—")
            infoRow("ENEMIES", p.enemies.map { "\($0)" } ?? "—")
            infoRow("KARMA", p.karma.map { "\($0)" } ?? "—")
        }
    }

    private func orgCard(_ p: PlayerProfile) -> some View {
        MatrixCard {
            TerminalHeader(text: "affiliations")
            infoRow("JOB", p.jobTitle.uppercased())
            infoRow("COMPANY", p.companyName.uppercased())
            infoRow("FACTION", p.factionName.uppercased())
            infoRow("FACTION ROLE", p.factionPosition.uppercased())
            infoRow("SPOUSE", p.spouseName.isEmpty ? "—" : p.spouseName.uppercased())
        }
    }

    private func financeCard(_ p: PlayerProfile) -> some View {
        MatrixCard {
            TerminalHeader(text: "finance")
            HStack(spacing: 8) {
                StatTile(title: "Networth", value: p.networthTotal.map { formatMoney($0) } ?? "—")
                StatTile(title: "Points", value: p.points.map { "\($0)" } ?? "—")
            }
        }
    }

    private var networthHistoryCard: some View {
        MatrixCard {
            TerminalHeader(text: "networth history // local log")
            HistoryChart(points: HistoryStore.shared.data.networth, label: "Networth")
        }
    }

    private func networthBreakdownCard(_ p: PlayerProfile) -> some View {
        let entries = p.networth
            .filter { $0.key != "total" && $0.value > 0 }
            .map { ($0.key, $0.value) }
        return MatrixCard {
            TerminalHeader(text: "networth breakdown")
            if entries.isEmpty {
                Text("NO BREAKDOWN DATA.")
                    .font(.mono(10))
                    .foregroundStyle(Color.mxGreenDim)
            } else {
                NetworthBreakdownChart(entries: entries)
            }
        }
    }

    private func educationCard(_ p: PlayerProfile) -> some View {
        MatrixCard {
            TerminalHeader(text: "education")
            infoRow("CURRENT", p.educationName.uppercased())
            if let end = p.educationEndDate, end > Date() {
                infoRow("COMPLETES IN", shortCountdown(until: end))
            } else {
                infoRow("COMPLETES IN", "—")
            }
            infoRow("COURSES DONE", "\(p.educationCompleted.count)")
        }
    }

    private func cooldownsCard(_ p: PlayerProfile) -> some View {
        MatrixCard {
            TerminalHeader(text: "cooldowns")
            cooldownLine("DRUG", p.drugCooldownDate)
            Divider().overlay(Color.mxFaint)
            cooldownLine("MEDICAL", p.medicalCooldownDate)
            Divider().overlay(Color.mxFaint)
            cooldownLine("BOOSTER", p.boosterCooldownDate)
        }
    }

    private func cooldownLine(_ label: String, _ date: Date?) -> some View {
        HStack {
            Text(label)
                .font(.mono(11, .bold))
                .foregroundStyle(Color.mxGreen)
            Spacer()
            if let date, date > Date() {
                Text(shortCountdown(until: date))
                    .font(.mono(11))
                    .foregroundStyle(Color.mxGreenDim)
                    .monospacedDigit()
            } else {
                Text("READY")
                    .font(.mono(11, .bold))
                    .foregroundStyle(Color.mxGreen)
            }
        }
    }

    private func infoRow(_ label: String, _ value: String) -> some View {
        HStack(alignment: .top) {
            Text(label)
                .font(.mono(9, .bold))
                .foregroundStyle(Color.mxGreenDim)
                .frame(width: 110, alignment: .leading)
            Text(value.isEmpty ? "—" : value)
                .font(.mono(9))
                .foregroundStyle(Color.mxGreen)
            Spacer()
        }
    }
}
