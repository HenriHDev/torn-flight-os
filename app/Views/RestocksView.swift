import SwiftUI

struct RestocksView: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Next 15-minute tick in")
                                .font(.subheadline)
                            Text("Shops refill on quarter-hour ticks")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        NextTickCountdown()
                            .font(.title2.bold())
                    }
                } footer: {
                    Text("Mechanic: when a shop sells out, it restocks on the next 15-minute tick (city shops refill 1,000 units, abroad shops ~2,500). Toggle items below to get a reminder at the next tick plus a daily repeat.")
                }

                ForEach(state.catalog) { country in
                    Section(country.country) {
                        ForEach(country.items) { item in
                            row(item, country: country.country)
                        }
                    }
                }
            }
            .navigationTitle("Restocks")
        }
    }

    private func row(_ item: CatalogItem, country: String) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(item.name)
                Text(item.type)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Toggle("Remind", isOn: reminderBinding(item.name))
                .labelsHidden()
        }
    }

    private func reminderBinding(_ name: String) -> Binding<Bool> {
        Binding(
            get: { state.settings.restockReminders[name] != nil },
            set: { enabled in
                if enabled {
                    let tick = FlightCalculator.nextQuarterHourTick()
                    let minute = Calendar.current.component(.minute, from: tick)
                    Task {
                        await state.setRestockReminder(itemName: name, minuteOfHour: minute)
                    }
                } else {
                    state.clearRestockReminder(itemName: name)
                }
            }
        )
    }
}
