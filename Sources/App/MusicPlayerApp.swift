import SwiftUI

@main
struct MusicPlayerApp: App {
    @StateObject private var player = PlayerEngine()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(player)
                // Fathom Veil 只有深海蓝一种外观：固定深色，状态栏白字
                .preferredColorScheme(.dark)
        }
    }
}
