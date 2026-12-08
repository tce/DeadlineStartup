import SwiftUI

struct ConferenceImportSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var url = ""
    @State private var result: ConferenceDraft?
    @State private var failure: String?
    @State private var request: Task<Void, Never>?
    @State private var editing: DeadlineEdit?
    let kinds: [String]
    let existing: () -> [Deadline]
    let save: (Deadline, Deadline?) async -> Bool

    var body: some View {
        NavigationStack {
            Form {
                Section("Conference Website") {
                    TextField("https://", text: $url)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Button("Find Deadlines", action: find)
                        .disabled(request != nil || ConferenceImporter.webURL(address) == nil)
                    if request != nil { ProgressView("Reading website") }
                    if let failure { Text(failure).foregroundStyle(.secondary) }
                }
                if let result {
                    Section("Review a Deadline") {
                        ForEach(result.candidates) { candidate in
                            Button {
                                review(result.deadline, candidate: candidate)
                            } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(candidate.kind).font(.headline)
                                    Text(candidate.evidence).font(.caption)
                                }
                            }
                        }
                        if result.candidates.isEmpty {
                            Button("Enter Date Manually") { review(result.deadline, candidate: nil) }
                        }
                        ForEach(result.warnings, id: \.self) { warning in
                            Text(warning).font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .navigationTitle("Import Conference")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
            }
        }
        .onDisappear { request?.cancel() }
        .sheet(item: $editing) { edit in
            DeadlineEditor(edit: edit, kinds: kinds) { deadline in
                await save(deadline, edit.original)
            }
        }
    }

    private var address: String { url.trimmingCharacters(in: .whitespacesAndNewlines) }

    private func find() {
        let input = address
        result = nil
        failure = nil
        request = Task {
            defer { request = nil }
            do {
                let draft = try await ConferenceImporter().analyze(input)
                try Task.checkCancellation()
                result = draft
            } catch {
                if !Task.isCancelled { failure = error.localizedDescription }
            }
        }
    }

    private func review(_ base: Deadline, candidate: DeadlineCandidate?) {
        var draft = base
        if let candidate {
            draft.date = candidate.date
            draft.kind = candidate.kind
            draft.hasTime = candidate.hasTime
            draft.timeZoneIdentifier = candidate.timeZone
        }
        let original = existing().first {
            $0.isSameConference(as: draft) &&
            $0.kind.caseInsensitiveCompare(draft.kind) == .orderedSame &&
            ($0.date == draft.date || ($0.hasTime != true && draft.hasTime != true &&
                                       Calendar.current.isDate($0.date, inSameDayAs: draft.date)))
        }
        editing = DeadlineEdit(draft: original ?? draft, original: original)
    }
}
