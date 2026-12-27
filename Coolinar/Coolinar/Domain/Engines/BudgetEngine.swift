import Foundation

public enum BudgetHealthState: String, Sendable, Equatable, Hashable {
    case noLimit
    case onTrack
    case warning
    case exceeded
}

public struct BudgetPeriodBounds: Sendable, Equatable {
    public let start: Date
    public let endExclusive: Date
    public let totalDays: Int
    public let elapsedDays: Int
    public let remainingDaysIncludingToday: Int

    public init(
        start: Date,
        endExclusive: Date,
        totalDays: Int,
        elapsedDays: Int,
        remainingDaysIncludingToday: Int
    ) {
        self.start = start
        self.endExclusive = endExclusive
        self.totalDays = max(1, totalDays)
        self.elapsedDays = max(1, elapsedDays)
        self.remainingDaysIncludingToday = max(1, remainingDaysIncludingToday)
    }
}

public struct BudgetSummary: Sendable, Equatable {
    public let period: BudgetPeriod
    public let bounds: BudgetPeriodBounds
    public let limit: Double?
    public let actualSpent: Double
    public let plannedRemainingCost: Double
    public let remainingTotal: Double?
    public let remainingPerDay: Double?
    public let progressRatio: Double?
    public let paceProjection: Double
    public let planProjection: Double
    public let projectedTotal: Double
    public let projectedDelta: Double?
    public let healthState: BudgetHealthState

    public init(
        period: BudgetPeriod,
        bounds: BudgetPeriodBounds,
        limit: Double?,
        actualSpent: Double,
        plannedRemainingCost: Double,
        remainingTotal: Double?,
        remainingPerDay: Double?,
        progressRatio: Double?,
        paceProjection: Double,
        planProjection: Double,
        projectedTotal: Double,
        projectedDelta: Double?,
        healthState: BudgetHealthState
    ) {
        self.period = period
        self.bounds = bounds
        self.limit = limit
        self.actualSpent = actualSpent
        self.plannedRemainingCost = plannedRemainingCost
        self.remainingTotal = remainingTotal
        self.remainingPerDay = remainingPerDay
        self.progressRatio = progressRatio
        self.paceProjection = paceProjection
        self.planProjection = planProjection
        self.projectedTotal = projectedTotal
        self.projectedDelta = projectedDelta
        self.healthState = healthState
    }
}

/// Чистый движок расчёта лимитов бюджета, дневного остатка и прогноза трат на неделю/месяц.
public enum BudgetEngine {
    public static func periodBounds(
        for period: BudgetPeriod,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> BudgetPeriodBounds {
        let startOfToday = calendar.startOfDay(for: now)

        switch period {
        case .week:
            let weekday = calendar.component(.weekday, from: startOfToday)
            let mondayOffset = (weekday + 5) % 7
            let start = calendar.date(byAdding: .day, value: -mondayOffset, to: startOfToday) ?? startOfToday
            let endExclusive = calendar.date(byAdding: .day, value: 7, to: start) ?? startOfToday
            let totalDays = 7
            let elapsedDays = mondayOffset + 1
            let remainingDaysIncludingToday = 7 - mondayOffset
            return BudgetPeriodBounds(
                start: start,
                endExclusive: endExclusive,
                totalDays: totalDays,
                elapsedDays: elapsedDays,
                remainingDaysIncludingToday: remainingDaysIncludingToday
            )

        case .month:
            let components = calendar.dateComponents([.year, .month], from: startOfToday)
            let start = calendar.date(from: components) ?? startOfToday
            let endExclusive = calendar.date(byAdding: .month, value: 1, to: start) ?? startOfToday
            let totalDays = calendar.range(of: .day, in: .month, for: start)?.count ?? 30
            let dayOfMonth = calendar.component(.day, from: startOfToday)
            let elapsedDays = max(1, min(totalDays, dayOfMonth))
            let remainingDaysIncludingToday = max(1, totalDays - elapsedDays + 1)
            return BudgetPeriodBounds(
                start: start,
                endExclusive: endExclusive,
                totalDays: totalDays,
                elapsedDays: elapsedDays,
                remainingDaysIncludingToday: remainingDaysIncludingToday
            )
        }
    }

    public static func summarize(
        period: BudgetPeriod,
        limit: Double?,
        records: [PurchaseRecord],
        plannedRemainingCost: Double,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> BudgetSummary {
        let bounds = periodBounds(for: period, now: now, calendar: calendar)
        let normalizedLimit: Double? = limit.flatMap { $0 > 0 ? $0 : nil }
        let safePlanned = max(0, plannedRemainingCost)

        let actualSpent = records
            .filter { $0.purchasedAt >= bounds.start && $0.purchasedAt < bounds.endExclusive }
            .reduce(0.0) { $0 + max(0, $1.totalPrice) }

        let paceProjection = (actualSpent / Double(bounds.elapsedDays)) * Double(bounds.totalDays)
        let planProjection = actualSpent + safePlanned
        let projectedTotal = actualSpent > 0 ? max(paceProjection, planProjection) : planProjection

        let remainingTotal = normalizedLimit.map { $0 - actualSpent }
        let remainingPerDay = remainingTotal.map { max(0, $0) / Double(bounds.remainingDaysIncludingToday) }
        let progressRatio = normalizedLimit.map { actualSpent / $0 }
        let projectedDelta = normalizedLimit.map { projectedTotal - $0 }

        let healthState: BudgetHealthState
        if let activeLimit = normalizedLimit {
            if actualSpent > activeLimit + 0.0001 {
                healthState = .exceeded
            } else if (actualSpent / activeLimit) >= 0.8 || projectedTotal > activeLimit + 0.0001 {
                healthState = .warning
            } else {
                healthState = .onTrack
            }
        } else {
            healthState = .noLimit
        }

        return BudgetSummary(
            period: period,
            bounds: bounds,
            limit: normalizedLimit,
            actualSpent: actualSpent,
            plannedRemainingCost: safePlanned,
            remainingTotal: remainingTotal,
            remainingPerDay: remainingPerDay,
            progressRatio: progressRatio,
            paceProjection: paceProjection,
            planProjection: planProjection,
            projectedTotal: projectedTotal,
            projectedDelta: projectedDelta,
            healthState: healthState
        )
    }

    public static func summarizeWaste(
        period: BudgetPeriod,
        records: [WasteRecord],
        actualSpent: Double,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> WasteSummary {
        let bounds = periodBounds(for: period, now: now, calendar: calendar)
        let filtered = records
            .filter { $0.deletedAt == nil && $0.wastedAt >= bounds.start && $0.wastedAt < bounds.endExclusive }
            .sorted { $0.wastedAt > $1.wastedAt }
        let totalLoss = filtered.reduce(0.0) { $0 + max(0, $1.estimatedLoss) }
        let shareOfSpent: Double? = (actualSpent > 0.0001 && totalLoss > 0.0001)
            ? (totalLoss / actualSpent)
            : nil

        return WasteSummary(
            period: period,
            totalLoss: totalLoss,
            itemCount: filtered.count,
            shareOfSpent: shareOfSpent,
            records: filtered
        )
    }
}

public struct WasteSummary: Sendable, Equatable {
    public let period: BudgetPeriod
    public let totalLoss: Double
    public let itemCount: Int
    public let shareOfSpent: Double?
    public let records: [WasteRecord]

    public init(
        period: BudgetPeriod,
        totalLoss: Double,
        itemCount: Int,
        shareOfSpent: Double?,
        records: [WasteRecord]
    ) {
        self.period = period
        self.totalLoss = max(0, totalLoss)
        self.itemCount = max(0, itemCount)
        self.shareOfSpent = shareOfSpent
        self.records = records
    }
}
