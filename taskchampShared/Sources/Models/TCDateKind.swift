import Foundation

/// The task dates that the edit screen can set. `start` is not here: the Start/Stop button owns it.
public enum TCDateKind: String, CaseIterable, Identifiable {
    case due
    case scheduled
    case wait
    case until

    public var id: String {
        rawValue
    }

    public var label: String {
        switch self {
        case .due: "Due"
        case .scheduled: "Scheduled"
        case .wait: "Wait"
        case .until: "Until"
        }
    }

    public var systemImage: String {
        switch self {
        case .due: SFSymbols.calendar.rawValue
        case .scheduled: SFSymbols.calendarClock.rawValue
        case .wait: SFSymbols.hourglass.rawValue
        case .until: SFSymbols.calendarXmark.rawValue
        }
    }
}

/// The dates assigned to a task, keyed by kind. At most one date per kind.
public struct TCDateAssignments: Equatable {
    public private(set) var dates: [TCDateKind: Date]

    public init(dates: [TCDateKind: Date] = [:]) {
        self.dates = dates
    }

    public init(task: TCTask) {
        var dates: [TCDateKind: Date] = [:]
        dates[.due] = task.due
        dates[.scheduled] = task.scheduled
        dates[.wait] = task.wait
        dates[.until] = task.until
        self.dates = dates
    }

    public subscript(kind: TCDateKind) -> Date? {
        dates[kind]
    }

    /// The assigned dates in display order: due, scheduled, wait, until.
    public var ordered: [(kind: TCDateKind, date: Date)] {
        TCDateKind.allCases.compactMap { kind in
            dates[kind].map { (kind, $0) }
        }
    }

    public var isEmpty: Bool {
        dates.isEmpty
    }

    /// Sets the date of `kind`, replacing any date it had.
    /// If `editing` names a different kind, that date moves to `kind`: the old kind is removed.
    public mutating func assign(_ date: Date, to kind: TCDateKind, editing: TCDateKind? = nil) {
        if let editing, editing != kind {
            dates[editing] = nil
        }
        dates[kind] = date
    }

    public mutating func remove(_ kind: TCDateKind) {
        dates[kind] = nil
    }

    /// Combines the day picked in the date picker with the time.
    /// With no time, due uses the user's default due time and the other kinds use the start of the day,
    /// as Taskwarrior does for a date with no time.
    public static func resolve(
        day: Date,
        time: Date?,
        kind: TCDateKind,
        defaultDueTime: Date?,
        calendar: Calendar = .current
    ) -> Date {
        var components = calendar.dateComponents([.year, .month, .day], from: day)
        let timeSource = time ?? (kind == .due ? defaultDueTime : nil)
        if let timeSource {
            let timeComponents = calendar.dateComponents([.hour, .minute], from: timeSource)
            components.hour = timeComponents.hour
            components.minute = timeComponents.minute
        }
        return calendar.date(from: components) ?? calendar.startOfDay(for: day)
    }

    /// False when `date` is at midnight, which is how a date with no time is stored.
    public static func hasTime(_ date: Date, calendar: Calendar = .current) -> Bool {
        let components = calendar.dateComponents([.hour, .minute], from: date)
        return components.hour != 0 || components.minute != 0
    }
}
