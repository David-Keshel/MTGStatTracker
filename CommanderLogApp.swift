import SwiftUI
import SwiftData

@main
struct CommanderLogApp: App {
    var body: some Scene {
        WindowGroup { ContentView() }
            .modelContainer(for: Game.self)
    }
}
