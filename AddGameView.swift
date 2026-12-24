import SwiftUI
import SwiftData

/// Who won: me (the deck's owner), an opponent slot (by index), or nobody (draw).
private enum WinnerChoice: Hashable {
    case me
    case opponent(Int)
    case draw
}

struct AddGameView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(filter: #Predicate<Deck> { !$0.isArchived }, sort: \Deck.name) private var decks: [Deck]

    @Query(sort: \Opponent.name) private var allOpponents: [Opponent]
    @AppStorage(SettingsKey.username) private var username = ""

    // One slot per possible opponent (max 10 players = 9 opponents); only the
    // first playerCount - 1 are shown, so shrinking never indexes out of range.
    @State private var playerCount = 4
    @State private var slots: [Opponent?] = Array(repeating: nil, count: 9)

    @State private var selected: Deck?
    @State private var winner: WinnerChoice?
    @State private var date = Date()
    @State private var notes = ""
    @State private var includeInStats = true

    var body: some View {
        NavigationStack {
            Form {
                Section("Deck") {
                    if decks.isEmpty {
                        Text("No decks yet. Add one in the Decks tab first.")
                            .foregroundStyle(.secondary)
                    } else {
                        Picker("Deck", selection: $selected) {
                            Text("Select…").tag(Deck?.none)
                            ForEach(decks) { d in
                                Text(d.name).tag(Optional(d))
                            }
                        }
                        if let d = selected {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(d.commander).font(.subheadline)
                                HStack(spacing: 8) {
                                    ColorPips(colors: d.colors)
                                    Text("Bracket \(d.bracket)")
                                }
                                .font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                Section("Game") {
                    Toggle("Include in stats", isOn: $includeInStats)
                    DatePicker("Date", selection: $date, displayedComponents: .date)
                }
                Section("Opponents") {
                    Stepper("Number of players: \(playerCount)", value: $playerCount, in: 2...10)
                    if allOpponents.isEmpty {
                        Text("Add opponents in the Opponents tab to pick them here.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    ForEach(0..<(playerCount - 1), id: \.self) { i in
                        Picker("Opponent \(i + 1)", selection: $slots[i]) {
                            Text("Select…").tag(Opponent?.none)
                            ForEach(choices(for: i)) { o in
                                Text(o.name).tag(Optional(o))
                            }
                        }
                    }
                }
                Section {
                    winnerRow(username.isEmpty ? "Me" : "\(username) (me)", .me)
                    ForEach(0..<(playerCount - 1), id: \.self) { i in
                        if let o = slots[i] {
                            winnerRow(o.name, .opponent(i))
                        }
                    }
                    winnerRow("Draw", .draw)
                } header: {
                    Text("Winner")
                } footer: {
                    if winner == nil { Text("Pick who won, or Draw.") }
                }
                Section("Notes") {
                    TextField("Optional", text: $notes, axis: .vertical)
                }
            }
            .navigationTitle("Log Game")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }.disabled(!canSave)
                }
            }
        }
    }

    /// One checkbox row; only one winner can be checked at a time.
    private func winnerRow(_ title: String, _ choice: WinnerChoice) -> some View {
        Button { winner = choice } label: {
            HStack {
                Text(title).foregroundStyle(.primary)
                Spacer()
                Image(systemName: winner == choice ? "checkmark.square.fill" : "square")
                    .font(.title3)
                    .foregroundStyle(winner == choice ? Color.accentColor : .secondary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(winner == choice ? "Winner" : "")
    }

    private var activeSlots: [Opponent?] { Array(slots.prefix(playerCount - 1)) }

    /// Opponents offered in slot i: everyone not already picked in another visible slot.
    private func choices(for i: Int) -> [Opponent] {
        let taken = activeSlots.enumerated().filter { $0.offset != i }.compactMap(\.element)
        return allOpponents.filter { o in !taken.contains { $0 === o } }
    }

    /// Save needs a deck and a winner. A chosen opponent must still be in a visible slot.
    private var canSave: Bool {
        guard selected != nil else { return false }
        switch winner {
        case nil: return false
        case .opponent(let i)?: return i < playerCount - 1 && slots[i] != nil
        case .me?, .draw?: return true
        }
    }

    private func save() {
        guard let deck = selected, canSave else { return }
        var won = false, isDraw = false, winnerName = ""
        switch winner {
        case .me?: won = true
        case .draw?: isDraw = true
        case .opponent(let i)?: winnerName = slots[i]?.name ?? ""
        case nil: return
        }
        context.insert(Game(date: date, deck: deck, won: won,
                            notes: notes, includeInStats: includeInStats,
                            playerCount: playerCount,
                            opponents: activeSlots.compactMap { $0 },
                            isDraw: isDraw, winnerName: winnerName))
        dismiss()
    }
}
