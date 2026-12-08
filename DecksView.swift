import SwiftUI
import SwiftData

struct DecksView: View {
    @Environment(\.modelContext) private var context
    @Query(filter: #Predicate<Deck> { !$0.isArchived }, sort: \Deck.name) private var decks: [Deck]
    @State private var showingAdd = false
    @State private var editing: Deck?
    @State private var pendingDelete: Deck?

    var body: some View {
        NavigationStack {
            List {
                ForEach(decks) { d in
                    Button { editing = d } label: { row(d) }
                        .buttonStyle(.plain)
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            Button { pendingDelete = d } label: {
                                Label("Delete", systemImage: "trash")
                            }
                            .tint(.red)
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
                Button { showingAdd = true } label: { Image(systemName: "plus") }
            }
            .sheet(isPresented: $showingAdd) { DeckFormView(deck: nil) }
            .sheet(item: $editing) { DeckFormView(deck: $0) }
            .sheet(item: $pendingDelete) { DeleteDeckSheet(deck: $0) }
        }
    }

    private func row(_ d: Deck) -> some View {
        let counted = d.games.filter(\.includeInStats)
        let wins = counted.filter(\.won).count
        let losses = counted.filter(\.isLoss).count
        let draws = counted.filter(\.isDraw).count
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
            Text(draws > 0 ? "\(wins)-\(losses)-\(draws)" : "\(wins)-\(losses)")
                .font(.subheadline).foregroundStyle(.secondary)
        }
        .contentShape(Rectangle())
    }
}

/// "Delete Deck?" confirmation. The checkbox decides whether the deck's stats go too.
/// Unchecked + Yes archives the deck (hidden, games kept); checked + Yes deletes it and its games.
struct DeleteDeckSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    let deck: Deck
    @State private var deleteStats = false

    var body: some View {
        VStack(spacing: 20) {
            Text("Delete Deck?").font(.headline)

            Button { deleteStats.toggle() } label: {
                Label("Delete Deck Stats",
                      systemImage: deleteStats ? "checkmark.square.fill" : "square")
                    .font(.body)
            }
            .buttonStyle(.plain)
            .accessibilityValue(deleteStats ? "On" : "Off")

            HStack(spacing: 12) {
                Button("No") { dismiss() }
                    .buttonStyle(.bordered)
                    .frame(maxWidth: .infinity)
                Button("Yes") {
                    if deleteStats {
                        context.delete(deck)          // cascades to its games
                    } else {
                        deck.isArchived = true        // hide, keep stats
                    }
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
                .frame(maxWidth: .infinity)
            }
        }
        .padding()
        .presentationDetents([.height(220)])
    }
}

/// Add a new deck (deck == nil) or edit an existing one.
struct DeckFormView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(filter: #Predicate<Deck> { !$0.isArchived }) private var all: [Deck]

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
