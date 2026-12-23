import Foundation
import Synchronization
import Testing

@testable import DictationKit

private final class TransferProtocol: URLProtocol {
    override static func canInit(with request: URLRequest) -> Bool { true }

    override static func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let url = request.url else {
            client?.urlProtocol(self, didFailWithError: URLError(.badURL))
            return
        }
        let chunk = Data(repeating: 0x6B, count: 524_288)
        let count = url.lastPathComponent == "small" ? 1 : 8
        guard
            let response = HTTPURLResponse(
                url: url, statusCode: 200, httpVersion: "HTTP/1.1",
                headerFields: ["Content-Length": String(count * chunk.count)])
        else {
            client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
            return
        }
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        for _ in 0..<count { client?.urlProtocol(self, didLoad: chunk) }
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

@Test func asyncDownloadReportsReceivedBytesAtMegabyteBoundaries() async throws {
    let transport = HTTPSModelTransport(protocols: [TransferProtocol.self])
    let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
    defer {
        do { try FileManager.default.removeItem(at: root) } catch { Issue.record(error) }
    }
    let directory = try DownloadDirectory(root)
    for size in ["small", "large"] {
        let url = try #require(URL(string: "https://model.invalid/\(size)"))
        let counts = Mutex<[Int64]>([])
        let file = ModelCatalog.File(name: size, bytes: size == "small" ? 524_288 : 4_194_304, sha256: "")
        let local = root.appending(path: size)
        let handle = try directory.file(size, size: 0)
        let transfer = ModelTransfer(asset: .init(url: url, file: file), handle: handle, offset: 0) { value in
            counts.withLock { $0.append(value) }
        }
        try await transport.fetch(transfer)
        try transfer.finish()
        try handle.close()
        let bytes = try local.resourceValues(forKeys: [.fileSizeKey]).fileSize
        try FileManager.default.removeItem(at: local)
        let events = counts.withLock { $0 }
        if size == "small" {
            #expect(bytes == 524_288)
            #expect(events.isEmpty)
        } else {
            #expect(bytes == 4_194_304)
            #expect(events.last == 4_194_304)
            #expect(events == events.sorted())
            #expect(events.count <= 4)
        }
    }
}
