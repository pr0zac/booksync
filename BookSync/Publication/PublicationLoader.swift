import BookSyncPublication
import CryptoKit
import Foundation
@preconcurrency import ReadiumShared
@preconcurrency import ReadiumStreamer

extension PublicationSession {
    /// External file grants and transactional import belong to T06. The current
    /// app exposes no file-opening UI; T02 invokes this with bundled fixtures.
    static func open(file url: URL) async throws -> PublicationSession {
        guard url.isFileURL, let file = FileURL(url: url),
              let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize,
              size <= 64 * 1024 * 1024 else { throw PublicationSessionError.resourceLimit }
        let fingerprint = try await Task.detached { try PublicationFileHash.sha256(url) }.value
        let retriever = AssetRetriever(
            formatSniffer: DefaultFormatSniffer(), resourceFactory: LocalPublicationResourceFactory(),
            archiveOpener: DefaultArchiveOpener()
        )
        let asset = try await retriever.retrieve(url: file).get()
        guard case let .container(archive) = asset, archive.container.entries.count <= 10_000 else {
            throw PublicationSessionError.unsupportedPublication
        }
        var total: UInt64 = 0
        for entry in archive.container.entries {
            guard entry.absoluteURL == nil, !entry.string.split(separator: "/").contains(".."),
                  let resource = archive.container[entry],
                  let length = try await resource.estimatedLength().get(), length <= 64 * 1024 * 1024 else {
                throw PublicationSessionError.resourceLimit
            }
            total += length
            guard total <= 256 * 1024 * 1024 else { throw PublicationSessionError.resourceLimit }
        }
        let opener = PublicationOpener(parser: EPUBParser())
        let publication = try await opener.open(asset: asset, allowUserInteraction: false,
            onCreatePublication: protectPublicationResources).get()
        guard !publication.isRestricted, publication.metadata.layout != .fixed else {
            throw PublicationSessionError.unsupportedPublication
        }
        var sentences: [IndexedSentence] = []
        for link in publication.readingOrder {
            guard link.mediaType?.isHTML == true else { continue }
            guard let resource = publication.get(link) else { throw PublicationSessionError.unsupportedPublication }
            let data = try await resource.read().get()
            guard let html = String(data: data, encoding: .utf8) else { throw PublicationSessionError.unsupportedEncoding }
            let href = link.href
            sentences += try await Task.detached {
                try HTMLSentenceIndexer.index(html: html, href: href, fingerprint: fingerprint)
            }.value
        }
        guard !sentences.isEmpty else { throw PublicationSessionError.unsupportedPublication }
        return PublicationSession(publication: publication, sentences: sentences)
    }
}

private struct LocalPublicationResourceFactory: ResourceFactory {
    func make(url: any AbsoluteURL) async -> Result<any Resource, ResourceMakeError> {
        guard let file = url.fileURL else { return .failure(.schemeNotSupported(url.scheme)) }
        return .success(FileResource(file: file))
    }
}

private enum PublicationFileHash {
    static func sha256(_ url: URL) throws -> String {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        var hash = SHA256()
        while let chunk = try handle.read(upToCount: 1_048_576), !chunk.isEmpty { hash.update(data: chunk) }
        return hash.finalize().map { String(format: "%02x", $0) }.joined()
    }
}

private func protectPublicationResources(_ manifest: inout Manifest, _ container: inout any Container, _ services: inout PublicationServicesBuilder) async {
    let htmlPaths = Set((manifest.readingOrder + manifest.resources)
        .filter { $0.mediaType?.isHTML == true }
        .map { $0.href.trimmingCharacters(in: CharacterSet(charactersIn: "/")) })
    container = container.map { href, resource in
        guard htmlPaths.contains(href.string.trimmingCharacters(in: CharacterSet(charactersIn: "/"))) else { return resource }
        return TransformingResource(resource) { result in
            switch result {
            case let .failure(error): return .failure(error)
            case let .success(data):
                let processed = await Task.detached { () throws -> Data in
                    guard let html = String(data: data, encoding: .utf8) else {
                        throw PublicationSessionError.unsupportedEncoding
                    }
                    return Data(try SafePublicationHTML.sanitize(html).utf8)
                }.result
                return processed.mapError { .decoding($0) }
            }
        }
    }
}
