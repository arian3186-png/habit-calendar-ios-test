import SwiftUI

/// Главный экран со списком привычек, фильтрами, поиском и быстрыми действиями.
@MainActor
struct HabitsListView: View {
    let container: AppContainer

    @State private var viewModel: HabitsListViewModel
    @State private var router = AppRouter()
    @State private var editMode: EditMode = .inactive
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorScheme) private var colorScheme

    init(container: AppContainer) {
        self.container = container
        self._viewModel = State(initialValue: HabitsListViewModel(container: container))
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            Color(.systemBackground)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                topBar
                    .padding(.horizontal, 18)
                    .padding(.top, 8)
                    .padding(.bottom, 6)

                List {
                    headerRows
                    contentSection
                    bottomSpacerRow
                }
                .listStyle(.plain)
                .listSectionSpacing(0)
                .scrollContentBackground(.hidden)
                .environment(\.editMode, $editMode)
            }

            bottomOverlay
        }
        .sheet(item: $router.activeSheet) { route in
            switch route {
            case .detail(let habitID):
                HabitDetailView(habitID: habitID, container: container)
            case .editor(let mode):
                HabitEditorView(mode: mode, container: container)
            case .settings:
                SettingsView(container: container)
            }
        }
        .onAppear {
            viewModel.syncIfNeeded()
            handlePendingDeepLinkIfNeeded()
        }
        .onChange(of: container.dataRevision) { _, _ in
            viewModel.syncIfNeeded()
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                viewModel.syncIfNeeded()
            }
        }
        .onChange(of: container.pendingDeepLinkHabitID) { _, _ in
            handlePendingDeepLinkIfNeeded()
        }
        .onChange(of: viewModel.canReorderManually) { _, canReorder in
            if !canReorder && editMode == .active {
                withAnimation(.snappy(duration: 0.2)) {
                    editMode = .inactive
                }
            }
        }
    }

    // MARK: - Header & Controls

    private var topBar: some View {
        HStack {
            Spacer()

            Text("Мои Цели")
                .font(.system(.headline, design: .rounded, weight: .semibold))
                .foregroundStyle(.primary)

            Spacer()
        }
        .overlay(alignment: .trailing) {
            HStack(spacing: 12) {
                Button {
                    withAnimation(.snappy(duration: 0.25)) {
                        viewModel.toggleSearch()
                    }
                } label: {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(viewModel.isSearchVisible ? Color.accentColor : Color.primary)
                        .frame(width: 28, height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Поиск")

                Menu {
                    ForEach(HabitSortOrder.allCases) { order in
                        Button {
                            container.haptics.selectionChanged()
                            withAnimation(.snappy(duration: 0.2)) {
                                viewModel.sortOrder = order
                            }
                        } label: {
                            if viewModel.sortOrder == order {
                                Label(order.title, systemImage: "checkmark")
                            } else {
                                Text(order.title)
                            }
                        }
                    }

                    if viewModel.canReorderManually {
                        Divider()

                        Button {
                            container.haptics.selectionChanged()
                            withAnimation(.snappy(duration: 0.2)) {
                                editMode = editMode == .active ? .inactive : .active
                            }
                        } label: {
                            Label(
                                editMode == .active ? "Завершить сортировку" : "Изменить порядок",
                                systemImage: editMode == .active ? "checkmark.circle" : "line.3.horizontal"
                            )
                        }
                    }
                } label: {
                    Image(systemName: "arrow.up.arrow.down")
                        .foregroundStyle(
                            (viewModel.sortOrder == .manual && editMode != .active)
                                ? Color.primary
                                : Color.accentColor
                        )
                        .frame(width: 28, height: 28)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Сортировка")

                Button {
                    router.openCreateHabit()
                } label: {
                    Image(systemName: "plus")
                        .frame(width: 28, height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Добавить привычку")
            }
            .font(.system(size: 16, weight: .medium))
            .foregroundStyle(.primary)
        }
    }

    @ViewBuilder
    private var headerRows: some View {
        if container.isUsingInMemoryFallback {
            storageFallbackBanner(
                container.storageFallbackMessage
                    ?? "Не удалось открыть локальное хранилище. Данные работают в памяти и не сохранятся после перезапуска."
            )
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 6, leading: 18, bottom: 6, trailing: 18))
            .deleteDisabled(true)
        }

        sectionHeader
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 10, leading: 18, bottom: 8, trailing: 18))
            .deleteDisabled(true)

        if viewModel.isSearchVisible {
            searchBar
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 4, leading: 18, bottom: 10, trailing: 18))
                .deleteDisabled(true)
        }

        if !viewModel.cards.isEmpty {
            filterChipsRow
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 2, leading: 18, bottom: 10, trailing: 18))
                .deleteDisabled(true)
        }

        if let errorMessage = viewModel.errorMessage {
            errorBanner(errorMessage)
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 2, leading: 18, bottom: 10, trailing: 18))
                .deleteDisabled(true)
        }
    }

    private var sectionHeader: some View {
        HStack(alignment: .firstTextBaseline) {
            Text("Привычки")
                .font(.system(.title, design: .rounded, weight: .bold))
                .foregroundStyle(.primary)

            Spacer()

            if editMode == .active {
                Button {
                    container.haptics.selectionChanged()
                    withAnimation(.snappy(duration: 0.2)) {
                        editMode = .inactive
                    }
                } label: {
                    Text("Готово")
                        .font(.system(.subheadline, design: .rounded, weight: .semibold))
                        .foregroundStyle(Color.accentColor)
                }
                .buttonStyle(.borderless)
            } else if viewModel.sortOrder != .manual {
                Text(viewModel.sortOrder.title)
                    .font(.system(.caption, design: .rounded, weight: .medium))
                    .foregroundStyle(.secondary)
            } else if viewModel.canReorderManually {
                Button {
                    container.haptics.selectionChanged()
                    withAnimation(.snappy(duration: 0.2)) {
                        editMode = .active
                    }
                } label: {
                    Label("Порядок", systemImage: "line.3.horizontal")
                        .font(.system(.caption, design: .rounded, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("Изменить порядок привычек")
            }
        }
    }

    private var searchBar: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(.secondary)

            TextField("Поиск привычек", text: $viewModel.searchText)
                .font(.system(.subheadline, design: .rounded))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()

            if !viewModel.searchText.isEmpty {
                Button {
                    viewModel.searchText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(.secondary)
                        .frame(width: 24, height: 24)
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("Очистить поиск")
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color(.secondarySystemBackground))
        )
        .transition(.opacity.combined(with: .move(edge: .top)))
    }

    private var filterChipsRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(HabitFilter.allCases) { filterOption in
                    let isSelected = viewModel.filter == filterOption
                    Button {
                        container.haptics.selectionChanged()
                        withAnimation(.snappy(duration: 0.2)) {
                            viewModel.filter = filterOption
                        }
                    } label: {
                        Text(filterOption.title)
                            .font(.system(.footnote, design: .rounded, weight: .semibold))
                            .foregroundStyle(isSelected ? Color(.systemBackground) : Color.primary.opacity(0.8))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(
                                Capsule()
                                    .fill(isSelected ? Color.primary : Color(.secondarySystemBackground))
                            )
                    }
                    .buttonStyle(.borderless)
                }
            }
            .padding(.vertical, 2)
        }
    }

    // MARK: - Content & Empty States

    @ViewBuilder
    private var contentSection: some View {
        let visibleCards = viewModel.filteredCards

        if viewModel.cards.isEmpty {
            EmptyStateView(
                title: "Пока нет привычек",
                subtitle: "Создайте собственную привычку или добавьте один из популярных шаблонов ниже.",
                systemImage: "calendar.badge.plus",
                primaryButtonTitle: "Создать привычку",
                onPrimaryAction: {
                    router.openCreateHabit()
                }
            )
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 6, leading: 18, bottom: 10, trailing: 18))
            .deleteDisabled(true)

            quickTemplatesSection
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 10, leading: 18, bottom: 6, trailing: 18))
                .deleteDisabled(true)
        } else if visibleCards.isEmpty {
            filteredEmptyState
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 6, leading: 18, bottom: 6, trailing: 18))
                .deleteDisabled(true)
        } else {
            ForEach(visibleCards) { card in
                HabitCardView(
                    card: card,
                    onSelectCard: {
                        router.openDetail(habitID: card.habit.id)
                    },
                    onTapDay: { dayKey in
                        viewModel.tapDay(habitID: card.habit.id, dayKey: dayKey)
                    },
                    onAdjustTodayCounter: { delta in
                        viewModel.adjustTodayCounter(habitID: card.habit.id, delta: delta)
                    }
                )
                .contextMenu {
                    cardContextMenu(for: card)
                }
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 7, leading: 16, bottom: 7, trailing: 16))
                .deleteDisabled(true)
            }
            .onMove(perform: viewModel.canReorderManually ? { source, destination in
                viewModel.moveHabits(from: source, to: destination)
            } : nil)
        }
    }

    @ViewBuilder
    private func cardContextMenu(for card: HabitCardPresentation) -> some View {
        Button {
            router.openDetail(habitID: card.id)
        } label: {
            Label("Открыть статистику", systemImage: "chart.bar.xaxis")
        }

        Button {
            router.openEditHabit(card.habit)
        } label: {
            Label("Изменить", systemImage: "pencil")
        }

        if !card.isCompletedToday {
            Button {
                viewModel.completeToday(habitID: card.id)
            } label: {
                Label("Выполнить сегодня", systemImage: "checkmark.circle")
            }
        }

        if card.todayValue > 0 {
            Button {
                viewModel.resetToday(habitID: card.id)
            } label: {
                Label("Сбросить сегодня", systemImage: "arrow.uturn.backward")
            }
        }

        Divider()

        Button(role: .destructive) {
            Task {
                await viewModel.archiveHabit(habitID: card.id)
            }
        } label: {
            Label("В архив", systemImage: "archivebox")
        }
    }

    @ViewBuilder
    private var filteredEmptyState: some View {
        if !viewModel.searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            EmptyStateView(
                title: "Ничего не найдено",
                subtitle: "Попробуйте изменить запрос или сбросить фильтр.",
                systemImage: "magnifyingglass",
                primaryButtonTitle: "Сбросить поиск",
                onPrimaryAction: {
                    viewModel.searchText = ""
                    viewModel.filter = .all
                }
            )
        } else if viewModel.filter == .incompleteToday {
            EmptyStateView(
                title: "На сегодня всё выполнено!",
                subtitle: "Все запланированные на сегодня привычки уже отмечены.",
                systemImage: "checkmark.circle",
                primaryButtonTitle: "Показать все",
                onPrimaryAction: {
                    viewModel.filter = .all
                }
            )
        } else {
            EmptyStateView(
                title: "На сегодня привычек нет",
                subtitle: "На этот день недели нет запланированных привычек.",
                systemImage: "calendar",
                primaryButtonTitle: "Показать все",
                onPrimaryAction: {
                    viewModel.filter = .all
                }
            )
        }
    }

    private var quickTemplatesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Быстрый старт")
                .font(.system(.headline, design: .rounded, weight: .semibold))
                .foregroundStyle(.primary)

            VStack(spacing: 10) {
                ForEach(StarterTemplates.quickTemplates) { template in
                    let palette = HabitPalette.resolve(template.theme, colorScheme: colorScheme)
                    Button {
                        withAnimation(.snappy(duration: 0.25)) {
                            viewModel.createFromTemplate(template)
                        }
                    } label: {
                        HStack(spacing: 12) {
                            Text(template.emoji)
                                .font(.system(size: 22))
                                .frame(width: 40, height: 40)
                                .background(
                                    Circle()
                                        .fill(palette.subCardBackground)
                                )

                            VStack(alignment: .leading, spacing: 2) {
                                Text(template.title)
                                    .font(.system(.subheadline, design: .rounded, weight: .semibold))
                                    .foregroundStyle(palette.accent)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.85)

                                Text(template.subtitle)
                                    .font(.system(.caption, design: .rounded))
                                    .foregroundStyle(Color.primary.opacity(colorScheme == .dark ? 0.68 : 0.55))
                                    .lineLimit(2)
                            }

                            Spacer()

                            Image(systemName: "plus.circle.fill")
                                .font(.system(size: 22))
                                .foregroundStyle(palette.accent)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                        .background(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .fill(palette.cardBackground)
                        )
                    }
                    .buttonStyle(.borderless)
                }
            }
        }
    }

    private var bottomSpacerRow: some View {
        Color.clear
            .frame(height: 112)
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())
            .deleteDisabled(true)
    }

    // MARK: - Banners & Bottom Overlay

    private func storageFallbackBanner(_ message: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.red)
                .padding(.top, 2)

            Text(message)
                .font(.system(.footnote, design: .rounded, weight: .medium))
                .foregroundStyle(.primary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.red.opacity(colorScheme == .dark ? 0.22 : 0.12))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(Color.red.opacity(colorScheme == .dark ? 0.40 : 0.24), lineWidth: 1)
                )
        )
    }

    private func errorBanner(_ message: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)

            Text(message)
                .font(.system(.footnote, design: .rounded, weight: .medium))
                .foregroundStyle(.primary)
                .frame(maxWidth: .infinity, alignment: .leading)

            Button {
                viewModel.errorMessage = nil
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 24, height: 24)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Скрыть ошибку")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.orange.opacity(colorScheme == .dark ? 0.22 : 0.12))
        )
    }

    private var bottomOverlay: some View {
        VStack(spacing: 10) {
            if let undoAction = viewModel.undoAction {
                undoToast(undoAction)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .task(id: undoAction.id) {
                        try? await Task.sleep(nanoseconds: 5_000_000_000)
                        guard !Task.isCancelled else { return }
                        if viewModel.undoAction?.id == undoAction.id {
                            withAnimation(.snappy(duration: 0.2)) {
                                viewModel.dismissUndo()
                            }
                        }
                    }
            }

            settingsFloatingButton
        }
        .padding(.horizontal, 18)
        .animation(.snappy(duration: 0.25), value: viewModel.undoAction?.id)
    }

    private func undoToast(_ action: HabitUndoAction) -> some View {
        HStack(spacing: 12) {
            Text(action.message)
                .font(.system(.footnote, design: .rounded, weight: .medium))
                .foregroundStyle(Color(.systemBackground))
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)

            Button {
                withAnimation(.snappy(duration: 0.2)) {
                    viewModel.performUndo()
                }
            } label: {
                Text("Отменить")
                    .font(.system(.footnote, design: .rounded, weight: .bold))
                    .foregroundStyle(Color.accentColor)
            }
            .buttonStyle(.plain)

            Button {
                withAnimation(.snappy(duration: 0.2)) {
                    viewModel.dismissUndo()
                }
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(Color(.systemBackground).opacity(0.75))
                    .frame(width: 22, height: 22)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Закрыть уведомление")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 11)
        .background(
            Capsule()
                .fill(Color.primary)
                .shadow(
                    color: Color.black.opacity(colorScheme == .dark ? 0.45 : 0.16),
                    radius: 12,
                    x: 0,
                    y: 4
                )
        )
    }

    private var settingsFloatingButton: some View {
        Button {
            router.openSettings()
        } label: {
            VStack(spacing: 4) {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 20))
                Text("Настройки")
                    .font(.system(.caption2, design: .rounded, weight: .medium))
            }
            .foregroundStyle(.primary)
            .padding(.horizontal, 22)
            .padding(.vertical, 10)
            .background(
                Capsule()
                    .fill(Color(.secondarySystemBackground).opacity(0.96))
                    .overlay(
                        Capsule()
                            .stroke(
                                Color.primary.opacity(colorScheme == .dark ? 0.12 : 0.06),
                                lineWidth: 1
                            )
                    )
                    .shadow(
                        color: Color.black.opacity(colorScheme == .dark ? 0.38 : 0.08),
                        radius: 12,
                        x: 0,
                        y: 4
                    )
            )
        }
        .buttonStyle(.plain)
        .padding(.bottom, 12)
        .accessibilityLabel("Настройки")
    }

    // MARK: - Navigation Helpers

    private func handlePendingDeepLinkIfNeeded() {
        guard let habitID = container.consumePendingDeepLinkHabitID() else { return }
        router.openDetail(habitID: habitID)
    }
}

#Preview("Светлая тема") {
    HabitsListView(container: AppContainer.makePreview())
        .preferredColorScheme(.light)
}

#Preview("Тёмная тема") {
    HabitsListView(container: AppContainer.makePreview())
        .preferredColorScheme(.dark)
}
