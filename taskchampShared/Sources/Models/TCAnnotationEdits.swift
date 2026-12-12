import Foundation

/// Annotation changes made on the edit screen. Nothing is written until the task is saved.
/// The Obsidian note link is left out: the toolbar manages it.
public struct TCAnnotationEdits: Equatable {
    public enum Item: Hashable, Identifiable {
        case saved(TCAnnotation)
        case new(index: Int, text: String)

        public var id: String {
            switch self {
            case let .saved(annotation): "saved-\(annotation.entrySeconds)"
            case let .new(index, _): "new-\(index)"
            }
        }

        public var text: String {
            switch self {
            case let .saved(annotation): annotation.description
            case let .new(_, text): text
            }
        }
    }

    public let original: [TCAnnotation]
    public private(set) var removed: [TCAnnotation] = []
    public private(set) var added: [String] = []

    public init(annotations: [TCAnnotation]) {
        original = annotations.filter { !$0.isObsidianNote }
    }

    /// Saved annotations that are not removed, oldest first, then the new ones in the order added.
    public var items: [Item] {
        let kept = original.filter { !removed.contains($0) }.map(Item.saved)
        let new = added.enumerated().map { Item.new(index: $0.offset, text: $0.element) }
        return kept + new
    }

    public var hasChanges: Bool {
        !removed.isEmpty || !added.isEmpty
    }

    /// Adds an annotation. Returns false, and adds nothing, when the text is blank.
    @discardableResult
    public mutating func add(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        added.append(trimmed)
        return true
    }

    public mutating func remove(_ item: Item) {
        switch item {
        case let .saved(annotation):
            if original.contains(annotation), !removed.contains(annotation) {
                removed.append(annotation)
            }
        case let .new(index, _):
            if added.indices.contains(index) {
                added.remove(at: index)
            }
        }
    }
}
