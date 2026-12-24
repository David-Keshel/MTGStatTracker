import SwiftUI
import SwiftData

struct ContentView: View {
    var body: some View {
        TabView {
            DecksView().tabItem { Label("Decks", systemImage: "square.stack.3d.up") }
            HistoryView().tabItem { Label("Games", systemImage: "list.bullet") }
            StatsView().tabItem { Label("Stats", systemImage: "chart.bar") }
            OpponentsView().tabItem { Label("Opponents", systemImage: "person.2") }
            SettingsView().tabItem { Label("Settings", systemImage: "gearshape") }
        }
    }
}

struct HistoryView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Game.date, order: .reverse) private var games: [Game]
    @State private var showingAdd = false
    @State private var pendingDelete: Game?

    var body: some View {
        NavigationStack {
            List {
                ForEach(games) { game in
                    NavigationLink {
                        GameDetailView(game: game)
                    } label: {
                    HStack(spacing: 12) {
                        Button {
                            game.includeInStats.toggle()
                        } label: {
                            Image(systemName: game.includeInStats ? "checkmark.circle.fill" : "circle")
                                .font(.title2)
                                .foregroundStyle(game.includeInStats ? Color.accentColor : .secondary)
                        }
                        .buttonStyle(.borderless)
                        .accessibilityLabel("Include in stats")
                        .accessibilityValue(game.includeInStats ? "On" : "Off")

                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(game.deckName).font(.headline)
                                Spacer()
                                Text(game.outcomeShort)
                                    .font(.subheadline.bold())
                                    .foregroundStyle(game.won ? .green : (game.isDraw ? .secondary : .red))
                            }
                            Text(game.commanderName)
                                .font(.subheadline).foregroundStyle(.secondary)
                            HStack(spacing: 6) {
                                ColorPips(colors: game.colors)
                                if let b = game.bracket {
                                    Text("Bracket \(b)")
                                    Text("·")
                                }
                                Text(game.date, style: .date)
                            }
                            .font(.caption).foregroundStyle(.secondary)
                            if !game.includeInStats {
                                Text("Not counted in stats")
                                    .font(.caption2).foregroundStyle(.orange)
                            }
                        }
                        .opacity(game.includeInStats ? 1 : 0.5)
                    }
                    }
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button { pendingDelete = game } label: {
                            Label("Delete", systemImage: "trash")
                        }
                        .tint(.red)
                    }
                }
            }
            .overlay {
                if games.isEmpty {
                    ContentUnavailableView("No games yet", systemImage: "rectangle.stack",
                                           description: Text("Add a deck first, then tap + to log a game."))
                }
            }
            .navigationTitle("Games")
            .toolbar {
                Button { showingAdd = true } label: { Image(systemName: "plus") }
            }
            .sheet(isPresented: $showingAdd) { AddGameView() }
            .confirmationDialog("Delete this game?",
                                isPresented: Binding(get: { pendingDelete != nil },
                                                     set: { if !$0 { pendingDelete = nil } }),
                                titleVisibility: .visible,
                                presenting: pendingDelete) { game in
                Button("Delete", role: .destructive) { context.delete(game) }
                Button("Cancel", role: .cancel) {}
            } message: { _ in
                Text("This can't be undone.")
            }
        }
    }
}
