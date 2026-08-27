import SwiftUI

// MARK: - App State
private enum AppState {
    case loading    // SwiftUI intro / loading screen
    case playing    // SpriteKit GameScene (full-screen)
}

// MARK: - ContentView
// Pure SwiftUI navigation shell.
// - LoadingView handles the animated intro sequence (SwiftUI).
// - GameView embeds SpriteKit's GameScene when the sequence completes.
// - GameScene → EndingScene transitions remain entirely inside SpriteKit (unchanged).

struct ContentView: View {

    @State private var appState: AppState = .loading

    var body: some View {
        ZStack {
            switch appState {

            case .loading:
                LoadingView {
                    // Called by LoadingView when its text sequence finishes
                    withAnimation(.easeInOut(duration: 1.5)) {
                        appState = .playing
                    }
                }
                .transition(.opacity)

            case .playing:
                GameView()
                    .transition(.opacity)
            }
        }
        .ignoresSafeArea()
        // Disable the default animation container so our .transition controls timing
        .animation(.easeInOut(duration: 1.5), value: appState)
    }
}
