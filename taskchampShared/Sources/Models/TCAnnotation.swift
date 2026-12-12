import Foundation
import Taskchampion

/// A task annotation. Taskchampion keys annotations by their entry time in whole seconds.
public struct TCAnnotation: Hashable, Identifiable {
    public let entry: Date
    public let description: String

    public init(entry: Date, description: String) {
        self.entry = entry
        self.description = description
    }

    /// Nil when the entry time is not a number of seconds.
    public init?(from rustAnnotation: AnnotationRef) {
        guard let seconds = TimeInterval(rustAnnotation.get_entry().toString()) else { return nil }
        entry = Date(timeIntervalSince1970: seconds)
        description = rustAnnotation.get_description().toString()
    }

    public var id: Int {
        entrySeconds
    }

    /// The entry time as Unix seconds, the key Taskchampion stores the annotation under.
    public var entrySeconds: Int {
        Int(entry.timeIntervalSince1970.rounded(.down))
    }

    /// True for the annotation that links the task to its Obsidian note.
    /// The edit screen shows that link in the toolbar, not in the annotations list.
    public var isObsidianNote: Bool {
        description.starts(with: "task-note:")
    }
}
