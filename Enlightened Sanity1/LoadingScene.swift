import SpriteKit

class LoadingScene: SKScene {
    
    // MARK: - PROPERTIES
    private var player: SKSpriteNode!
    private var titleLabel: SKLabelNode!
    
    // MARK: - SCENE LIFECYCLE
    override func didMove(to view: SKView) {
        backgroundColor = .black
        anchorPoint = CGPoint(x: 0.5, y: 0.5)
        
        setupBackgroundParticles()
        setupCharacter()
        setupLight()          // Glow sekarang lebih kecil
        setupPermanentTitle()
        showSubTexts()
        setupDisclaimer()
    }
    
    // MARK: - ✨ BACKGROUND PARTICLES
    func setupBackgroundParticles() {
        let emitter = SKEmitterNode()
        emitter.particleBirthRate = 5
        emitter.particleLifetime = 8
        emitter.particlePositionRange = CGVector(dx: size.width, dy: size.height)
        emitter.particleSpeed = 3
        emitter.particleAlpha = 0.1
        emitter.particleScale = 0.03
        emitter.particleColor = .white
        emitter.zPosition = -5
        addChild(emitter)
    }
    
    // MARK: - 👤 CHARACTER
    func setupCharacter() {
        player = SKSpriteNode(imageNamed: "player_idle")
        player.setScale(2.5)
        // Posisi dinaikkan sedikit ke y: 80 supaya tidak mepet teks
        player.position = CGPoint(x: 0, y: 80)
        player.zPosition = 10
        addChild(player)
    }
    
    // MARK: - 🔦 LIGHT (Flickering & Offset)
        func setupLight() {
            // Radius dinaikkan sedikit ke 85 agar lebih kelihatan
            let glow = SKShapeNode(circleOfRadius: 100)
            glow.fillColor = .white
            glow.strokeColor = .clear
            glow.alpha = 0.15
            
            // Posisi sedikit ke kiri dari karakter (x: -15)
            glow.position = CGPoint(x: player.position.x - 8, y: player.position.y)
            glow.zPosition = 5
            glow.glowWidth = 40
            addChild(glow)
            
            // EFEK KEDAP-KEDIP (Flicker Logic)
            let fadeLow = SKAction.fadeAlpha(to: 0.05, duration: 0.1)
            let fadeHigh = SKAction.fadeAlpha(to: 0.3, duration: 0.1)
            let waitShort = SKAction.wait(forDuration: 0.05)
            let waitLong = SKAction.wait(forDuration: 2.0)
            
            // Sequence: Kedap-kedip cepat, lalu kembali ke pulse pelan
            let flicker = SKAction.sequence([
                fadeLow, waitShort, fadeHigh, waitShort,
                fadeLow, waitShort, fadeHigh, waitLong
            ])
            
            // Gabungkan dengan pulse standar agar tidak terlalu pusing matanya
            let pulse = SKAction.sequence([
                SKAction.fadeAlpha(to: 0.4, duration: 1.5),
                SKAction.fadeAlpha(to: 0.1, duration: 1.5)
            ])
            
            let mixedEffect = SKAction.group([
                SKAction.repeatForever(flicker),
                SKAction.repeatForever(pulse)
            ])
            
            glow.run(mixedEffect)
        }
    
    // MARK: - 🏆 PERMANENT TITLE
    func setupPermanentTitle() {
        titleLabel = SKLabelNode(fontNamed: "AvenirNext-Bold")
        titleLabel.text = "Enlightened Sanity"
        titleLabel.fontSize = 32
        titleLabel.fontColor = .gray // Kembali ke merah agar kontras
        titleLabel.position = CGPoint(x: 0, y: -80) // Jarak aman dari karakter
        titleLabel.zPosition = 20
        titleLabel.alpha = 0
        addChild(titleLabel)
        
        titleLabel.run(SKAction.fadeIn(withDuration: 1.5))
    }
    
    // MARK: - 📝 SUB-TEXTS
    func showSubTexts() {
        let subTexts = [
            "You Are Lost in Your Own Thoughts",
            "Find 3 Hearts to Regain Your Sanity",
        ]
        
        let subLabel = SKLabelNode(fontNamed: "AvenirNext")
        subLabel.fontSize = 16
        subLabel.fontColor = .white
        subLabel.position = CGPoint(x: 0, y: -125) // Di bawah judul utama
        subLabel.zPosition = 20
        subLabel.alpha = 0
        addChild(subLabel)
        
        let firstText = SKAction.run { subLabel.text = subTexts[0] }
        let secondText = SKAction.run { subLabel.text = subTexts[1] }
        
        let fadeIn = SKAction.fadeIn(withDuration: 1.0)
        let wait = SKAction.wait(forDuration: 2.5)
        let fadeOut = SKAction.fadeOut(withDuration: 1.0)
        
        let sequence = SKAction.sequence([
            SKAction.wait(forDuration: 1.5),
            firstText, fadeIn, wait, fadeOut,
            secondText, fadeIn, wait,
            SKAction.run { self.transitionToGame() }
        ])
        
        subLabel.run(sequence)
    }
    
    // MARK: - ⚠️ DISCLAIMER
        func setupDisclaimer() {
            let disclaimerLabel = SKLabelNode(fontNamed: "AvenirNext-Bold")
            disclaimerLabel.text = "Disclaimer : For Better Quality, Please Use Earphones"
            disclaimerLabel.fontSize = 12
            disclaimerLabel.fontColor = .red // Warna merah sesuai permintaan
            
            // Posisi di bagian paling bawah layar
            disclaimerLabel.position = CGPoint(x: 0, y: -(size.height / 2) + 40)
            disclaimerLabel.zPosition = 25
            disclaimerLabel.alpha = 0
            addChild(disclaimerLabel)
            
            // Efek muncul perlahan (Fade In)
            let fadeIn = SKAction.fadeIn(withDuration: 2.0)
            disclaimerLabel.run(fadeIn)
        }
    
    // MARK: - 🚀 TRANSITION
    func transitionToGame() {
        let scene = GameScene(size: self.size)
        scene.scaleMode = .aspectFill
        let transition = SKTransition.crossFade(withDuration: 2.0)
        self.view?.presentScene(scene, transition: transition)
    }
}
