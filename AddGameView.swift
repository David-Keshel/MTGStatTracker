import SwiftUI
import SwiftData

struct AddGameView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(filter: #Predicate<Deck> { !$0.isArchived }, sort: \Deck.name) private var decks: [Deck]

    @State private var selected: Deck?
    @State private var won = false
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
                    Toggle("I won", isOn: $won)
                    Toggle("Include in stats", isOn: $includeInStats)
                    DatePicker("Date", selection: $date, displayedComponents: .date)
                }
                Section("Notes") {
                    TextField("Optional", text: $notes, axis: .vertical)
                }
            }
            .navigationTitle("Log Game")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }.disabled(selected == nil)
                }
            }
        }
    }

    private func save() {
        guard let deck = selected else { return }
        context.insert(Game(date: date, deck: deck, won: won,
                            notes: notes, includeInStats: includeInStats))
        dismiss()
    }
}
