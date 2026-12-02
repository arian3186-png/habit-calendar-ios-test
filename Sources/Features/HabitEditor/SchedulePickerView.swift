import SwiftUI

/// Компонент выбора расписания привычки: ежедневно, по дням недели или N раз в неделю.
struct SchedulePickerView: View {
    @Binding var scheduleKind: EditorScheduleKind
    @Binding var selectedWeekdays: Set<Weekday>
    @Binding var weeklyTarget: Int
    let palette: HabitPalette
    var onSelectionChanged: (() -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            scheduleKindSelector

            switch scheduleKind {
            case .daily:
                Text("Выполнять привычку каждый день")
                    .font(.system(size: 13, weight: .regular, design: .rounded))
                    .foregroundStyle(.secondary)

            case .weekdays:
                weekdaySelector

            case .weeklyTarget:
                weeklyTargetSelector
            }
        }
        .padding(.vertical, 4)
        .animation(.easeInOut(duration: 0.2), value: scheduleKind)
    }

    // MARK: - Subviews

    private var scheduleKindSelector: some View {
        HStack(spacing: 6) {
            ForEach(EditorScheduleKind.allCases) { kind in
                let isSelected = scheduleKind == kind
                Button {
                    scheduleKind = kind
                    onSelectionChanged?()
                } label: {
                    Text(kind.title)
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)
                        .foregroundStyle(isSelected ? .white : .primary.opacity(0.8))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .padding(.horizontal, 6)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(isSelected ? palette.accent : Color.clear)
                        )
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(4)
        .background(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(palette.cardBackground)
        )
    }

    private var weekdaySelector: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 0) {
                ForEach(Weekday.mondayFirstOrder) { weekday in
                    let isSelected = selectedWeekdays.contains(weekday)
                    Button {
                        toggleWeekday(weekday)
                    } label: {
                        Text(weekday.shortTitle)
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundStyle(isSelected ? .white : palette.accent)
                            .frame(width: 36, height: 36)
                            .background(
                                Circle()
                                    .fill(isSelected ? palette.accent : palette.mutedCircle)
                            )
                    }
                    .buttonStyle(.plain)
                    .frame(maxWidth: .infinity)
                    .accessibilityLabel(weekday.shortTitle)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }

            if selectedWeekdays.isEmpty {
                Text("Выберите хотя бы один день недели")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(.red)
            } else {
                Text(HabitSchedule.weekdays(selectedWeekdays).summaryTitle)
                    .font(.system(size: 13, weight: .regular, design: .rounded))
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var weeklyTargetSelector: some View {
        Stepper(value: $weeklyTarget, in: 1...7) {
            HStack(spacing: 6) {
                Text("Цель:")
                    .font(.system(size: 15, weight: .regular, design: .rounded))
                    .foregroundStyle(.secondary)
                Text(HabitSchedule.weeklyTarget(daysPerWeek: weeklyTarget).summaryTitle)
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundStyle(.primary)
            }
        }
        .onChange(of: weeklyTarget) { _, _ in
            onSelectionChanged?()
        }
    }

    // MARK: - Actions

    private func toggleWeekday(_ weekday: Weekday) {
        if selectedWeekdays.contains(weekday) {
            selectedWeekdays.remove(weekday)
        } else {
            selectedWeekdays.insert(weekday)
        }
        onSelectionChanged?()
    }
}

private struct SchedulePreviewContainer: View {
    @State private var kind: EditorScheduleKind = .weekdays
    @State private var weekdays: Set<Weekday> = [.monday, .wednesday, .friday]
    @State private var target = 3

    var body: some View {
        Form {
            Section("Расписание") {
                SchedulePickerView(
                    scheduleKind: $kind,
                    selectedWeekdays: $weekdays,
                    weeklyTarget: $target,
                    palette: HabitPalette.resolve(.amber)
                )
            }
        }
    }
}

#Preview {
    SchedulePreviewContainer()
}
