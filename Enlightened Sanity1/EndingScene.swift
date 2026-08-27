import SpriteKit
import GameplayKit

class EndingScene: SKScene {
    
    // MARK: - PROPERTIES
    var player: SKSpriteNode!
    var freedomBackground: SKSpriteNode!
    var cinematicContainer: SKNode!
    // playAgainButton is now a SwiftUI Button overlay in GameView — no SKLabelNode needed.

    // SwiftUI bridge — set by GameScene.goToEndingScene() before presenting
    var viewModel: GameViewModel!

    var isCinematicPlaying = true
    var walkFrames: [SKTexture] = []
    
    var moveArea: CGRect = .zero

    // MARK: - LIFECYCLE
    override func didMove(to view: SKView) {
        anchorPoint = CGPoint(x: 0.5, y: 0.5)
        backgroundColor = .black
        
        moveArea = CGRect(x: -size.width/2 + 100,
                          y: -size.height/2 + 150,
                          width: size.width - 200,
                          height: size.height - 300)
        
        setupFreedomMap()
        setupPlayer()
        loadAnimations()
        
        // Register self so the SwiftUI Play Again button can call handlePlayAgain()
        viewModel.endingScene = self
        viewModel.showPlayAgainButton = false

        startCinematic()
    }
    
    // MARK: - CINEMATIC (Frame 1-5) — unchanged
    func startCinematic() {
        isCinematicPlaying = true
        cinematicContainer = SKNode()
        cinematicContainer.zPosition = 1000
        addChild(cinematicContainer)
        
        let f1 = SKSpriteNode(imageNamed: "ending_scene_1")
        f1.size = self.size
        f1.zPosition = 1
        cinematicContainer.addChild(f1)
        
        let others = ["ending_scene_2", "ending_scene_3", "ending_scene_4", "ending_scene_5"]
        var actions: [SKAction] = [SKAction.wait(forDuration: 1.0)]
        
        for (i, name) in others.enumerated() {
            actions.append(SKAction.run {
                let node = SKSpriteNode(imageNamed: name)
                node.size = self.size
                node.alpha = 0
                node.zPosition = CGFloat(i + 2)
                self.cinematicContainer.addChild(node)
                node.run(SKAction.fadeIn(withDuration: 1.0))
            })
            
            if name == "ending_scene_5" {
                actions.append(SKAction.wait(forDuration: 4.0))
            } else {
                actions.append(SKAction.wait(forDuration: 1.5))
            }
        }
        
        actions.append(SKAction.run {
            self.freedomBackground.run(SKAction.fadeIn(withDuration: 0.8))
            self.cinematicContainer.run(SKAction.fadeOut(withDuration: 1.0)) {
                self.cinematicContainer.removeFromParent()
                self.isCinematicPlaying = false
                // Show Play Again via SwiftUI overlay instead of SKLabelNode
                self.viewModel.showPlayAgainButton = true
                self.makeNextMove()
            }
        })
        
        run(SKAction.sequence(actions))
    }
    
    // MARK: - SMOOTH MOVEMENT LOGIC — unchanged
    func makeNextMove() {
        player.removeAllActions()
        
        let rx = CGFloat.random(in: moveArea.minX...moveArea.maxX)
        let ry = CGFloat.random(in: moveArea.minY...moveArea.maxY)
        let target = CGPoint(x: rx, y: ry)
        
        let dist = sqrt(pow(target.x - player.position.x, 2) + pow(target.y - player.position.y, 2))
        let duration = TimeInterval(dist / 60.0)
        
        player.xScale = target.x > player.position.x ? abs(player.xScale) : -abs(player.xScale)
        
        let walk = SKAction.repeatForever(SKAction.animate(with: walkFrames, timePerFrame: 0.15))
        player.run(walk, withKey: "anim_walk")
        
        let move = SKAction.move(to: target, duration: duration)
        move.timingMode = .easeInEaseOut
        
        player.run(move) { [weak self] in
            self?.player.removeAction(forKey: "anim_walk")
            self?.player.texture = self?.walkFrames[0]
            
            let wait = SKAction.wait(forDuration: Double.random(in: 1.0...1.25))
            self?.run(wait) {
                self?.makeNextMove()
            }
        }
    }
    
    // MARK: - HELPERS — unchanged
    func setupFreedomMap() {
        freedomBackground = SKSpriteNode(imageNamed: "freedom")
        freedomBackground.size = self.size
        freedomBackground.position = .zero
        freedomBackground.zPosition = -10
        freedomBackground.alpha = 0
        addChild(freedomBackground)
    }
    
    func setupPlayer() {
        player = SKSpriteNode(texture: SKTexture(imageNamed: "player_walk_1"))
        player.setScale(3.0)
        player.position = .zero
        player.zPosition = 10
        addChild(player)
    }
    
    func loadAnimations() {
        walkFrames = [SKTexture(imageNamed: "player_walk_1"), SKTexture(imageNamed: "player_walk_2")]
    }

    // MARK: - PLAY AGAIN (called by SwiftUI button via viewModel.playAgain())
    // Replicates the original touchesBegan "btn" tap logic.
    func handlePlayAgain() {
        let scene = GameScene(size: self.size)
        scene.scaleMode = self.scaleMode
        // Reuse the SAME viewModel so GameView's @StateObject stays connected.
        // State is already reset by GameViewModel.playAgain() before this is called.
        viewModel.endingScene = nil
        scene.viewModel = viewModel
        view?.presentScene(scene, transition: .crossFade(withDuration: 1.5))
    }
    
    // touchesBegan removed — Play Again is now a SwiftUI Button overlay.
}
