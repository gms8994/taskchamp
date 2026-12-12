import Foundation
@testable import taskchampShared
import Testing

private var utc: Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "UTC") ?? .gmt
    return calendar
}

private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0, _ minute: Int = 0) -> Date {
    utc.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute)) ?? .distantPast
}

@Suite("Date assignments")
struct TCDateAssignmentsTests {
    @Test
    func readsAllDateKindsFromTask() {
        var task = TCTask(uuid: UUID().uuidString, description: "Task", status: .pending, due: date(2_026, 10, 14, 19))
        task.scheduled = date(2_026, 10, 13, 9)
        task.wait = date(2_026, 10, 14, 18)
        task.until = date(2_026, 10, 20)

        let dates = TCDateAssignments(task: task)

        #expect(dates.ordered.map(\.kind) == [.due, .scheduled, .wait, .until])
        #expect(dates[.wait] == date(2_026, 10, 14, 18))
    }

    @Test
    func assignAddsAndReplacesDateOfKind() {
        var dates = TCDateAssignments()
        dates.assign(date(2_026, 10, 14), to: .due)
        dates.assign(date(2_026, 10, 15), to: .due)
        #expect(dates.dates == [.due: date(2_026, 10, 15)])
    }

    @Test
    func assigningEditedDateToOtherKindMovesIt() {
        var dates = TCDateAssignments(dates: [.due: date(2_026, 10, 14)])
        dates.assign(date(2_026, 10, 14), to: .wait, editing: .due)
        #expect(dates.dates == [.wait: date(2_026, 10, 14)])
    }

    @Test
    func movingOntoKindThatHasDateReplacesIt() {
        var dates = TCDateAssignments(dates: [.due: date(2_026, 10, 14), .wait: date(2_026, 10, 1)])
        dates.assign(date(2_026, 10, 14), to: .wait, editing: .due)
        #expect(dates.dates == [.wait: date(2_026, 10, 14)])
    }

    @Test
    func removeClearsOnlyThatKind() {
        var dates = TCDateAssignments(dates: [.due: date(2_026, 10, 14), .until: date(2_026, 11, 1)])
        dates.remove(.due)
        #expect(dates.dates == [.until: date(2_026, 11, 1)])
    }

    @Test
    func resolveUsesPickedTime() {
        let result = TCDateAssignments.resolve(
            day: date(2_026, 10, 14, 3),
            time: date(2_000, 1, 1, 17, 30),
            kind: .wait,
            defaultDueTime: date(2_000, 1, 1, 9),
            calendar: utc
        )
        #expect(result == date(2_026, 10, 14, 17, 30))
    }

    @Test
    func resolveWithoutTimeUsesDefaultDueTimeOnlyForDue() {
        let defaultTime = date(2_000, 1, 1, 9)
        let due = TCDateAssignments.resolve(
            day: date(2_026, 10, 14, 15), time: nil, kind: .due, defaultDueTime: defaultTime, calendar: utc
        )
        let wait = TCDateAssignments.resolve(
            day: date(2_026, 10, 14, 15), time: nil, kind: .wait, defaultDueTime: defaultTime, calendar: utc
        )
        #expect(due == date(2_026, 10, 14, 9))
        #expect(wait == date(2_026, 10, 14))
    }

    @Test
    func resolveWithoutTimeOrDefaultIsStartOfDay() {
        let due = TCDateAssignments.resolve(
            day: date(2_026, 10, 14, 15), time: nil, kind: .due, defaultDueTime: nil, calendar: utc
        )
        #expect(due == date(2_026, 10, 14))
    }

    @Test
    func hasTimeIsFalseOnlyAtMidnight() {
        #expect(!TCDateAssignments.hasTime(date(2_026, 10, 14), calendar: utc))
        #expect(TCDateAssignments.hasTime(date(2_026, 10, 14, 0, 1), calendar: utc))
    }
}

@Suite("Annotation edits")
struct TCAnnotationEditsTests {
    private let first = TCAnnotation(entry: Date(timeIntervalSince1970: 1_794_340_000), description: "Quote received")
    private let note = TCAnnotation(entry: Date(timeIntervalSince1970: 1_794_340_100), description: "task-note: Visit")
    private let second = TCAnnotation(entry: Date(timeIntervalSince1970: 1_794_340_200), description: "Booked")

    @Test
    func hidesObsidianNoteLink() {
        let edits = TCAnnotationEdits(annotations: [first, note, second])
        #expect(edits.items.map(\.text) == ["Quote received", "Booked"])
        #expect(!edits.hasChanges)
    }

    @Test
    func addTrimsTextAndIgnoresBlank() {
        var edits = TCAnnotationEdits(annotations: [])
        let addedBlank = edits.add("   \n")
        let addedText = edits.add("  Call back  ")
        #expect(!addedBlank)
        #expect(addedText)
        #expect(edits.added == ["Call back"])
        #expect(edits.hasChanges)
    }

    @Test
    func removingSavedAnnotationRecordsIt() {
        var edits = TCAnnotationEdits(annotations: [first, second])
        edits.remove(.saved(first))
        edits.remove(.saved(first))
        #expect(edits.removed == [first])
        #expect(edits.items == [.saved(second)])
    }

    @Test
    func removingNewAnnotationDropsIt() {
        var edits = TCAnnotationEdits(annotations: [first])
        edits.add("one")
        edits.add("two")
        edits.remove(.new(index: 0, text: "one"))
        #expect(edits.added == ["two"])
        #expect(edits.removed.isEmpty)
        #expect(edits.items == [.saved(first), .new(index: 0, text: "two")])
    }

    @Test
    func cannotRemoveObsidianNoteLink() {
        var edits = TCAnnotationEdits(annotations: [note])
        edits.remove(.saved(note))
        #expect(edits.removed.isEmpty)
    }
}

/// Saves through a real on-disk replica, as the edit screen does.
@MainActor
@Suite("Saving task details", .serialized)
struct UpdateTaskDetailsTests {
    private func makeService() throws -> TaskchampionService {
        let service = TaskchampionService()
        service.pauseSyncing()
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try service.setDbUrl(path: directory.path)
        return service
    }

    private func makeTask(_ service: TaskchampionService) throws -> TCTask {
        let task = TCTask(
            uuid: UUID().uuidString,
            description: "Insulation visit",
            status: .pending,
            due: Date(timeIntervalSince1970: 1_794_348_000)
        )
        try service.createTask(task)
        return task
    }

    @Test
    func savesScheduledWaitAndUntil() throws {
        let service = try makeService()
        let task = try makeTask(service)
        let dates = TCDateAssignments(dates: [
            .due: Date(timeIntervalSince1970: 1_794_348_000),
            .scheduled: Date(timeIntervalSince1970: 1_794_340_000),
            .wait: Date(timeIntervalSince1970: 1_794_344_400),
            .until: Date(timeIntervalSince1970: 1_794_400_000)
        ])

        try service.updateTaskDetails(task, dates: dates)

        let saved = try service.getTask(uuid: task.uuid)
        #expect(TCDateAssignments(task: saved) == dates)
    }

    @Test
    func clearsDatesThatWereRemoved() throws {
        let service = try makeService()
        let task = try makeTask(service)
        try service.updateTaskDetails(task, dates: TCDateAssignments(dates: [
            .due: Date(timeIntervalSince1970: 1_794_348_000),
            .wait: Date(timeIntervalSince1970: 1_794_344_400)
        ]))

        var withoutDue = task
        withoutDue.due = nil
        try service.updateTaskDetails(withoutDue, dates: TCDateAssignments())

        let saved = try service.getTask(uuid: task.uuid)
        #expect(saved.due == nil)
        #expect(saved.wait == nil)
    }

    @Test
    func addsAndRemovesAnnotations() throws {
        let service = try makeService()
        let task = try makeTask(service)
        let dates = TCDateAssignments(task: task)

        try service.updateTaskDetails(task, dates: dates, annotationsToAdd: ["first", "second"])
        let afterAdd = try service.getTask(uuid: task.uuid)
        #expect(afterAdd.annotations.map(\.description).sorted() == ["first", "second"])

        let first = try #require(afterAdd.annotations.first { $0.description == "first" })
        try service.updateTaskDetails(task, dates: dates, annotationsToRemove: [first])
        let afterRemove = try service.getTask(uuid: task.uuid)
        #expect(afterRemove.annotations.map(\.description) == ["second"])
    }
}
