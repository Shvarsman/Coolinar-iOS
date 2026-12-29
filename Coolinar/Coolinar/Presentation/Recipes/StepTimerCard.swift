import SwiftUI
import UIKit

/// Интерактивный таймер шага в стиле Apple HIG (Clock / Live Activity):
/// круговой индикатор прогресса, крупный табличный отсчёт MM:SS с numericText-переходом
/// и круглые кнопки управления (44pt) справа.
struct StepTimerCard: View {
    let totalSeconds: Int

    @State private var remainingSeconds: Int
    @State private var isRunning = false
    @State private var timerTask: Task<Void, Never>?

    init(totalSeconds: Int) {
        let clamped = max(1, totalSeconds)
        self.totalSeconds = clamped
        _remainingSeconds = State(initialValue: clamped)
    }

    private var isFinished: Bool {
        remainingSeconds <= 0
    }

    private var progress: Double {
        guard totalSeconds > 0 else { return 0 }
        return Double(remainingSeconds) / Double(totalSeconds)
    }

    private var accentColor: Color {
        isFinished ? CoolinarTheme.destructive : CoolinarTheme.accent
    }

    private var totalMinutes: Int {
        max(1, totalSeconds / 60)
    }

    private var statusText: String {
        if isFinished { return "Время вышло" }
        if isRunning { return "Идёт отсчёт" }
        if remainingSeconds != totalSeconds { return "Пауза · \(totalMinutes) мин" }
        return "Таймер · \(totalMinutes) мин"
    }

    private var primarySystemImage: String {
        if isFinished { return "arrow.clockwise" }
        return isRunning ? "pause.fill" : "play.fill"
    }

    private var primaryAccessibilityLabel: String {
        if isFinished { return "Начать таймер заново" }
        return isRunning ? "Пауза" : "Запустить таймер"
    }

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .stroke(Color.primary.opacity(0.08), lineWidth: 3.5)

                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(
                        accentColor,
                        style: StrokeStyle(lineWidth: 3.5, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .animation(.linear(duration: 0.25), value: progress)

                Image(systemName: isFinished ? "bell.badge.fill" : "timer")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(accentColor)
                    .symbolEffect(.bounce, value: isFinished)
            }
            .frame(width: 44, height: 44)

            VStack(alignment: .leading, spacing: 2) {
                Text(Self.formatRemaining(remainingSeconds))
                    .font(.system(.title2, design: .rounded).weight(.semibold).monospacedDigit())
                    .foregroundStyle(isFinished ? CoolinarTheme.destructive : .primary)
                    .contentTransition(.numericText(countsDown: true))
                    .animation(.snappy, value: remainingSeconds)

                Text(statusText)
                    .font(.caption.weight(isRunning || isFinished ? .medium : .regular))
                    .foregroundStyle(isFinished ? CoolinarTheme.destructive : (isRunning ? .primary : .secondary))
            }

            Spacer(minLength: 8)

            HStack(spacing: 10) {
                if remainingSeconds != totalSeconds {
                    Button {
                        withAnimation(.snappy) {
                            stopTimer()
                            remainingSeconds = totalSeconds
                        }
                    } label: {
                        Image(systemName: "arrow.counterclockwise")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.primary)
                            .frame(width: 40, height: 40)
                            .background(Color(uiColor: .tertiarySystemFill), in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Сбросить таймер")
                    .transition(.scale.combined(with: .opacity))
                }

                Button {
                    if isFinished {
                        remainingSeconds = totalSeconds
                        startTimer()
                    } else if isRunning {
                        stopTimer()
                    } else {
                        startTimer()
                    }
                } label: {
                    Image(systemName: primarySystemImage)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(isFinished ? Color.white : CoolinarTheme.accentForeground)
                        .frame(width: 44, height: 44)
                        .background(accentColor, in: Circle())
                        .contentTransition(.symbolEffect(.replace))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(primaryAccessibilityLabel)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(
            Color(uiColor: .tertiarySystemGroupedBackground),
            in: RoundedRectangle(cornerRadius: 18, style: .continuous)
        )
        .animation(.snappy, value: remainingSeconds == totalSeconds)
        .onChange(of: totalSeconds) { _, newValue in
            stopTimer()
            remainingSeconds = max(1, newValue)
        }
        .onDisappear {
            stopTimer()
        }
    }

    private func startTimer() {
        stopTimer()
        guard remainingSeconds > 0 else { return }
        isRunning = true
        timerTask = Task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                if Task.isCancelled { break }
                await MainActor.run {
                    if remainingSeconds > 0 {
                        remainingSeconds -= 1
                    }
                    if remainingSeconds <= 0 {
                        isRunning = false
                        timerTask?.cancel()
                        timerTask = nil
                        UINotificationFeedbackGenerator().notificationOccurred(.success)
                    }
                }
                if remainingSeconds <= 0 { break }
            }
        }
    }

    private func stopTimer() {
        isRunning = false
        timerTask?.cancel()
        timerTask = nil
    }

    static func formatRemaining(_ totalSeconds: Int) -> String {
        let clamped = max(0, totalSeconds)
        let minutes = clamped / 60
        let seconds = clamped % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }
}

/// Шторка выбора длительности таймера шага в минутах (по аналогии с TimerMinutesPickerDialog на Android).
struct TimerMinutesPickerSheet: View {
    @Environment(\.dismiss) private var dismiss

    @State private var minutes: Int
    @State private var contentHeight: CGFloat = 396
    let onConfirm: (Int) -> Void

    private let presets = [1, 3, 5, 10, 15, 20, 30, 45, 60]

    init(initialMinutes: Int, onConfirm: @escaping (Int) -> Void) {
        _minutes = State(initialValue: max(1, min(180, initialMinutes)))
        self.onConfirm = onConfirm
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                Picker("Минуты", selection: $minutes) {
                    ForEach(1...180, id: \.self) { value in
                        Text("\(value) мин").tag(value)
                    }
                }
                .pickerStyle(.wheel)
                .frame(height: 160)

                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                    ForEach(presets, id: \.self) { preset in
                        Button {
                            minutes = preset
                        } label: {
                            Text("\(preset) мин")
                                .font(.subheadline.weight(.medium))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .background(
                                    minutes == preset ? CoolinarTheme.accent : CoolinarTheme.neutralSoft,
                                    in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                                )
                                .foregroundStyle(minutes == preset ? CoolinarTheme.accentForeground : .primary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal)
            }
            .padding(.top, 12)
            .padding(.bottom, 16)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { newHeight in
                contentHeight = max(360, newHeight + 68)
            }
            .navigationTitle("Таймер шага")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                        .foregroundStyle(.primary)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Готово") {
                        onConfirm(minutes)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .foregroundStyle(.primary)
                }
            }
        }
        .presentationDetents([.height(contentHeight)])
        .presentationDragIndicator(.visible)
    }
}
