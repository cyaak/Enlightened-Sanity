import SpriteKit
import GameplayKit
import AVFoundation

class GameScene: SKScene, SKPhysicsContactDelegate {
    
    // MARK: - PROPERTIES
    
    var player: SKSpriteNode!
    var ghost: SKSpriteNode?
    var idleTexture: SKTexture!
    var walkFrames: [SKTexture] = []
    var lightNode: SKSpriteNode!
    
    // SwiftUI bridge — set by GameView before presenting this scene
    var viewModel: GameViewModel!

    // UI & Navigation
    var cameraNode = SKCameraNode()

    // Internal joystick tracking (replaces SKShapeNode knob/base)
    var joystickActive = false
    var joystickDeltaX: CGFloat = 0   // normalized pixel offset, SpriteKit Y-up
    var joystickDeltaY: CGFloat = 0

    // Game Logic
    var heartsCollected = 0
    let totalHearts = 3
    let mapBoundary: CGFloat = 4250
    
    // States
    var lastHeartCollectedTime: TimeInterval = 0
    var ghostSpawnTime: TimeInterval = 0
    var isGhostActive = false
    var isGameOver = false
    var isTouchingWall = false
    
    // Movement & Footsteps
    var lastFootstepTime: TimeInterval = 0
    let footstepInterval: TimeInterval = 0.25
    
    var wallVisual: SKShapeNode!
    var audioPlayer: AVAudioPlayer?


    // MARK: - PHYSICS CATEGORY
    
    struct PhysicsCategory {
        static let none: UInt32 = 0
        static let player: UInt32 = 0b1
        static let heart: UInt32 = 0b10
        static let wall: UInt32 = 0b100
        static let ghost: UInt32 = 0b1000
        static let escapeDoor: UInt32 = 0b10000
    }
    
    
    // MARK: - SCENE LIFECYCLE
    
    override func didMove(to view: SKView) {
        backgroundColor = .black
        anchorPoint = CGPoint(x: 0.5, y: 0.5)
        
        physicsWorld.contactDelegate = self
        physicsWorld.gravity = .zero
        
        setupPlayer()
        setupCamera()
        setupMap()
        setupFlashlight()
        // UI nodes (scoreLabel, joystick, hintArrow, jumpscare, redOverlay)
        // are now SwiftUI overlays in GameView — no SKNode setup needed here.
        
        spawnRandomHearts()
        
        loadAnimations()
        
        lastHeartCollectedTime = CACurrentMediaTime()
        
        playBackgroundMusic()
    }
    
    override func willMove(from view: SKView) {
        audioPlayer?.stop()
        audioPlayer = nil
    }
    
    
    // MARK: - UPDATES
    
    override func update(_ currentTime: TimeInterval) {
        guard !isGameOver else { return }
        
        cameraNode.position = player.position
        lightNode.position = player.position
        
        var targetNode: SKNode?
        var minDistance = CGFloat.infinity
        
        let searchName = (heartsCollected >= totalHearts) ? "exit" : "heart"
        
        self.enumerateChildNodes(withName: searchName) { node, _ in
            let dist = self.player.position.distance(to: node.position)
            if dist < minDistance {
                minDistance = dist
                targetNode = node
            }
        }
        
        if heartsCollected < totalHearts {
            if currentTime - lastHeartCollectedTime > 22 {
                if minDistance > 250 {
                    updateHintArrow(to: targetNode)
                    if !isGhostActive { spawnGhost() }
                } else {
                    viewModel.showHintArrow = false
                }
            } else {
                viewModel.showHintArrow = false
            }
            
        } else {
            if let door = targetNode {
                let distToDoor = player.position.distance(to: door.position)
                if distToDoor > 300 {
                    updateHintArrow(to: door)
                } else {
                    if viewModel.showHintArrow {
                        viewModel.showHintArrow = false
                    }
                }
            }
        }
        
        // Ghost AI & dynamic red overlay alpha
        if isGhostActive {
            if currentTime - ghostSpawnTime > 7.0 {
                removeGhost()
            } else if let g = ghost {
                let dx = player.position.x - g.position.x
                let dy = player.position.y - g.position.y
                let distanceToGhost = sqrt(dx*dx + dy*dy)
                let angle = atan2(dy, dx)
                
                g.position.x += cos(angle) * 3.192
                g.position.y += sin(angle) * 3.192
                
                g.xScale = dx > 0 ? abs(3) : -abs(3)

                let minRadius: CGFloat = 80.0
                let maxRadius: CGFloat = 450.0
                
                let intensity = 1.0 - ((distanceToGhost - minRadius) / (maxRadius - minRadius))
                let finalAlpha = max(0.15, min(1.0, intensity))
                
                // Publish to SwiftUI overlay (replaces redFrameOverlay.alpha)
                viewModel.ghostOverlayAlpha = Double(finalAlpha)
            }
        }
        
        handleMovement()
        checkWallCollision()
    }


    // MARK: - BORDER LOGIC & IMPACT
    
    func checkWallCollision() {
        let halfMap = mapBoundary / 2
        let margin: CGFloat = 45
        
        let isAtBoundary = abs(player.position.x) >= (halfMap - margin) || abs(player.position.y) >= (halfMap - margin)
        
        if isAtBoundary {
            wallVisual.strokeColor = .red
            wallVisual.run(SKAction.fadeAlpha(to: 0.8, duration: 0.1))
            
            if !isTouchingWall {
                isTouchingWall = true
                shakeCamera()
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                run(SKAction.playSoundFileNamed("borderMusic2.mp3", waitForCompletion: false))
            }
        } else {
            wallVisual.run(SKAction.fadeAlpha(to: 0.0, duration: 0.4))
            isTouchingWall = false
        }
    }

    func shakeCamera() {
        let shakeAmount: CGFloat = 18
        
        let singleShake = SKAction.sequence([
            SKAction.moveBy(x: -shakeAmount, y: shakeAmount, duration: 0.03),
            SKAction.moveBy(x: shakeAmount * 1.5, y: -shakeAmount * 1.2, duration: 0.03),
            SKAction.moveBy(x: -shakeAmount * 1.2, y: -shakeAmount, duration: 0.03),
            SKAction.moveBy(x: shakeAmount, y: shakeAmount, duration: 0.03)
        ])
        
        let repeatShake = SKAction.repeat(singleShake, count: 3)
        
        let finalize = SKAction.run {
            self.cameraNode.position = self.player.position
            UISelectionFeedbackGenerator().selectionChanged()
        }
        
        cameraNode.run(SKAction.sequence([repeatShake, finalize]), withKey: "shaking")
    }


    // MARK: - HEART SPAWN (DISTANCED LOGIC)
    
    func spawnRandomHearts() {
        self.enumerateChildNodes(withName: "heart") { node, _ in node.removeFromParent() }
        for _ in 1...totalHearts { spawnOneHeart() }
    }
    
    func playBackgroundMusic() {
        audioPlayer?.stop()
        
        guard let url = Bundle.main.url(forResource: "hauntedDuringGame", withExtension: "mp3") else { return }
        
        do {
            audioPlayer = try AVAudioPlayer(contentsOf: url)
            audioPlayer?.numberOfLoops = -1
            audioPlayer?.currentTime = 20.0
            audioPlayer?.prepareToPlay()
            audioPlayer?.play()
            
            let timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
                if let currentTime = self?.audioPlayer?.currentTime, currentTime >= 60.0 {
                    self?.audioPlayer?.currentTime = 20.0
                }
            }
            _ = timer
        } catch {
            print("Audio tidak bisa diputar")
        }
    }

    func spawnOneHeart() {
        let h = SKSpriteNode(imageNamed: "heart")
        h.name = "heart"
        h.setScale(2)
        h.zPosition = 5
        
        var finalPos = CGPoint.zero
        var foundPosition = false
        
        let minGapBetweenHearts: CGFloat = 1300
        let margin = (mapBoundary / 2) - 600
        
        var attempts = 0
        while !foundPosition && attempts < 50 {
            attempts += 1
            let testPos = CGPoint(
                x: CGFloat.random(in: -margin...margin),
                y: CGFloat.random(in: -margin...margin)
            )
            
            var tooClose = false
            if testPos.distance(to: player.position) < 800 { tooClose = true }
            
            self.enumerateChildNodes(withName: "heart") { node, _ in
                if testPos.distance(to: node.position) < minGapBetweenHearts { tooClose = true }
            }
            
            if !tooClose {
                finalPos = testPos
                foundPosition = true
            }
        }
        
        h.position = foundPosition ? finalPos : CGPoint(x: CGFloat.random(in: -400...400), y: CGFloat.random(in: -400...400))
        h.physicsBody = SKPhysicsBody(circleOfRadius: h.size.width / 2)
        h.physicsBody?.isDynamic = false
        h.physicsBody?.categoryBitMask = PhysicsCategory.heart
        
        addChild(h)
    }


    // MARK: - GAMEPLAY ACTIONS
    
    func collect(heart: SKSpriteNode) {
        heart.physicsBody = nil
        heartsCollected += 1
        // Publish new score to SwiftUI HUD
        viewModel.heartsCollected = heartsCollected
        
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        
        lastHeartCollectedTime = CACurrentMediaTime()
        removeGhost()
        
        heart.run(SKAction.sequence([
            SKAction.fadeOut(withDuration: 0.1),
            SKAction.removeFromParent()
        ]))
        
        run(SKAction.playSoundFileNamed("collectSound4.mp3", waitForCompletion: false))
        
        if heartsCollected == totalHearts {
            spawnEscapeDoor()
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        }
    }

    func triggerJumpscare() {
        guard !isGameOver else { return }
        isGameOver = true
        joystickActive = false
        viewModel.isJoystickActive = false
        viewModel.joystickKnobOffset = .zero
        
        if heartsCollected > 0 {
            heartsCollected -= 1
            viewModel.heartsCollected = heartsCollected
            spawnOneHeart()
        }
        
        run(SKAction.playSoundFileNamed("jumpyscareSound4.mp3", waitForCompletion: false))
        
        let shakeAmount: CGFloat = 40
        let violentShake = SKAction.sequence([
            SKAction.moveBy(x: -shakeAmount, y: shakeAmount, duration: 0.02),
            SKAction.moveBy(x: shakeAmount * 2, y: -shakeAmount * 1.5, duration: 0.02),
            SKAction.moveBy(x: -shakeAmount * 1.5, y: -shakeAmount, duration: 0.02),
            SKAction.moveBy(x: shakeAmount, y: shakeAmount, duration: 0.02)
        ])
        cameraNode.run(SKAction.repeat(violentShake, count: 10))
        
        let generator = UINotificationFeedbackGenerator()
        generator.prepare()
        generator.notificationOccurred(.error)
        
        let impact = UIImpactFeedbackGenerator(style: .heavy)
        impact.prepare()
        for i in 0...5 {
            DispatchQueue.main.asyncAfter(deadline: .now() + (Double(i) * 0.1)) {
                impact.impactOccurred(intensity: 1.0)
            }
        }

        // Drive SwiftUI jumpscare overlay — animation handled by .animation() modifiers in GameView
        viewModel.jumpscareOpacity = 1.0
        viewModel.jumpscareScale = 1.2
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            self.viewModel.jumpscareOpacity = 0.0
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
            self.viewModel.jumpscareScale = 1.0
            self.respawnPlayerAfterGhost()
        }
    }
    
    func respawnPlayerAfterGhost() {
        removeGhost()
        viewModel.jumpscareOpacity = 0
        viewModel.jumpscareScale = 1.0
        viewModel.showHintArrow = false

        isGameOver = false
        lastHeartCollectedTime = CACurrentMediaTime()
    }


    // MARK: - MOVEMENT & JOYSTICK
    
    func handleMovement() {
        guard joystickActive && !isGameOver else { return }
        
        // Read from internal delta vars (populated by touchesMoved via viewModel bridge)
        let dx = joystickDeltaX / 50
        let dy = joystickDeltaY / 50
        
        player.position.x += dx * 3.5
        player.position.y += dy * 3.5
        
        if dx != 0 || dy != 0 {
            if player.action(forKey: "walk") == nil {
                player.run(SKAction.repeatForever(SKAction.animate(with: walkFrames, timePerFrame: 0.15)), withKey: "walk")
            }
            
            player.xScale = dx > 0 ? abs(3) : -abs(3)
            
            if CACurrentMediaTime() - lastFootstepTime > footstepInterval {
                spawnFootstep()
                
                let footstepNode = SKAudioNode(fileNamed: "footstep.mp3")
                footstepNode.autoplayLooped = false
                addChild(footstepNode)
                
                footstepNode.run(SKAction.sequence([
                    SKAction.changeVolume(to: 8.0, duration: 0),
                    SKAction.play(),
                    SKAction.wait(forDuration: 0.5),
                    SKAction.removeFromParent()
                ]))
                
                lastFootstepTime = CACurrentMediaTime()
            }
        }
    }


    // MARK: - UTILITY & SETUP
    
    func didBegin(_ contact: SKPhysicsContact) {
        guard !isGameOver else { return }
        let col = contact.bodyA.categoryBitMask | contact.bodyB.categoryBitMask
        
        if col == (PhysicsCategory.player | PhysicsCategory.heart) {
            let node = (contact.bodyA.categoryBitMask == PhysicsCategory.heart) ? contact.bodyA.node : contact.bodyB.node
            if let h = node as? SKSpriteNode { collect(heart: h) }
        } else if col == (PhysicsCategory.player | PhysicsCategory.ghost) {
            triggerJumpscare()
        } else if col == (PhysicsCategory.player | PhysicsCategory.escapeDoor) {
            goToEndingScene()
        }
    }

    func setupMap() {
        let mapRect = CGRect(x: -mapBoundary/2, y: -mapBoundary/2, width: mapBoundary, height: mapBoundary)
        
        wallVisual = SKShapeNode(rect: mapRect)
        wallVisual.strokeColor = .white
        wallVisual.lineWidth = 150
        wallVisual.zPosition = 1
        wallVisual.alpha = 0
        addChild(wallVisual)
        
        self.physicsBody = SKPhysicsBody(edgeLoopFrom: mapRect)
        self.physicsBody?.categoryBitMask = PhysicsCategory.wall
    }

    func setupPlayer() {
        idleTexture = SKTexture(imageNamed: "player_idle")
        player = SKSpriteNode(texture: idleTexture)
        player.setScale(3)
        player.zPosition = 10
        player.physicsBody = SKPhysicsBody(circleOfRadius: player.size.width / 2.5)
        player.physicsBody?.allowsRotation = false
        player.physicsBody?.categoryBitMask = PhysicsCategory.player
        player.physicsBody?.contactTestBitMask = PhysicsCategory.heart | PhysicsCategory.ghost | PhysicsCategory.escapeDoor
        player.physicsBody?.collisionBitMask = PhysicsCategory.wall
        addChild(player)
    }

    func setupCamera() {
        camera = cameraNode
        addChild(cameraNode)
        cameraNode.position = player.position
    }

    func spawnGhost() {
        guard !isGhostActive && !isGameOver else { return }
        isGhostActive = true
        ghostSpawnTime = CACurrentMediaTime()
        
        startHeartbeatAnimation(isFast: true)
        
        ghost = SKSpriteNode(imageNamed: "ghost")
        ghost?.setScale(3)
        ghost?.zPosition = 9
        ghost?.alpha = 0
        
        let angle = CGFloat.random(in: 0...CGFloat.pi*2)
        ghost?.position = CGPoint(
            x: player.position.x + cos(angle) * 450,
            y: player.position.y + sin(angle) * 450
        )
        
        ghost?.physicsBody = SKPhysicsBody(circleOfRadius: 25)
        ghost?.physicsBody?.isDynamic = true
        ghost?.physicsBody?.categoryBitMask = PhysicsCategory.ghost
        
        if let g = ghost { addChild(g) }
        ghost?.run(SKAction.fadeIn(withDuration: 1.0))
    }

    func removeGhost() {
        isGhostActive = false
        startHeartbeatAnimation(isFast: false)
        // Reset SwiftUI red overlay
        viewModel.ghostOverlayAlpha = 0
        ghost?.run(SKAction.sequence([
            SKAction.fadeOut(withDuration: 0.5),
            SKAction.removeFromParent()
        ]))
    }

    func spawnFootstep() {
        let footstep = SKSpriteNode(color: UIColor.white.withAlphaComponent(0.3), size: CGSize(width: 12, height: 8))
        footstep.position = CGPoint(x: player.position.x, y: player.position.y - 15)
        footstep.zPosition = 2
        addChild(footstep)
        
        footstep.run(SKAction.sequence([
            SKAction.wait(forDuration: 1),
            SKAction.fadeOut(withDuration: 0.55),
            SKAction.removeFromParent()
        ]))
    }

    func setupFlashlight() {
        lightNode = SKSpriteNode(texture: createLightTexture(radius: 350))
        lightNode.zPosition = 6
        lightNode.blendMode = .add
        lightNode.alpha = 0.4
        addChild(lightNode)
        startHeartbeatAnimation(isFast: false)
    }
    
    func spawnEscapeDoor() {
        let door = SKSpriteNode(imageNamed: "escape_door")
        door.name = "exit"
        door.setScale(3)
        door.zPosition = 5
        
        let r = (mapBoundary / 2) - 600
        door.position = CGPoint(x: CGFloat.random(in: -r...r), y: CGFloat.random(in: -r...r))
        
        door.physicsBody = SKPhysicsBody(rectangleOf: door.size)
        door.physicsBody?.isDynamic = false
        door.physicsBody?.categoryBitMask = PhysicsCategory.escapeDoor
        door.physicsBody?.contactTestBitMask = PhysicsCategory.player
        
        addChild(door)
        
        let pulse = SKAction.sequence([
            SKAction.fadeAlpha(to: 0.6, duration: 0.5),
            SKAction.fadeAlpha(to: 1.0, duration: 0.5)
        ])
        door.run(SKAction.repeatForever(pulse))
    }
    
    func createLightTexture(radius: CGFloat) -> SKTexture {
        let size = CGSize(width: radius * 2, height: radius * 2)
        UIGraphicsBeginImageContextWithOptions(size, false, 1)
        let context = UIGraphicsGetCurrentContext()!
        
        let colors = [UIColor.white.withAlphaComponent(0.8).cgColor, UIColor.clear.cgColor] as CFArray
        let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0.0, 1.0])!
        
        context.drawRadialGradient(grad, startCenter: CGPoint(x: radius, y: radius), startRadius: 0, endCenter: CGPoint(x: radius, y: radius), endRadius: radius, options: [])
        
        let img = UIGraphicsGetImageFromCurrentImageContext()!
        UIGraphicsEndImageContext()
        return SKTexture(image: img)
    }
    
    func startHeartbeatAnimation(isFast: Bool) {
        lightNode.removeAction(forKey: "heartbeat_loop")
        
        // Use viewModel.ghostOverlayAlpha instead of redFrameOverlay.alpha
        var soundFile = "heartBeat.mp3"
        if isFast && viewModel.ghostOverlayAlpha > 0.2 {
            soundFile = "FastHeartBeat.mp3"
        }
        
        let cycleDuration: TimeInterval = isFast ? 0.45 : 1.0
        let flashIn: TimeInterval = 0.08
        let flashOut: TimeInterval = 0.15
        
        let heartbeatSequence = SKAction.sequence([
            SKAction.group([
                SKAction.playSoundFileNamed(soundFile, waitForCompletion: false),
                SKAction.fadeAlpha(to: 0.8, duration: flashIn)
            ]),
            SKAction.fadeAlpha(to: 0.2, duration: flashOut),
            SKAction.wait(forDuration: 0.05),
            SKAction.fadeAlpha(to: 0.5, duration: flashIn),
            SKAction.fadeAlpha(to: 0.2, duration: flashOut),
            
            SKAction.run { [weak self] in
                guard let self = self else { return }
                if isFast {
                    let currentAudio = (self.viewModel.ghostOverlayAlpha > 0.2) ? "FastHeartBeat.mp3" : "heartBeat.mp3"
                    if soundFile != currentAudio {
                        self.startHeartbeatAnimation(isFast: true)
                    }
                }
            },
            
            SKAction.wait(forDuration: max(0.01, cycleDuration - (flashIn*2 + flashOut*2 + 0.05)))
        ])
        
        lightNode.run(SKAction.repeatForever(heartbeatSequence), withKey: "heartbeat_loop")
    }

    func updateHintArrow(to target: SKNode?) {
        guard let target = target else { return }
        
        let dx = target.position.x - player.position.x
        let dy = target.position.y - player.position.y
        let angleToTarget = Double(atan2(dy, dx))
        
        // Publish to SwiftUI overlay
        viewModel.hintArrowAngle = angleToTarget
        viewModel.showHintArrow = true
    }
    
    func loadAnimations() {
        walkFrames = [SKTexture(imageNamed: "player_walk_1"), SKTexture(imageNamed: "player_walk_2")]
    }
    
    func goToEndingScene() {
        isGameOver = true
        // Reset game UI state before transitioning
        viewModel.showHintArrow = false
        viewModel.ghostOverlayAlpha = 0
        viewModel.isJoystickActive = false
        viewModel.joystickKnobOffset = .zero

        let transition = SKTransition.fade(withDuration: 2.0)
        let endingScene = EndingScene(size: self.size)
        endingScene.scaleMode = self.scaleMode
        // Pass viewModel so EndingScene can update SwiftUI Play Again button
        endingScene.viewModel = self.viewModel
        self.view?.presentScene(endingScene, transition: transition)
    }

    // MARK: - TOUCH HANDLING (Joystick state → ViewModel for SwiftUI rendering)

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first, !isGameOver else { return }
        joystickActive = true

        // Store UIKit screen coords so SwiftUI overlay can position the joystick base
        let viewLocation = touch.location(in: self.view)
        viewModel.joystickCenter = viewLocation
        viewModel.isJoystickActive = true
        viewModel.joystickKnobOffset = .zero
    }
    
    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first, joystickActive else { return }

        let viewLocation = touch.location(in: self.view)
        let rawDX = viewLocation.x - viewModel.joystickCenter.x
        let rawDY = viewLocation.y - viewModel.joystickCenter.y   // UIKit: Y increases downward

        let d = sqrt(rawDX * rawDX + rawDY * rawDY)
        let angle = atan2(rawDY, rawDX)
        let clampedX = d <= 50 ? rawDX : cos(angle) * 50
        let clampedY = d <= 50 ? rawDY : sin(angle) * 50

        // For SwiftUI visual (UIKit Y-down coords)
        viewModel.joystickKnobOffset = CGSize(width: clampedX, height: clampedY)

        // For SpriteKit movement (flip Y to match SpriteKit Y-up)
        joystickDeltaX = clampedX
        joystickDeltaY = -clampedY
    }
    
    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        joystickActive = false
        viewModel.isJoystickActive = false
        viewModel.joystickKnobOffset = .zero
        joystickDeltaX = 0
        joystickDeltaY = 0
        
        if !isGameOver {
            player.removeAction(forKey: "walk")
            player.texture = idleTexture
        }
    }
}

extension CGPoint {
    func distance(to point: CGPoint) -> CGFloat {
        return sqrt(pow(x - point.x, 2) + pow(y - point.y, 2))
    }
}
