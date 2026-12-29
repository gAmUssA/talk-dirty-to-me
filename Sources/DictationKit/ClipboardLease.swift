import AppKit
import Foundation

public enum ClipboardFailure: LocalizedError, Equatable, Sendable {
    case busy, unavailable, write, restore
    public var errorDescription: String? {
        switch self {
        case .busy: "A previous paste is finishing."
        case .unavailable: "Couldn’t preserve the clipboard. Choose Copy to replace it."
        case .write: "The pasteboard rejected the text."
        case .restore: "The previous clipboard could not be restored."
        }
    }
}

@MainActor
final class ClipboardLease {
    typealias Failure = ClipboardFailure

    private let board: NSPasteboard
    private var saved: [NSPasteboardItem] = []
    private var generation: Int?
    private var restoreTask: Task<Void, Never>?

    init(board: NSPasteboard = .general) { self.board = board }

    var inFlight: Bool { generation != nil }

    var ownsContents: Bool {
        guard let generation else { return false }
        return generation == board.changeCount
    }

    private func snapshot() throws(Failure) -> [NSPasteboardItem] {
        if #available(macOS 15.4, *), board.accessBehavior == .alwaysDeny { throw Failure.unavailable }
        let initial = board.changeCount
        guard let items = board.pasteboardItems, items.count <= 32 else { throw Failure.unavailable }
        var bytes = 0
        var copies = [NSPasteboardItem]()
        for item in items {
            let copy = NSPasteboardItem()
            guard !item.types.isEmpty else { throw Failure.unavailable }
            for type in item.types {
                let name = type.rawValue.lowercased()
                guard
                    !["concealed", "transient", "promised", "filepromise", "password"].contains(
                        where: { name.contains($0) }
                    )
                else { throw Failure.unavailable }
                // macOS can advertise a derived UTF-16 flavor without supplying its bytes.
                let derived = type.rawValue == "public.utf16-external-plain-text"
                let fallback = derived ? item.string(forType: .string)?.data(using: .utf16) : nil
                guard let data = item.data(forType: type) ?? fallback else { throw Failure.unavailable }
                bytes += data.count
                guard bytes <= 8 * 1024 * 1024, copy.setData(data, forType: type) else {
                    throw Failure.unavailable
                }
            }
            copies.append(copy)
        }
        guard initial == board.changeCount else { throw Failure.unavailable }
        return copies
    }

    func begin(_ text: String) throws(Failure) {
        guard generation == nil else { throw Failure.busy }
        saved = try snapshot()
        generation = board.prepareForNewContents(with: .currentHostOnly)
        guard board.setString(text, forType: .string) else {
            try restore()
            throw Failure.write
        }
    }

    func finishAfterPaste(completion: @escaping @MainActor (String?) -> Void) {
        restoreTask = Task { @MainActor [weak self] in
            do {
                try await Task.sleep(for: .milliseconds(550))
                guard let self else { return }
                try restore()
                completion(nil)
            } catch is CancellationError {
                return
            } catch {
                completion(error.localizedDescription)
            }
        }
    }

    func restore() throws(Failure) {
        restoreTask?.cancel()
        restoreTask = nil
        defer {
            saved.removeAll()
            generation = nil
        }
        guard ownsContents else { return }
        board.prepareForNewContents(with: .currentHostOnly)
        if !saved.isEmpty, !board.writeObjects(saved) { throw Failure.restore }
    }

    func copy(_ text: String) throws(Failure) {
        guard !inFlight else { throw Failure.busy }
        board.prepareForNewContents(with: .currentHostOnly)
        guard board.setString(text, forType: .string) else { throw Failure.write }
    }
}
