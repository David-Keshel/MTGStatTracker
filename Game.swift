import SwiftUI
import SwiftData

enum ManaColor: String, CaseIterable, Identifiable {
    case white = "W", blue = "U", black = "B", red = "R", green = "G"
    var id: String { rawValue }
    var name: String {
        switch self {
        case .white: "White"; case .blue: "Blue"; case .black: "Black"
        case .red: "Red"; case .green: "Green"
        }
    }
    var tint: Color {
        switch self {
        case .white: Color(red: 0.95, green: 0.92, blue: 0.80)
        case .blue: .blue; case .black: .black; case .red: .red; case .green: .green
        }
    }
}

/// A deck: entered once on the Decks tab, then picked when logging games.
/// Several decks can share the same commander.
@Model
final class Deck {
    var name: String            // unique deck name, e.g. "Atraxa Superfriends"
    var commander: String       // e.g. "Atraxa, Praetors' Voice"
    var colorCodes: String      // e.g. "WUBG"; empty = colorless
    var bracket: Int            // 1...5
    var isArchived: Bool = false  // hidden from Decks/picker, but its games stay in stats

    // Deleting a deck also deletes its logged games.
    @Relationship(deleteRule: .cascade, inverse: \Game.deck)
    var games: [Game] = []

    init(name: String, commander: String, colorCodes: String, bracket: Int) {
        self.name = name
        self.commander = commander
        self.colorCodes = colorCodes
        self.bracket = bracket
    }

    var colors: [ManaColor] {
        ManaColor.allCases.filter { colorCodes.contains($0.rawValue) }
    }
}

/// Someone you play against: entered once on the Opponents tab, then picked when logging games.
/// Deleting an opponent just removes them from past games' opponent lists.
@Model
final class Opponent {
    var name: String

    @Relationship(inverse: \Game.opponents)
    var games: [Game] = []

    init(name: String) { self.name = name }
}

@Model
final class Game {
    var date: Date
    var won: Bool               // true = I (the deck's owner) won
    var isDraw: Bool = false    // nobody won
    var winnerName: String = "" // set when an opponent won; "" for my wins, draws, and older games
    var notes: String
    var includeInStats: Bool = true
    var deck: Deck?
    var playerCount: Int = 4
    var opponents: [Opponent] = []

    init(date: Date = .now, deck: Deck?, won: Bool,
         notes: String = "", includeInStats: Bool = true,
         playerCount: Int = 4, opponents: [Opponent] = [],
         isDraw: Bool = false, winnerName: String = "") {
        self.date = date
        self.deck = deck
        self.won = won
        self.isDraw = isDraw
        self.winnerName = winnerName
        self.notes = notes
        self.includeInStats = includeInStats
        self.playerCount = playerCount
        self.opponents = opponents
    }

    /// Neither a win nor a draw.
    var isLoss: Bool { !won && !isDraw }
    var outcomeShort: String { won ? "Win" : (isDraw ? "Draw" : "Loss") }
    var outcomeDetail: String {
        if won { return "Win" }
        if isDraw { return "Draw" }
        return winnerName.isEmpty ? "Loss" : "Won by \(winnerName)"
    }

    var deckName: String { deck?.name ?? "Deleted deck" }
    var commanderName: String { deck?.commander ?? "" }
    var colors: [ManaColor] { deck?.colors ?? [] }
    var bracket: Int? { deck?.bracket }
}

// MARK: - Shared views

struct ColorPips: View {
    let colors: [ManaColor]
    var body: some View {
        HStack(spacing: 4) {
            ForEach(colors) { c in
                Circle().fill(c.tint).frame(width: 14, height: 14)
                    .overlay(Circle().stroke(.secondary, lineWidth: 0.5))
            }
        }
    }
}

struct ManaColorSelector: View {
    @Binding var selected: Set<ManaColor>
    var body: some View {
        HStack {
            ForEach(ManaColor.allCases) { c in
                Button {
                    if selected.contains(c) { selected.remove(c) } else { selected.insert(c) }
                } label: {
                    Text(c.rawValue)
                        .font(.headline)
                        .frame(width: 40, height: 40)
                        .background(c.tint.opacity(selected.contains(c) ? 1 : 0.2))
                        .foregroundStyle(c == .white || !selected.contains(c) ? Color.primary : Color.white)
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
                if c != .green { Spacer() }
            }
        }
    }
}
