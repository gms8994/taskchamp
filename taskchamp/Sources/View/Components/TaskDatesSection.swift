import SwiftUI
import taskchampShared

extension TCDateKind {
    var color: Color {
        switch self {
        case .due: .orange
        case .scheduled: .blue
        case .wait: .gray
        case .until: .purple
        }
    }

    /// "Oct 15" or "Oct 15, 5:00 PM", with the year when it is not the current year.
    static func shortText(_ date: Date, calendar: Calendar = .current) -> String {
        var format = Date.FormatStyle.dateTime.month(.abbreviated).day()
        if !calendar.isDate(date, equalTo: .now, toGranularity: .year) {
            format = format.year()
        }
        if TCDateAssignments.hasTime(date, calendar: calendar) {
            format = format.hour().minute()
        }
        return date.formatted(format)
    }
}

/// The rows of the Dates section: the assigned dates as chips, an "Add date" row, and the
/// composer, where the user picks a date and then picks what it means (due, scheduled, wait, until).
/// Tapping a chip opens the composer for that date.
struct TaskDatesSection: View {
    @Binding var dates: TCDateAssignments

    @State private var isComposerOpen = false
    @State private var editing: TCDateKind?
    @State private var day = Date()
    @State private var time = Date()
    @State private var hasTime = false
    @State private var isTimeShowing = false

    var body: some View {
        if !dates.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(dates.ordered, id: \.kind) { entry in
                        chip(entry.kind, entry.date)
                    }
                }
            }
        }
        if isComposerOpen {
            composer
        } else {
            Button {
                openComposer(for: nil)
            } label: {
                Label("Add date", systemImage: SFSymbols.plus.rawValue)
            }
        }
    }

    private func chip(_ kind: TCDateKind, _ date: Date) -> some View {
        HStack(spacing: 6) {
            Button {
                openComposer(for: kind)
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: kind.systemImage)
                    Text(kind.label)
                        .bold()
                    Text(TCDateKind.shortText(date))
                }
                .font(.footnote)
                .foregroundStyle(.primary)
            }
            .accessibilityLabel("\(kind.label), \(TCDateKind.shortText(date))")
            .accessibilityHint("Edit date")
            Button {
                withAnimation {
                    if editing == kind {
                        closeComposer()
                    }
                    dates.remove(kind)
                }
            } label: {
                Image(systemName: SFSymbols.xmarkCircleFill.rawValue)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .accessibilityLabel("Remove \(kind.label) date")
        }
        .buttonStyle(.borderless)
        .padding(5)
        .background(
            RoundedRectangle(cornerRadius: 5)
                .fill(kind.color.opacity(editing == kind ? 0.4 : 0.2))
        )
    }

    @ViewBuilder private var composer: some View {
        HStack {
            Spacer()
            DatePicker("Date", selection: $day, displayedComponents: [.date])
                .datePickerStyle(.graphical)
                .labelsHidden()
            Spacer()
        }
        .listRowInsets(.init(top: 0, leading: 10, bottom: 0, trailing: 10))
        FormDateToggleButton(isOnlyTime: true, date: $time, isSet: $hasTime, isDateShowing: $isTimeShowing)
            .onChange(of: hasTime) { _, newValue in
                withAnimation {
                    isTimeShowing = newValue
                }
            }
        ForEach(TCDateKind.allCases) { kind in
            Button {
                assign(to: kind)
            } label: {
                HStack {
                    Label {
                        Text("Set as \(kind.label)")
                            .foregroundStyle(.primary)
                    } icon: {
                        Image(systemName: kind.systemImage)
                            .foregroundStyle(kind.color)
                    }
                    Spacer()
                    if let hint = hint(for: kind) {
                        Text(hint)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        HStack {
            Button("Cancel") {
                withAnimation {
                    closeComposer()
                }
            }
            Spacer()
            if let editing {
                Button("Remove", role: .destructive) {
                    withAnimation {
                        dates.remove(editing)
                        closeComposer()
                    }
                }
            }
        }
        .buttonStyle(.borderless)
    }

    /// "Current" for the date being edited, or "Replaces <date>" when the kind already has a date.
    private func hint(for kind: TCDateKind) -> String? {
        if kind == editing {
            return "Current"
        }
        if let existing = dates[kind] {
            return "Replaces \(TCDateKind.shortText(existing))"
        }
        return nil
    }

    private func openComposer(for kind: TCDateKind?) {
        let existing = kind.flatMap { dates[$0] }
        editing = kind
        day = existing ?? Date()
        hasTime = existing.map { TCDateAssignments.hasTime($0) } ?? false
        time = existing ?? UserDefaultsManager.standard.defaultDueTime() ?? Date()
        isTimeShowing = false
        withAnimation {
            isComposerOpen = true
        }
    }

    private func closeComposer() {
        isComposerOpen = false
        editing = nil
        isTimeShowing = false
    }

    private func assign(to kind: TCDateKind) {
        let date = TCDateAssignments.resolve(
            day: day,
            time: hasTime ? time : nil,
            kind: kind,
            defaultDueTime: UserDefaultsManager.standard.defaultDueTime()
        )
        withAnimation {
            dates.assign(date, to: kind, editing: editing)
            closeComposer()
        }
    }
}
