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

@Model
final class Game {
    var date: Date
    var commander: String
    var colorCodes: String      // e.g. "WUB"; empty = colorless
    var bracket: Int            // 1...5
    var won: Bool
    var notes: String
    var includeInStats: Bool = true

    init(date: Date = .now, commander: String, colorCodes: String,
         bracket: Int, won: Bool, notes: String = "",
         includeInStats: Bool = true) {
        self.date = date
        self.commander = commander
        self.colorCodes = colorCodes
        self.bracket = bracket
        self.won = won
        self.notes = notes
        self.includeInStats = includeInStats
    }

    var colors: [ManaColor] {
        ManaColor.allCases.filter { colorCodes.contains($0.rawValue) }
    }
}
