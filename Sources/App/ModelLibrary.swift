import AppKit
import DictationKit
import Foundation
import Observation

@Observable @MainActor
final class ModelLibrary {
    private(set) var manager: ModelManager?
    private(set) var engines: LocalEngines?
    private(set) var states: [ModelID: ModelStore.Availability] = [:]
    private(set) var downloads: [PartialDownload] = []
    private(set) var apple: [SpeechEngine: EngineReadiness] = [:]
    private(set) var intelligence = AppleEngines.intelligence
    private(set) var connected = false
    private(set) var checking = true
    private(set) var pendingDrive: String?
    private(set) var transferring: ModelID?
    private(set) var removing: ModelID?
    private(set) var appleTransfer: SpeechEngine?
    private(set) var progress: Double = 0
    private(set) var warming = false
    private(set) var failedLoad: SpeechEngine?
    var issue: String?
    private let location: ModelLocation
    @ObservationIgnored private var transfer: Task<Void, Never>?
    @ObservationIgnored private var downloadID = 0
    @ObservationIgnored private var warmingTask: Task<Void, Never>?
    @ObservationIgnored private var retirement: Task<Void, Never>?
    @ObservationIgnored private var generation = 0
    @ObservationIgnored private var scan: Task<Void, Never>?

    init(location: ModelLocation = ModelLocation()) {
        self.location = location
        do { try configure(location.load()) } catch {
            issue = StorageError.location.localizedDescription
            checking = false
        }
    }

    var path: String { manager?.store.root.path ?? "Select a model folder" }
    var modifying: Bool { transferring != nil || appleTransfer != nil || removing != nil }
    var needsAccess: Bool { states.values.contains(.inaccessible) }
    var installed: Set<ModelID> { Set(states.compactMap { $0.value == .installed ? $0.key : nil }) }

    func deferFirstVolumeCheck() {
        guard checking, let parts = manager?.store.root.pathComponents else { return }
        guard parts.starts(with: ["/", "Volumes"]), parts.count > 2 else { return }
        pendingDrive = parts[2]
        checking = false
    }

    private func configure(_ root: URL) throws {
        let store = try ModelStore(root: root, catalog: ModelCatalog())
        retireEngines()
        manager = ModelManager(store: store)
        engines = LocalEngines(store: store)
        scan?.cancel()
        scan = nil
        checking = true
        connected = false
        pendingDrive = nil
        states = [:]
        downloads = []
        failedLoad = nil
    }

    func paused(_ model: ModelID) -> PartialDownload? {
        downloads.first { $0.model == model && $0.current }
    }

    func refreshLocal(checkDrive: Bool = false) async {
        if pendingDrive != nil {
            guard checkDrive else { return }
            pendingDrive = nil
            checking = true
        }
        guard let store = manager?.store else { return }
        scan?.cancel()
        scan = Task { [weak self] in
            guard !Task.isCancelled else { return }
            let result = await Inventory.inspect(store)
            guard let self, !Task.isCancelled else { return }
            connected = result != nil
            states = result?.states ?? [:]
            downloads = result?.downloads ?? []
            if let message = result?.issue { issue = message }
            checking = false
            scan = nil
        }
        // A newer refresh can replace this one while an action waits for a current inventory.
        while let scan { await scan.value }
    }

    func refreshApple() async {
        intelligence = AppleEngines.intelligence
        for engine in [SpeechEngine.appleEnglish, .appleRussian] {
            apple[engine] = await AppleEngines.speechStatus(engine)
        }
    }

    private func available(_ engine: SpeechEngine) -> Bool {
        if let model = engine.model { return states[model] == .installed }
        return apple[engine] == .ready
    }

    func ready(_ engine: SpeechEngine) -> Bool { available(engine) && failedLoad != engine }

    func readiness(_ engine: SpeechEngine) -> String {
        guard let model = engine.model else { return apple[engine]?.rawValue ?? "Checking…" }
        if pendingDrive != nil { return "Check drive to see installed models" }
        if checking { return "Checking…" }
        if !connected { return "Drive disconnected" }
        if transferring == model { return "Downloading…" }
        if removing == model { return "Removing…" }
        if failedLoad == engine { return "Couldn’t load model" }
        return availabilityDescription(model)
    }

    private func availabilityDescription(_ model: ModelID) -> String {
        switch states[model] {
        case .installed: return "Ready"
        case .inaccessible: return "Folder access required"
        case .damaged: return "Reinstall model"
        case .missing where paused(model) != nil: return "Download paused"
        default: return "Download required"
        }
    }

    func prepare(_ preferences: Preferences) {
        warmingTask?.cancel()
        generation += 1
        let token = generation
        warming = false
        guard let engines else { return }
        guard available(preferences.speech) else {
            warmingTask = Task { await engines.unload() }
            return
        }
        warming = true
        warmingTask = Task {
            defer { if token == generation { warming = false } }
            do {
                let notice = try await engines.prepare(preferences)
                guard token == generation else { return }
                failedLoad = nil
                if let notice { issue = notice }
            } catch is CancellationError {
                return
            } catch {
                guard token == generation else { return }
                failedLoad = preferences.speech
                issue = error.localizedDescription
            }
        }
    }

    func selectFolder(preferences: Preferences) {
        guard !modifying else { return }
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.prompt = "Use Folder"
        panel.message = "Select a model folder. Existing downloads stay in their current location."
        if connected { panel.directoryURL = manager?.store.root }
        guard panel.runModal() == .OK, let selected = panel.url else { return }
        defer { selected.stopAccessingSecurityScopedResource() }
        do {
            try configure(location.select(selected))
            issue = nil
            Task {
                await refreshLocal()
                prepare(preferences)
            }
        } catch { issue = error.localizedDescription }
    }

    func install(_ model: ModelID, preferences: Preferences) {
        guard !modifying, let manager, connected, states[model] == .missing else { return }
        downloadID += 1
        let token = downloadID
        let partial = paused(model)
        transferring = model
        progress = min(0.999, Double(partial?.bytes ?? 0) / Double(manager.store.catalog.bytes(model)))
        issue = nil
        transfer = Task {
            do {
                try await manager.install(model, resuming: partial) { [weak owner = self] value in
                    Task { @MainActor [weak owner] in
                        guard let owner, owner.transferring == model, owner.downloadID == token else { return }
                        owner.progress = max(owner.progress, value)
                    }
                }
            } catch {
                if !Task.isCancelled { issue = error.localizedDescription }
            }
            await finishTransfer(preferences)
        }
    }

    func installApple(_ engine: SpeechEngine, preferences: Preferences) {
        guard !modifying, apple[engine] == .download else { return }
        appleTransfer = engine
        issue = nil
        transfer = Task {
            do {
                try await AppleEngines.install(engine)
            } catch {
                if !Task.isCancelled { issue = error.localizedDescription }
            }
            await refreshApple()
            await finishTransfer(preferences)
        }
    }

    func discard(_ partial: PartialDownload, preferences: Preferences) {
        guard !modifying, let manager, connected, downloads.contains(partial) else { return }
        removing = partial.model
        issue = nil
        transfer = Task {
            do { try await manager.discard(partial) } catch { issue = error.localizedDescription }
            await finishTransfer(preferences)
        }
    }

    func remove(_ model: ModelID, preferences: Preferences) {
        guard !modifying, let manager, states[model] == .installed || states[model] == .damaged else { return }
        removing = model
        warmingTask?.cancel()
        issue = nil
        transfer = Task {
            await engines?.unload()
            do { try await manager.remove(model) } catch { issue = error.localizedDescription }
            await finishTransfer(preferences)
        }
    }

    private func finishTransfer(_ settings: Preferences) async {
        await refreshLocal()
        transferring = nil
        appleTransfer = nil
        removing = nil
        transfer = nil
        prepare(settings)
    }

    func cancelDownload() {
        if removing == nil { transfer?.cancel() }
    }

    func close() {
        transfer?.cancel()
        retireEngines()
        manager = nil
        scan?.cancel()
        scan = nil
    }

    private func retireEngines() {
        guard let engines else { return }
        self.engines = nil
        warmingTask?.cancel()
        warmingTask = nil
        warming = false
        generation += 1
        // A folder change may leave an earlier inference actor finishing its last request.
        let previous = retirement
        retirement = Task {
            await previous?.value
            await engines.unload()
        }
    }

    func waitForUnload() async {
        if transferring != nil || removing != nil { await transfer?.value }
        await retirement?.value
    }
}

private struct Inventory: Sendable {
    let states: [ModelID: ModelStore.Availability]
    let downloads: [PartialDownload]
    var issue: String?

    @concurrent static func inspect(_ store: ModelStore) async -> Inventory? {
        guard ModelLocation.available(store.root) else { return nil }
        let states = Dictionary(uniqueKeysWithValues: ModelID.allCases.map { ($0, store.availability($0)) })
        do {
            var invalid = Set<ModelID>()
            let downloads = try store.partialDownloads { model, _ in invalid.insert(model) }
            let names = invalid.map(\.name).sorted().joined(separator: ", ")
            let issue = invalid.isEmpty ? nil : "Check the unfinished files for \(names) in your model folder."
            return Inventory(states: states, downloads: downloads, issue: issue)
        } catch {
            return Inventory(states: states, downloads: [], issue: error.localizedDescription)
        }
    }
}
