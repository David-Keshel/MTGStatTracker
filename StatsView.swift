import SwiftUI
import SwiftData
import Charts

/// "W-L", or "W-L-D" once there are draws.
private func recordText(wins: Int, losses: Int, draws: Int) -> String {
    draws > 0 ? "\(wins)-\(losses)-\(draws)" : "\(wins)-\(losses)"
}

struct CommanderStat: Identifiable {
    let id: String              // lowercased name, so "Atraxa" and "atraxa" merge
    let name: String
    let colors: [ManaColor]
    let games: [Game]           // newest first

    var wins: Int { games.filter(\.won).count }
    var losses: Int { games.filter(\.isLoss).count }
    var draws: Int { games.filter(\.isDraw).count }
    var rate: Double { games.isEmpty ? 0 : Double(wins) / Double(games.count) }
    var record: String { recordText(wins: wins, losses: losses, draws: draws) }
}

/// One bar on a stats chart: a group of games (a deck, a color combo, or a single color).
struct GroupStat: Identifiable {
    let id: String
    let label: String
    let games: [Game]
    var tint: Color = .accentColor
    var isDeleted: Bool = false     // archived deck: still counted, drawn faded

    var displayLabel: String { isDeleted ? "\(label) (deleted)" : label }
    var wins: Int { games.filter(\.won).count }
    var losses: Int { games.filter(\.isLoss).count }
    var draws: Int { games.filter(\.isDraw).count }
    var rate: Double { games.isEmpty ? 0 : Double(wins) / Double(games.count) }
    var record: String { recordText(wins: wins, losses: losses, draws: draws) }
}

private func pct(_ x: Double) -> String {
    x.formatted(.percent.precision(.fractionLength(0)))
}

/// Horizontal bar chart shared by the stats sections.
/// percent: bars are win rate (0-100%); otherwise bars are games played.
private struct StatBarChart: View {
    let stats: [GroupStat]
    let percent: Bool

    var body: some View {
        Chart(stats) { s in
            BarMark(x: .value(percent ? "Win %" : "Games", value(s)),
                    y: .value("Name", s.id))        // id is unique, so same-named decks stay separate
                .foregroundStyle(s.tint.opacity(s.isDeleted ? 0.35 : 1))
                .annotation(position: .trailing) {
                    Text(s.record).font(.caption2).foregroundStyle(.secondary)
                }
        }
        .chartYAxis {
            AxisMarks { value in
                AxisValueLabel {
                    if let id = value.as(String.self),
                       let s = stats.first(where: { $0.id == id }) {
                        Text(s.displayLabel)
                            .foregroundStyle(s.isDeleted ? .secondary : .primary)
                    }
                }
            }
        }
        .chartXScale(domain: domain)
        .chartXAxis { AxisMarks(values: axisValues) }
        .frame(height: CGFloat(stats.count) * 36 + 30)
    }

    private func value(_ s: GroupStat) -> Double {
        percent ? s.rate * 100 : Double(s.games.count)
    }

    private var domain: ClosedRange<Double> {
        if percent { return 0...115 }
        let largest = stats.map { Double($0.games.count) }.max() ?? 1
        return 0...(max(largest, 1) * 1.3)   // room for the record annotation
    }

    private var axisValues: AxisMarkValues {
        percent ? AxisMarkValues.stride(by: 50) : AxisMarkValues.automatic(desiredCount: 3)
    }
}

struct StatsView: View {
    @Query(filter: #Predicate<Game> { $0.includeInStats }) private var games: [Game]

    private var commanders: [CommanderStat] {
        Dictionary(grouping: games) { $0.commanderName.lowercased() }
            .map { key, gs in
                let sorted = gs.sorted { $0.date > $1.date }
                return CommanderStat(id: key, name: sorted[0].commanderName,
                                     colors: sorted[0].colors, games: sorted)
            }
            .sorted { $0.games.count > $1.games.count }
    }

    /// Best Deck: one bar per deck (by identity, so a new deck reusing an archived deck's
    /// name gets its own bar), best win rate first. Archived decks are flagged for fading.
    private var deckStats: [GroupStat] {
        Dictionary(grouping: games) { $0.deck?.persistentModelID }
            .map { key, gs in
                let deck = gs[0].deck
                return GroupStat(id: key.map { String(describing: $0) } ?? "deleted-deck",
                                 label: gs[0].deckName, games: gs,
                                 isDeleted: deck?.isArchived ?? false)
            }
            .sorted { ($0.rate, $0.games.count) > ($1.rate, $1.games.count) }
    }

    /// Favorite Colors: one bar per exact color combination (e.g. "WUBG"), most played first.
    private var colorComboStats: [GroupStat] {
        Dictionary(grouping: games) { $0.colors.map(\.rawValue).joined() }
            .map { code, gs in
                GroupStat(id: code.isEmpty ? "colorless" : code,
                          label: code.isEmpty ? "Colorless" : code, games: gs)
            }
            .sorted { $0.games.count > $1.games.count }
    }

    /// Mage Type: every game counts toward each of its colors; colorless decks count toward Colorless.
    private var mageTypeStats: [GroupStat] {
        let colored = ManaColor.allCases.map { c in
            GroupStat(id: c.rawValue, label: c.name,
                      games: games.filter { $0.colors.contains(c) }, tint: c.tint)
        }
        let colorless = GroupStat(id: "colorless", label: "Colorless",
                                  games: games.filter { $0.colors.isEmpty }, tint: .gray)
        return colored + [colorless]
    }

    var body: some View {
        let total = games.count
        let wins = games.filter(\.won).count
        let losses = games.filter(\.isLoss).count
        let draws = games.filter(\.isDraw).count
        let stats = commanders

        NavigationStack {
            List {
                Section("Overall") {
                    LabeledContent("Games", value: "\(total)")
                    LabeledContent("Record", value: recordText(wins: wins, losses: losses, draws: draws))
                    LabeledContent("Win rate", value: total == 0 ? "–" : pct(Double(wins) / Double(total)))
                }

                if !stats.isEmpty {
                    Section("Best Deck") {
                        let decks = deckStats
                        StatBarChart(stats: decks, percent: true)
                        if decks.contains(where: \.isDeleted) {
                            Text("Faded bars are deleted decks")
                                .font(.caption2).foregroundStyle(.secondary)
                        }
                    }

                    Section("Favorite Colors") {
                        StatBarChart(stats: colorComboStats, percent: false)
                    }

                    Section("Mage Type") {
                        StatBarChart(stats: mageTypeStats, percent: false)
                    }

                    Section("Commanders") {
                        ForEach(stats) { c in
                            NavigationLink {
                                CommanderDetailView(stat: c)
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(c.name).font(.headline)
                                        HStack(spacing: 4) {
                                            ForEach(c.colors) { col in
                                                Circle().fill(col.tint).frame(width: 12, height: 12)
                                                    .overlay(Circle().stroke(.secondary, lineWidth: 0.5))
                                            }
                                        }
                                    }
                                    Spacer()
                                    VStack(alignment: .trailing) {
                                        Text(c.record).font(.headline)
                                        Text(pct(c.rate)).font(.caption).foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                    }
                } else {
                    ContentUnavailableView("No stats yet", systemImage: "chart.bar",
                                           description: Text("Log a game to see commander records."))
                }
            }
            .navigationTitle("Stats")
        }
    }
}

struct CommanderDetailView: View {
    let stat: CommanderStat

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
                        Text(g.outcomeDetail)
                            .bold()
                            .foregroundStyle(g.won ? .green : (g.isDraw ? .secondary : .red))
                    }
                }
            }
        }
        .navigationTitle(stat.name)
    }
}
