import SwiftUI
import SwiftData

/// Read-only details for one logged game: its deck, the result, and who it was played against.
struct GameDetailView: View {
    let game: Game

    private var sortedOpponents: [Opponent] {
        game.opponents.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    var body: some View {
        List {
            Section("Deck") {
                LabeledContent("Deck") {
                    Text(game.deckName + ((game.deck?.isArchived ?? false) ? " (deleted)" : ""))
                }
                if game.deck != nil {
                    LabeledContent("Commander", value: game.commanderName)
                    LabeledContent("Colors") {
                        if game.colors.isEmpty { Text("Colorless") } else { ColorPips(colors: game.colors) }
                    }
                    if let b = game.bracket {
                        LabeledContent("Bracket", value: "\(b)")
                    }
                }
            }

            Section("Game") {
                LabeledContent("Result") {
                    Text(game.outcomeDetail)
                        .bold()
                        .foregroundStyle(game.won ? .green : (game.isDraw ? .secondary : .red))
                }
                LabeledContent("Date") { Text(game.date, style: .date) }
                LabeledContent("Players", value: "\(game.playerCount)")
                LabeledContent("Counted in stats", value: game.includeInStats ? "Yes" : "No")
            }

            Section("Opponents") {
                if sortedOpponents.isEmpty {
                    Text("No opponents recorded").foregroundStyle(.secondary)
                } else {
                    ForEach(sortedOpponents) { Text($0.name) }
                }
            }

            if !game.notes.isEmpty {
                Section("Notes") { Text(game.notes) }
            }
        }
        .navigationTitle(game.deckName)
        .navigationBarTitleDisplayMode(.inline)
    }
}
