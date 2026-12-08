import SwiftUI

struct ContentView: View {
    @EnvironmentObject var state: AppState
    @Environment(\.scenePhase) private var scenePhase
    @State private var showSplash = true

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            TabView {
                DashboardView()
                    .tabItem { Label("STATUS", systemImage: "waveform.path.ecg") }
                PlannerView()
                    .tabItem { Label("PLANNER", systemImage: "airplane") }
                AlertsView()
                    .tabItem { Label("ALERTS", systemImage: "bell.badge.fill") }
                ProfileView()
                    .tabItem { Label("PROFILE", systemImage: "person.text.rectangle.fill") }
                TipsView()
                    .tabItem { Label("TIPS", systemImage: "lightbulb.max.fill") }
                SettingsView()
                    .tabItem { Label("CONFIG", systemImage: "gearshape.fill") }
            }
            .tint(Color.mxGreen)

            // Privacy cover: hide everything in the app switcher
            if scenePhase != .active {
                Color.black.ignoresSafeArea()
                VStack(spacing: 12) {
                    Text("FLIGHT//OS")
                        .font(.mono(26, .bold))
                        .foregroundStyle(Color.mxGreen)
                        .glow()
                    Text("DATA SEALED")
                        .font(.mono(12))
                        .foregroundStyle(Color.mxGreenDim)
                }
            }

            // Biometric lock
            if state.isLocked {
                LockScreenView()
                    .transition(.opacity)
            }

            // Versioned Matrix splash — shows first on every cold launch
            if showSplash {
                SplashView()
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: state.isLocked)
        .animation(.easeInOut(duration: 0.15), value: scenePhase)
        .animation(.easeInOut(duration: 0.4), value: showSplash)
        .task {
            try? await Task.sleep(nanoseconds: 2_300_000_000)
            withAnimation(.easeInOut(duration: 0.4)) { showSplash = false }
        }
        .alert("SYSTEM MESSAGE", isPresented: Binding(
            get: { state.errorMessage != nil },
            set: { if !$0 { state.errorMessage = nil } }
        )) {
            Button("ACKNOWLEDGE", role: .cancel) {}
        } message: {
            Text(state.errorMessage ?? "")
        }
        .onChange(of: scenePhase) { phase in
            if phase == .background {
                state.lock()
            }
        }
    }
}

// MARK: - Lock screen (Face ID is the standard way in)

/// Glowing face-id glyph with a sweeping scan line.
struct FaceScanGlyph: View {
    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
            let phase = (context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 2.2)) / 2.2
            ZStack {
                Image(systemName: "faceid")
                    .font(.system(size: 88, weight: .thin))
                    .foregroundStyle(Color.mxGreen)
                    .glow(0.6)
                RoundedRectangle(cornerRadius: 2)
                    .fill(Color.mxGreen)
                    .frame(width: 96, height: 2)
                    .shadow(color: .mxGreen, radius: 7)
                    .offset(y: (phase - 0.5) * 130)
            }
            .frame(width: 150, height: 150)
        }
    }
}

struct LockScreenView: View {
    @EnvironmentObject var state: AppState
    @State private var pulse = true

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 20) {
                Text("FLIGHT//OS")
                    .font(.mono(34, .bold))
                    .foregroundStyle(Color.mxGreen)
                    .glow(0.8)
                Text("BIOMETRIC ACCESS CONTROL")
                    .font(.mono(11))
                    .foregroundStyle(Color.mxGreenDim)

                FaceScanGlyph()

                HStack(spacing: 6) {
                    Text(state.lockStatus)
                        .font(.mono(12, .bold))
                        .foregroundStyle(Color.mxGreen)
                    if state.lockStatus.contains("SCANNING") {
                        BlinkingCursor()
                    }
                }
                .opacity(pulse ? 1 : 0.45)
                .onAppear {
                    withAnimation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true)) {
                        pulse = false
                    }
                }

                Button {
                    state.authenticate()
                } label: {
                    Text("> SCAN FACE")
                        .font(.mono(16, .bold))
                        .foregroundStyle(Color.black)
                        .padding(.horizontal, 32)
                        .padding(.vertical, 14)
                        .background(Color.mxGreen, in: RoundedRectangle(cornerRadius: 8))
                }
                .glow(0.7)

                Button {
                    state.authenticateWithPasscode()
                } label: {
                    Text("USE DEVICE PASSCODE")
                        .font(.mono(10, .bold))
                        .foregroundStyle(Color.mxGreenDim)
                }

                Text("FACE ID IS THE STANDARD WAY IN.\nALL DATA STAYS ON THIS PHONE —\nENCRYPTED KEYCHAIN & LOCAL FILES.")
                    .font(.mono(9))
                    .foregroundStyle(Color.mxGreenDim)
                    .multilineTextAlignment(.center)
            }
            .padding()
        }
        .task {
            // The scan fires automatically the moment the lock appears.
            try? await Task.sleep(nanoseconds: 400_000_000)
            state.authenticate()
        }
    }
}
