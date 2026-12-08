import SwiftUI

struct AlertsView: View {
    @EnvironmentObject var state: AppState
    @State private var showAddReminder = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    tripsCard
                    cooldownsCard
                    educationCard
                    restockCard
                    customCard
                }
                .padding()
            }
            .background(Color.black.ignoresSafeArea())
            .navigationTitle("ALERT CENTER")
            .toolbar {
                Button {
                    showAddReminder = true
                } label: {
                    Image(systemName: "plus")
                        .foregroundStyle(Color.mxGreen)
                }
            }
            .sheet(isPresented: $showAddReminder) {
                AddReminderSheet()
            }
        }
    }

    // MARK: - Cards

    private var tripsCard: some View {
        MatrixCard {
            TerminalHeader(text: "trip reminders")
            if state.upcomingTrips.isEmpty {
                Text("NO SCHEDULED TRIPS. PLAN ONE FROM THE PLANNER TAB.")
                    .font(.mono(10))
                    .foregroundStyle(Color.mxGreenDim)
            } else {
                ForEach(state.upcomingTrips) { trip in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("FLY: \(trip.country.uppercased())")
                                .font(.mono(11, .bold))
                                .foregroundStyle(Color.mxGreen)
                            Text("DEPART \(formatDateTime(trip.departure)) · LAND \(formatTime(trip.landing))")
                                .font(.mono(8))
                                .foregroundStyle(Color.mxGreenDim)
                        }
                        Spacer()
                        CountdownChip(date: trip.departure)
                        Button {
                            state.removeTrip(id: trip.id)
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(Color.mxDanger)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
        }
    }

    private var cooldownsCard: some View {
        MatrixCard {
            TerminalHeader(text: "cooldown watchers")
            cooldownRow("drug", label: "DRUG (XANAX)")
            Divider().overlay(Color.mxFaint)
            cooldownRow("medical", label: "MEDICAL (MORPHINE)")
            Divider().overlay(Color.mxFaint)
            cooldownRow("booster", label: "BOOSTER")
        }
    }

    private func cooldownRow(_ key: String, label: String) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                    .font(.mono(11, .bold))
                    .foregroundStyle(Color.mxGreen)
                if let date = state.cooldownDate(for: key), date > Date() {
                    Text("READY IN " + shortCountdown(until: date))
                        .font(.mono(9))
                        .foregroundStyle(Color.mxGreenDim)
                        .monospacedDigit()
                } else {
                    Text("NO ACTIVE COOLDOWN")
                        .font(.mono(9))
                        .foregroundStyle(Color.mxGreenDim)
                }
            }
            Spacer()
            Toggle("", isOn: Binding(
                get: { state.settings.cooldownReminders.contains(key) },
                set: { _ in Task { await state.toggleCooldownReminder(key) } }
            ))
            .labelsHidden()
            .tint(Color.mxGreen)
        }
    }

    private var educationCard: some View {
        MatrixCard {
            TerminalHeader(text: "education")
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text((state.profile?.educationName ?? "—").uppercased())
                        .font(.mono(11, .bold))
                        .foregroundStyle(Color.mxGreen)
                    if let end = state.profile?.educationEndDate, end > Date() {
                        Text("COMPLETES IN " + shortCountdown(until: end))
                            .font(.mono(9))
                            .foregroundStyle(Color.mxGreenDim)
                            .monospacedDigit()
                    } else {
                        Text("NO COURSE RUNNING")
                            .font(.mono(9))
                            .foregroundStyle(Color.mxGreenDim)
                    }
                }
                Spacer()
                Toggle("", isOn: Binding(
                    get: { state.settings.educationReminderOn },
                    set: { on in Task { await state.setEducationReminder(on) } }
                ))
                .labelsHidden()
                .tint(Color.mxGreen)
            }
        }
    }

    private var restockCard: some View {
        MatrixCard {
            TerminalHeader(text: "restock watchers // 15-min ticks")
            if state.settings.restockReminders.isEmpty {
                Text("NONE ARMED. TOGGLE ITEMS FROM THE PLANNER OR RESTOCK LIST BELOW.")
                    .font(.mono(9))
                    .foregroundStyle(Color.mxGreenDim)
            } else {
                ForEach(state.settings.restockReminders.keys.sorted(), id: \.self) { name in
                    HStack {
                        Text(name.uppercased())
                            .font(.mono(10))
                            .foregroundStyle(Color.mxGreen)
                        Spacer()
                        Text("DAILY @ :\(String(format: "%02d", state.settings.restockReminders[name] ?? 0))")
                            .font(.mono(9))
                            .foregroundStyle(Color.mxGreenDim)
                        Button {
                            state.clearRestockReminder(itemName: name)
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(Color.mxDanger)
                        }
                    }
                }
                Divider().overlay(Color.mxFaint)
                Text("NEXT TICK IN")
                    .font(.mono(9))
                    .foregroundStyle(Color.mxGreenDim)
                    .frame(maxWidth: .infinity, alignment: .leading)
                NextTickCountdown()
                    .font(.mono(16, .bold))
            }
        }
    }

    private var customCard: some View {
        MatrixCard {
            TerminalHeader(text: "custom reminders")
            if state.customReminders.isEmpty {
                Text("NONE. TAP + TO CREATE YOUR OWN REMINDER.")
                    .font(.mono(10))
                    .foregroundStyle(Color.mxGreenDim)
            } else {
                ForEach(state.customReminders) { reminder in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(reminder.title.uppercased())
                                .font(.mono(11, .bold))
                                .foregroundStyle(Color.mxGreen)
                            Text("\(formatDateTime(reminder.fireAt)) · \(reminder.repeatRule.label.uppercased())")
                                .font(.mono(8))
                                .foregroundStyle(Color.mxGreenDim)
                        }
                        Spacer()
                        if reminder.repeatRule == .none {
                            CountdownChip(date: reminder.fireAt)
                        }
                        Button {
                            state.removeCustomReminder(id: reminder.id)
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(Color.mxDanger)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
        }
    }
}

// MARK: - Add custom reminder

struct AddReminderSheet: View {
    @EnvironmentObject var state: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var title = ""
    @State private var note = ""
    @State private var fireAt = Date().addingTimeInterval(3600)
    @State private var repeatRule = RepeatRule.none

    var body: some View {
        NavigationStack {
            Form {
                Section("REMINDER") {
                    TextField("Title (e.g. TAKE XANAX)", text: $title)
                        .foregroundStyle(Color.mxGreen)
                    TextField("Note (optional)", text: $note)
                        .foregroundStyle(Color.mxGreen)
                }
                Section("WHEN") {
                    DatePicker("Fire at", selection: $fireAt, in: Date.now...)
                        .foregroundStyle(Color.mxGreen)
                    Picker("Repeat", selection: $repeatRule) {
                        ForEach(RepeatRule.allCases) { rule in
                            Text(rule.label.uppercased()).tag(rule)
                        }
                    }
                    .tint(Color.mxGreen)
                }
                Section {
                    Button {
                        Task {
                            await state.addCustomReminder(CustomReminder(
                                title: title.isEmpty ? "REMINDER" : title,
                                note: note,
                                fireAt: fireAt,
                                repeatRule: repeatRule
                            ))
                            dismiss()
                        }
                    } label: {
                        Text("> ARM REMINDER")
                            .font(.mono(13, .bold))
                            .foregroundStyle(Color.black)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                            .background(Color.mxGreen, in: RoundedRectangle(cornerRadius: 6))
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.black.ignoresSafeArea())
            .navigationTitle("NEW REMINDER")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("CANCEL") { dismiss() }
                        .foregroundStyle(Color.mxGreen)
                }
            }
        }
    }
}
