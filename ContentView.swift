import SwiftUI
import SwiftData

struct ContentView: View {
    var body: some View {
        TabView {
            HistoryView().tabItem { Label("Games", systemImage: "list.bullet") }
            StatsView().tabItem { Label("Stats", systemImage: "chart.bar") }
        }
    }
}

struct HistoryView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Game.date, order: .reverse) private var games: [Game]
    @State private var showingAdd = false

    var body: some View {
        NavigationStack {
            List {
                ForEach(games) { game in
                    HStack(spacing: 12) {
                        // One-tap "count this game in stats" checkbox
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
                                Text(game.commander).font(.headline)
                                Spacer()
                                Text(game.won ? "Win" : "Loss")
                                    .font(.subheadline.bold())
                                    .foregroundStyle(game.won ? .green : .red)
                            }
                            HStack(spacing: 6) {
                                ForEach(game.colors) { c in
                                    Circle().fill(c.tint).frame(width: 14, height: 14)
                                        .overlay(Circle().stroke(.secondary, lineWidth: 0.5))
                                }
                                Text("Bracket \(game.bracket)")
                                Text("·")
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
                .onDelete { offsets in
                    for i in offsets { context.delete(games[i]) }
                }
            }
            .overlay {
                if games.isEmpty {
                    ContentUnavailableView("No games yet", systemImage: "rectangle.stack",
                                           description: Text("Tap + to log your first game."))
                }
            }
            .navigationTitle("Commander Log")
            .toolbar {
                Button { showingAdd = true } label: { Image(systemName: "plus") }
            }
            .sheet(isPresented: $showingAdd) { AddGameView() }
        }
    }
}
