import SwiftUI

struct CookingModeView: View {
    @Environment(\.dismiss) private var dismiss

    let recipe: Recipe
    let onCompleteCooking: () -> Void

    @State private var currentIndex = 0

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
                        VStack(spacing: 16) {
                            if step.kind == .image {
                                RecipeImageView(path: step.imagePath, contentMode: .fit)
                                    .frame(maxWidth: .infinity, maxHeight: 360)
                                    .clipShape(RoundedRectangle(cornerRadius: CoolinarTheme.cornerMedium, style: .continuous))
                            } else if step.kind == .timer {
                                StepTimerCard(totalSeconds: step.timerSeconds ?? 300)
                                    .id(step.id)
                            } else {
                                Text(step.text)
                                    .font(.title3.weight(.medium))
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .coolinarCardStyle()

                                if let totalSec = step.timerSeconds, totalSec > 0 {
                                    StepTimerCard(totalSeconds: totalSec)
                                        .id(step.id)
                                }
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
                            currentIndex -= 1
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
                            currentIndex += 1
                        } else {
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
                        dismiss()
                    }
                    .foregroundStyle(.primary)
                }
            }
        }
    }
}
