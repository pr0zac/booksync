import AVFoundation
import Foundation

public struct AudioChapter: Identifiable, Equatable, Sendable {
    public let id: Int
    public let title: String
    public let start: Double
}

@MainActor public final class AudioPlayer {
    public enum Failure: Error { case unsupported, unavailable }
    nonisolated public static let rates = [0.75, 1, 1.25, 1.5, 2.0]
    public private(set) var duration = 0.0
    public private(set) var rate = 1.0
    public private(set) var playing = false
    public private(set) var chapters: [AudioChapter] = []
    public private(set) var loadingChapters = false
    public private(set) var chaptersUnavailable = false
    public var onChange: (() -> Void)?
    public var onFailure: (() -> Void)?
    public var onEnd: (() -> Void)?

    private var native: AVPlayer?
    private var asset: AVURLAsset?
    private var itemID = UUID()
    private var seekID = UUID()
    private var confirmed = false
    private var terminalFailure = false
    private var failed: Bool { terminalFailure || native?.status == .failed || native?.currentItem?.status == .failed }
    private var periodic: Any?
    private var notifications: [NSObjectProtocol] = []
    private var observations: [NSKeyValueObservation] = []
    private var chapterLoad: Task<Void, Never>?
    // Package tests can hold delivery after AVPlayer's real completion.
    var beforeNativeSeek: (() async -> Void)?
    var beforeSeekDelivery: ((AVPlayerItem) async -> Void)?

    public init() {}

    public var position: Double? {
        guard confirmed, !failed, let native, let seconds = native.currentTime().numericSeconds else { return nil }
        return min(duration, max(0, seconds))
    }

    public func open(url: URL, mimeType: String, durationLimit: Double, initialTime: Double, rate: Double) async throws {
        stop()
        guard url.isFileURL, ["audio/mpeg", "audio/mp4"].contains(mimeType),
              durationLimit.isFinite, durationLimit > 0, initialTime.isFinite else { throw Failure.unsupported }
        let token = itemID
        let asset = AVURLAsset(url: url, options: [
            AVURLAssetOverrideMIMETypeKey: mimeType,
            AVURLAssetReferenceRestrictionsKey: NSNumber(value: 0xFFFF)
        ])
        self.asset = asset
        do {
            let (playable, protected, length) = try await asset.load(.isPlayable, .hasProtectedContent, .duration)
            let tracks = try await asset.loadTracks(withMediaType: .audio)
            guard token == itemID, !Task.isCancelled else { throw CancellationError() }
            guard playable, !protected, !tracks.isEmpty, let seconds = length.numericSeconds, seconds > 0 else {
                throw Failure.unsupported
            }
            duration = min(seconds, durationLimit)
            let item = AVPlayerItem(asset: asset)
            let native = AVPlayer(playerItem: item)
            self.native = native
            observe(native, item: item, token: token)
            let deadline = ContinuousClock.now + .seconds(5)
            while !failed && item.status == .unknown && ContinuousClock.now < deadline {
                try await Task.sleep(for: .milliseconds(25))
                guard token == itemID else { throw CancellationError() }
            }
            guard !failed, item.status == .readyToPlay else { throw Failure.unavailable }
            setRate(rate)
            guard await seek(to: initialTime) else { throw Failure.unavailable }
            guard token == itemID, !Task.isCancelled else { throw CancellationError() }
            guard !failed, position != nil else { throw Failure.unavailable }
            loadingChapters = true
            let duration = self.duration
            chapterLoad = Task { [weak self] in
                let result = try? await Self.loadChapters(asset, duration: duration)
                guard let self, self.itemID == token, !Task.isCancelled else { return }
                self.chapters = result ?? []
                self.chaptersUnavailable = result == nil
                self.loadingChapters = false
                self.onChange?()
            }
        } catch {
            if token == itemID { stop() }
            throw error
        }
    }

    public func play() {
        guard confirmed, !failed, let native, native.currentItem?.status == .readyToPlay else { return }
        playing = true
        native.play()
        onChange?()
    }

    public func pause() {
        playing = false
        native?.pause()
        onChange?()
    }

    public func setRate(_ requested: Double) {
        guard Self.rates.contains(requested), let native else { return }
        rate = requested < 1 && native.currentItem?.canPlaySlowForward != true ? 1 : requested
        native.defaultRate = Float(rate)
        if playing && confirmed { native.rate = Float(rate) }
        onChange?()
    }

    public func seek(to seconds: Double) async -> Bool {
        guard !Task.isCancelled else { return false }
        let request = beginSeek(to: seconds)
        return await withTaskCancellationHandler { await request.value } onCancel: { request.cancel() }
    }

    /// Install the request identity before returning to the caller. A queued
    /// completion from the previous request can no longer affect play intent.
    public func beginSeek(to seconds: Double) -> Task<Bool, Never> {
        guard seconds.isFinite, !failed, let native, let item = native.currentItem,
              item.status == .readyToPlay else { return Task { false } }
        let token = UUID()
        seekID = token
        confirmed = false
        native.pause()
        item.cancelPendingSeeks()
        let target = CMTime(seconds: min(duration, max(0, seconds)), preferredTimescale: 60_000)
        return Task {
            await beforeNativeSeek?()
            guard seekID == token else { return false }
            if Task.isCancelled {
                playing = false
                onChange?()
                return false
            }
            let finished = await native.seek(to: target, toleranceBefore: .zero, toleranceAfter: .zero)
            await beforeSeekDelivery?(item)
            guard seekID == token else { return false }
            guard finished, !Task.isCancelled, !failed, item.status == .readyToPlay, native.currentTime().numericSeconds != nil else {
                playing = false
                onChange?()
                return false
            }
            confirmed = true
            if playing { native.play() }
            onChange?()
            return true
        }
    }

    public func stop() {
        itemID = UUID(); seekID = UUID()
        confirmed = false; playing = false; terminalFailure = false
        chapterLoad?.cancel(); chapterLoad = nil
        observations.removeAll()
        notifications.forEach(NotificationCenter.default.removeObserver); notifications.removeAll()
        if let periodic { native?.removeTimeObserver(periodic) }
        periodic = nil
        native?.pause()
        native?.currentItem?.cancelPendingSeeks()
        native?.replaceCurrentItem(with: nil); native = nil
        asset?.cancelLoading(); asset = nil
        duration = 0; chapters = []; loadingChapters = false; chaptersUnavailable = false
    }

    private func observe(_ native: AVPlayer, item: AVPlayerItem, token: UUID) {
        // Ignore callback timestamps. A queued pre-seek tick must sample the
        // currently confirmed timeline, even after a backward jump.
        periodic = native.addPeriodicTimeObserver(forInterval: CMTime(value: 1, timescale: 4), queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.itemID == token, self.confirmed else { return }
                self.onChange?()
            }
        }
        let failure: @MainActor @Sendable () -> Void = { [weak self] in
            guard let self, self.itemID == token, !self.terminalFailure else { return }
            self.terminalFailure = true
            self.seekID = UUID(); self.confirmed = false; self.playing = false
            self.native?.pause(); self.onFailure?()
        }
        observations.append(item.observe(\.status, options: [.initial, .new]) { item, _ in
            if item.status == .failed { Task { @MainActor in failure() } }
        })
        observations.append(native.observe(\.status, options: [.initial, .new]) { player, _ in
            if player.status == .failed { Task { @MainActor in failure() } }
        })
        let center = NotificationCenter.default
        notifications.append(center.addObserver(forName: .AVPlayerItemFailedToPlayToEndTime, object: item, queue: .main) { _ in
            MainActor.assumeIsolated { failure() }
        })
        notifications.append(center.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.itemID == token, let position = self.position,
                      position >= self.duration - 0.1 else { return }
                self.playing = false; self.onEnd?()
            }
        })
    }

    nonisolated private static func loadChapters(_ asset: AVURLAsset, duration: Double) async throws -> [AudioChapter] {
        let locales = try await asset.load(.availableChapterLocales)
        guard let locale = locales.first else { return [] }
        let groups = try await asset.loadChapterMetadataGroups(withTitleLocale: locale, containingItemsWithCommonKeys: [])
        var chapters: [AudioChapter] = []
        for (index, group) in groups.enumerated() {
            try Task.checkCancellation()
            guard let start = group.timeRange.start.numericSeconds, start >= 0, start <= duration else { continue }
            let item = AVMetadataItem.metadataItems(from: group.items, filteredByIdentifier: .commonIdentifierTitle).first
            let title = try await item?.load(.stringValue)?.trimmingCharacters(in: .whitespacesAndNewlines)
            chapters.append(AudioChapter(id: index, title: title.flatMap { $0.isEmpty ? nil : $0 } ?? "Chapter \(index + 1)", start: start))
        }
        return chapters.sorted { ($0.start, $0.id) < ($1.start, $1.id) }
    }
}

private extension CMTime {
    var numericSeconds: Double? { isNumeric && seconds.isFinite ? seconds : nil }
}
