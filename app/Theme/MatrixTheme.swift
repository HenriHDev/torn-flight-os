import SwiftUI

// MARK: - Matrix theme

extension Color {
    /// Primary phosphor green (#00FF40)
    static let mxGreen = Color(red: 0.0, green: 1.0, blue: 0.25)
    /// Dimmer green for secondary text
    static let mxGreenDim = Color(red: 0.13, green: 0.72, blue: 0.27)
    /// Very faint green (grids, dividers)
    static let mxFaint = Color(red: 0.05, green: 0.32, blue: 0.12)
    /// Card background — near-black with a green cast
    static let mxCard = Color(red: 0.015, green: 0.09, blue: 0.04)
    static let mxWarn = Color(red: 1.0, green: 0.65, blue: 0.1)
    static let mxDanger = Color(red: 1.0, green: 0.25, blue: 0.25)
}

extension Font {
    static func mono(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }
}

struct GlowModifier: ViewModifier {
    var strength: Double = 0.5
    func body(content: Content) -> some View {
        content.shadow(color: .mxGreen.opacity(strength), radius: 3)
    }
}

extension View {
    func glow(_ strength: Double = 0.5) -> some View {
        modifier(GlowModifier(strength: strength))
    }
}

/// "> SECTION NAME" terminal-style header
struct TerminalHeader: View {
    let text: String
    var body: some View {
        Text("> " + text.uppercased())
            .font(.mono(11, .bold))
            .foregroundStyle(Color.mxGreenDim)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Blinking block cursor for that terminal feel
struct BlinkingCursor: View {
    @State private var on = true
    var body: some View {
        Text("\u{2588}")
            .font(.mono(13, .bold))
            .foregroundStyle(Color.mxGreen)
            .opacity(on ? 1 : 0.05)
            .onAppear {
                withAnimation(.easeInOut(duration: 0.55).repeatForever(autoreverses: true)) {
                    on = false
                }
            }
    }
}
