import SwiftUI
import UniformTypeIdentifiers

struct DeadlineEditor: View {
    @Environment(\.dismiss) private var dismiss
    @State private var draft: Deadline
    @State private var hasTime: Bool
    @State private var zoneID: String
    @State private var saving = false
    @State private var saveFailed = false
    let kinds: [String]
    let save: (Deadline) async -> Bool

    init(edit: DeadlineEdit, kinds: [String], save: @escaping (Deadline) async -> Bool) {
        _draft = State(initialValue: edit.draft)
        _hasTime = State(initialValue: edit.draft.hasTime == true)
        _zoneID = State(initialValue: edit.draft.timeZone.identifier)
        self.kinds = kinds
        self.save = save
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Deadline") {
                    TextField("Name", text: $draft.name)
                    TextField("Type", text: $draft.kind)
                    Menu("Choose a Saved Type") {
                        ForEach(kinds, id: \.self) { kind in
                            Button(kind) { draft.kind = kind }
                        }
                    }
                    Toggle("Specify Time", isOn: $hasTime)
                    DatePicker("Due", selection: $draft.date,
                               displayedComponents: hasTime ? [.date, .hourAndMinute] : [.date])
                        .environment(\.timeZone, hasTime ? TimeZone(identifier: zoneID) ?? .current : .current)
                    if hasTime {
                        TextField("Time zone identifier", text: $zoneID)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                    }
                    Toggle("Completed", isOn: $draft.completed)
                }
                Section("Conference") {
                    TextField("Website URL", text: $draft.link)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextField("Full name", text: optional($draft.fullName))
                    TextField("Event dates", text: optional($draft.eventDates))
                    TextField("Location", text: optional($draft.location))
                    TextField("Notes", text: optional($draft.notes), axis: .vertical)
                    if let url = draft.url {
                        Link("Open Conference Website", destination: url)
                    }
                    if let address = draft.overleafProjectURL, let url = ConferenceImporter.webURL(address) {
                        Link("Open Overleaf Project", destination: url)
                    }
                    ShareLink(item: calendarExport, preview: SharePreview(draft.name)) {
                        Label("Share Calendar Event", systemImage: "square.and.arrow.up")
                    }
                }
                if saveFailed {
                    Section {
                        Text("Your edit is still here. Cancel and refresh the deadlines if the shared file changed.")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .disabled(saving)
            .navigationTitle("Deadline")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.disabled(saving)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { Task { await commit() } }
                        .disabled(saving || trimmed(draft.name).isEmpty || trimmed(draft.kind).isEmpty ||
                                  (hasTime && TimeZone(identifier: zoneID) == nil) ||
                                  (!trimmed(draft.link).isEmpty && ConferenceImporter.webURL(trimmed(draft.link)) == nil))
                }
            }
        }
        .interactiveDismissDisabled(saving)
    }

    private var calendarExport: CalendarExport {
        CalendarExport(contents: Data(normalizedDraft.calendarFile().utf8))
    }

    private func optional(_ value: Binding<String?>) -> Binding<String> {
        Binding(get: { value.wrappedValue ?? "" }, set: { value.wrappedValue = $0.isEmpty ? nil : $0 })
    }

    private func trimmed(_ string: String) -> String {
        string.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var normalizedDraft: Deadline {
        var updated = draft
        updated.name = trimmed(draft.name)
        updated.kind = trimmed(draft.kind)
        updated.link = trimmed(draft.link)
        updated.hasTime = hasTime
        updated.timeZoneIdentifier = hasTime ? zoneID : nil
        if !hasTime { updated.date = Calendar.current.startOfDay(for: updated.date) }
        return updated
    }

    private func commit() async {
        saving = true
        defer { saving = false }
        if await save(normalizedDraft) { dismiss() } else { saveFailed = true }
    }
}

private struct CalendarExport: Transferable {
    let contents: Data

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: UTType(filenameExtension: "ics") ?? .data) { (event: Self) in event.contents }
            .suggestedFileName("Deadline.ics")
    }
}
