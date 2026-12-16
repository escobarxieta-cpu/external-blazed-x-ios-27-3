import AVFoundation
import Foundation

struct PatchStoreAlert: Identifiable {
    let id = UUID()
    let titleKey: String
    let messageKey: String
    var messageArgument: String?

    init(titleKey: String, messageKey: String, messageArgument: String? = nil) {
        self.titleKey = titleKey
        self.messageKey = messageKey
        self.messageArgument = messageArgument
    }

    func message(language: AppLanguage) -> String {
        if let messageArgument {
            return language.text(messageKey, messageArgument)
        }
        return language.text(messageKey)
    }
}

enum PatchToggleGroup {
    case aimMax
    case aimFreeFire
    case location
    case skin
    case capCut
}

struct BundledPatch {
    let resourceName: String
    let projectName: String
    let password: String?
}

enum FreeFireGame: Hashable {
    case max
    case regular
    case capCut

    var bundledPatches: [BundledPatch] {
        switch self {
        case .max:
            return [
                BundledPatch(resourceName: "AimNeck", projectName: "Aim Neck", password: "nmkiosvn"),
                BundledPatch(resourceName: "AimChest", projectName: "Aim Chest", password: "nmkiosvn"),
                BundledPatch(resourceName: "AimDrag", projectName: "Aim Drag", password: "nmkiosvn"),
                BundledPatch(resourceName: "AimDau", projectName: "Aim Đâu", password: "nmkiosvn"),
                BundledPatch(resourceName: "SungTrang", projectName: "Súng Trắng", password: "YaBao"),
                BundledPatch(resourceName: "ChamDo", projectName: "Chạm Đô", password: "YaBao"),
                BundledPatch(resourceName: "Pose01", projectName: "Aim Cuello 95", password: nil),
                BundledPatch(resourceName: "Pose02", projectName: "Aim Pecho 95", password: nil),
                BundledPatch(resourceName: "Pose03", projectName: "Aim Cabeza 95", password: nil),
                BundledPatch(resourceName: "Pose04", projectName: "Aim Drag 95", password: nil)
            ]
        case .regular:
            return [
                BundledPatch(resourceName: "AimNeckFreeFire", projectName: "Aim Neck Free Fire", password: "james"),
                BundledPatch(resourceName: "AimBodyFreeFire", projectName: "Aim Body Free Fire", password: "james"),
                BundledPatch(resourceName: "AimDragFreeFire", projectName: "Aim Drag Free Fire", password: "james"),
                BundledPatch(resourceName: "AimHeadFreeFire", projectName: "Aim Head Free Fire", password: "YB"),
                BundledPatch(resourceName: "UnlockFPS144", projectName: "Unlock FPS 144", password: "alpha_fps"),
                BundledPatch(resourceName: "ChamsHoloTim", projectName: "Chams + Holo tím", password: "james"),
                BundledPatch(resourceName: "ChamsKhongMau", projectName: "Chams Không màu", password: "@dovietphuog"),
                BundledPatch(resourceName: "DinhViBlue", projectName: "Định vị blue", password: "james"),
                BundledPatch(resourceName: "DinhVi", projectName: "Định Vị", password: nil),
                BundledPatch(resourceName: "ModSkinGojo", projectName: "Mod Skin Gojo", password: "YaBaor"),
                BundledPatch(resourceName: "Pose05", projectName: "Aim Cuello 95 Free Fire", password: nil),
                BundledPatch(resourceName: "Pose06", projectName: "Aim Pecho 95 Free Fire", password: nil),
                BundledPatch(resourceName: "Pose07", projectName: "Aim Cabeza 95 Free Fire", password: nil),
                BundledPatch(resourceName: "Pose08", projectName: "Aim Drag 95 Free Fire", password: nil)
            ]
        case .capCut:
            return [
                BundledPatch(resourceName: "capcutpro", projectName: "CapCut Pro", password: "Hoangdz")
            ]
        }
    }
}

enum AimShortcutPreferences {
    static let visibilityKey = "aimShortcutsVisible"
    static let scheme = "threeoneosfive"
}

struct AimShortcutCommand {
    let game: FreeFireGame
    let option: String
    let enabled: Bool

    init(game: FreeFireGame, option: String, enabled: Bool) {
        self.game = game
        self.option = option
        self.enabled = enabled
    }

    init?(url: URL) {
        guard url.scheme?.lowercased() == AimShortcutPreferences.scheme,
              url.host?.lowercased() == "aim",
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return nil
        }
        var values: [String: String] = [:]
        for item in components.queryItems ?? [] {
            guard let value = item.value else { continue }
            values[item.name.lowercased()] = value
        }
        guard let gameValue = values["game"]?.lowercased(),
              let optionValue = values["option"],
              !optionValue.isEmpty,
              let actionValue = values["action"]?.lowercased() else {
            return nil
        }

        switch gameValue {
        case "max":
            self.game = .max
        case "regular":
            self.game = .regular
        default:
            return nil
        }

        switch actionValue {
        case "on", "1", "true":
            self.enabled = true
        case "off", "0", "false":
            self.enabled = false
        default:
            return nil
        }
        self.option = optionValue
    }

    var url: URL? {
        var components = URLComponents()
        components.scheme = AimShortcutPreferences.scheme
        components.host = "aim"
        components.queryItems = [
            URLQueryItem(name: "game", value: game == .max ? "max" : "regular"),
            URLQueryItem(name: "option", value: option),
            URLQueryItem(name: "action", value: enabled ? "on" : "off")
        ]
        return components.url
    }
}

enum AimShortcutIdentifier {
    static func normalized(_ name: String) -> String {
        name.folding(
            options: [.caseInsensitive, .diacriticInsensitive],
            locale: Locale(identifier: "en_US_POSIX")
        )
        .filter { $0.isLetter || $0.isNumber }
    }

    static func optionID(for item: PatchLibraryItem) -> String {
        normalized(item.project?.name ?? item.packageURL.deletingPathExtension().lastPathComponent)
    }

    static func matches(option: String, item: PatchLibraryItem) -> Bool {
        let target = normalized(option)
        let projectName = item.project?.name ?? ""
        let fileName = item.packageURL.deletingPathExtension().lastPathComponent
        return normalized(projectName) == target || normalized(fileName) == target
    }
}

@MainActor
final class PatchProjectStoreRegistry {
    static let shared = PatchProjectStoreRegistry()
    private var stores: [FreeFireGame: PatchProjectStore] = [:]

    private init() {}

    func store(for game: FreeFireGame) -> PatchProjectStore {
        if let existing = stores[game] {
            return existing
        }
        let created = PatchProjectStore(game: game)
        stores[game] = created
        return created
    }
}

@MainActor
enum AimShortcutService {
    private static var isExecuting = false

    static func execute(_ command: AimShortcutCommand) async {
        guard !isExecuting else { return }
        isExecuting = true
        defer { isExecuting = false }

        let store = PatchProjectStoreRegistry.shared.store(for: command.game)
        guard let item = store.items.first(where: { AimShortcutIdentifier.matches(option: command.option, item: $0) }) else {
            store.alert = PatchStoreAlert(
                titleKey: "common.failed",
                messageKey: "patch.error.invalid_project"
            )
            return
        }
        guard !item.isLocked else {
            store.alert = PatchStoreAlert(
                titleKey: "common.failed",
                messageKey: "patch.tap_to_unlock"
            )
            return
        }

        let group: PatchToggleGroup = command.game == .max ? .aimMax : .aimFreeFire
        let title = item.project?.name ?? command.option
        if await store.setEnabledForShortcut(command.enabled, for: item, group: group) {
            AuraPatchFeedbackCenter.shared.show(title: title, isOn: command.enabled)
        }
    }
}

@MainActor
final class PatchProjectStore: ObservableObject {
    @Published private(set) var items: [PatchLibraryItem] = []
    @Published private(set) var appliedProjectIDs: Set<UUID> = []
    @Published private(set) var isBusy = false
    @Published var passwordRequest: PatchPasswordRequest?
    @Published var alert: PatchStoreAlert?
    @Published var unlockErrorKey: String?

    private struct PendingUnlock {
        let data: Data
        let summary: PatchPackageSummary
        let existingURL: URL?
    }

    private var pendingUnlock: PendingUnlock?
    private var pendingAppliedID: UUID?
    private var pendingRestoredIDs: Set<UUID> = []
    private var pendingCompletion: ((Bool) -> Void)?

    init(game: FreeFireGame = .max) {
        if game == .max {
            PatchProjectLibrary.removeBundledPackage(named: "Free Fire Max")
        } else if game == .regular {
            PatchProjectLibrary.removeBundledPackage(named: "Người Nhân")
            PatchProjectLibrary.removeBundledPackage(named: "Quái Nhân Đến")
        }
        for patch in game.bundledPatches {
            if patch.resourceName.hasSuffix(".3105") {
                PatchProjectLibrary.installBundledFileIfNeeded(
                    filename: patch.resourceName,
                    projectName: patch.projectName,
                    password: patch.password
                )
            } else {
                PatchProjectLibrary.installBundledPackageIfNeeded(
                    resourceName: patch.resourceName,
                    projectName: patch.projectName,
                    password: patch.password
                )
            }
        }
        reload()
        PatchSoundPlayer.prepare()
    }

    func reload() {
        items = PatchProjectLibrary.load()
        refreshAppliedReceipts()
    }

    // Cached so toggle switches do not hit the disk on every render.
    func isApplied(_ item: PatchLibraryItem) -> Bool {
        appliedProjectIDs.contains(item.id)
    }

    func refreshAppliedReceipts() {
        appliedProjectIDs = Set(items.compactMap { item in
            DevicePatchService.latestReceipt(projectID: item.id) == nil ? nil : item.id
        })
    }

    func create(project: PatchProject, password: String?) {
        runOperation(successMessageKey: "patch.created_message") {
            let encoded = try PatchPackageCodec.encodeNew(project: project, password: password)
            let summary = try PatchPackageCodec.inspect(encoded.data)
            let workspace = try PatchWorkspaceService.createWorkspace(for: project)
            do {
                if summary.isPasswordProtected {
                    try PatchKeyStore.store(encoded.contentKey, for: summary)
                }
                _ = try PatchProjectLibrary.save(data: encoded.data, projectName: project.name)
            } catch {
                try? FileManager.default.removeItem(at: workspace)
                try? PatchKeyStore.delete(for: summary)
                throw error
            }
        }
    }

    func update(project: PatchProject) {
        guard let item = items.first(where: { $0.id == project.id }),
              let contentKey = item.contentKey else {
            present(.invalidProject)
            return
        }
        runOperation(successMessageKey: "patch.updated_message") {
            let original = try PatchProjectLibrary.readPackage(at: item.packageURL)
            let updated = try PatchPackageCodec.update(
                original,
                project: project,
                contentKey: contentKey
            )
            _ = try PatchProjectLibrary.save(
                data: updated,
                projectName: project.name,
                existingURL: item.packageURL
            )
        }
    }

    func importPackage(at sourceURL: URL) {
        guard !isBusy else { return }
        isBusy = true
        let hasAccess = sourceURL.startAccessingSecurityScopedResource()
        Task.detached(priority: .userInitiated) { [weak self] in
            defer {
                if hasAccess { sourceURL.stopAccessingSecurityScopedResource() }
            }
            do {
                let data = try PatchProjectLibrary.readPackage(at: sourceURL)
                let summary = try PatchPackageCodec.inspect(data)
                let existingURL = await self?.existingPackageURL(for: summary.packageID)
                if let pending = try Self.persistImportedPackage(
                    data: data,
                    summary: summary,
                    existingURL: existingURL
                ) {
                    await self?.requestPassword(pending: pending)
                } else {
                    await self?.finishOperation(successMessageKey: "patch.imported_message")
                }
            } catch let error as PatchPackageError {
                await self?.failOperation(error)
            } catch {
                await self?.failOperation(.unsupportedFormat)
            }
        }
    }

    func importPackage(from source: PatchImportSource) {
        switch source {
        case .file(let url):
            importPackage(at: url)
        case .remote(let url):
            importPackage(fromRemoteURL: url)
        case .invalid:
            present(.invalidImportLink)
        }
    }

    private func importPackage(fromRemoteURL remoteURL: URL) {
        guard !isBusy,
              PatchImportRoute.validatedRemoteURL(remoteURL) != nil else {
            if !isBusy { present(.invalidImportLink) }
            return
        }
        isBusy = true
        Task.detached(priority: .userInitiated) { [weak self] in
            do {
                let configuration = URLSessionConfiguration.ephemeral
                configuration.timeoutIntervalForRequest = 60
                configuration.timeoutIntervalForResource = 600
                let session = URLSession(configuration: configuration)
                defer { session.invalidateAndCancel() }

                let (temporaryURL, response) = try await session.download(from: remoteURL)
                defer { try? FileManager.default.removeItem(at: temporaryURL) }
                guard let response = response as? HTTPURLResponse,
                      (200..<300).contains(response.statusCode),
                      let finalURL = response.url,
                      PatchImportRoute.validatedRemoteURL(finalURL) != nil else {
                    throw PatchPackageError.remoteImportFailed
                }

                let data = try PatchProjectLibrary.readPackage(at: temporaryURL)
                let summary = try PatchPackageCodec.inspect(data)
                let existingURL = await self?.existingPackageURL(for: summary.packageID)
                if let pending = try Self.persistImportedPackage(
                    data: data,
                    summary: summary,
                    existingURL: existingURL
                ) {
                    await self?.requestPassword(pending: pending)
                } else {
                    await self?.finishOperation(successMessageKey: "patch.imported_message")
                }
            } catch let error as PatchPackageError {
                await self?.failOperation(error)
            } catch {
                await self?.failOperation(.remoteImportFailed)
            }
        }
    }

    private static func persistImportedPackage(
        data: Data,
        summary: PatchPackageSummary,
        existingURL: URL?
    ) throws -> PendingUnlock? {
        if summary.isPasswordProtected {
            return PendingUnlock(data: data, summary: summary, existingURL: existingURL)
        }
        _ = try PatchProjectLibrary.save(
            data: data,
            projectName: summary.projectName,
            existingURL: existingURL
        )
        return nil
    }

    func requestPassword(pending: PendingUnlock) {
        guard !isBusy else { return }
        isBusy = true
        pendingUnlock = pending
        passwordRequest = PatchPasswordRequest(summary: pending.summary)
    }

    func unlock(password: String) {
        guard let pending = pendingUnlock, !isBusy else { return }
        isBusy = true
        unlockErrorKey = nil
        Task.detached(priority: .userInitiated) { [weak self] in
            do {
                let decoded = try PatchPackageCodec.decode(pending.data, password: password)
                try PatchKeyStore.store(decoded.contentKey, for: pending.summary)
                do {
                    try PatchProjectLibrary.installImportedPackage(
                        data: pending.data,
                        decoded: decoded,
                        summary: pending.summary,
                        existingURL: pending.existingURL
                    )
                } catch {
                    try? PatchKeyStore.delete(for: pending.summary)
                    throw error
                }
                await self?.clearPendingUnlock()
                await self?.finishOperation(successMessageKey: "patch.imported_message")
            } catch let error as PatchPackageError {
                await self?.failOperation(error)
            } catch {
                await self?.failOperation(.invalidPassword)
            }
        }
    }

    func delete(_ item: PatchLibraryItem) {
        runOperation(successMessageKey: "patch.deleted_message") {
            if item.isLocked {
                try PatchKeyStore.delete(for: item.summary)
            }
            try PatchProjectLibrary.delete(item)
        }
    }

    func apply(_ item: PatchLibraryItem, completion: ((Bool) -> Void)? = nil) {
        guard !item.isLocked,
              !isBusy else {
            completion?(false)
            return
        }
        isBusy = true
        pendingAppliedID = item.id
        pendingRestoredIDs = []
        pendingCompletion = completion
        Task.detached(priority: .userInitiated) { [weak self] in
            do {
                let result = try await DevicePatchService.apply(projectID: item.id)
                await self?.finishOperation(successMessageKey: "patch.applied_message")
                await self?.handleApplyResult(result, item: item)
            } catch let error as PatchPackageError {
                await self?.failOperation(error)
            } catch {
                await self?.failOperation(.invalidProject)
            }
        }
    }

    private func handleApplyResult(_ result: PatchApplyResult, item: PatchLibraryItem) {
        guard let self else { return }
        pendingRestoredIDs = Set(result.restoredProjectIDs)
        if result.restoredProjectIDs.isEmpty {
            pendingRestoredIDs = []
        }
        if !result.restoredProjectIDs.isEmpty {
            appliedProjectIDs.subtract(result.restoredProjectIDs)
        }
    }

    func restore(_ item: PatchLibraryItem, completion: ((Bool) -> Void)? = nil) {
        guard !isBusy else {
            completion?(false)
            return
        }
        isBusy = true
        pendingAppliedID = nil
        pendingRestoredIDs = [item.id]
        pendingCompletion = completion
        Task.detached(priority: .userInitiated) { [weak self] in
            do {
                try await DevicePatchService.restore(projectID: item.id)
                await self?.finishOperation(successMessageKey: "patch.restored_message")
            } catch let error as PatchPackageError {
                await self?.failOperation(error)
            } catch {
                await self?.failOperation(.invalidProject)
            }
        }
    }

    func setEnabled(_ enabled: Bool, for item: PatchLibraryItem, group: PatchToggleGroup) {
        guard !item.isLocked else { return }
        let siblings = items.filter { sibling in
            guard sibling.id != item.id else { return false }
            switch group {
            case .aimMax, .aimFreeFire:
                return sibling.toggleGroup == .aimMax || sibling.toggleGroup == .aimFreeFire
            case .location:
                return sibling.toggleGroup == .location
            case .skin:
                return sibling.toggleGroup == .skin
            case .capCut:
                return sibling.toggleGroup == .capCut
            }
        }
        if enabled {
            // Deactivate siblings in the same group.
            for sibling in siblings where appliedProjectIDs.contains(sibling.id) {
                Task { [weak self] in
                    try? await DevicePatchService.restore(projectID: sibling.id)
                    await self?.appliedProjectIDs.remove(sibling.id)
                }
            }
        }
        apply(item) { [weak self] success in
            if success {
                if enabled {
                    self?.appliedProjectIDs.insert(item.id)
                } else {
                    self?.appliedProjectIDs.remove(item.id)
                }
            }
        }
    }

    func setEnabledForShortcut(_ enabled: Bool, for item: PatchLibraryItem, group: PatchToggleGroup) async -> Bool {
        guard !item.isLocked else { return false }
        let siblings = items.filter { sibling in
            guard sibling.id != item.id else { return false }
            switch group {
            case .aimMax, .aimFreeFire:
                return sibling.toggleGroup == .aimMax || sibling.toggleGroup == .aimFreeFire
            case .location:
                return sibling.toggleGroup == .location
            case .skin:
                return sibling.toggleGroup == .skin
            case .capCut:
                return sibling.toggleGroup == .capCut
            }
        }
        if enabled {
            for sibling in siblings where appliedProjectIDs.contains(sibling.id) {
                try? await DevicePatchService.restore(projectID: sibling.id)
                appliedProjectIDs.remove(sibling.id)
            }
        }
        do {
            if enabled {
                _ = try await DevicePatchService.apply(projectID: item.id)
                appliedProjectIDs.insert(item.id)
            } else {
                try await DevicePatchService.restore(projectID: item.id)
                appliedProjectIDs.remove(item.id)
            }
            return true
        } catch {
            return false
        }
    }

    private func runOperation(successMessageKey: String, operation: @escaping () throws -> Void) {
        guard !isBusy else { return }
        isBusy = true
        Task.detached(priority: .userInitiated) { [weak self] in
            do {
                try operation()
                await self?.finishOperation(successMessageKey: successMessageKey)
            } catch let error as PatchPackageError {
                await self?.failOperation(error)
            } catch {
                await self?.failOperation(.invalidProject)
            }
        }
    }

    private func finishOperation(successMessageKey: String) {
        isBusy = false
        reload()
        alert = PatchStoreAlert(titleKey: "common.success", messageKey: successMessageKey)
        pendingCompletion?(true)
        pendingCompletion = nil
        pendingAppliedID = nil
        pendingRestoredIDs = []
    }

    private func failOperation(_ error: PatchPackageError) {
        isBusy = false
        switch error {
        case .applyFailed:
            if pendingAppliedID != nil {
                if let id = pendingAppliedID {
                    appliedProjectIDs.insert(id)
                }
                appliedProjectIDs.subtract(pendingRestoredIDs)
            } else if !pendingRestoredIDs.isEmpty {
                appliedProjectIDs.formUnion(pendingRestoredIDs)
            }
        default:
            break
        }
        reload()
        alert = PatchStoreAlert(titleKey: "common.failed", messageKey: error.messageKey)
        pendingCompletion?(false)
        pendingCompletion = nil
        pendingAppliedID = nil
        pendingRestoredIDs = []
    }

    private func present(_ error: PatchPackageError) {
        alert = PatchStoreAlert(titleKey: "common.failed", messageKey: error.messageKey)
    }

    func synchronizeWorkspace(projectID: UUID, reportsSuccess: Bool = false) {
        guard let item = items.first(where: { $0.id == projectID }),
              item.summary.schemaVersion >= 2,
              !isBusy else { return }
        isBusy = true
        Task.detached(priority: .userInitiated) { [weak self] in
            do {
                _ = try PatchProjectLibrary.synchronizeWorkspace(item: item)
                await self?.finishWorkspaceSynchronization(reportsSuccess: reportsSuccess)
            } catch let error as PatchPackageError {
                await self?.failOperation(error)
            } catch {
                await self?.failOperation(.invalidProject)
            }
        }
    }

    private func finishWorkspaceSynchronization(reportsSuccess: Bool) {
        isBusy = false
        reload()
        if reportsSuccess {
            alert = PatchStoreAlert(titleKey: "common.success", messageKey: "patch.workspace_synced_message")
        }
        pendingCompletion?(true)
        pendingCompletion = nil
        pendingAppliedID = nil
        pendingRestoredIDs = []
    }
}
