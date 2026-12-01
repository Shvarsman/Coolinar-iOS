import SwiftUI
import UIKit

/// Интерактивный таймер шага (по аналогии с CookingStepTimer на Android):
/// заголовок с иконкой и MM:SS, линейный прогресс-бар, Старт/Пауза/Продолжить/Начать заново и Сброс.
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
        isFinished ? CoolinarTheme.warmAmber : CoolinarTheme.olive
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: "timer")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(accentColor)

                Text(isFinished ? "Время вышло!" : "Таймер")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.primary)

                Spacer()

                Text(Self.formatRemaining(remainingSeconds))
                    .font(.title2.weight(.semibold).monospacedDigit())
                    .foregroundStyle(isFinished ? CoolinarTheme.warmAmber : .primary)
            }

            ProgressView(value: progress)
                .tint(accentColor)

            HStack(spacing: 8) {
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
                    Label(primaryButtonTitle, systemImage: isRunning ? "pause.fill" : "play.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(accentColor)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(accentColor.opacity(0.14), in: Capsule())
                }
                .buttonStyle(.plain)

                if remainingSeconds != totalSeconds {
                    Button {
                        stopTimer()
                        remainingSeconds = totalSeconds
                    } label: {
                        Label("Сброс", systemImage: "arrow.counterclockwise")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                    }
                    .buttonStyle(.plain)
                }

                Spacer()
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(
            Color(uiColor: .secondarySystemGroupedBackground),
            in: RoundedRectangle(cornerRadius: 16, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.primary.opacity(0.06), lineWidth: 1)
        )
        .onChange(of: totalSeconds) { _, newValue in
            stopTimer()
            remainingSeconds = max(1, newValue)
        }
        .onDisappear {
            stopTimer()
        }
    }

    private var primaryButtonTitle: String {
        if isFinished { return "Начать заново" }
        if isRunning { return "Пауза" }
        if remainingSeconds == totalSeconds { return "Старт" }
        return "Продолжить"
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

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 72), spacing: 8)], spacing: 8) {
                    ForEach(presets, id: \.self) { preset in
                        Button {
                            minutes = preset
                        } label: {
                            Text("\(preset) мин")
                                .font(.subheadline.weight(.medium))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .background(
                                    minutes == preset ? CoolinarTheme.olive : Color(uiColor: .tertiarySystemFill),
                                    in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                                )
                                .foregroundStyle(minutes == preset ? .white : .primary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal)

                Spacer()
            }
            .padding(.top, 12)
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
                    .foregroundStyle(CoolinarTheme.olive)
                }
            }
        }
        .presentationDetents([.medium])
    }
}
