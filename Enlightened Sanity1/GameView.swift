import SwiftUI
import SpriteKit

// MARK: - GameView
// SwiftUI wrapper for SpriteKit GameScene.
// All game UI (score HUD, joystick, red overlay, hint arrow, jumpscare, play-again button)
// is rendered as SwiftUI overlays on top of SpriteView.

struct GameView: View {

    @StateObject private var viewModel = GameViewModel()

    // Scene created once; viewModel injected via onAppear to avoid initialization order issues
    @State private var gameScene: GameScene? = nil

    var body: some View {
        GeometryReader { geo in
            ZStack {

                // ── SpriteKit Game World ───────────────────────────────
                if let scene = gameScene {
                    SpriteView(scene: scene)
                        .ignoresSafeArea()
                }

                // ── Score HUD (top-left) ─────────────────────────────────────
                VStack {
                    HStack {
                        scoreHUD
                        Spacer()
                    }
                    .padding(.top, geo.safeAreaInsets.top + 20)
                    .padding(.leading, 20)
                    Spacer()
                }

                // ── Hint Arrow (center-relative offset) ───────────────
                hintArrow

                // ── Ghost Red Frame Overlay ─────────────────────────────
                redFrameOverlay(size: geo.size)

                // ── Joystick ───────────────────────────────────────────
                joystickView

                // ── Jumpscare Full-Screen Overlay ─────────────────────
                jumpscareOverlay

                // ── Play Again Button (EndingScene) ────────────────────
                playAgainOverlay(geo: geo)
            }
        }
        .ignoresSafeArea()
        .onAppear {
            let scene = GameScene()
            scene.size = UIScreen.main.bounds.size
            scene.scaleMode = .aspectFill
            scene.viewModel = viewModel
            gameScene = scene
        }
    }

    // MARK: - Score HUD
    @ViewBuilder
    private var scoreHUD: some View {
        HStack(spacing: 6) {
            Image("heart")
                .resizable()
                .interpolation(.none)
                .frame(width: 28, height: 28)
            Text("\(viewModel.heartsCollected)/\(viewModel.totalHearts)")
                .font(.custom("AvenirNext-Bold", size: 22))
                .foregroundColor(.white)
                .shadow(color: .black.opacity(0.8), radius: 4)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color.black.opacity(0.4))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    // MARK: - Hint Arrow
    @ViewBuilder
    private var hintArrow: some View {
        if viewModel.showHintArrow {
            let angle = viewModel.hintArrowAngle
            Image("arrow")
                .resizable()
                .renderingMode(.template)
                .foregroundColor(.red)
                .frame(width: 28, height: 28)
                // Offset in screen space (convert SpriteKit angle: flip Y)
                .offset(
                    x: CGFloat(cos(angle)) * 130,
                    y: CGFloat(-sin(angle)) * 130
                )
                // Rotate to point toward target (negate angle to match SwiftUI Y-down)
                .rotationEffect(.radians(-angle))
                .animation(.easeInOut(duration: 0.3), value: angle)
        }
    }

    // MARK: - Red Frame Overlay (Ghost Proximity)
    @ViewBuilder
    private func redFrameOverlay(size: CGSize) -> some View {
        let lineWidth: CGFloat = 40.0 + CGFloat(viewModel.ghostOverlayAlpha) * 60.0
        Rectangle()
            .stroke(Color.red, lineWidth: lineWidth)
            .blur(radius: 18)
            .opacity(viewModel.ghostOverlayAlpha)
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .animation(.linear(duration: 0.1), value: viewModel.ghostOverlayAlpha)
    }

    // MARK: - Joystick
    @ViewBuilder
    private var joystickView: some View {
        if viewModel.isJoystickActive {
            ZStack {
                // Base: fill + stroke as separate layers (stroke returns 'some View',
                // so fill must be applied to the Shape before stroking)
                Circle()
                    .fill(Color.white.opacity(0.12))
                    .overlay(Circle().stroke(Color.white.opacity(0.35), lineWidth: 2))
                    .frame(width: viewModel.joystickRadius * 2,
                           height: viewModel.joystickRadius * 2)

                // Knob
                Circle()
                    .fill(Color.white.opacity(0.55))
                    .frame(width: viewModel.joystickRadius,
                           height: viewModel.joystickRadius)
                    .offset(viewModel.joystickKnobOffset)
            }
            // Position joystick base at the touch-down point (UIKit screen coords)
            .position(viewModel.joystickCenter)
        }
    }

    // MARK: - Jumpscare
    @ViewBuilder
    private var jumpscareOverlay: some View {
        Image("weeping_angel")
            .resizable()
            .scaledToFit()
            .scaleEffect(viewModel.jumpscareScale)
            .opacity(viewModel.jumpscareOpacity)
            .ignoresSafeArea()
            .allowsHitTesting(false)
            // Animation modifiers replicate the original SKAction timings:
            // scale pops to 1.2 quickly, opacity fades out slowly
            .animation(.easeIn(duration: 0.1), value: viewModel.jumpscareScale)
            .animation(.easeOut(duration: 0.5), value: viewModel.jumpscareOpacity)
    }

    // MARK: - Play Again Button (Ending)
    @ViewBuilder
    private func playAgainOverlay(geo: GeometryProxy) -> some View {
        if viewModel.showPlayAgainButton {
            VStack {
                Spacer()
                Button(action: {
                    viewModel.playAgain()
                }) {
                    Text("[ Play Again ]")
                        .font(.custom("AvenirNext-Bold", size: 24))
                        .foregroundColor(.white)
                        .padding(.horizontal, 28)
                        .padding(.vertical, 14)
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(Color.white.opacity(0.15))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12)
                                        .stroke(Color.white.opacity(0.5), lineWidth: 1.5)
                                )
                        )
                        .shadow(color: .white.opacity(0.3), radius: 12)
                }
                .transition(.opacity.combined(with: .scale))
                .padding(.bottom, geo.safeAreaInsets.bottom + 50)
            }
            .animation(.easeIn(duration: 0.8), value: viewModel.showPlayAgainButton)
        }
    }
}
