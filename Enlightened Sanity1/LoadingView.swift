import SwiftUI

// MARK: - LoadingView
// Pure SwiftUI replacement for the loading/intro sequence.
// LoadingScene.swift is preserved untouched — this view handles the UI layer only.

struct LoadingView: View {

    // MARK: - Callback
    var onComplete: () -> Void

    // MARK: - Animation States
    @State private var titleOpacity: Double = 0
    @State private var subTextOpacity: Double = 0
    @State private var subTextContent: String = ""
    @State private var disclaimerOpacity: Double = 0

    // Glow / heartbeat
    @State private var glowOpacity: Double = 0.08
    @State private var glowScale: CGFloat = 0.9

    // Particle dots
    @State private var particles: [ParticleDot] = []

    // MARK: - Constants
    private let subTexts = [
        "You Are Lost in Your Own Thoughts",
        "Find 3 Hearts to Regain Your Sanity"
    ]

    // MARK: - Body
    var body: some View {
        GeometryReader { geo in
            ZStack {
                // ── 1. Black Background ──────────────────────────────────
                Color.black.ignoresSafeArea()

                // ── 2. Background Particles ──────────────────────────────
                ForEach(particles) { dot in
                    Circle()
                        .fill(Color.white.opacity(dot.opacity))
                        .frame(width: dot.size, height: dot.size)
                        .position(dot.position)
                }

                // ── 3. Glow / Flashlight behind character ─────────────────
                RadialGradient(
                    gradient: Gradient(colors: [
                        Color.white.opacity(glowOpacity * 2.0),
                        Color.white.opacity(glowOpacity * 0.5),
                        Color.clear
                    ]),
                    center: .center,
                    startRadius: 0,
                    endRadius: 160
                )
                .frame(width: 320, height: 320)
                .scaleEffect(glowScale)
                .blendMode(.screen)
                .offset(x: -10, y: -geo.size.height * 0.07)

                // ── 4. Player Character ──────────────────────────────────
                Image("player_idle")
                    .resizable()
                    .interpolation(.none)
                    .scaledToFit()
                    .frame(width: 64, height: 64)        // native tile size × scale
                    .scaleEffect(2.5)
                    .offset(y: -geo.size.height * 0.07)  // slight upward offset

                // ── 5. Title ─────────────────────────────────────────────
                VStack(spacing: 12) {
                    Text("Enlightened Sanity")
                        .font(.custom("AvenirNext-Bold", size: 32))
                        .foregroundColor(.gray)
                        .opacity(titleOpacity)

                    // ── 6. Sub-text ─────────────────────────────────────
                    Text(subTextContent)
                        .font(.custom("AvenirNext-Regular", size: 16))
                        .foregroundColor(.white)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)
                        .opacity(subTextOpacity)
                }
                .offset(y: geo.size.height * 0.13)  // below character

                // ── 7. Disclaimer ─────────────────────────────────────────
                VStack {
                    Spacer()
                    Text("Disclaimer : For Better Quality, Please Use Earphones")
                        .font(.custom("AvenirNext-Bold", size: 12))
                        .foregroundColor(.red)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                        .opacity(disclaimerOpacity)
                        .padding(.bottom, 40)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .onAppear {
                spawnParticles(in: geo.size)
                startGlowAnimation()
                startSequence()
            }
        }
    }

    // MARK: - Glow Animation (Flicker + Pulse)
    private func startGlowAnimation() {
        // Slow pulse loop
        withAnimation(
            Animation
                .easeInOut(duration: 1.5)
                .repeatForever(autoreverses: true)
        ) {
            glowOpacity = 0.25
            glowScale = 1.1
        }

        // Flicker overlaid on pulse using DispatchQueue rapid toggles
        let flickerDelays: [Double] = [0.0, 0.1, 0.15, 0.25, 0.3, 2.0, 2.1, 2.15, 2.25, 2.3]
        for (i, delay) in flickerDelays.enumerated() {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [self] in
                withAnimation(.easeInOut(duration: 0.05)) {
                    glowOpacity = (i % 2 == 0) ? 0.04 : 0.22
                }
            }
        }
    }

    // MARK: - Text / Sequence Animation
    private func startSequence() {
        // Title fade in after 0s
        withAnimation(.easeIn(duration: 1.5)) {
            titleOpacity = 1.0
        }

        // Disclaimer fade in
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [self] in
            withAnimation(.easeIn(duration: 2.0)) {
                disclaimerOpacity = 1.0
            }
        }

        // First sub-text appears at 1.5s, fades out at 4s
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [self] in
            subTextContent = subTexts[0]
            withAnimation(.easeIn(duration: 1.0)) { subTextOpacity = 1.0 }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 4.0) { [self] in
            withAnimation(.easeOut(duration: 1.0)) { subTextOpacity = 0.0 }
        }

        // Second sub-text appears at 5s, stays visible
        DispatchQueue.main.asyncAfter(deadline: .now() + 5.2) { [self] in
            subTextContent = subTexts[1]
            withAnimation(.easeIn(duration: 1.0)) { subTextOpacity = 1.0 }
        }

        // Transition to game at 8.5s — matches original LoadingScene timing
        DispatchQueue.main.asyncAfter(deadline: .now() + 8.5) { [self] in
            onComplete()
        }
    }

    // MARK: - Particle Spawn
    private func spawnParticles(in size: CGSize) {
        particles = (0..<25).map { _ in
            ParticleDot(
                position: CGPoint(
                    x: CGFloat.random(in: 0...size.width),
                    y: CGFloat.random(in: 0...size.height)
                ),
                opacity: Double.random(in: 0.03...0.12),
                size: CGFloat.random(in: 1.5...4)
            )
        }
    }
}

// MARK: - ParticleDot Model
struct ParticleDot: Identifiable {
    let id = UUID()
    let position: CGPoint
    let opacity: Double
    let size: CGFloat
}
