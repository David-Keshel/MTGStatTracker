import SwiftUI
import SwiftData

/// A plain list of opponent names. They feed the opponent pickers when logging a game.
struct OpponentsView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Opponent.name) private var opponents: [Opponent]
    @State private var showingAdd = false
    @State private var newName = ""

    private var trimmedName: String { newName.trimmingCharacters(in: .whitespaces) }
    private var isDuplicate: Bool {
        opponents.contains { $0.name.caseInsensitiveCompare(trimmedName) == .orderedSame }
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(opponents) { o in
                    Text(o.name)
                }
                .onDelete { offsets in
                    for i in offsets { context.delete(opponents[i]) }
                }
            }
            .overlay {
                if opponents.isEmpty {
                    ContentUnavailableView("No opponents yet", systemImage: "person.2",
                                           description: Text("Tap + to add someone you play against."))
                }
            }
            .navigationTitle("Opponents")
            .toolbar {
                Button { newName = ""; showingAdd = true } label: { Image(systemName: "plus") }
            }
            .alert("New Opponent", isPresented: $showingAdd) {
                TextField("Name", text: $newName)
                Button("Add") {
                    context.insert(Opponent(name: trimmedName))
                }
                .disabled(trimmedName.isEmpty || isDuplicate)
                Button("Cancel", role: .cancel) {}
            } message: {
                if isDuplicate { Text("An opponent with this name already exists.") }
            }
        }
    }
}
