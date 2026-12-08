import SwiftUI
import SwiftData
import Charts

struct CommanderStat: Identifiable {
    let id: String              // lowercased name, so "Atraxa" and "atraxa" merge
    let name: String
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

    private var commanders: [CommanderStat] {
        Dictionary(grouping: games) { $0.commanderName.lowercased() }
            .map { key, gs in
                let sorted = gs.sorted { $0.date > $1.date }
                return CommanderStat(id: key, name: sorted[0].commanderName,
                                     colors: sorted[0].colors, games: sorted)
            }
            .sorted { $0.games.count > $1.games.count }
    }

    var body: some View {
        let total = games.count
        let wins = games.filter(\.won).count
        let stats = commanders

        NavigationStack {
            List {
                Section("Overall") {
                    LabeledContent("Games", value: "\(total)")
                    LabeledContent("Record", value: "\(wins)-\(total - wins)")
                    LabeledContent("Win rate", value: total == 0 ? "–" : pct(Double(wins) / Double(total)))
                }

                if !stats.isEmpty {
                    Section("Win rate by commander") {
                        Chart(stats) { c in
                            BarMark(x: .value("Win %", c.rate * 100),
                                    y: .value("Commander", c.name))
                                .annotation(position: .trailing) {
                                    Text(c.record).font(.caption2).foregroundStyle(.secondary)
                                }
                        }
                        .chartXScale(domain: 0...115)
                        .chartXAxis { AxisMarks(values: [0, 50, 100]) }
                        .frame(height: CGFloat(stats.count) * 36 + 30)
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
