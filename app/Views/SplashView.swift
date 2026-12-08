import SwiftUI

// MARK: - Splash screen (versioned Matrix boot sequence)

struct SplashView: View {
    @State private var bootStep = 0

    private let bootLines = [
        "> BOOT SEQUENCE OK",
        "> LOADING MARKET MATRIX...",
        "> SEALING LOCAL VAULT...",
        "> READY"
    ]

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
                let phase = (context.date.timeIntervalSinceReferenceDate
                    .truncatingRemainder(dividingBy: 2.4)) / 2.4
                ZStack {
                    VStack(spacing: 16) {
                        Text("FLIGHT//OS")
                            .font(.mono(46, .bold))
                            .foregroundStyle(Color.mxGreen)
                            .glow(0.9)

                        Text("TORN FLIGHT & REMINDER CONSOLE")
                            .font(.mono(11))
                            .foregroundStyle(Color.mxGreenDim)

                        Text("VERSION \(AppVersion.display) · BUILD \(AppVersion.build)")
                            .font(.mono(10, .bold))
                            .foregroundStyle(Color.mxGreen)
                            .monospacedDigit()

                        HStack(spacing: 6) {
                            Text(bootLines[min(bootStep, bootLines.count - 1)])
                                .font(.mono(10))
                                .foregroundStyle(Color.mxGreen)
                            BlinkingCursor()
                        }
                        .padding(.top, 10)
                    }

                    // Sweeping scan line
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color.mxGreen.opacity(0.8))
                        .frame(width: 320, height: 2)
                        .shadow(color: .mxGreen, radius: 8)
                        .offset(y: (phase - 0.5) * 420)
                }
            }
        }
        .task {
            for step in 1..<bootLines.count {
                try? await Task.sleep(nanoseconds: 550_000_000)
                bootStep = step
            }
        }
    }
}
