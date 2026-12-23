import Foundation
import Synchronization

protocol ModelTransport: Sendable {
    func fetch(_ transfer: ModelTransfer) async throws
}

final class ModelTransfer: Sendable {
    private struct State {
        var accepted = false
        var written: Int64
    }

    let request: URLRequest
    let expected: Int64
    private let state: Mutex<State>
    private let handle: FileHandle
    private let report: @Sendable (Int64) -> Void

    init(
        asset: ModelCatalog.Asset, handle: FileHandle, offset: Int64,
        report: @escaping @Sendable (Int64) -> Void
    ) {
        var request = URLRequest(url: asset.url)
        request.setValue("identity", forHTTPHeaderField: "Accept-Encoding")
        if offset > 0 { request.setValue("bytes=\(offset)-", forHTTPHeaderField: "Range") }
        self.request = request
        expected = asset.file.bytes
        self.state = Mutex(State(written: offset))
        self.handle = handle
        self.report = report
    }

    func redirect(_ redirected: URLRequest) -> URLRequest? {
        guard redirected.url?.scheme == "https" else { return nil }
        var next = redirected
        for key in ["Range", "Accept-Encoding"] {
            next.setValue(request.value(forHTTPHeaderField: key), forHTTPHeaderField: key)
        }
        return next
    }

    func accept(_ response: URLResponse) throws {
        try state.withLock { state in
            guard !state.accepted, let http = response as? HTTPURLResponse, http.url?.scheme == "https",
                (http.value(forHTTPHeaderField: "Content-Encoding") ?? "identity").lowercased() == "identity"
            else { throw StorageError.transfer }
            let range = http.value(forHTTPHeaderField: "Content-Range")
            let start: Int64
            switch http.statusCode {
            case 200 where range == nil:
                start = 0
            case 206 where state.written > 0 && range == "bytes \(state.written)-\(expected - 1)/\(expected)":
                start = state.written
            default:
                throw StorageError.transfer
            }
            if let length = http.value(forHTTPHeaderField: "Content-Length"), Int64(length) != expected - start {
                throw StorageError.transfer
            }
            guard try handle.seekToEnd() == state.written else { throw StorageError.conflict }
            if start == 0, state.written > 0 {
                try handle.truncate(atOffset: 0)
                try handle.seek(toOffset: 0)
            }
            state.written = start
            state.accepted = true
        }
    }

    func append(_ data: Data) throws {
        let progress = try state.withLock { state -> Int64? in
            let prior = state.written
            guard state.accepted, Int64(data.count) <= expected - prior else { throw StorageError.transfer }
            try handle.write(contentsOf: data)
            state.written += Int64(data.count)
            return state.written / 1_048_576 > prior / 1_048_576 ? state.written : nil
        }
        if let progress { report(progress) }
    }

    func finish() throws {
        guard state.withLock({ $0.accepted && $0.written == expected }) else { throw StorageError.transfer }
    }
}

struct HTTPSModelTransport: ModelTransport {
    var protocols: [URLProtocol.Type]?

    func fetch(_ transfer: ModelTransfer) async throws {
        let active = Mutex<URLSessionDataTask?>(nil)
        try await withTaskCancellationHandler {
            try Task.checkCancellation()
            try await withCheckedThrowingContinuation { continuation in
                let config = URLSessionConfiguration.ephemeral
                if let protocols { config.protocolClasses = protocols }
                config.httpShouldSetCookies = false
                config.httpCookieStorage = nil
                config.urlCache = nil
                config.urlCredentialStorage = nil
                let delegate = ModelStream(transfer, continuation)
                let session = URLSession(configuration: config, delegate: delegate, delegateQueue: nil)
                let task = session.dataTask(with: transfer.request)
                active.withLock { current in
                    current = task
                    task.resume()
                    if Task.isCancelled { task.cancel() }
                }
                session.finishTasksAndInvalidate()
            }
        } onCancel: {
            active.withLock { $0?.cancel() }
        }
    }
}

private final class ModelStream: NSObject, URLSessionDataDelegate {
    private let transfer: ModelTransfer
    private let completion: CheckedContinuation<Void, any Error>
    private let failure = Mutex<(any Error)?>(nil)

    init(_ transfer: ModelTransfer, _ completion: CheckedContinuation<Void, any Error>) {
        self.transfer = transfer
        self.completion = completion
    }

    func urlSession(
        _ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest, completionHandler: @escaping @Sendable (URLRequest?) -> Void
    ) {
        completionHandler(transfer.redirect(request))
    }

    func urlSession(
        _ session: URLSession, dataTask: URLSessionDataTask, didReceive response: URLResponse,
        completionHandler: @escaping @Sendable (URLSession.ResponseDisposition) -> Void
    ) {
        do {
            try transfer.accept(response)
            completionHandler(.allow)
        } catch {
            failure.withLock { $0 = error }
            completionHandler(.cancel)
        }
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        guard failure.withLock({ $0 == nil }) else { return }
        do {
            try transfer.append(data)
        } catch {
            failure.withLock { $0 = error }
            dataTask.cancel()
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: (any Error)?) {
        // Release the directory lock only after the delegate's serial queue is done writing.
        if let issue = failure.withLock({ $0 }) ?? error {
            completion.resume(throwing: issue)
        } else {
            completion.resume()
        }
    }
}
