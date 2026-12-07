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

@Model
final class Game {
    var date: Date
    var won: Bool
    var notes: String
    var includeInStats: Bool = true
    var deck: Deck?

    init(date: Date = .now, deck: Deck?, won: Bool,
         notes: String = "", includeInStats: Bool = true) {
        self.date = date
        self.deck = deck
        self.won = won
        self.notes = notes
        self.includeInStats = includeInStats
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
                chip(c)
                if c != .green { Spacer() }
            }
        }
    }

    private func chip(_ c: ManaColor) -> some View {
        let isOn: Bool = selected.contains(c)
        let useDarkText: Bool = !isOn || c == .white
        let textColor: Color = useDarkText ? Color.primary : Color.white
        let fill: Color = c.tint.opacity(isOn ? 1.0 : 0.2)
        return Button {
            if isOn { selected.remove(c) } else { selected.insert(c) }
        } label: {
            Text(c.rawValue)
                .font(.headline)
                .frame(width: 40, height: 40)
                .background(fill)
                .foregroundStyle(textColor)
                .clipShape(Circle())
        }
        .buttonStyle(.plain)
    }
}
