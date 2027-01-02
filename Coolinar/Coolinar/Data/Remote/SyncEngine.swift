import Foundation
import Network
import Observation
import SwiftData

enum SyncStatus: Equatable {
    case idle
    case syncing
    case synced(Date)
    case offlinePending
    case failed(String)
}

@Observable
@MainActor
final class SyncEngine {
    private struct FridgeActiveKey: Hashable {
        let productID: UUID
        let variantID: UUID?
    }

    private struct StorePriceActiveKey: Hashable {
        let storeID: UUID
        let productID: UUID
        let variantID: UUID?
    }

    private static let pendingChangesKey = "coolinar.sync.hasPendingChanges"
    private static let timestampEpsilon: TimeInterval = 0.05

    private let modelContainer: ModelContainer
    private let authManager: AuthManager
    private let personalNutritionStore: PersonalNutritionStore?
    private let restClient: SupabaseRestClient?
    private let storageClient: SupabaseStorageClient?
    private let isDisabled: Bool
    private let pathMonitor = NWPathMonitor()

    private(set) var status: SyncStatus = .idle
    private(set) var lastSyncedAt: Date?
    private(set) var remoteRevision: Int = 0
    private(set) var hasPendingChanges: Bool {
        didSet {
            if !isDisabled {
                UserDefaults.standard.set(hasPendingChanges, forKey: Self.pendingChangesKey)
            }
        }
    }

    private var isOnline = true
    private var isSyncInFlight = false
    private var needsAnotherPass = false
    private var debounceTask: Task<Void, Never>?

    init(
        modelContainer: ModelContainer,
        authManager: AuthManager,
        personalNutritionStore: PersonalNutritionStore? = nil,
        config: SupabaseConfig? = nil,
        disabled: Bool = false
    ) {
        self.modelContainer = modelContainer
        self.authManager = authManager
        self.personalNutritionStore = personalNutritionStore
        self.isDisabled = disabled
        if disabled {
            self.restClient = nil
            self.storageClient = nil
            self.hasPendingChanges = false
        } else {
            let resolvedConfig = config ?? SupabaseConfig.load()
            self.restClient = resolvedConfig.map { SupabaseRestClient(config: $0) }
            self.storageClient = resolvedConfig.map { SupabaseStorageClient(config: $0) }
            self.hasPendingChanges = UserDefaults.standard.bool(forKey: Self.pendingChangesKey)

            pathMonitor.pathUpdateHandler = { [weak self] path in
                let satisfied = (path.status == .satisfied)
                Task { @MainActor [weak self] in
                    self?.handleNetworkStatusChange(isOnline: satisfied)
                }
            }
            pathMonitor.start(queue: DispatchQueue(label: "com.shvarsman.Coolinar.network"))
        }
    }

    isolated deinit {
        pathMonitor.cancel()
        debounceTask?.cancel()
    }

    func scheduleDebouncedSync() {
        guard !isDisabled, authManager.state.isAuthenticated else { return }
        hasPendingChanges = true

        debounceTask?.cancel()
        debounceTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1.5))
            guard !Task.isCancelled else { return }
            await self?.syncNow()
        }
    }

    func syncIfNeededOnForeground() async {
        guard !isDisabled, authManager.state.isAuthenticated else { return }
        if hasPendingChanges || lastSyncedAt == nil || Date().timeIntervalSince(lastSyncedAt ?? .distantPast) >= 10 {
            await syncNow()
        }
    }

    func resetForOffline() {
        debounceTask?.cancel()
        debounceTask = nil
        needsAnotherPass = false
        hasPendingChanges = false
        lastSyncedAt = nil
        status = .idle
    }

    func syncNow(force: Bool = false) async {
        guard !isDisabled, let restClient else { return }
        guard case .authenticated(let userID, _, _, let householdID, _, _) = authManager.state else {
            return
        }

        if isSyncInFlight {
            needsAnotherPass = true
            return
        }

        if !isOnline && !force {
            status = .offlinePending
            return
        }

        isSyncInFlight = true
        status = .syncing

        defer {
            isSyncInFlight = false
            if needsAnotherPass {
                needsAnotherPass = false
                Task { @MainActor [weak self] in
                    await self?.syncNow()
                }
            }
        }

        do {
            let token = try await authManager.validAccessToken()
            let context = modelContainer.mainContext
            var didMutateLocal = false

            if try await syncStores(
                client: restClient,
                token: token,
                context: context
            ) {
                didMutateLocal = true
            }

            if try await syncPlannerSettings(
                client: restClient,
                token: token,
                householdID: householdID,
                context: context
            ) {
                didMutateLocal = true
            }

            if try await syncPersonalNutritionProfile(
                client: restClient,
                token: token,
                userID: userID
            ) {
                didMutateLocal = true
            }

            if try await syncProducts(
                client: restClient,
                token: token,
                householdID: householdID,
                context: context
            ) {
                didMutateLocal = true
            }

            if try await syncProductVariants(
                client: restClient,
                token: token,
                householdID: householdID,
                context: context
            ) {
                didMutateLocal = true
            }

            if try await syncStoreProductPrices(
                client: restClient,
                token: token,
                householdID: householdID,
                context: context
            ) {
                didMutateLocal = true
            }

            if try await syncRecipes(
                client: restClient,
                token: token,
                householdID: householdID,
                context: context
            ) {
                didMutateLocal = true
            }

            if let storageClient, try await syncRecipeImages(
                storageClient: storageClient,
                token: token,
                householdID: householdID,
                context: context
            ) {
                didMutateLocal = true
            }

            if try await syncPreparedDishes(
                client: restClient,
                token: token,
                householdID: householdID,
                context: context
            ) {
                didMutateLocal = true
            }

            if try await syncFridgeItems(
                client: restClient,
                token: token,
                householdID: householdID,
                context: context
            ) {
                didMutateLocal = true
            }

            if try await syncMealSlots(
                client: restClient,
                token: token,
                householdID: householdID,
                context: context
            ) {
                didMutateLocal = true
            }

            if try await syncShoppingItems(
                client: restClient,
                token: token,
                householdID: householdID,
                context: context
            ) {
                didMutateLocal = true
            }

            if try await syncPurchaseRecords(
                client: restClient,
                token: token,
                householdID: householdID,
                userID: userID,
                context: context
            ) {
                didMutateLocal = true
            }

            if try await syncWasteRecords(
                client: restClient,
                token: token,
                householdID: householdID,
                userID: userID,
                context: context
            ) {
                didMutateLocal = true
            }

            if context.hasChanges {
                try context.save()
            }

            if didMutateLocal {
                if let settingsEntity = try? context.fetch(
                    FetchDescriptor<PlannerSettingsEntity>(predicate: #Predicate { $0.householdID == householdID })
                ).first {
                    CoolinarCurrency.currentCode = settingsEntity.currency
                }
                remoteRevision += 1
            }

            let syncedDate = Date()
            hasPendingChanges = false
            lastSyncedAt = syncedDate
            status = .synced(syncedDate)
        } catch let authError as SupabaseAuthError where authError.isNetworkError {
            status = .offlinePending
        } catch {
            status = .failed(error.localizedDescription)
        }
    }

    // MARK: - Network Monitor

    private func handleNetworkStatusChange(isOnline: Bool) {
        let wasOffline = !self.isOnline
        self.isOnline = isOnline
        guard isOnline, authManager.state.isAuthenticated else { return }

        if hasPendingChanges || wasOffline || status == .offlinePending {
            Task { [weak self] in
                await self?.syncNow()
            }
        }
    }

    // MARK: - 0. Stores

    private func syncStores(
        client: SupabaseRestClient,
        token: String,
        context: ModelContext
    ) async throws -> Bool {
        let remoteRows: [RemoteStoreDTO] = try await client.fetch(
            table: "stores",
            queryItems: [URLQueryItem(name: "is_active", value: "eq.true")],
            accessToken: token
        )
        guard !remoteRows.isEmpty else { return false }

        let localEntities = try context.fetch(FetchDescriptor<StoreEntity>())
        var localByID = Dictionary(uniqueKeysWithValues: localEntities.map { ($0.id, $0) })
        var didMutateLocal = false

        for dto in remoteRows {
            let remote = dto.toDomain()
            if let local = localByID[remote.id] {
                if isRemoteNewer(remote.updatedAt, than: local.updatedAt) {
                    local.apply(from: remote)
                    didMutateLocal = true
                }
            } else {
                let entity = StoreEntity(from: remote)
                context.insert(entity)
                localByID[remote.id] = entity
                didMutateLocal = true
            }
        }
        return didMutateLocal
    }

    // MARK: - 1. Planner Settings

    private func syncPlannerSettings(
        client: SupabaseRestClient,
        token: String,
        householdID: UUID,
        context: ModelContext
    ) async throws -> Bool {
        let hidString = householdID.uuidString.lowercased()
        let remoteRows: [RemotePlannerSettingsDTO] = try await client.fetch(
            table: "planner_settings",
            queryItems: [URLQueryItem(name: "household_id", value: "eq.\(hidString)")],
            accessToken: token
        )

        let localEntity = try context.fetch(
            FetchDescriptor<PlannerSettingsEntity>(predicate: #Predicate { $0.householdID == householdID })
        ).first

        var didMutateLocal = false

        if let remoteDTO = remoteRows.first {
            let remoteDomain = remoteDTO.toDomain()
            if let localEntity {
                if isRemoteNewer(remoteDomain.updatedAt, than: localEntity.updatedAt) {
                    localEntity.apply(from: remoteDomain)
                    didMutateLocal = true
                } else if isLocalNewer(localEntity.updatedAt, than: remoteDomain.updatedAt) {
                    let pushed: [ServerSettingsTimestampRow] = try await client.upsert(
                        table: "planner_settings",
                        body: [RemotePlannerSettingsDTO(from: localEntity.toDomain())],
                        onConflict: "household_id",
                        accessToken: token
                    )
                    if let ts = PostgresDateCodec.parseTimestamp(pushed.first?.updatedAt) {
                        localEntity.updatedAt = ts
                    }
                }
            } else {
                context.insert(PlannerSettingsEntity(from: remoteDomain))
                didMutateLocal = true
            }
        } else if let localEntity {
            let pushed: [ServerSettingsTimestampRow] = try await client.upsert(
                table: "planner_settings",
                body: [RemotePlannerSettingsDTO(from: localEntity.toDomain())],
                onConflict: "household_id",
                accessToken: token
            )
            if let ts = PostgresDateCodec.parseTimestamp(pushed.first?.updatedAt) {
                localEntity.updatedAt = ts
            }
        }

        return didMutateLocal
    }

    // MARK: - 1b. Personal Nutrition Profile (per user)

    private func syncPersonalNutritionProfile(
        client: SupabaseRestClient,
        token: String,
        userID: UUID
    ) async throws -> Bool {
        guard let store = personalNutritionStore else { return false }
        let uidString = userID.uuidString.lowercased()
        let rows: [RemoteProfileNutritionRow] = try await client.fetch(
            table: "profiles",
            queryItems: [
                URLQueryItem(name: "id", value: "eq.\(uidString)"),
                URLQueryItem(name: "select", value: "id,nutrition_goal,nutrition_goal_updated_at")
            ],
            accessToken: token
        )
        guard let row = rows.first else { return false }

        let local = store.profile
        let remote = row.nutritionGoal
        let remoteUpdatedAt = PostgresDateCodec.parseTimestamp(row.nutritionGoalUpdatedAt) ?? remote?.updatedAt

        if let remote, let remoteTS = remoteUpdatedAt {
            if let local {
                if isRemoteNewer(remoteTS, than: local.updatedAt) {
                    var updatedRemote = remote
                    updatedRemote.updatedAt = remoteTS
                    store.applyRemote(updatedRemote, for: userID)
                    return true
                } else if isLocalNewer(local.updatedAt, than: remoteTS) {
                    try await client.patch(
                        table: "profiles",
                        queryItems: [URLQueryItem(name: "id", value: "eq.\(uidString)")],
                        body: RemoteProfileNutritionPatchDTO(profile: local),
                        accessToken: token
                    )
                }
            } else {
                var updatedRemote = remote
                updatedRemote.updatedAt = remoteTS
                store.applyRemote(updatedRemote, for: userID)
                return true
            }
        } else if let local {
            try await client.patch(
                table: "profiles",
                queryItems: [URLQueryItem(name: "id", value: "eq.\(uidString)")],
                body: RemoteProfileNutritionPatchDTO(profile: local),
                accessToken: token
            )
        }

        return false
    }

    // MARK: - 2. Custom Products

    private func syncProducts(
        client: SupabaseRestClient,
        token: String,
        householdID: UUID,
        context: ModelContext
    ) async throws -> Bool {
        let hidString = householdID.uuidString.lowercased()
        let remoteRows: [RemoteProductDTO] = try await client.fetch(
            table: "products",
            queryItems: [URLQueryItem(name: "household_id", value: "eq.\(hidString)")],
            accessToken: token
        )

        let localEntities = try context.fetch(
            FetchDescriptor<ProductEntity>(predicate: #Predicate { $0.householdID == householdID })
        )
        var localByID = Dictionary(uniqueKeysWithValues: localEntities.map { ($0.id, $0) })
        var remoteByID: [UUID: Product] = [:]
        var didMutateLocal = false

        for dto in remoteRows {
            let remote = dto.toDomain()
            remoteByID[remote.id] = remote

            if let local = localByID[remote.id] {
                if isRemoteNewer(remote.updatedAt, than: local.updatedAt) {
                    local.apply(from: remote)
                    didMutateLocal = true
                }
            } else if remote.deletedAt == nil {
                let entity = ProductEntity(from: remote)
                context.insert(entity)
                localByID[remote.id] = entity
                didMutateLocal = true
            }
        }

        var toPush: [RemoteProductDTO] = []
        for local in localEntities {
            if let remote = remoteByID[local.id] {
                if isLocalNewer(local.updatedAt, than: remote.updatedAt) {
                    toPush.append(RemoteProductDTO(from: local.toDomain()))
                }
            } else {
                toPush.append(RemoteProductDTO(from: local.toDomain()))
            }
        }

        if !toPush.isEmpty {
            let returned: [ServerTimestampRow] = try await client.upsert(
                table: "products",
                body: toPush,
                onConflict: "id",
                accessToken: token
            )
            applyServerTimestamps(returned, to: localByID) { $0.updatedAt = $1 }
        }

        return didMutateLocal
    }

    // MARK: - 2b. Product Variants

    private func syncProductVariants(
        client: SupabaseRestClient,
        token: String,
        householdID: UUID,
        context: ModelContext
    ) async throws -> Bool {
        let hidString = householdID.uuidString.lowercased()
        let remoteRows: [RemoteProductVariantDTO] = try await client.fetch(
            table: "product_variants",
            queryItems: [URLQueryItem(name: "household_id", value: "eq.\(hidString)")],
            accessToken: token
        )

        let localEntities = try context.fetch(
            FetchDescriptor<ProductVariantEntity>(predicate: #Predicate { $0.householdID == householdID })
        )
        var localByID = Dictionary(uniqueKeysWithValues: localEntities.map { ($0.id, $0) })
        var remoteByID: [UUID: ProductVariant] = [:]
        var didMutateLocal = false

        for dto in remoteRows {
            let remote = dto.toDomain()
            remoteByID[remote.id] = remote

            if let local = localByID[remote.id] {
                if isRemoteNewer(remote.updatedAt, than: local.updatedAt) {
                    local.apply(from: remote)
                    didMutateLocal = true
                }
            } else if remote.deletedAt == nil {
                let entity = ProductVariantEntity(from: remote)
                context.insert(entity)
                localByID[remote.id] = entity
                didMutateLocal = true
            }
        }

        var toPush: [RemoteProductVariantDTO] = []
        for local in localEntities {
            if let remote = remoteByID[local.id] {
                if isLocalNewer(local.updatedAt, than: remote.updatedAt) {
                    toPush.append(RemoteProductVariantDTO(from: local.toDomain()))
                }
            } else {
                toPush.append(RemoteProductVariantDTO(from: local.toDomain()))
            }
        }

        if !toPush.isEmpty {
            let returned: [ServerTimestampRow] = try await client.upsert(
                table: "product_variants",
                body: toPush,
                onConflict: "id",
                accessToken: token
            )
            applyServerTimestamps(returned, to: localByID) { $0.updatedAt = $1 }
        }

        return didMutateLocal
    }

    // MARK: - 2c. Store Product Prices (global pull + household bidirectional sync)

    private func syncStoreProductPrices(
        client: SupabaseRestClient,
        token: String,
        householdID: UUID,
        context: ModelContext
    ) async throws -> Bool {
        var didMutateLocal = false

        // Pull глобальных цен справочника РБ (household_id IS NULL)
        let globalRows: [RemoteStoreProductPriceDTO] = try await client.fetch(
            table: "store_product_prices",
            queryItems: [
                URLQueryItem(name: "household_id", value: "is.null"),
                URLQueryItem(name: "deleted_at", value: "is.null")
            ],
            accessToken: token
        )
        if !globalRows.isEmpty {
            let localGlobal = try context.fetch(
                FetchDescriptor<StoreProductPriceEntity>(predicate: #Predicate { $0.householdID == nil })
            )
            var localGlobalByID = Dictionary(uniqueKeysWithValues: localGlobal.map { ($0.id, $0) })
            for dto in globalRows {
                let remote = dto.toDomain()
                if let local = localGlobalByID[remote.id] {
                    if isRemoteNewer(remote.updatedAt, than: local.updatedAt) {
                        local.apply(from: remote)
                        didMutateLocal = true
                    }
                } else {
                    let entity = StoreProductPriceEntity(from: remote)
                    context.insert(entity)
                    localGlobalByID[remote.id] = entity
                    didMutateLocal = true
                }
            }
        }

        // Двусторонняя синхронизация личных цен семьи (например, из чеков CLNR-20)
        let hidString = householdID.uuidString.lowercased()
        let remoteRows: [RemoteStoreProductPriceDTO] = try await client.fetch(
            table: "store_product_prices",
            queryItems: [URLQueryItem(name: "household_id", value: "eq.\(hidString)")],
            accessToken: token
        )
        var localEntities = try context.fetch(
            FetchDescriptor<StoreProductPriceEntity>(predicate: #Predicate { $0.householdID == householdID })
        )
        var localByID = Dictionary(uniqueKeysWithValues: localEntities.map { ($0.id, $0) })
        var remoteByID: [UUID: StoreProductPrice] = [:]
        var remoteActiveByKey: [StorePriceActiveKey: StoreProductPrice] = [:]

        for dto in remoteRows {
            let remote = dto.toDomain()
            remoteByID[remote.id] = remote
            if remote.deletedAt == nil {
                let key = StorePriceActiveKey(storeID: remote.storeID, productID: remote.productID, variantID: remote.variantID)
                if let existing = remoteActiveByKey[key] {
                    if isRemoteNewer(remote.updatedAt, than: existing.updatedAt) {
                        remoteActiveByKey[key] = remote
                    }
                } else {
                    remoteActiveByKey[key] = remote
                }
            }
        }

        // Предварительная дедупликация локальных активных дубликатов по (storeID, productID, variantID)
        let groupedActivePrices = Dictionary(
            grouping: localEntities.filter { $0.deletedAt == nil },
            by: { StorePriceActiveKey(storeID: $0.storeID, productID: $0.productID, variantID: $0.variantID) }
        )
        for (_, group) in groupedActivePrices where group.count > 1 {
            let keeper = group.sorted { lhs, rhs in
                let lhsRank = remoteByID[lhs.id]?.deletedAt == nil && remoteByID[lhs.id] != nil ? 2 : (remoteByID[lhs.id] != nil ? 1 : 0)
                let rhsRank = remoteByID[rhs.id]?.deletedAt == nil && remoteByID[rhs.id] != nil ? 2 : (remoteByID[rhs.id] != nil ? 1 : 0)
                if lhsRank != rhsRank { return lhsRank > rhsRank }
                return lhs.updatedAt > rhs.updatedAt
            }.first!

            if let freshest = group.max(by: { $0.updatedAt < $1.updatedAt }), freshest.id != keeper.id {
                let freshestDomain = freshest.toDomain()
                keeper.pricePerBaseUnit = freshestDomain.pricePerBaseUnit
                keeper.sampleSkuName = freshestDomain.sampleSkuName
                keeper.samplePackPrice = freshestDomain.samplePackPrice
                keeper.samplePackQtyBase = freshestDomain.samplePackQtyBase
                keeper.isPromo = freshestDomain.isPromo
                keeper.sourceRaw = freshestDomain.source.rawValue
                keeper.fetchedAt = freshestDomain.fetchedAt
                keeper.updatedAt = freshestDomain.updatedAt
                keeper.deletedAt = nil
            }

            for dup in group where dup.id != keeper.id {
                if let remoteDup = remoteByID[dup.id] {
                    let tombstoneDate = max(Date(), max(dup.updatedAt, remoteDup.updatedAt).addingTimeInterval(0.1))
                    dup.deletedAt = tombstoneDate
                    dup.updatedAt = tombstoneDate
                } else {
                    context.delete(dup)
                    localByID.removeValue(forKey: dup.id)
                    localEntities.removeAll { $0.id == dup.id }
                }
            }
            didMutateLocal = true
        }

        var activeLocalByKey: [StorePriceActiveKey: StoreProductPriceEntity] = [:]
        for entity in localEntities where entity.deletedAt == nil {
            let key = StorePriceActiveKey(storeID: entity.storeID, productID: entity.productID, variantID: entity.variantID)
            activeLocalByKey[key] = entity
        }

        for remote in remoteByID.values {
            let key = StorePriceActiveKey(storeID: remote.storeID, productID: remote.productID, variantID: remote.variantID)
            if let local = localByID[remote.id] {
                if isRemoteNewer(remote.updatedAt, than: local.updatedAt) {
                    let oldKey = StorePriceActiveKey(storeID: local.storeID, productID: local.productID, variantID: local.variantID)
                    if activeLocalByKey[oldKey]?.id == local.id {
                        activeLocalByKey.removeValue(forKey: oldKey)
                    }
                    local.apply(from: remote)
                    if remote.deletedAt == nil {
                        if let other = activeLocalByKey[key], other.id != local.id {
                            if isLocalNewer(other.updatedAt, than: remote.updatedAt) {
                                let otherDomain = other.toDomain()
                                local.pricePerBaseUnit = otherDomain.pricePerBaseUnit
                                local.sampleSkuName = otherDomain.sampleSkuName
                                local.samplePackPrice = otherDomain.samplePackPrice
                                local.samplePackQtyBase = otherDomain.samplePackQtyBase
                                local.isPromo = otherDomain.isPromo
                                local.sourceRaw = otherDomain.source.rawValue
                                local.fetchedAt = otherDomain.fetchedAt
                                local.updatedAt = otherDomain.updatedAt
                                local.deletedAt = nil
                            }
                            if let remoteOther = remoteByID[other.id] {
                                let tombstoneDate = max(Date(), max(other.updatedAt, remoteOther.updatedAt).addingTimeInterval(0.1))
                                other.deletedAt = tombstoneDate
                                other.updatedAt = tombstoneDate
                            } else {
                                context.delete(other)
                                localByID.removeValue(forKey: other.id)
                                localEntities.removeAll { $0.id == other.id }
                            }
                        }
                        activeLocalByKey[key] = local
                    }
                    didMutateLocal = true
                }
            } else if remote.deletedAt == nil {
                if let duplicate = activeLocalByKey[key] {
                    let mergedDomain: StoreProductPrice
                    if isLocalNewer(duplicate.updatedAt, than: remote.updatedAt) {
                        let dupDomain = duplicate.toDomain()
                        mergedDomain = StoreProductPrice(
                            id: remote.id,
                            householdID: householdID,
                            storeID: dupDomain.storeID,
                            productID: dupDomain.productID,
                            variantID: dupDomain.variantID,
                            pricePerBaseUnit: dupDomain.pricePerBaseUnit,
                            sampleSkuName: dupDomain.sampleSkuName ?? remote.sampleSkuName,
                            samplePackPrice: dupDomain.samplePackPrice ?? remote.samplePackPrice,
                            samplePackQtyBase: dupDomain.samplePackQtyBase ?? remote.samplePackQtyBase,
                            isPromo: dupDomain.isPromo,
                            source: dupDomain.source,
                            fetchedAt: dupDomain.fetchedAt,
                            updatedAt: dupDomain.updatedAt,
                            deletedAt: nil
                        )
                    } else {
                        mergedDomain = remote
                    }
                    if let remoteDup = remoteByID[duplicate.id] {
                        let tombstoneDate = max(Date(), max(duplicate.updatedAt, remoteDup.updatedAt).addingTimeInterval(0.1))
                        duplicate.deletedAt = tombstoneDate
                        duplicate.updatedAt = tombstoneDate
                    } else {
                        context.delete(duplicate)
                        localByID.removeValue(forKey: duplicate.id)
                        localEntities.removeAll { $0.id == duplicate.id }
                    }
                    let replacement = StoreProductPriceEntity(from: mergedDomain)
                    context.insert(replacement)
                    localByID[remote.id] = replacement
                    localEntities.append(replacement)
                    activeLocalByKey[key] = replacement
                    didMutateLocal = true
                } else {
                    let entity = StoreProductPriceEntity(from: remote)
                    context.insert(entity)
                    localByID[remote.id] = entity
                    localEntities.append(entity)
                    activeLocalByKey[key] = entity
                    didMutateLocal = true
                }
            }
        }

        var deletedToPush: [RemoteStoreProductPriceDTO] = []
        var activeCandidates: [StoreProductPriceEntity] = []
        for local in localEntities {
            let shouldPush: Bool
            if let remote = remoteByID[local.id] {
                shouldPush = isLocalNewer(local.updatedAt, than: remote.updatedAt)
            } else {
                shouldPush = true
            }
            guard shouldPush else { continue }
            if local.deletedAt != nil {
                deletedToPush.append(RemoteStoreProductPriceDTO(from: local.toDomain()))
            } else {
                activeCandidates.append(local)
            }
        }

        let deletedToPushIDs = Set(deletedToPush.map(\.id))
        var activeByKeyToPush: [StorePriceActiveKey: StoreProductPriceEntity] = [:]
        for local in activeCandidates {
            let key = StorePriceActiveKey(storeID: local.storeID, productID: local.productID, variantID: local.variantID)
            if let remoteActive = remoteActiveByKey[key],
               remoteActive.id != local.id,
               !deletedToPushIDs.contains(remoteActive.id) {
                continue
            }
            if let existing = activeByKeyToPush[key] {
                if local.updatedAt > existing.updatedAt {
                    activeByKeyToPush[key] = local
                }
            } else {
                activeByKeyToPush[key] = local
            }
        }
        let activeToPush = activeByKeyToPush.values.map { RemoteStoreProductPriceDTO(from: $0.toDomain()) }

        if !deletedToPush.isEmpty {
            let returned: [ServerTimestampRow] = try await client.upsert(
                table: "store_product_prices",
                body: deletedToPush,
                onConflict: "id",
                accessToken: token
            )
            applyServerTimestamps(returned, to: localByID) { $0.updatedAt = $1 }
        }

        if !activeToPush.isEmpty {
            let returned: [ServerTimestampRow] = try await client.upsert(
                table: "store_product_prices",
                body: activeToPush,
                onConflict: "id",
                accessToken: token
            )
            applyServerTimestamps(returned, to: localByID) { $0.updatedAt = $1 }
        }

        return didMutateLocal
    }

    // MARK: - 3. Recipes & Ingredients

    private func syncRecipes(
        client: SupabaseRestClient,
        token: String,
        householdID: UUID,
        context: ModelContext
    ) async throws -> Bool {
        let hidString = householdID.uuidString.lowercased()
        let remoteRows: [RemoteRecipeDTO] = try await client.fetch(
            table: "recipes",
            queryItems: [
                URLQueryItem(name: "household_id", value: "eq.\(hidString)"),
                URLQueryItem(name: "select", value: "*,recipe_ingredients(*)")
            ],
            accessToken: token
        )

        let localEntities = try context.fetch(
            FetchDescriptor<RecipeEntity>(predicate: #Predicate { $0.householdID == householdID })
        )
        var localByID = Dictionary(uniqueKeysWithValues: localEntities.map { ($0.id, $0) })
        var remoteByID: [UUID: Recipe] = [:]
        var didMutateLocal = false

        for dto in remoteRows {
            let remote = dto.toDomain()
            remoteByID[remote.id] = remote

            if let local = localByID[remote.id] {
                if isRemoteNewer(remote.updatedAt, than: local.updatedAt) {
                    local.apply(from: remote)
                    didMutateLocal = true
                }
            } else if remote.deletedAt == nil {
                let entity = RecipeEntity(from: remote)
                context.insert(entity)
                localByID[remote.id] = entity
                didMutateLocal = true
            }
        }

        var recipesToPush: [Recipe] = []
        for local in localEntities {
            let domain = local.toDomain()
            if let remote = remoteByID[domain.id] {
                if isLocalNewer(domain.updatedAt, than: remote.updatedAt) {
                    recipesToPush.append(domain)
                }
            } else {
                recipesToPush.append(domain)
            }
        }

        if !recipesToPush.isEmpty {
            let returned: [ServerTimestampRow] = try await client.upsert(
                table: "recipes",
                body: recipesToPush.map(RemoteRecipeUpsertDTO.init(from:)),
                onConflict: "id",
                accessToken: token
            )
            applyServerTimestamps(returned, to: localByID) { $0.updatedAt = $1 }

            for recipe in recipesToPush {
                try await client.delete(
                    table: "recipe_ingredients",
                    queryItems: [URLQueryItem(name: "recipe_id", value: "eq.\(recipe.id.uuidString.lowercased())")],
                    accessToken: token
                )
                if recipe.deletedAt == nil && !recipe.ingredients.isEmpty {
                    let ingredientDTOs = recipe.ingredients.enumerated().map { idx, ing in
                        var updated = ing
                        updated.sortOrder = idx
                        return RemoteRecipeIngredientDTO(from: updated, recipeID: recipe.id)
                    }
                    try await client.insert(
                        table: "recipe_ingredients",
                        body: ingredientDTOs,
                        accessToken: token
                    )
                }
            }
        }

        return didMutateLocal
    }

    // MARK: - 4. Prepared Dishes

    private func syncPreparedDishes(
        client: SupabaseRestClient,
        token: String,
        householdID: UUID,
        context: ModelContext
    ) async throws -> Bool {
        let hidString = householdID.uuidString.lowercased()
        let remoteRows: [RemotePreparedDishDTO] = try await client.fetch(
            table: "prepared_dishes",
            queryItems: [URLQueryItem(name: "household_id", value: "eq.\(hidString)")],
            accessToken: token
        )

        let localEntities = try context.fetch(
            FetchDescriptor<PreparedDishEntity>(predicate: #Predicate { $0.householdID == householdID })
        )
        var localByID = Dictionary(uniqueKeysWithValues: localEntities.map { ($0.id, $0) })
        var remoteByID: [UUID: PreparedDish] = [:]
        var didMutateLocal = false

        for dto in remoteRows {
            let remote = dto.toDomain()
            remoteByID[remote.id] = remote

            if let local = localByID[remote.id] {
                if isRemoteNewer(remote.updatedAt, than: local.updatedAt) {
                    local.apply(from: remote)
                    didMutateLocal = true
                }
            } else if remote.deletedAt == nil {
                let entity = PreparedDishEntity(from: remote)
                context.insert(entity)
                localByID[remote.id] = entity
                didMutateLocal = true
            }
        }

        var toPush: [RemotePreparedDishDTO] = []
        for local in localEntities {
            if let remote = remoteByID[local.id] {
                if isLocalNewer(local.updatedAt, than: remote.updatedAt) {
                    toPush.append(RemotePreparedDishDTO(from: local.toDomain()))
                }
            } else {
                toPush.append(RemotePreparedDishDTO(from: local.toDomain()))
            }
        }

        if !toPush.isEmpty {
            let returned: [ServerTimestampRow] = try await client.upsert(
                table: "prepared_dishes",
                body: toPush,
                onConflict: "id",
                accessToken: token
            )
            applyServerTimestamps(returned, to: localByID) { $0.updatedAt = $1 }
        }

        return didMutateLocal
    }

    // MARK: - 5. Fridge Items

    private func syncFridgeItems(
        client: SupabaseRestClient,
        token: String,
        householdID: UUID,
        context: ModelContext
    ) async throws -> Bool {
        let hidString = householdID.uuidString.lowercased()
        let remoteRows: [RemoteFridgeItemDTO] = try await client.fetch(
            table: "fridge_items",
            queryItems: [URLQueryItem(name: "household_id", value: "eq.\(hidString)")],
            accessToken: token
        )

        var localEntities = try context.fetch(
            FetchDescriptor<FridgeItemEntity>(predicate: #Predicate { $0.householdID == householdID })
        )
        var localByID = Dictionary(uniqueKeysWithValues: localEntities.map { ($0.id, $0) })
        var remoteByID: [UUID: FridgeItem] = [:]
        var remoteActiveByKey: [FridgeActiveKey: FridgeItem] = [:]
        var didMutateLocal = false

        for dto in remoteRows {
            let remote = dto.toDomain()
            remoteByID[remote.id] = remote
            if remote.deletedAt == nil {
                let key = FridgeActiveKey(productID: remote.productID, variantID: remote.variantID)
                if let existing = remoteActiveByKey[key] {
                    if isRemoteNewer(remote.updatedAt, than: existing.updatedAt) {
                        remoteActiveByKey[key] = remote
                    }
                } else {
                    remoteActiveByKey[key] = remote
                }
            }
        }

        // Предварительная дедупликация локальных активных дубликатов по (productID, variantID)
        let groupedActiveLocal = Dictionary(
            grouping: localEntities.filter { $0.deletedAt == nil },
            by: { FridgeActiveKey(productID: $0.productID, variantID: $0.variantID) }
        )
        for (_, group) in groupedActiveLocal where group.count > 1 {
            let keeper = group.sorted { lhs, rhs in
                let lhsRank = remoteByID[lhs.id]?.deletedAt == nil && remoteByID[lhs.id] != nil ? 2 : (remoteByID[lhs.id] != nil ? 1 : 0)
                let rhsRank = remoteByID[rhs.id]?.deletedAt == nil && remoteByID[rhs.id] != nil ? 2 : (remoteByID[rhs.id] != nil ? 1 : 0)
                if lhsRank != rhsRank { return lhsRank > rhsRank }
                return lhs.updatedAt > rhs.updatedAt
            }.first!

            if let freshest = group.max(by: { $0.updatedAt < $1.updatedAt }), freshest.id != keeper.id {
                keeper.quantityInBaseUnit = freshest.quantityInBaseUnit
                keeper.lastPricePerBaseUnit = freshest.lastPricePerBaseUnit ?? keeper.lastPricePerBaseUnit
                keeper.expiresAt = freshest.expiresAt
                keeper.updatedAt = freshest.updatedAt
                keeper.deletedAt = nil
            }

            for dup in group where dup.id != keeper.id {
                if let remoteDup = remoteByID[dup.id] {
                    let tombstoneDate = max(Date(), max(dup.updatedAt, remoteDup.updatedAt).addingTimeInterval(0.1))
                    dup.deletedAt = tombstoneDate
                    dup.updatedAt = tombstoneDate
                } else {
                    context.delete(dup)
                    localByID.removeValue(forKey: dup.id)
                    localEntities.removeAll { $0.id == dup.id }
                }
            }
            didMutateLocal = true
        }

        var activeLocalByKey: [FridgeActiveKey: FridgeItemEntity] = [:]
        for item in localEntities where item.deletedAt == nil {
            let key = FridgeActiveKey(productID: item.productID, variantID: item.variantID)
            activeLocalByKey[key] = item
        }

        for remote in remoteByID.values {
            let key = FridgeActiveKey(productID: remote.productID, variantID: remote.variantID)

            if let local = localByID[remote.id] {
                if isRemoteNewer(remote.updatedAt, than: local.updatedAt) {
                    let oldKey = FridgeActiveKey(productID: local.productID, variantID: local.variantID)
                    if activeLocalByKey[oldKey]?.id == local.id {
                        activeLocalByKey.removeValue(forKey: oldKey)
                    }
                    local.apply(from: remote)
                    if remote.deletedAt == nil {
                        if let other = activeLocalByKey[key], other.id != local.id {
                            if isLocalNewer(other.updatedAt, than: remote.updatedAt) {
                                local.quantityInBaseUnit = other.quantityInBaseUnit
                                local.lastPricePerBaseUnit = other.lastPricePerBaseUnit ?? local.lastPricePerBaseUnit
                                local.expiresAt = other.expiresAt
                                local.updatedAt = other.updatedAt
                                local.deletedAt = nil
                            }
                            if let remoteOther = remoteByID[other.id] {
                                let tombstoneDate = max(Date(), max(other.updatedAt, remoteOther.updatedAt).addingTimeInterval(0.1))
                                other.deletedAt = tombstoneDate
                                other.updatedAt = tombstoneDate
                            } else {
                                context.delete(other)
                                localByID.removeValue(forKey: other.id)
                                localEntities.removeAll { $0.id == other.id }
                            }
                        }
                        activeLocalByKey[key] = local
                    }
                    didMutateLocal = true
                }
            } else if remote.deletedAt == nil {
                // Разрешение конфликта по уникальному (household_id, product_id, variant_id) при наличии локального дубля
                if let duplicate = activeLocalByKey[key] {
                    let mergedDomain: FridgeItem
                    if isLocalNewer(duplicate.updatedAt, than: remote.updatedAt) {
                        mergedDomain = FridgeItem(
                            id: remote.id,
                            householdID: householdID,
                            productID: duplicate.productID,
                            variantID: duplicate.variantID,
                            quantityInBaseUnit: duplicate.quantityInBaseUnit,
                            lastPricePerBaseUnit: duplicate.lastPricePerBaseUnit ?? remote.lastPricePerBaseUnit,
                            expiresAt: duplicate.expiresAt,
                            updatedAt: duplicate.updatedAt,
                            deletedAt: nil
                        )
                    } else {
                        mergedDomain = remote
                    }
                    if let remoteDup = remoteByID[duplicate.id] {
                        let tombstoneDate = max(Date(), max(duplicate.updatedAt, remoteDup.updatedAt).addingTimeInterval(0.1))
                        duplicate.deletedAt = tombstoneDate
                        duplicate.updatedAt = tombstoneDate
                    } else {
                        context.delete(duplicate)
                        localByID.removeValue(forKey: duplicate.id)
                        localEntities.removeAll { $0.id == duplicate.id }
                    }

                    let replacement = FridgeItemEntity(from: mergedDomain)
                    context.insert(replacement)
                    localByID[remote.id] = replacement
                    localEntities.append(replacement)
                    activeLocalByKey[key] = replacement
                    didMutateLocal = true
                } else {
                    let entity = FridgeItemEntity(from: remote)
                    context.insert(entity)
                    localByID[remote.id] = entity
                    localEntities.append(entity)
                    activeLocalByKey[key] = entity
                    didMutateLocal = true
                }
            }
        }

        var deletedToPush: [RemoteFridgeItemDTO] = []
        var activeCandidates: [FridgeItemEntity] = []

        for local in localEntities {
            let shouldPush: Bool
            if let remote = remoteByID[local.id] {
                shouldPush = isLocalNewer(local.updatedAt, than: remote.updatedAt)
            } else {
                shouldPush = true
            }

            guard shouldPush else { continue }
            if local.deletedAt != nil {
                deletedToPush.append(RemoteFridgeItemDTO(from: local.toDomain()))
            } else {
                activeCandidates.append(local)
            }
        }

        let deletedToPushIDs = Set(deletedToPush.map(\.id))
        var activeByKeyToPush: [FridgeActiveKey: FridgeItemEntity] = [:]
        for local in activeCandidates {
            let key = FridgeActiveKey(productID: local.productID, variantID: local.variantID)
            if let remoteActive = remoteActiveByKey[key],
               remoteActive.id != local.id,
               !deletedToPushIDs.contains(remoteActive.id) {
                continue
            }
            if let existing = activeByKeyToPush[key] {
                if local.updatedAt > existing.updatedAt {
                    activeByKeyToPush[key] = local
                }
            } else {
                activeByKeyToPush[key] = local
            }
        }
        let activeToPush = activeByKeyToPush.values.map { RemoteFridgeItemDTO(from: $0.toDomain()) }

        if !deletedToPush.isEmpty {
            let returned: [ServerTimestampRow] = try await client.upsert(
                table: "fridge_items",
                body: deletedToPush,
                onConflict: "id",
                accessToken: token
            )
            applyServerTimestamps(returned, to: localByID) { $0.updatedAt = $1 }
        }

        if !activeToPush.isEmpty {
            let returned: [ServerTimestampRow] = try await client.upsert(
                table: "fridge_items",
                body: activeToPush,
                onConflict: "id",
                accessToken: token
            )
            applyServerTimestamps(returned, to: localByID) { $0.updatedAt = $1 }
        }

        return didMutateLocal
    }

    // MARK: - 6. Meal Slots

    private func syncMealSlots(
        client: SupabaseRestClient,
        token: String,
        householdID: UUID,
        context: ModelContext
    ) async throws -> Bool {
        let hidString = householdID.uuidString.lowercased()
        let remoteRows: [RemoteMealSlotDTO] = try await client.fetch(
            table: "meal_slots",
            queryItems: [URLQueryItem(name: "household_id", value: "eq.\(hidString)")],
            accessToken: token
        )

        let localEntities = try context.fetch(
            FetchDescriptor<MealSlotEntity>(predicate: #Predicate { $0.householdID == householdID })
        )
        var localByID = Dictionary(uniqueKeysWithValues: localEntities.map { ($0.id, $0) })
        var remoteByID: [UUID: MealSlot] = [:]
        var didMutateLocal = false

        for dto in remoteRows {
            let remote = dto.toDomain()
            remoteByID[remote.id] = remote

            if let local = localByID[remote.id] {
                if isRemoteNewer(remote.updatedAt, than: local.updatedAt) {
                    local.apply(from: remote)
                    didMutateLocal = true
                }
            } else if remote.deletedAt == nil {
                let entity = MealSlotEntity(from: remote)
                context.insert(entity)
                localByID[remote.id] = entity
                didMutateLocal = true
            }
        }

        var toPush: [RemoteMealSlotDTO] = []
        for local in localEntities {
            if let remote = remoteByID[local.id] {
                if isLocalNewer(local.updatedAt, than: remote.updatedAt) {
                    toPush.append(RemoteMealSlotDTO(from: local.toDomain()))
                }
            } else {
                toPush.append(RemoteMealSlotDTO(from: local.toDomain()))
            }
        }

        if !toPush.isEmpty {
            let returned: [ServerTimestampRow] = try await client.upsert(
                table: "meal_slots",
                body: toPush,
                onConflict: "id",
                accessToken: token
            )
            applyServerTimestamps(returned, to: localByID) { $0.updatedAt = $1 }
        }

        return didMutateLocal
    }

    // MARK: - 7. Shopping List Items

    private func syncShoppingItems(
        client: SupabaseRestClient,
        token: String,
        householdID: UUID,
        context: ModelContext
    ) async throws -> Bool {
        let hidString = householdID.uuidString.lowercased()
        let remoteRows: [RemoteShoppingItemDTO] = try await client.fetch(
            table: "shopping_list_items",
            queryItems: [URLQueryItem(name: "household_id", value: "eq.\(hidString)")],
            accessToken: token
        )

        let localEntities = try context.fetch(
            FetchDescriptor<ShoppingListItemEntity>(predicate: #Predicate { $0.householdID == householdID })
        )
        var localByID = Dictionary(uniqueKeysWithValues: localEntities.map { ($0.id, $0) })
        var remoteByID: [UUID: ShoppingListItem] = [:]
        var didMutateLocal = false

        for dto in remoteRows {
            let remote = dto.toDomain()
            remoteByID[remote.id] = remote

            if let local = localByID[remote.id] {
                if isRemoteNewer(remote.updatedAt, than: local.updatedAt) {
                    local.apply(from: remote)
                    didMutateLocal = true
                }
            } else if remote.deletedAt == nil {
                let entity = ShoppingListItemEntity(from: remote)
                context.insert(entity)
                localByID[remote.id] = entity
                didMutateLocal = true
            }
        }

        var toPush: [RemoteShoppingItemDTO] = []
        for local in localEntities {
            if let remote = remoteByID[local.id] {
                if isLocalNewer(local.updatedAt, than: remote.updatedAt) {
                    toPush.append(RemoteShoppingItemDTO(from: local.toDomain()))
                }
            } else {
                toPush.append(RemoteShoppingItemDTO(from: local.toDomain()))
            }
        }

        if !toPush.isEmpty {
            let returned: [ServerTimestampRow] = try await client.upsert(
                table: "shopping_list_items",
                body: toPush,
                onConflict: "id",
                accessToken: token
            )
            applyServerTimestamps(returned, to: localByID) { $0.updatedAt = $1 }
        }

        return didMutateLocal
    }

    // MARK: - 8. Purchase Records (Append-only)

    private func syncPurchaseRecords(
        client: SupabaseRestClient,
        token: String,
        householdID: UUID,
        userID: UUID,
        context: ModelContext
    ) async throws -> Bool {
        let hidString = householdID.uuidString.lowercased()
        let remoteRows: [RemotePurchaseRecordDTO] = try await client.fetch(
            table: "purchase_records",
            queryItems: [URLQueryItem(name: "household_id", value: "eq.\(hidString)")],
            accessToken: token
        )

        let localEntities = try context.fetch(
            FetchDescriptor<PurchaseRecordEntity>(predicate: #Predicate { $0.householdID == householdID })
        )
        let localIDs = Set(localEntities.map(\.id))
        let remoteIDs = Set(remoteRows.map(\.id))
        var didMutateLocal = false

        for dto in remoteRows where !localIDs.contains(dto.id) {
            context.insert(PurchaseRecordEntity(from: dto.toDomain()))
            didMutateLocal = true
        }

        let toPush: [RemotePurchaseRecordDTO] = localEntities
            .filter { !remoteIDs.contains($0.id) }
            .map { entity in
                var domain = entity.toDomain()
                if domain.purchasedBy == nil {
                    domain = PurchaseRecord(
                        id: domain.id,
                        householdID: domain.householdID,
                        productID: domain.productID,
                        itemName: domain.itemName,
                        quantityInBaseUnit: domain.quantityInBaseUnit,
                        totalPrice: domain.totalPrice,
                        pricePerBaseUnit: domain.pricePerBaseUnit,
                        purchasedAt: domain.purchasedAt,
                        purchasedBy: userID
                    )
                }
                return RemotePurchaseRecordDTO(from: domain)
            }

        if !toPush.isEmpty {
            try await client.upsertMinimal(
                table: "purchase_records",
                body: toPush,
                onConflict: "id",
                ignoreDuplicates: true,
                accessToken: token
            )
        }

        return didMutateLocal
    }

    // MARK: - 8b. Waste Records

    private func syncWasteRecords(
        client: SupabaseRestClient,
        token: String,
        householdID: UUID,
        userID: UUID,
        context: ModelContext
    ) async throws -> Bool {
        let hidString = householdID.uuidString.lowercased()
        let remoteRows: [RemoteWasteRecordDTO] = try await client.fetch(
            table: "waste_records",
            queryItems: [URLQueryItem(name: "household_id", value: "eq.\(hidString)")],
            accessToken: token
        )

        let localEntities = try context.fetch(
            FetchDescriptor<WasteRecordEntity>(predicate: #Predicate { $0.householdID == householdID })
        )
        var localByID = Dictionary(uniqueKeysWithValues: localEntities.map { ($0.id, $0) })
        var remoteByID: [UUID: WasteRecord] = [:]
        var didMutateLocal = false

        for dto in remoteRows {
            let remote = dto.toDomain()
            remoteByID[remote.id] = remote

            if let local = localByID[remote.id] {
                if isRemoteNewer(remote.updatedAt, than: local.updatedAt) {
                    local.apply(from: remote)
                    didMutateLocal = true
                }
            } else if remote.deletedAt == nil {
                let entity = WasteRecordEntity(from: remote)
                context.insert(entity)
                localByID[remote.id] = entity
                didMutateLocal = true
            }
        }

        var toPush: [RemoteWasteRecordDTO] = []
        for local in localEntities {
            let shouldPush: Bool
            if let remote = remoteByID[local.id] {
                shouldPush = isLocalNewer(local.updatedAt, than: remote.updatedAt)
            } else {
                shouldPush = true
            }
            guard shouldPush else { continue }
            var domain = local.toDomain()
            if domain.recordedBy == nil {
                domain.recordedBy = userID
                local.recordedBy = userID
            }
            toPush.append(RemoteWasteRecordDTO(from: domain))
        }

        if !toPush.isEmpty {
            let returned: [ServerTimestampRow] = try await client.upsert(
                table: "waste_records",
                body: toPush,
                onConflict: "id",
                accessToken: token
            )
            applyServerTimestamps(returned, to: localByID) { $0.updatedAt = $1 }
        }

        return didMutateLocal
    }

    // MARK: - 3b. Recipe Images (Supabase Storage)

    private func syncRecipeImages(
        storageClient: SupabaseStorageClient,
        token: String,
        householdID: UUID,
        context: ModelContext
    ) async throws -> Bool {
        let hidString = householdID.uuidString.lowercased()
        let activeRecipes = try context.fetch(
            FetchDescriptor<RecipeEntity>(
                predicate: #Predicate { $0.deletedAt == nil && $0.householdID == householdID }
            )
        )

        var activePathByFileName: [String: String] = [:]
        for entity in activeRecipes {
            let domain = entity.toDomain()
            if let path = domain.imagePath, !path.isEmpty {
                let name = RecipeImageStorage.fileName(for: path)
                if !name.isEmpty {
                    activePathByFileName[name] = path
                }
            }
            for step in domain.steps {
                if let path = step.imagePath, !path.isEmpty {
                    let name = RecipeImageStorage.fileName(for: path)
                    if !name.isEmpty {
                        activePathByFileName[name] = path
                    }
                }
            }
        }

        let remoteFileNames = Set(try await storageClient.list(prefix: hidString, accessToken: token))

        // 1. Загрузка локальных фото, которых ещё нет в облаке
        for (fileName, path) in activePathByFileName where !remoteFileNames.contains(fileName) {
            guard let data = RecipeImageStorage.readLocalJPEGData(at: path) else { continue }
            let objectPath = RecipeImageStorage.storageObjectPath(for: path, householdID: householdID)
            do {
                try await storageClient.upload(objectPath: objectPath, data: data, accessToken: token)
            } catch let authError as SupabaseAuthError where authError.isNetworkError || authError.isSessionInvalid {
                throw authError
            } catch {
                // Ошибка отдельного файла не прерывает синхронизацию остальных
            }
        }

        // 2. Скачивание облачных фото, которых ещё нет локально
        var didDownloadAny = false
        for (fileName, path) in activePathByFileName where remoteFileNames.contains(fileName) {
            guard !RecipeImageStorage.fileExistsLocally(at: path) else { continue }
            let objectPath = RecipeImageStorage.storageObjectPath(for: path, householdID: householdID)
            do {
                if let data = try await storageClient.download(objectPath: objectPath, accessToken: token),
                   RecipeImageStorage.cacheDownloadedData(data, for: path) != nil {
                    didDownloadAny = true
                }
            } catch let authError as SupabaseAuthError where authError.isNetworkError || authError.isSessionInvalid {
                throw authError
            } catch {
                // Ошибка отдельного файла не прерывает синхронизацию остальных
            }
        }

        // 3. Удаление неиспользуемых файлов в облаке
        let unusedRemote = remoteFileNames.subtracting(activePathByFileName.keys)
        if !unusedRemote.isEmpty {
            let pathsToRemove = unusedRemote.map { "\(hidString)/\($0)" }
            do {
                try await storageClient.remove(objectPaths: pathsToRemove, accessToken: token)
            } catch let authError as SupabaseAuthError where authError.isNetworkError || authError.isSessionInvalid {
                throw authError
            } catch {
                // Почистим при следующей синхронизации
            }
        }

        // 4. Очистка неиспользуемых локальных файлов (с учётом всех домов на устройстве)
        let allActiveRecipes = try context.fetch(
            FetchDescriptor<RecipeEntity>(predicate: #Predicate { $0.deletedAt == nil })
        )
        var allLocalActiveFileNames: Set<String> = []
        for entity in allActiveRecipes {
            let domain = entity.toDomain()
            if let path = domain.imagePath, !path.isEmpty {
                allLocalActiveFileNames.insert(RecipeImageStorage.fileName(for: path))
            }
            for step in domain.steps {
                if let path = step.imagePath, !path.isEmpty {
                    allLocalActiveFileNames.insert(RecipeImageStorage.fileName(for: path))
                }
            }
        }
        RecipeImageStorage.cleanupOrphanLocalFiles(keepingFileNames: allLocalActiveFileNames)

        return didDownloadAny
    }

    // MARK: - Timestamp Helpers

    private func isRemoteNewer(_ remoteDate: Date, than localDate: Date) -> Bool {
        remoteDate.timeIntervalSince(localDate) > Self.timestampEpsilon
    }

    private func isLocalNewer(_ localDate: Date, than remoteDate: Date) -> Bool {
        localDate.timeIntervalSince(remoteDate) > Self.timestampEpsilon
    }

    private func applyServerTimestamps<Entity>(
        _ rows: [ServerTimestampRow],
        to entitiesByID: [UUID: Entity],
        update: (Entity, Date) -> Void
    ) {
        for row in rows {
            if let entity = entitiesByID[row.id],
               let serverDate = PostgresDateCodec.parseTimestamp(row.updatedAt) {
                update(entity, serverDate)
            }
        }
    }
}
