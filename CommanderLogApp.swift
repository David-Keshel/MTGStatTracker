import SwiftUI
import SwiftData

@main
struct CommanderLogApp: App {
    var body: some Scene {
        WindowGroup { ContentView() }
            .modelContainer(for: [Deck.self, Game.self, Opponent.self])
    }
}
