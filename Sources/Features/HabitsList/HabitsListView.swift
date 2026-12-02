import SwiftUI

/// Главный экран со списком привычек, фильтрами, поиском и быстрыми действиями.
@MainActor
struct HabitsListView: View {
    let container: AppContainer

    @State private var viewModel: HabitsListViewModel
    @State private var router = AppRouter()
    @Environment(\.scenePhase) private var scenePhase

    init(container: AppContainer) {
        self.container = container
        self._viewModel = State(initialValue: HabitsListViewModel(container: container))
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            Color(red: 0.985, green: 0.985, blue: 0.99)
                .ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    topBar

                    sectionHeader

                    if viewModel.isSearchVisible {
                        searchBar
                    }

                    if !viewModel.cards.isEmpty {
                        filterChipsRow
                    }

                    if let errorMessage = viewModel.errorMessage {
                        errorBanner(errorMessage)
                    }

                    contentSection

                    Spacer(minLength: 96)
                }
                .padding(.horizontal, 18)
                .padding(.top, 8)
            }

            settingsFloatingButton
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
            viewModel.load()
        }
        .onChange(of: container.dataRevision) { _, _ in
            viewModel.load()
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                viewModel.load()
            }
        }
    }

    // MARK: - Header & Controls

    private var topBar: some View {
        HStack {
            Spacer()

            Text("Мои Цели")
                .font(.system(size: 17, weight: .semibold, design: .rounded))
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
                } label: {
                    Image(systemName: "arrow.up.arrow.down")
                        .foregroundStyle(viewModel.sortOrder == .manual ? Color.primary : Color.accentColor)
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
        .padding(.top, 8)
    }

    private var sectionHeader: some View {
        HStack(alignment: .firstTextBaseline) {
            Text("Привычки")
                .font(.system(size: 28, weight: .bold, design: .rounded))
                .foregroundStyle(.primary)

            Spacer()

            if viewModel.sortOrder != .manual {
                Text(viewModel.sortOrder.title)
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.top, 6)
    }

    private var searchBar: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(.secondary)

            TextField("Поиск привычек", text: $viewModel.searchText)
                .font(.system(size: 15, weight: .regular, design: .rounded))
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
                .buttonStyle(.plain)
                .accessibilityLabel("Очистить поиск")
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.white)
                .shadow(color: Color.black.opacity(0.04), radius: 6, x: 0, y: 2)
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
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundStyle(isSelected ? Color.white : Color.primary.opacity(0.78))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(
                                Capsule()
                                    .fill(isSelected ? Color.primary : Color.white)
                                    .shadow(
                                        color: Color.black.opacity(isSelected ? 0.08 : 0.04),
                                        radius: 5,
                                        x: 0,
                                        y: 2
                                    )
                            )
                    }
                    .buttonStyle(.plain)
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
            VStack(spacing: 20) {
                EmptyStateView(
                    title: "Пока нет привычек",
                    subtitle: "Создайте собственную привычку или добавьте один из популярных шаблонов ниже.",
                    systemImage: "calendar.badge.plus",
                    primaryButtonTitle: "Создать привычку",
                    onPrimaryAction: {
                        router.openCreateHabit()
                    }
                )

                quickTemplatesSection
            }
        } else if visibleCards.isEmpty {
            filteredEmptyState
        } else {
            LazyVStack(spacing: 14) {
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
                }
            }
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
                .font(.system(size: 16, weight: .semibold, design: .rounded))
                .foregroundStyle(.primary)

            VStack(spacing: 10) {
                ForEach(StarterTemplates.quickTemplates) { template in
                    let palette = HabitPalette.resolve(template.theme)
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
                                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                                    .foregroundStyle(palette.accent)

                                Text(template.subtitle)
                                    .font(.system(size: 12, weight: .regular, design: .rounded))
                                    .foregroundStyle(Color.black.opacity(0.55))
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
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func errorBanner(_ message: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)

            Text(message)
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundStyle(.primary)
                .frame(maxWidth: .infinity, alignment: .leading)

            Button {
                viewModel.errorMessage = nil
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.orange.opacity(0.12))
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
                    .font(.system(size: 11, weight: .medium, design: .rounded))
            }
            .foregroundStyle(.primary)
            .padding(.horizontal, 22)
            .padding(.vertical, 10)
            .background(
                Capsule()
                    .fill(Color.white.opacity(0.95))
                    .shadow(color: Color.black.opacity(0.08), radius: 12, x: 0, y: 4)
            )
        }
        .buttonStyle(.plain)
        .padding(.bottom, 12)
        .accessibilityLabel("Настройки")
    }
}

#Preview {
    HabitsListView(container: AppContainer.makePreview())
}
