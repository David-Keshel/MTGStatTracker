import SwiftUI
import SwiftData
import Charts

/// One row of stats: either a deck or a commander (which can span several decks).
struct StatGroup: Identifiable {
    let id: String
    let name: String
    let subtitle: String?
    let colors: [ManaColor]
    let games: [Game]           // newest first

    var wins: Int { games.filter(\.won).count }
    var losses: Int { games.count - wins }
    var rate: Double { games.isEmpty ? 0 : Double(wins) / Double(games.count) }
    var record: String { "\(wins)-\(losses)" }
}

private func pct(_ x: Double) -> String {
    x.formatted(.percent.precision(.fractionLength(0)))
}

struct StatsView: View {
    @Query(filter: #Predicate<Game> { $0.includeInStats }) private var games: [Game]

    private static func mostPlayedFirst(_ a: StatGroup, _ b: StatGroup) -> Bool {
        if a.games.count != b.games.count { return a.games.count > b.games.count }
        return a.name < b.name
    }

    private func makeGroups(key: (Game) -> String?,
                            name: (Game) -> String,
                            subtitle: (Game) -> String?) -> [StatGroup] {
        var buckets: [String: [Game]] = [:]
        for g in games {
            guard let k = key(g)?.lowercased() else { continue }
            buckets[k, default: []].append(g)
        }
        var result: [StatGroup] = []
        for (k, gs) in buckets {
            let newestFirst: [Game] = gs.sorted { $0.date > $1.date }
            let latest: Game = newestFirst[0]
            result.append(StatGroup(id: k,
                                    name: name(latest),
                                    subtitle: subtitle(latest),
                                    colors: latest.colors,
                                    games: newestFirst))
        }
        result.sort(by: Self.mostPlayedFirst)
        return result
    }

    var body: some View {
        let total = games.count
        let wins = games.filter(\.won).count
        let deckStats = makeGroups(key: { $0.deck?.name },
                                   name: { (g: Game) -> String in g.deckName },
                                   subtitle: { (g: Game) -> String? in g.commanderName })
        let commanderStats = makeGroups(key: { $0.deck?.commander },
                                        name: { (g: Game) -> String in g.commanderName },
                                        subtitle: { (_: Game) -> String? in nil })

        NavigationStack {
            List {
                Section("Overall") {
                    LabeledContent("Games", value: "\(total)")
                    LabeledContent("Record", value: "\(wins)-\(total - wins)")
                    LabeledContent("Win rate", value: total == 0 ? "–" : pct(Double(wins) / Double(total)))
                }

                if !deckStats.isEmpty {
                    Section("Win rate by deck") { WinRateChart(groups: deckStats) }
                    Section("Win rate by commander") { WinRateChart(groups: commanderStats) }
                    Section("Decks") { groupRows(deckStats) }
                    Section("Commanders") { groupRows(commanderStats) }
                } else {
                    ContentUnavailableView("No stats yet", systemImage: "chart.bar",
                                           description: Text("Log a game to see deck and commander records."))
                }
            }
            .navigationTitle("Stats")
        }
    }

    @ViewBuilder
    private func groupRows(_ groups: [StatGroup]) -> some View {
        ForEach(groups) { g in
            NavigationLink {
                StatDetailView(group: g)
            } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(g.name).font(.headline)
                        if let sub = g.subtitle {
                            Text(sub).font(.subheadline).foregroundStyle(.secondary)
                        }
                        ColorPips(colors: g.colors)
                    }
                    Spacer()
                    VStack(alignment: .trailing) {
                        Text(g.record).font(.headline)
                        Text(pct(g.rate)).font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        }
    }
}

/// Horizontal bars, best win rate first, each labeled "60% · 3-2".
struct WinRateChart: View {
    let groups: [StatGroup]

    private static func rateFirst(_ a: StatGroup, _ b: StatGroup) -> Bool {
        if a.rate != b.rate { return a.rate > b.rate }
        return a.games.count > b.games.count
    }

    var body: some View {
        let ranked: [StatGroup] = groups.sorted(by: Self.rateFirst)
        Chart(ranked) { g in
            BarMark(x: .value("Win %", g.rate * 100),
                    y: .value("Name", g.name))
                .annotation(position: .trailing) {
                    Text("\(pct(g.rate)) · \(g.record)")
                        .font(.caption2).foregroundStyle(.secondary)
                }
        }
        .chartYScale(domain: ranked.map(\.name))
        .chartXScale(domain: 0...140)
        .chartXAxis { AxisMarks(values: [0, 50, 100]) }
        .frame(height: CGFloat(ranked.count) * 40 + 30)
    }
}

struct StatDetailView: View {
    let group: StatGroup

    var body: some View {
        List {
            Section {
                LabeledContent("Games", value: "\(group.games.count)")
                LabeledContent("Record", value: group.record)
                LabeledContent("Win rate", value: pct(group.rate))
            }
            Section("Games") {
                ForEach(group.games) { g in
                    HStack {
                        VStack(alignment: .leading) {
                            Text(g.deckName)
                            Text(g.date, style: .date)
                                .font(.caption).foregroundStyle(.secondary)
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
        .navigationTitle(group.name)
    }
}
