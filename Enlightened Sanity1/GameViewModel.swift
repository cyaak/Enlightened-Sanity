import SwiftUI
import SpriteKit
import Combine

// MARK: - GameViewModel
// Observable bridge between SpriteKit scenes (GameScene / EndingScene) and SwiftUI overlays.
// All game LOGIC remains in SpriteKit. This class only carries UI display state.

class GameViewModel: ObservableObject {

    // MARK: - Score HUD
    @Published var heartsCollected: Int = 0
    let totalHearts: Int = 3

    // MARK: - Joystick Visual (SwiftUI renders; SpriteKit reads delta for movement)
    @Published var isJoystickActive: Bool = false
    @Published var joystickCenter: CGPoint = .zero      // UIKit screen coords
    @Published var joystickKnobOffset: CGSize = .zero   // pixel offset from center
    let joystickRadius: CGFloat = 50

    // MARK: - Ghost Proximity Red Overlay
    @Published var ghostOverlayAlpha: Double = 0.0      // 0 = transparent, 1 = full red

    // MARK: - Jumpscare Overlay
    @Published var jumpscareOpacity: Double = 0.0
    @Published var jumpscareScale: CGFloat = 1.0

    // MARK: - Hint Arrow
    @Published var showHintArrow: Bool = false
    @Published var hintArrowAngle: Double = 0           // radians, SpriteKit space

    // MARK: - Ending Scene
    @Published var showPlayAgainButton: Bool = false

    // Weak reference to EndingScene so SwiftUI button can trigger SpriteKit scene transition
    weak var endingScene: EndingScene?

    // MARK: - Play Again Action
    // Called by the SwiftUI "Play Again" button in GameView overlay.
    func playAgain() {
        showPlayAgainButton = false
        heartsCollected = 0
        ghostOverlayAlpha = 0
        jumpscareOpacity = 0
        jumpscareScale = 1.0
        showHintArrow = false
        isJoystickActive = false
        joystickKnobOffset = .zero
        endingScene?.handlePlayAgain()
    }
}
