import SwiftUI

struct ContentView: View {
    var body: some View {
        #if os(tvOS)
        TVRootView()
            .ignoresSafeArea()
            .modifier(LoadsArtwork())
        #else
        SplitRootView()
            .modifier(LoadsArtwork())
        #endif
    }
}

/// Loads album covers and artist photos whenever the app becomes active, until it has them all.
private struct LoadsArtwork: ViewModifier {
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        content
            .task(id: scenePhase) {
                if scenePhase == .active {
                    await ArtworkStore.shared.load()
                }
            }
    }
}

#Preview {
    ContentView()
}
