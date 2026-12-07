import SwiftUI
import SwiftData

struct AddGameView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var commander = ""
    @State private var selected: Set<ManaColor> = []
    @State private var bracket = 2
    @State private var won = false
    @State private var date = Date()
    @State private var notes = ""
    @State private var includeInStats = true

    var body: some View {
        NavigationStack {
            Form {
                Section("Commander") {
                    TextField("Commander name", text: $commander)
                    HStack {
                        ForEach(ManaColor.allCases) { c in
                            Button {
                                if selected.contains(c) { selected.remove(c) } else { selected.insert(c) }
                            } label: {
                                Text(c.rawValue)
                                    .font(.headline)
                                    .frame(width: 40, height: 40)
                                    .background(c.tint.opacity(selected.contains(c) ? 1 : 0.2))
                                    .foregroundStyle(c == .white || !selected.contains(c) ? .primary : Color.white)
                                    .clipShape(Circle())
                            }
                            .buttonStyle(.plain)
                            if c != .green { Spacer() }
                        }
                    }
                }
                Section("Game") {
                    Picker("Bracket", selection: $bracket) {
                        ForEach(1...5, id: \.self) { Text("\($0)").tag($0) }
                    }
                    .pickerStyle(.segmented)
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
                    Button("Save") { save() }
                        .disabled(commander.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }

    private func save() {
        let codes = ManaColor.allCases.filter(selected.contains).map(\.rawValue).joined()
        context.insert(Game(date: date,
                            commander: commander.trimmingCharacters(in: .whitespaces),
                            colorCodes: codes, bracket: bracket, won: won, notes: notes,
                            includeInStats: includeInStats))
        dismiss()
    }
}
