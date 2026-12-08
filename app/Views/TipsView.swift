import SwiftUI

/// Hard-won Torn wisdom, delivered in the green text of the Matrix.
enum TipsData {
    static let tips: [(String, String)] = [
        ("China & UAE are the sweet spot",
         "Pandas, Peonies, Camels and Tribulus Omanense clear roughly $45k-$55k profit each. Best bang per suitcase slot for mid-game players."),
        ("Japan & South Africa = Xanax lanes",
         "Way more profit per item, but way more cash tied up. Bring a fat wallet — and stash it before you land home to avoid muggers."),
        ("Quick hops for low capital",
         "Mexico (24 min), Cayman (33 min) and Canada (39 min) have thin margins but fast cycles. Great when your bank is small."),
        ("Restocks land on 15-minute ticks",
         "When a shop sells out, it refills on the next quarter-hour tick: 1,000 units in the city, ~2,500 abroad. Watch the tick countdown."),
        ("Museum sets: do the math first",
         "A plushie or flower set trades for 10 points. Compare the full set cost against 10x the point price BEFORE collecting — points move."),
        ("Item market fees are real",
         "The item market takes 5% of every sale (15% if anonymous). Always subtract the fee from market value when estimating profit."),
        ("Stack your speed bonuses",
         "Airstrip cuts flight time 30%, WLT benefit 50%, Business Class 70%, the Mailing Yourself Abroad book ~25% (multiplies with the others)."),
        ("Flight times vary ±3%",
         "Torn randomizes flight duration up to 3%. Don't schedule anything to the second — leave a little buffer."),
        ("Suitcases live in Hawaii",
         "Base carry capacity is 5 items. Small/Medium/Large Suitcases (sold in Hawaii) add slots. Set your real capacity in CONFIG."),
        ("Tourism Day doubles capacity",
         "Around September 27 every year your carrying capacity doubles. Plan your biggest hauls for that window."),
        ("Cash on hand attracts muggers",
         "Flying with a wallet full of cash paints a target on you. Bank it before long trips — losing 10% to a mugger kills your margin."),
        ("Chain your drug cooldowns",
         "Arm the drug-cooldown watcher in ALERTS so you can pop your next Xanax the moment it is ready and keep the energy flowing."),
        ("Price history is your friend",
         "The app logs market values locally every refresh. Check an item's history graph before a big haul — sell into strength."),
        ("Networth graph tells a story",
         "The networth chart is logged locally on every sync. If it flattens, your flying routine needs a rethink."),
        ("Set education reminders",
         "Courses finish at odd hours. The education watcher pings you the moment your course completes so no study time is wasted."),
        ("Use a Full Access key — safely",
         "The app reads your whole profile (bars, networth, education, cooldowns). The key lives in your iPhone Keychain and only ever talks to api.torn.com."),
        ("The 7-day sideload dance",
         "Free Apple ID builds expire weekly. Keep AltServer on your computer and AltStore refreshes on shared Wi-Fi automatically."),
        ("Everything stays on this phone",
         "No cloud, no accounts, no telemetry. App Lock (Face ID) seals the console from prying eyes — enable it in CONFIG.")
    ]
}

struct TipsView: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    ForEach(Array(TipsData.tips.enumerated()), id: \.offset) { index, tip in
                        MatrixCard {
                            HStack(alignment: .top, spacing: 10) {
                                Text(String(format: "%02d", index + 1))
                                    .font(.mono(16, .bold))
                                    .foregroundStyle(Color.black)
                                    .frame(width: 34, height: 34)
                                    .background(Color.mxGreen, in: RoundedRectangle(cornerRadius: 6))
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(tip.0.uppercased())
                                        .font(.mono(12, .bold))
                                        .foregroundStyle(Color.mxGreen)
                                    Text(tip.1)
                                        .font(.mono(10))
                                        .foregroundStyle(Color.mxGreenDim)
                                }
                            }
                        }
                    }
                }
                .padding()
            }
            .background(Color.black.ignoresSafeArea())
            .navigationTitle("FIELD MANUAL")
        }
    }
}
