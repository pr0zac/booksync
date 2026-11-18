import AVFoundation
import Foundation
import Testing
@testable import BookSyncAudio

@MainActor @Suite(.serialized) struct AudioPlayerTests {
    private func source(_ name: String, _ ext: String) throws -> URL {
        try #require(Bundle.module.url(forResource: name, withExtension: ext, subdirectory: "Fixtures"))
    }

    @Test func chapteredAndUnchapteredExtensionlessMedia() async throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "audio")
        try FileManager.default.copyItem(at: source("PlayerChapters", "m4b"), to: url)
        let player = AudioPlayer()
        defer { player.stop() }
        try await player.open(url: url, mimeType: "audio/mp4", durationLimit: 60, initialTime: 23, rate: 1.5)
        #expect(abs((player.position ?? 0) - 23) < 0.1)
        #expect(!player.playing)
        try await waitForChapters(player)
        #expect(player.chapters.map(\.start) == [0, 20, 40])
        #expect(player.chapters.map(\.title) == ["Opening Tone", "Middle Tone", "Closing Tone"])
        try await player.open(url: source("PlayerTimeline", "mp3"), mimeType: "audio/mpeg", durationLimit: 60, initialTime: 10, rate: 1)
        try await waitForChapters(player)
        #expect(player.chapters.isEmpty && !player.chaptersUnavailable)
        #expect(await player.seek(to: -15))
        #expect((player.position ?? 1) < 0.1)
        #expect(await player.seek(to: 100))
        #expect(abs((player.position ?? 0) - 60) < 0.12)
        #expect(!player.playing)
    }

    private func waitForChapters(_ player: AudioPlayer) async throws {
        for _ in 0..<100 where player.loadingChapters { try await Task.sleep(for: .milliseconds(25)) }
        try #require(!player.loadingChapters)
    }

    @Test func originalTimelineAndPausedRate() async throws {
        let player = AudioPlayer()
        defer { player.stop() }
        try await player.open(url: source("PlayerTimeline", "mp3"), mimeType: "audio/mpeg", durationLimit: 60, initialTime: 10, rate: 1)
        player.setRate(2)
        try await Task.sleep(for: .milliseconds(200))
        #expect(!player.playing)
        #expect(abs((player.position ?? 0) - 10) < 0.1)
        player.play()
        for _ in 0..<100 where (player.position ?? 0) < 10.2 { try await Task.sleep(for: .milliseconds(25)) }
        let start = try #require(player.position)
        let clock = ContinuousClock.now
        try await Task.sleep(for: .seconds(1))
        player.pause()
        let elapsed = clock.duration(to: .now).components
        let seconds = Double(elapsed.seconds) + Double(elapsed.attoseconds) / 1e18
        #expect(abs((player.position ?? 0) - start - 2 * seconds) < 0.2)
        #expect(player.rate == 2)
        player.play(); player.pause()
        #expect(player.rate == 2)
    }

    @Test func pauseDuringNativeSeekDeliveryAndInvalidInput() async throws {
        let player = AudioPlayer()
        defer { player.stop() }
        try await player.open(url: source("PlayerTimeline", "mp3"), mimeType: "audio/mpeg", durationLimit: 60, initialTime: 8, rate: 1.25)
        player.play()
        var release: CheckedContinuation<Void, Never>?
        player.beforeSeekDelivery = { _ in await withCheckedContinuation { release = $0 } }
        let pending = Task { await player.seek(to: 35) }
        for _ in 0..<100 where release == nil { try await Task.sleep(for: .milliseconds(10)) }
        try #require(release != nil)
        player.pause()
        release?.resume()
        #expect(await pending.value)
        try await Task.sleep(for: .milliseconds(300))
        #expect(!player.playing && abs((player.position ?? 0) - 35) < 0.1)
        #expect(await player.seek(to: .nan) == false)
        #expect(abs((player.position ?? 0) - 35) < 0.1)
    }

    @Test func itemFailureNotificationDuringRestoreRejectsReadyHandoff() async throws {
        let player = AudioPlayer()
        defer { player.stop() }
        var observed = false
        player.onFailure = { observed = true }
        // Exercise real AVPlayerItem notification routing at an exact point.
        // The test posts the terminal notification; the fixture itself is valid.
        player.beforeSeekDelivery = { item in
            NotificationCenter.default.post(name: .AVPlayerItemFailedToPlayToEndTime, object: item)
        }
        await #expect(throws: (any Error).self) {
            try await player.open(url: source("PlayerTimeline", "mp3"), mimeType: "audio/mpeg", durationLimit: 60, initialTime: 7, rate: 1)
        }
        #expect(observed && player.position == nil)
    }

    @Test func corruptAudioIsRejectedAndCannotPublishAPosition() async throws {
        let file = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try Data("generated invalid audio".utf8).write(to: file)
        defer { try? FileManager.default.removeItem(at: file) }
        let player = AudioPlayer()
        await #expect(throws: (any Error).self) {
            try await player.open(url: file, mimeType: "audio/mpeg", durationLimit: 60, initialTime: 12, rate: 1)
        }
        #expect(player.position == nil && !player.playing)
    }

    @Test(arguments: [false, true]) func queuedCompletionBeforeNewNativeSeekPreservesCurrentIntent(pause: Bool) async throws {
        let player = AudioPlayer()
        defer { player.stop() }
        try await player.open(url: source("PlayerTimeline", "mp3"), mimeType: "audio/mpeg", durationLimit: 60, initialTime: 8, rate: 1)
        player.play()
        var firstDelivery: CheckedContinuation<Void, Never>?, nextInstall: CheckedContinuation<Void, Never>?
        player.beforeSeekDelivery = { _ in await withCheckedContinuation { firstDelivery = $0 } }
        let first = player.beginSeek(to: 47)
        for _ in 0..<100 where firstDelivery == nil { try await Task.sleep(for: .milliseconds(10)) }
        try #require(firstDelivery != nil)
        player.beforeSeekDelivery = nil
        player.beforeNativeSeek = { await withCheckedContinuation { nextInstall = $0 } }
        let next = player.beginSeek(to: 12)
        first.cancel()
        for _ in 0..<100 where nextInstall == nil { try await Task.sleep(for: .milliseconds(10)) }
        try #require(nextInstall != nil)
        if pause { player.pause() }
        firstDelivery?.resume()
        #expect(await first.value == false)
        #expect(player.playing == !pause && player.position == nil)
        nextInstall?.resume()
        #expect(await next.value)
        try await Task.sleep(for: .milliseconds(400))
        let time = try #require(player.position)
        #expect(pause ? abs(time - 12) < 0.1 : time > 12.15)
        #expect(player.playing == !pause)
    }

    @Test func staleSeekCannotConfirmReplacementOrLaterRequest() async throws {
        let player = AudioPlayer()
        defer { player.stop() }
        let url = try source("PlayerTimeline", "mp3")
        try await player.open(url: url, mimeType: "audio/mpeg", durationLimit: 60, initialTime: 4, rate: 1)
        var release: CheckedContinuation<Void, Never>?
        player.beforeSeekDelivery = { _ in await withCheckedContinuation { release = $0 } }
        let delayed = Task { await player.seek(to: 30) }
        for _ in 0..<100 where release == nil { try await Task.sleep(for: .milliseconds(10)) }
        try #require(release != nil)
        player.beforeSeekDelivery = nil
        #expect(player.position == nil)
        #expect(await player.seek(to: 12))
        release?.resume()
        #expect(await delayed.value == false)
        #expect(abs((player.position ?? 0) - 12) < 0.1)

        release = nil
        player.beforeSeekDelivery = { _ in await withCheckedContinuation { release = $0 } }
        let replaced = Task { await player.seek(to: 31) }
        for _ in 0..<100 where release == nil { try await Task.sleep(for: .milliseconds(10)) }
        try #require(release != nil)
        player.beforeSeekDelivery = nil
        try await player.open(url: url, mimeType: "audio/mpeg", durationLimit: 60, initialTime: 7, rate: 1)
        release?.resume()
        #expect(await replaced.value == false)
        #expect(abs((player.position ?? 0) - 7) < 0.1)
    }
}
