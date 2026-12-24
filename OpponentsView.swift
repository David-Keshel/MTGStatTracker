import SwiftUI
import SwiftData

/// A plain list of opponent names. They feed the opponent pickers when logging a game.
struct OpponentsView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Opponent.name) private var opponents: [Opponent]
    @State private var showingAdd = false
    @State private var newName = ""
    @State private var editing: Opponent?
    @State private var editName = ""
    @State private var pendingDelete: Opponent?

    private var trimmedName: String { newName.trimmingCharacters(in: .whitespaces) }
    private var trimmedEditName: String { editName.trimmingCharacters(in: .whitespaces) }

    /// True if another opponent already uses `name` (case-insensitive), ignoring `excluding`.
    private func isDuplicate(_ name: String, excluding: Opponent? = nil) -> Bool {
        opponents.contains { $0 !== excluding && $0.name.caseInsensitiveCompare(name) == .orderedSame }
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(opponents) { o in
                    Button { editName = o.name; editing = o } label: {
                        Text(o.name)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button { pendingDelete = o } label: {
                            Label("Delete", systemImage: "trash")
                        }
                        .tint(.red)
                    }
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
                .disabled(trimmedName.isEmpty || isDuplicate(trimmedName))
                Button("Cancel", role: .cancel) {}
            } message: {
                if isDuplicate(trimmedName) { Text("An opponent with this name already exists.") }
            }
            .alert("Rename Opponent",
                   isPresented: Binding(get: { editing != nil },
                                        set: { if !$0 { editing = nil } })) {
                TextField("Name", text: $editName)
                Button("Save") {
                    editing?.name = trimmedEditName
                }
                .disabled(trimmedEditName.isEmpty || isDuplicate(trimmedEditName, excluding: editing))
                Button("Cancel", role: .cancel) {}
            } message: {
                if isDuplicate(trimmedEditName, excluding: editing) {
                    Text("An opponent with this name already exists.")
                }
            }
            .confirmationDialog("Delete this opponent?",
                                isPresented: Binding(get: { pendingDelete != nil },
                                                     set: { if !$0 { pendingDelete = nil } }),
                                titleVisibility: .visible,
                                presenting: pendingDelete) { o in
                Button("Delete", role: .destructive) { context.delete(o) }
                Button("Cancel", role: .cancel) {}
            } message: { _ in
                Text("This can't be undone.")
            }
        }
    }
}
