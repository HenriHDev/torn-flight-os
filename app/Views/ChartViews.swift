import SwiftUI
import Charts

// MARK: - Swift Charts, Matrix-styled

func shortCountry(_ name: String) -> String {
    switch name {
    case "United Arab Emirates": return "UAE"
    case "United Kingdom": return "UK"
    case "Cayman Islands": return "Cayman"
    case "South Africa": return "S.Africa"
    case "Switzerland": return "Switz."
    default: return name
    }
}

func prettyCategory(_ key: String) -> String {
    if key == "total" { return "Total" }
    return key
        .replacingOccurrences(of: "_", with: " ")
        .split(separator: " ")
        .map { $0.prefix(1).uppercased() + $0.dropFirst() }
        .joined(separator: " ")
}

/// Horizontal bars: profit per hour by destination.
struct ProfitBarChart: View {
    let ranks: [CountryRank]

    var body: some View {
        Chart(Array(ranks.prefix(8))) { rank in
            BarMark(
                x: .value("Profit/hr", max(0, rank.profitPerHour)),
                y: .value("Country", shortCountry(rank.country.country))
            )
            .foregroundStyle(Color.mxGreen.opacity(0.85))
            .cornerRadius(3)
        }
        .chartXAxis {
            AxisMarks { _ in
                AxisGridLine().foregroundStyle(Color.mxFaint.opacity(0.55))
                AxisTick().foregroundStyle(Color.mxGreenDim)
                AxisValueLabel().foregroundStyle(Color.mxGreenDim)
            }
        }
        .chartYAxis {
            AxisMarks { _ in
                AxisTick().foregroundStyle(Color.mxGreenDim)
                AxisValueLabel().foregroundStyle(Color.mxGreen)
            }
        }
        .frame(height: 220)
    }
}

/// Line + area history (market value or networth over time).
struct HistoryChart: View {
    let points: [PricePoint]
    var label: String = "Value"

    var body: some View {
        if points.count < 2 {
            Text("COLLECTING DATA... NEED 2+ SAMPLES.\nHISTORY BUILDS EVERY TIME THE APP REFRESHES.")
                .font(.mono(9))
                .foregroundStyle(Color.mxGreenDim)
                .frame(maxWidth: .infinity, minHeight: 120)
                .multilineTextAlignment(.center)
        } else {
            Chart(points) { point in
                LineMark(
                    x: .value("Date", point.date),
                    y: .value(label, point.value)
                )
                .foregroundStyle(Color.mxGreen)
                .interpolationMethod(.monotone)

                AreaMark(
                    x: .value("Date", point.date),
                    y: .value(label, point.value)
                )
                .foregroundStyle(Color.mxGreen.opacity(0.14))
                .interpolationMethod(.monotone)
            }
            .chartXAxis {
                AxisMarks(values: .automatic(desiredCount: 4)) { _ in
                    AxisGridLine().foregroundStyle(Color.mxFaint.opacity(0.45))
                    AxisTick().foregroundStyle(Color.mxGreenDim)
                    AxisValueLabel().foregroundStyle(Color.mxGreenDim)
                }
            }
            .chartYAxis {
                AxisMarks { _ in
                    AxisGridLine().foregroundStyle(Color.mxFaint.opacity(0.45))
                    AxisTick().foregroundStyle(Color.mxGreenDim)
                    AxisValueLabel().foregroundStyle(Color.mxGreenDim)
                }
            }
            .frame(height: 150)
        }
    }
}

/// Networth breakdown by category (horizontal bars).
struct NetworthBreakdownChart: View {
    let entries: [(String, Double)]

    var body: some View {
        Chart(Array(entries.sorted { $0.1 > $1.1 }.prefix(8)), id: \.0) { entry in
            BarMark(
                x: .value("Value", entry.1),
                y: .value("Category", prettyCategory(entry.0))
            )
            .foregroundStyle(Color.mxGreen.opacity(0.8))
            .cornerRadius(3)
        }
        .chartXAxis {
            AxisMarks { _ in
                AxisGridLine().foregroundStyle(Color.mxFaint.opacity(0.55))
                AxisTick().foregroundStyle(Color.mxGreenDim)
                AxisValueLabel().foregroundStyle(Color.mxGreenDim)
            }
        }
        .chartYAxis {
            AxisMarks { _ in
                AxisTick().foregroundStyle(Color.mxGreenDim)
                AxisValueLabel().foregroundStyle(Color.mxGreen)
            }
        }
        .frame(height: 220)
    }
}
