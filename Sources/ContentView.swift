import SwiftUI

struct ContentView: View {
    @State private var selectedHabit: HabitItem?
    private let habits = HabitItem.samples

    var body: some View {
        ZStack(alignment: .bottom) {
            Color(red: 0.985, green: 0.985, blue: 0.99)
                .ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    // Верхняя навигационная панель
                    HStack {
                        Spacer()

                        Text("Мои Цели")
                            .font(.system(size: 17, weight: .semibold, design: .rounded))
                            .foregroundColor(.primary)

                        Spacer()
                    }
                    .overlay(alignment: .trailing) {
                        HStack(spacing: 14) {
                            Image(systemName: "magnifyingglass")
                            Image(systemName: "arrow.up.arrow.down")
                            Image(systemName: "plus")
                        }
                        .font(.system(size: 16, weight: .medium))
                        .foregroundColor(.primary)
                    }
                    .padding(.top, 8)

                    // Заголовок секции
                    HStack {
                        Text("Привычки")
                            .font(.system(size: 28, weight: .bold, design: .rounded))
                            .foregroundColor(.primary)

                        Spacer()

                        Image(systemName: "chevron.down")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(.secondary)
                    }
                    .padding(.top, 6)

                    // Карточки привычек
                    VStack(spacing: 14) {
                        ForEach(habits) { habit in
                            Button {
                                selectedHabit = habit
                            } label: {
                                HabitCardView(habit: habit)
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    Spacer(minLength: 90)
                }
                .padding(.horizontal, 18)
                .padding(.top, 8)
            }

            // Нижняя панель настроек в стиле iOS
            HStack {
                VStack(spacing: 4) {
                    Image(systemName: "gearshape.fill")
                        .font(.system(size: 20))
                    Text("Настройки")
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                }
                .foregroundColor(.primary)
                .padding(.horizontal, 22)
                .padding(.vertical, 10)
                .background(
                    Capsule()
                        .fill(Color.white.opacity(0.95))
                        .shadow(color: Color.black.opacity(0.08), radius: 12, x: 0, y: 4)
                )
            }
            .padding(.bottom, 12)
        }
        .sheet(item: $selectedHabit) { habit in
            HabitDetailView(habit: habit)
        }
    }
}