import SwiftUI
import SwiftData
import Charts

/// One bar or list row on the Stats tab: a group of games and its record.
struct WinStat: Identifiable {
    let id: String
    let name: String
    let colors: [ManaColor]
    let games: [Game]          // newest first

    var wins: Int { games.filter(\.won).count }
    var losses: Int { games.count - wins }
    var rate: Double { games.isEmpty ? 0 : Double(wins) / Double(games.count) }
    var record: String { "\(wins)-\(losses)" }
}

private func pct(_ x: Double) -> String {
    x.formatted(.percent.precision(.fractionLength(0)))
}

/// Groups games by key; each group takes its name and colors from its newest game.
private func makeStats(_ games: [Game], key: (Game) -> String, name: (Game) -> String) -> [WinStat] {
    Dictionary(grouping: games, by: key)
        .map { k, gs in
            let sorted = gs.sorted { $0.date > $1.date }
            return WinStat(id: k, name: name(sorted[0]), colors: sorted[0].colors, games: sorted)
        }
        .sorted { $0.games.count > $1.games.count }
}

/// Horizontal win-rate bars with the record at the end of each bar.
struct WinRateChart: View {
    let stats: [WinStat]

    var body: some View {
        Chart(stats) { c in
            BarMark(x: .value("Win %", c.rate * 100),
                    y: .value("Group", c.name))
                .annotation(position: .trailing) {
                    Text(c.record).font(.caption2).foregroundStyle(.secondary)
                }
        }
        .chartXScale(domain: 0...115)
        .chartXAxis { AxisMarks(values: [0, 50, 100]) }
        .frame(height: CGFloat(stats.count) * 36 + 30)
    }
}

struct StatsView: View {
    @Query(filter: #Predicate<Game> { $0.includeInStats }) private var games: [Game]

    /// One row per deck. Games from deleted decks show up here as "Deleted deck".
    private var deckStats: [WinStat] {
        makeStats(games, key: { $0.deckName.lowercased() }, name: { $0.deckName })
    }

    /// One bar per exact color set, e.g. "UB"; colorless decks form "Colorless".
    private var comboStats: [WinStat] {
        let withDeck = games.filter { $0.deck != nil }
        return makeStats(withDeck,
                         key: { Self.colorKey($0.colors) },
                         name: { Self.colorKey($0.colors).isEmpty ? "Colorless" : Self.colorKey($0.colors) })
    }

    /// One bar per single color. A deck counts toward every color it contains.
    private var colorStats: [WinStat] {
        let colored = games.filter { $0.deck != nil && !$0.colors.isEmpty }
        return ManaColor.allCases.compactMap { c in
            let gs = colored.filter { $0.colors.contains(c) }
            guard !gs.isEmpty else { return nil }
            return WinStat(id: c.rawValue, name: c.name, colors: [c],
                           games: gs.sorted { $0.date > $1.date })
        }
    }

    /// Color codes in WUBRG order; empty for colorless.
    private static func colorKey(_ colors: [ManaColor]) -> String {
        ManaColor.allCases.filter { colors.contains($0) }.map(\.rawValue).joined()
    }

    var body: some View {
        let total = games.count
        let wins = games.filter(\.won).count
        let decks = deckStats
        let combos = comboStats
        let colors = colorStats

        NavigationStack {
            List {
                Section("Overall") {
                    LabeledContent("Games", value: "\(total)")
                    LabeledContent("Record", value: "\(wins)-\(total - wins)")
                    LabeledContent("Win rate", value: total == 0 ? "–" : pct(Double(wins) / Double(total)))
                }

                if !decks.isEmpty {
                    Section("Win rate by deck") {
                        WinRateChart(stats: decks)
                    }
                    if !combos.isEmpty {
                        Section("Win rate by color combination") {
                            WinRateChart(stats: combos)
                        }
                    }
                    if !colors.isEmpty {
                        Section("Win rate by color") {
                            WinRateChart(stats: colors)
                        }
                    }

                    Section("Decks") {
                        ForEach(decks) { s in
                            NavigationLink {
                                DeckStatDetailView(stat: s)
                            } label: {
                                deckRow(s)
                            }
                        }
                    }
                } else {
                    ContentUnavailableView("No stats yet", systemImage: "chart.bar",
                                           description: Text("Log a game to see deck records."))
                }
            }
            .navigationTitle("Stats")
        }
    }

    private func deckRow(_ s: WinStat) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(s.name).font(.headline)
                ColorPips(colors: s.colors)
            }
            Spacer()
            VStack(alignment: .trailing) {
                Text(s.record).font(.headline)
                Text(pct(s.rate)).font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}

struct DeckStatDetailView: View {
    let stat: WinStat

    var body: some View {
        List {
            Section {
                LabeledContent("Games", value: "\(stat.games.count)")
                LabeledContent("Record", value: stat.record)
                LabeledContent("Win rate", value: pct(stat.rate))
            }
            Section("Games") {
                ForEach(stat.games) { g in
                    HStack {
                        VStack(alignment: .leading) {
                            Text(g.date, style: .date)
                            if !g.notes.isEmpty {
                                Text(g.notes).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        Spacer()
                        Text(g.won ? "Win" : "Loss")
                            .bold()
                            .foregroundStyle(g.won ? .green : .red)
                    }
                }
            }
        }
        .navigationTitle(stat.name)
    }
}
