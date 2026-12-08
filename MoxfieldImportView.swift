import SwiftUI
import SwiftData
import UniformTypeIdentifiers

/// Sheet that loads a Moxfield user's decks and adds the chosen ones to the app.
struct MoxfieldImportView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var existing: [Deck]

    @State private var username = ""
    @State private var loading = false
    @State private var errorText: String?
    @State private var notice: String?
    @State private var allDecks: [ImportedDeck] = []   // every row parsed, any format
    @State private var selected: Set<String> = []      // Moxfield ids
    @State private var showingFilePicker = false

    private var existingNames: Set<String> { Set(existing.map { $0.name.lowercased() }) }

    /// Rows whose format is in MoxfieldImporter.allowedFormats.
    private var candidates: [ImportedDeck] {
        allDecks.filter { MoxfieldImporter.allowedFormats.contains($0.format) }
    }

    /// Format labels that were skipped, for the footer.
    private var skippedFormats: String {
        Set(allDecks.map(\.format))
            .subtracting(MoxfieldImporter.allowedFormats)
            .sorted()
            .joined(separator: ", ")
    }

    /// Candidate ids that can't be imported, with the reason shown in the row.
    private var blocked: [String: String] {
        var reasons: [String: String] = [:]
        var seen = existingNames
        for d in candidates {
            let key = d.name.lowercased()
            if existingNames.contains(key) {
                reasons[d.id] = "Already in app"
            } else if seen.contains(key) {
                reasons[d.id] = "Duplicate name on Moxfield"
            }
            seen.insert(key)
        }
        return reasons
    }

    private var toImport: [ImportedDeck] {
        candidates.filter { blocked[$0.id] == nil && selected.contains($0.id) }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Moxfield username") {
                    TextField("e.g. keshel", text: $username)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Button {
                        Task { await fetch() }
                    } label: {
                        if loading { ProgressView() } else { Text("Load decks") }
                    }
                    .disabled(loading || username.trimmingCharacters(in: .whitespaces).isEmpty)
                    Button("Import from saved page file…") { showingFilePicker = true }
                }

                if let errorText {
                    Section { Text(errorText).foregroundStyle(.red) }
                }
                if let notice {
                    Section { Text(notice).font(.caption).foregroundStyle(.secondary) }
                }
                if !allDecks.isEmpty {
                    previewSection
                }
            }
            .navigationTitle("Import from Moxfield")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Import \(toImport.count)") { importSelected() }
                        .disabled(toImport.isEmpty)
                }
            }
            .fileImporter(isPresented: $showingFilePicker,
                          allowedContentTypes: [.html, .data, .text]) { result in
                switch result {
                case .success(let url): loadFile(url)
                case .failure(let error): errorText = error.localizedDescription
                }
            }
        }
    }

    @ViewBuilder
    private var previewSection: some View {
        Section {
            ForEach(candidates) { d in
                row(d)
            }
        } header: {
            Text("\(candidates.count) decks in allowed formats")
        } footer: {
            if !skippedFormats.isEmpty {
                Text("Skipped \(allDecks.count - candidates.count) deck(s) not in an allowed format (\(skippedFormats)).")
            }
        }
    }

    private func row(_ d: ImportedDeck) -> some View {
        let reason = blocked[d.id]
        let isOn = selected.contains(d.id)
        let icon: String
        let iconColor: Color
        if reason != nil {
            icon = "minus.circle"; iconColor = .secondary
        } else if isOn {
            icon = "checkmark.circle.fill"; iconColor = .accentColor
        } else {
            icon = "circle"; iconColor = .secondary
        }
        return Button {
            guard reason == nil else { return }
            if isOn { selected.remove(d.id) } else { selected.insert(d.id) }
        } label: {
            HStack {
                Image(systemName: icon).foregroundStyle(iconColor)
                VStack(alignment: .leading, spacing: 4) {
                    Text(d.name).font(.headline)
                    HStack(spacing: 8) {
                        ColorPips(colors: d.colors)
                        Text(bracketText(d))
                        if let reason { Text(reason) }
                    }
                    .font(.caption).foregroundStyle(.secondary)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func bracketText(_ d: ImportedDeck) -> String {
        if let b = d.bracket { return "Bracket \(b)" }
        return "Bracket \(MoxfieldImporter.defaultBracket) (default)"
    }

    private func fetch() async {
        loading = true
        errorText = nil
        notice = nil
        defer { loading = false }
        do {
            let result = try await MoxfieldImporter.fetch(username: username)
            apply(result.decks)
            if result.fromCache {
                notice = "Showing the last result for this user. No new request was made."
            }
        } catch {
            errorText = error.localizedDescription
        }
    }

    private func loadFile(_ url: URL) {
        errorText = nil
        notice = nil
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        do {
            let text = try String(contentsOf: url, encoding: .utf8)
            let decks = MoxfieldParser.parse(html: text)
            if decks.isEmpty {
                errorText = "No deck rows were found in that file."
            } else {
                apply(decks)
            }
        } catch {
            errorText = error.localizedDescription
        }
    }

    /// Shows the parsed rows and selects every row that can be imported.
    private func apply(_ decks: [ImportedDeck]) {
        allDecks = decks
        selected = Set(candidates.map(\.id)).subtracting(blocked.keys)
    }

    private func importSelected() {
        for d in toImport {
            context.insert(Deck(name: d.name,
                                commander: d.name,   // placeholder: the page has no commander column
                                colorCodes: d.colorCodes,
                                bracket: d.bracket ?? MoxfieldImporter.defaultBracket))
        }
        dismiss()
    }
}
