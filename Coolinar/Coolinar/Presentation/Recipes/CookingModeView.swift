import SwiftUI

struct CookingModeView: View {
    @Environment(\.dismiss) private var dismiss

    let recipe: Recipe
    let onCompleteCooking: () -> Void

    @State private var currentIndex = 0
    @State private var remainingSeconds: Int = 0
    @State private var isTimerRunning = false
    @State private var timerTask: Task<Void, Never>?

    private var steps: [RecipeStep] {
        recipe.steps.sorted { $0.order < $1.order }
    }

    private var currentStep: RecipeStep? {
        guard steps.indices.contains(currentIndex) else { return nil }
        return steps[currentIndex]
    }

    private var progress: Double {
        guard !steps.isEmpty else { return 1 }
        return Double(currentIndex + 1) / Double(steps.count)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Шаг \(min(currentIndex + 1, max(1, steps.count))) из \(max(1, steps.count))")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(CoolinarTheme.olive)
                        Spacer()
                        Text("\(Int((progress * 100).rounded()))%")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                    }
                    ProgressView(value: progress)
                        .tint(CoolinarTheme.olive)
                }
                .padding(.horizontal)

                if let step = currentStep {
                    ScrollView {
                        VStack(spacing: 20) {
                            Text(step.text)
                                .font(.title3.weight(.medium))
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .coolinarCardStyle()

                            if let totalSec = step.timerSeconds, totalSec > 0 {
                                timerCard(defaultSeconds: totalSec)
                            }
                        }
                        .padding(.horizontal)
                    }
                } else {
                    Spacer()
                    ContentUnavailableView(
                        "Нет пошаговой инструкции",
                        systemImage: "list.number",
                        description: Text("Вы можете сразу завершить готовку и положить блюдо в холодильник.")
                    )
                    Spacer()
                }

                HStack(spacing: 12) {
                    if currentIndex > 0 {
                        Button {
                            goToStep(currentIndex - 1)
                        } label: {
                            Text("Назад")
                                .font(.body.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                        }
                        .buttonStyle(.bordered)
                        .tint(CoolinarTheme.olive)
                    }

                    Button {
                        if currentIndex + 1 < steps.count {
                            goToStep(currentIndex + 1)
                        } else {
                            stopTimer()
                            dismiss()
                            onCompleteCooking()
                        }
                    } label: {
                        Text(currentIndex + 1 < steps.count ? "Дальше" : "Завершить готовку")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(CoolinarTheme.olive)
                }
                .padding()
            }
            .padding(.top, 8)
            .background(CoolinarTheme.warmBackground)
            .navigationTitle(recipe.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Закрыть") {
                        stopTimer()
                        dismiss()
                    }
                    .foregroundStyle(.primary)
                }
            }
            .onAppear {
                resetTimerForCurrentStep()
            }
            .onDisappear {
                stopTimer()
            }
        }
    }

    private func timerCard(defaultSeconds: Int) -> some View {
        VStack(spacing: 14) {
            Label("Таймер шага", systemImage: "timer")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)

            Text(formatSeconds(remainingSeconds))
                .font(.system(size: 44, weight: .bold, design: .monospaced))
                .foregroundStyle(remainingSeconds == 0 ? CoolinarTheme.warmAmber : .primary)

            HStack(spacing: 12) {
                Button {
                    if isTimerRunning {
                        stopTimer()
                    } else {
                        startTimer()
                    }
                } label: {
                    Label(isTimerRunning ? "Пауза" : "Старт", systemImage: isTimerRunning ? "pause.fill" : "play.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(CoolinarTheme.olive)

                Button {
                    stopTimer()
                    remainingSeconds = defaultSeconds
                } label: {
                    Image(systemName: "arrow.counterclockwise")
                }
                .buttonStyle(.bordered)
                .tint(CoolinarTheme.olive)
            }
        }
        .frame(maxWidth: .infinity)
        .coolinarCardStyle()
    }

    private func goToStep(_ index: Int) {
        stopTimer()
        currentIndex = index
        resetTimerForCurrentStep()
    }

    private func resetTimerForCurrentStep() {
        remainingSeconds = currentStep?.timerSeconds ?? 0
    }

    private func startTimer() {
        guard remainingSeconds > 0, !isTimerRunning else { return }
        isTimerRunning = true
        timerTask = Task {
            while !Task.isCancelled && remainingSeconds > 0 {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled else { break }
                if remainingSeconds > 0 {
                    remainingSeconds -= 1
                }
                if remainingSeconds == 0 {
                    isTimerRunning = false
                    break
                }
            }
        }
    }

    private func stopTimer() {
        isTimerRunning = false
        timerTask?.cancel()
        timerTask = nil
    }

    private func formatSeconds(_ total: Int) -> String {
        let mins = total / 60
        let secs = total % 60
        return String(format: "%02d:%02d", mins, secs)
    }
}
