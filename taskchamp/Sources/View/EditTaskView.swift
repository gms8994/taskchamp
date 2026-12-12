import SwiftUI
import taskchampShared

public struct EditTaskView: View, UseKeyboardToolbar {
    @Environment(StoreKitManager.self) var storeKit: StoreKitManager
    @State var task: TCTask

    @Environment(\.dismiss) var dismiss
    @Environment(GlobalState.self) var globalState: GlobalState

    @State var project = ""
    @State var tags: [TCTag] = []
    @State var description = ""
    @State var status: TCTask.Status = .pending
    @State var priority: TCTask.Priority = .none

    @State var dates = TCDateAssignments()
    @State var annotationEdits = TCAnnotationEdits(annotations: [])
    @State var newAnnotationText = ""

    @State private var showTagPopover = false
    @State private var showProjectPopover = false
    @State var isShowingAlert = false
    @State var isShowingObsidianSettings = false
    @State var alertTitle = ""
    @State var alertMessage = ""
    @State var showNoteView = false

    @FocusState var focusedField: FormField?
    enum FormField {
        case description
        case annotation
    }

    init(task: TCTask) {
        description = task.description
        project = task.project ?? ""
        status = task.status
        priority = task.priority ?? .none
        tags = task.tags ?? []
        _dates = State(initialValue: TCDateAssignments(task: task))
        _annotationEdits = State(initialValue: TCAnnotationEdits(annotations: task.annotations))

        self.task = task
    }

    public var body: some View {
        Form {
            Section {
                ZStack(alignment: .topLeading) {
                    Text(description.isEmpty ? " " : description)
                        .bold()
                        .padding(.vertical, 8)
                        .padding(.horizontal, 5)
                        .opacity(0)
                    TextEditor(text: $description)
                        .focused($focusedField, equals: .description)
                        .bold()
                }
                .frame(minHeight: 40)
                SelectProjectButton(project: $project) {
                    showProjectPopover = true
                }
            } header: {
                Text("Description")
            }
            Section {
                TaskDatesSection(dates: $dates)
                if task.isRecurring, let recur = task.recur {
                    HStack {
                        Label("Recurrence", systemImage: SFSymbols.recurringTask.rawValue)
                        Spacer()
                        Text(recur)
                            .foregroundStyle(.secondary)
                    }
                }
            } header: {
                Text("Dates")
            }
            Section {
                Picker("Priority", systemImage: SFSymbols.exclamationmark.rawValue, selection: $priority) {
                    Text(TCTask.Priority.none.rawValue.capitalized)
                        .tag(TCTask.Priority.none)
                    Divider()
                    ForEach(TCTask.Priority.allCases, id: \.self) { priority in
                        if priority != .none {
                            Text(priority.rawValue.capitalized)
                        }
                    }
                }
                AddTagButton(tags: $tags) {
                    showTagPopover = true
                }
            }
            Section {
                TaskAnnotationsSection(
                    edits: $annotationEdits,
                    newText: $newAnnotationText,
                    focusedField: $focusedField
                )
            } header: {
                Text("Annotations")
            }
            if task.status == .pending {
                Section {
                    Button(action: {
                        handleStartStopTap()
                    }, label: {
                        Label(
                            task.isActive ? "Stop task" : "Start task",
                            systemImage: task.isActive ? SFSymbols.stopFill.rawValue : SFSymbols.playFill.rawValue
                        )
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                        .foregroundStyle(.white)
                    })
                    .buttonStyle(.borderedProminent)
                    .tint(task.isActive ? .orange : .green)
                    .listRowInsets(.init(top: 0, leading: 0, bottom: 0, trailing: 0))
                }
            }
            Section {
                Button(action: {
                    handleTaskActionTap()
                }, label: {
                    Label(
                        task.isDeleted ? "Restore task" : task.isCompleted ? "Mark as pending" : "Mark as completed",
                        systemImage: (task.isDeleted || task.isCompleted) ? SFSymbols.backArrow.rawValue : SFSymbols
                            .checkmark.rawValue
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                    .foregroundStyle(.white)
                })
                .buttonStyle(.borderedProminent)
                .listRowInsets(.init(top: 0, leading: 0, bottom: 0, trailing: 0))
            }
        }.toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button("Save") {
                    updateTask()
                }
                .disabled(!didChange)
                .bold()
                .tint(Color(asset: TaskchampAsset.Assets.accentColor))
            }
            ToolbarItemGroup(placement: .bottomBar) {
                Button {
                    handleObsidianTap()
                } label: {
                    Label(
                        task.hasNote ? "Open Obsidian note" : "Create Obsidian note",
                        systemImage: task.hasNote ? SFSymbols.obsidianOpen.rawValue : SFSymbols.obsidianCreate.rawValue
                    )
                    .labelStyle(.automatic)
                }
                .buttonStyle(.plain)
                .foregroundStyle(Color(asset: TaskchampAsset.Assets.accentColor))
                Spacer()
                Menu {
                    Button(role: .destructive) {
                        deleteTask()
                    } label: {
                        Label(
                            "Delete task",
                            systemImage: SFSymbols.trash.rawValue
                        )
                    }
                } label: {
                    Label("Delete", systemImage: SFSymbols.trash.rawValue)
                }
            }
            ToolbarItem(placement: .keyboard) {
                KeyboardToolbarView(
                    onPrevious: {
                        calculatePreviousField()
                    },
                    onNext: {
                        calculateNextField()
                    },
                    onDismiss: {
                        onDismissKeyboard()
                    }
                )
            }
        }
        .alert(isPresented: $isShowingAlert) {
            Alert(title: Text(alertTitle), message: Text(alertMessage), dismissButton: .default(Text("OK")))
        }
        .sheet(isPresented: $isShowingObsidianSettings) {
            ObsidianSettingsView()
        }
        .sheet(isPresented: $showTagPopover) {
            NavigationStack {
                AddTagView(selectedTags: $tags)
            }
        }
        .sheet(isPresented: $showProjectPopover) {
            NavigationStack {
                SelectProjectView(selectedProject: $project)
            }
        }
        .sheet(isPresented: $showNoteView) {
            NavigationStack {
                ObsidianNoteView(taskNote: task.obsidianNote ?? "")
            }
        }
        .navigationTitle(description)
    }
}
