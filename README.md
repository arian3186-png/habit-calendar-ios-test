# HabitCalendar (Привычки) v1.1.0

Минималистичный iOS-трекер привычек на **SwiftUI**, **Observation (`@Observable`)** и **SwiftData** (`iOS 17.0+`).

## Возможности v1.1.0
- **Типы целей:** бинарные привычки (Да/Нет в 1 тап) и счётчики (с выбором любого дня и быстрыми кнопками `+1`, `+5`, `+10`, «Выполнить», «Сбросить»).
- **Гибкое расписание:** каждый день, выбранные дни недели (`.weekdays`) или N раз в неделю (`.weeklyTarget`).
- **Аналитика и серии:** текущая и лучшая серия, 7-дневная лента на карточках, месячный календарь и процент выполнения.
- **Удобное управление:** ручная сортировка drag-and-drop, контекстное меню карточек, Undo-тост отмены действий, поиск и фильтры.
- **Оформление:** полная поддержка Dark Mode, системный/светлый/тёмный режимы и адаптация под Dynamic Type.
- **Напоминания:** локальные уведомления с deep link к карточке привычки и баннерами в открытом приложении.
- **Надёжность и резервное копирование:** экспорт/импорт в JSON с валидацией и подтверждением, локальный архив привычек, версионированная схема SwiftData (`HabitSchemaV1`).

## Архитектура
Clean MVVM + feature-first структура:
- `Sources/App` — DI-контейнер `AppContainer`, `AppRouter`, жизненный цикл и смена суток.
- `Sources/Domain` — модели (`DayKey`, `Habit`, `HabitEntry`), калькуляторы серий и прогресса, `CalendarEngine`, протоколы репозиториев.
- `Sources/Data` — SwiftData-схема, маппер, `SwiftDataHabitRepository`, `JSONBackupService`, стартовые шаблоны.
- `Sources/Core` — дизайн-система (`HabitPalette` Light/Dark), компоненты, кэшируемые хаптики и `LocalNotificationService`.
- `Sources/Features` — `HabitsList`, `HabitDetail`, `HabitEditor`, `Settings`.
- `Tests/` — 14 юнит-тест-сьютов (Domain, Data, Core, App, Features).

## Сборка и CI
Проект собирается через **XcodeGen** (`project.yml`) и **GitHub Actions** (`.github/workflows/build-ipa.yml`):
1. Генерация иконки `AppIcon.png` (`scripts/ensure_app_icon.py`).
2. Прогон всех юнит-тестов на iOS Simulator (`xcodebuild test`).
3. Сборка неподписанного `HabitCalendar_unsigned.ipa` и загрузка артефакта `HabitCalendar-ipa` в GitHub Actions.
