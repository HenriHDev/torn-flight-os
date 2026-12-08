import SwiftUI

// MARK: - Formatting helpers

func formatMoney(_ value: Double) -> String {
    let formatter = NumberFormatter()
    formatter.numberStyle = .currency
    formatter.currencyCode = "USD"
    formatter.maximumFractionDigits = 0
    return formatter.string(from: NSNumber(value: value)) ?? "$\(Int(value))"
}

func formatMoney(_ value: Int) -> String {
    formatMoney(Double(value))
}

/// "2h 29m" / "24m" style duration from minutes.
func formatDuration(minutes: Double) -> String {
    let total = Int(minutes.rounded())
    if total >= 60 {
        return "\(total / 60)h \(total % 60)m"
    }
    return "\(total)m"
}

func formatDateTime(_ date: Date) -> String {
    let formatter = DateFormatter()
    formatter.dateFormat = "EEE HH:mm"
    return formatter.string(from: date)
}

func formatTime(_ date: Date) -> String {
    NotificationManager.time(date)
}

/// Compact live countdown like "2h 14m" / "09:32".
func shortCountdown(until date: Date) -> String {
    let seconds = Int(date.timeIntervalSinceNow)
    if seconds <= 0 { return "NOW" }
    if seconds >= 3600 {
        return "\(seconds / 3600)h \((seconds % 3600) / 60)m"
    }
    return String(format: "%02d:%02d", seconds / 60, seconds % 60)
}

// MARK: - Matrix building blocks

struct MatrixCard<Content: View>: View {
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Color.mxCard, in: RoundedRectangle(cornerRadius: 10))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(Color.mxFaint, lineWidth: 1)
        )
    }
}

struct StatTile: View {
    let title: String
    let value: String
    var accent: Color = .mxGreen

    var body: some View {
        VStack(spacing: 4) {
            Text(title.uppercased())
                .font(.mono(9, .bold))
                .foregroundStyle(Color.mxGreenDim)
            Text(value)
                .font(.mono(14, .bold))
                .foregroundStyle(accent)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(Color.mxCard, in: RoundedRectangle(cornerRadius: 8))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.mxFaint.opacity(0.7), lineWidth: 1)
        )
    }
}

struct CountdownText: View {
    let target: Date

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            Text(remaining(from: context.date))
                .monospacedDigit()
        }
    }

    private func remaining(from now: Date) -> String {
        let seconds = Int(target.timeIntervalSince(now))
        guard seconds > 0 else { return "00:00:00" }
        return String(format: "%02d:%02d:%02d", seconds / 3600, (seconds % 3600) / 60, seconds % 60)
    }
}

/// Countdown to the next 15-minute restock tick.
struct NextTickCountdown: View {
    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let tick = FlightCalculator.nextQuarterHourTick(from: context.date)
            let seconds = max(0, Int(tick.timeIntervalSince(context.date)))
            Text(String(format: "%02d:%02d", seconds / 60, seconds % 60))
                .monospacedDigit()
                .foregroundStyle(Color.mxGreen)
        }
    }
}

/// Energy / nerve / happy / life bar
struct MatrixGauge: View {
    let title: String
    let gauge: BarGauge

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(title.uppercased())
                    .font(.mono(9, .bold))
                    .foregroundStyle(Color.mxGreenDim)
                Spacer()
                Text("\(gauge.current)/\(gauge.max)")
                    .font(.mono(10, .bold))
                    .foregroundStyle(Color.mxGreen)
                    .monospacedDigit()
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.mxFaint.opacity(0.45))
                    Capsule()
                        .fill(Color.mxGreen)
                        .frame(width: max(6, geo.size.width * gauge.fraction))
                        .glow(0.35)
                }
            }
            .frame(height: 7)
            if let full = gauge.fulltime, full > Date() {
                Text("FULL IN \(shortCountdown(until: full))")
                    .font(.mono(8))
                    .foregroundStyle(Color.mxGreenDim)
                    .monospacedDigit()
            }
        }
    }
}

/// Small green countdown pill used across alerts.
struct CountdownChip: View {
    let date: Date
    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            Text(shortCountdown(until: date))
                .font(.mono(11, .bold))
                .foregroundStyle(Color.mxGreen)
                .monospacedDigit()
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Color.mxFaint.opacity(0.5), in: Capsule())
        }
    }
}

// MARK: - App version (shown on the splash screen)

enum AppVersion {
    static var display: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "2.1"
    }
    static var build: String {
        (Bundle.main.infoDictionary?["CFBundleVersion"] as? String) ?? "2"
    }
}

// MARK: - Keyboard management

extension UIApplication {
    func matrixEndEditing() {
        sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}

/// A DONE button above the keyboard so number pads can always be dismissed.
struct MatrixKeyboardToolbar: ViewModifier {
    func body(content: Content) -> some View {
        content
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("DONE") {
                        UIApplication.shared.matrixEndEditing()
                    }
                    .font(.mono(12, .bold))
                    .foregroundStyle(Color.mxGreen)
                }
            }
    }
}

extension View {
    func matrixKeyboardToolbar() -> some View { modifier(MatrixKeyboardToolbar()) }
}
