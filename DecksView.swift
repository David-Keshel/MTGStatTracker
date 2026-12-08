import SwiftUI
import SwiftData

struct DecksView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Deck.name) private var decks: [Deck]
    @State private var showingAdd = false
    @State private var showingImport = false
    @State private var editing: Deck?
    @State private var pendingDelete: Deck?

    var body: some View {
        NavigationStack {
            List {
                ForEach(decks) { d in
                    Button { editing = d } label: { row(d) }
                        .buttonStyle(.plain)
                        .swipeActions {
                            Button(role: .destructive) { pendingDelete = d } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                }
            }
            .overlay {
                if decks.isEmpty {
                    ContentUnavailableView("No decks yet", systemImage: "square.stack.3d.up",
                                           description: Text("Tap + to add your first deck."))
                }
            }
            .navigationTitle("Decks")
            .toolbar {
                ToolbarItemGroup {
                    Button { showingImport = true } label: { Image(systemName: "square.and.arrow.down") }
                    Button { showingAdd = true } label: { Image(systemName: "plus") }
                }
            }
            .sheet(isPresented: $showingImport) { MoxfieldImportView() }
            .sheet(isPresented: $showingAdd) { DeckFormView(deck: nil) }
            .sheet(item: $editing) { DeckFormView(deck: $0) }
            .alert("Delete deck?",
                   isPresented: Binding(get: { pendingDelete != nil },
                                        set: { if !$0 { pendingDelete = nil } }),
                   presenting: pendingDelete) { d in
                Button("Delete", role: .destructive) { context.delete(d) }
                Button("Cancel", role: .cancel) {}
            } message: { d in
                Text("This also deletes its \(d.games.count) logged game(s).")
            }
        }
    }

    private func row(_ d: Deck) -> some View {
        let counted = d.games.filter(\.includeInStats)
        let wins = counted.filter(\.won).count
        return HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(d.name).font(.headline)
                Text(d.commander).font(.subheadline).foregroundStyle(.secondary)
                HStack(spacing: 8) {
                    ColorPips(colors: d.colors)
                    Text("Bracket \(d.bracket)")
                }
                .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Text("\(wins)-\(counted.count - wins)")
                .font(.subheadline).foregroundStyle(.secondary)
        }
        .contentShape(Rectangle())
    }
}

/// Add a new deck (deck == nil) or edit an existing one.
struct DeckFormView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var all: [Deck]

    let deck: Deck?
    @State private var name: String
    @State private var commander: String
    @State private var selected: Set<ManaColor>
    @State private var bracket: Int

    init(deck: Deck?) {
        self.deck = deck
        _name = State(initialValue: deck?.name ?? "")
        _commander = State(initialValue: deck?.commander ?? "")
        _selected = State(initialValue: Set(deck?.colors ?? []))
        _bracket = State(initialValue: deck?.bracket ?? 2)
    }

    private var trimmedName: String { name.trimmingCharacters(in: .whitespaces) }
    private var trimmedCommander: String { commander.trimmingCharacters(in: .whitespaces) }
    private var isDuplicate: Bool {
        all.contains { $0 !== deck && $0.name.caseInsensitiveCompare(trimmedName) == .orderedSame }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Deck") {
                    TextField("Deck name", text: $name)
                    if isDuplicate {
                        Text("A deck with this name already exists.")
                            .font(.caption).foregroundStyle(.red)
                    }
                    TextField("Commander", text: $commander)
                }
                Section("Colors") { ManaColorSelector(selected: $selected) }
                Section("Bracket") {
                    Picker("Bracket", selection: $bracket) {
                        ForEach(1...5, id: \.self) { Text("\($0)").tag($0) }
                    }
                    .pickerStyle(.segmented)
                }
            }
            .navigationTitle(deck == nil ? "New Deck" : "Edit Deck")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(trimmedName.isEmpty || trimmedCommander.isEmpty || isDuplicate)
                }
            }
        }
    }

    private func save() {
        let codes = ManaColor.allCases.filter(selected.contains).map(\.rawValue).joined()
        if let d = deck {
            d.name = trimmedName
            d.commander = trimmedCommander
            d.colorCodes = codes
            d.bracket = bracket
        } else {
            context.insert(Deck(name: trimmedName, commander: trimmedCommander,
                                colorCodes: codes, bracket: bracket))
        }
        dismiss()
    }
}
