import SwiftUI
import taskchampShared

/// The rows of the Annotations section: one row per annotation, swipe to delete,
/// and a field to add one. Changes are kept in `edits` until the task is saved.
struct TaskAnnotationsSection: View {
    @Binding var edits: TCAnnotationEdits
    /// Text in the add field. The edit screen also adds it on save, so typed text is not lost.
    @Binding var newText: String
    var focusedField: FocusState<EditTaskView.FormField?>.Binding

    var body: some View {
        ForEach(edits.items) { item in
            VStack(alignment: .leading, spacing: 2) {
                Text(item.text)
                switch item {
                case let .saved(annotation):
                    Text(annotation.entry, format: .dateTime.month(.abbreviated).day().year().hour().minute())
                        .font(.caption)
                        .foregroundStyle(.secondary)
                case .new:
                    Text("Added when you save")
                        .font(.caption)
                        .foregroundStyle(.tint)
                }
            }
            .swipeActions(edge: .trailing) {
                Button(role: .destructive) {
                    withAnimation {
                        edits.remove(item)
                    }
                } label: {
                    Label("Delete", systemImage: SFSymbols.trash.rawValue)
                }
            }
        }
        HStack {
            Label {
                TextField("Add annotation", text: $newText)
                    .focused(focusedField, equals: .annotation)
                    .submitLabel(.done)
                    .onSubmit(add)
            } icon: {
                Image(systemName: SFSymbols.textBubble.rawValue)
                    .foregroundStyle(.tint)
            }
            Button("Add", action: add)
                .buttonStyle(.borderless)
                .disabled(newText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
    }

    private func add() {
        withAnimation {
            if edits.add(newText) {
                newText = ""
            }
        }
    }
}
