import Foundation
import ImageIO
import UIKit
@preconcurrency import ReadiumShared

@MainActor final class PublicationCoverLoader {
    static let shared = PublicationCoverLoader()
    private let cache = NSCache<NSUUID, UIImage>()
    private var generations: [UUID: UUID] = [:]
    private init() { cache.totalCostLimit = 32 * 1024 * 1024 }
    func remove(_ id: UUID) { generations[id] = UUID(); cache.removeObject(forKey: id as NSUUID) }
    func cover(id: UUID, url: URL) async -> UIImage? {
        if let image = cache.object(forKey: id as NSUUID) { return image }
        let generation = generations[id] ?? UUID()
        generations[id] = generation
        do {
            let publication = try await PublicationSession.openValidatedPublication(file: url)
            for link in publication.linksWithRel(.cover) {
                guard let resource = publication.get(link),
                      let length = try await resource.estimatedLength().get(), length > 0, length <= 8 * 1024 * 1024 else { continue }
                let data = try await resource.read(range: 0..<length).get()
                guard UInt64(data.count) == length, data.count <= 8 * 1024 * 1024,
                      let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary),
                      let type = CGImageSourceGetType(source) as String?,
                      ["public.jpeg", "public.png", "com.compuserve.gif", "public.heic", "public.heif", "org.webmproject.webp"].contains(type),
                      let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                        kCGImageSourceCreateThumbnailFromImageAlways: true,
                        kCGImageSourceCreateThumbnailWithTransform: true,
                        kCGImageSourceThumbnailMaxPixelSize: 512,
                        kCGImageSourceShouldCacheImmediately: true
                      ] as CFDictionary) else { continue }
                let result = UIImage(cgImage: image)
                guard generations[id] == generation, !Task.isCancelled else { return nil }
                cache.setObject(result, forKey: id as NSUUID, cost: image.bytesPerRow * image.height)
                return result
            }
        } catch { return nil }
        return nil
    }
}
