#if DEBUG
import BookSyncCore
import SwiftUI
import UIKit

struct PreparationLabStatus: Codable, Sendable {
    let schema: Int
    let mode: String
    let requestedNamespace: String
    let stage: String
    let occurredAtUnixSeconds: Double
    let idleTimerDisabledAtEvent: Bool
    let errorDomain: String?
    let errorCode: Int?
    @MainActor static func recordIdle() {
        let value = PreparationLabStatus(schema:1,mode:"none",requestedNamespace:"none",stage:"idle",
            occurredAtUnixSeconds:Date().timeIntervalSince1970,idleTimerDisabledAtEvent:UIApplication.shared.isIdleTimerDisabled,
            errorDomain:nil,errorCode:nil)
        try? JSONEncoder().encode(value).write(to:URL.documentsDirectory.appending(path:"PreparationLabStatus.json"),options:.atomic)
    }
}

@MainActor
@Observable
private final class TranscriptionLabModel {
    var status = "Ready. Keep BookSync in the foreground during preparation."
    var running = false
    var stage = "ready"
    private var job: Task<Void, Never>?
    private var activeMode = "invalidMode"
    private let runNamespace = CommandLine.arguments.first(where: { $0.hasPrefix("--transcription-run-id=") })?.split(separator: "=", maxSplits: 1).last.map(String.init)
    func start(_ mode: String) { start(modes: [mode]) }
    func startPublicSamples() { start(modes: ["publicAlice", "publicOz", "publicPride"]) }
    private func start(modes: [String]) {
        guard !running else { return }
        running = true
        job = Task { [self] in
            do {
                for mode in modes {
                    activeMode = mode
                    publish(stage:"starting")
                    if let sample = TranscriptionBenchmarkSample(rawValue: mode), sample.bookFilename != nil {
                        publish(stage:"indexing")
                        status = "Indexing \(sample.displayName)…"
                        _ = try await AlignmentSourceExporter.export(sample)
                        try Task.checkCancellation()
                    }
                    publish(stage:"transcribing")
                    let report = try await TranscriptionBenchmark().run(mode: mode, runNamespace: runNamespace) { [weak self] value in
                        await self?.update(value)
                    }
                    if let sample = TranscriptionBenchmarkSample(rawValue:mode), sample.bookFilename != nil {
                        publish(stage:"aligning"); status = "Matching \(sample.displayName)…"
                        let alignment = try await AlignmentBenchmark.run(sample,namespace:runNamespace ?? "persistent")
                        status = "Prepared \(report.completed) windows; \(alignment.trustedSentences) source sentences have timing evidence."
                    } else { status = "Completed \(report.completed) windows in \(Int(report.invocationWallSeconds)) seconds." }
                    publish(stage:"completed")
                }
            } catch SpeechProviderError.thermalPressure {
                if Task.isCancelled { status = "Paused. Completed checkpoints will be reused."; publish(stage:"pausedCancelled") }
                else { status = "Paused for thermal pressure. Let the phone cool, then resume."; publish(stage:"pausedThermal") }
            }
            catch is CancellationError { status = "Paused. Completed checkpoints will be reused."; publish(stage:"pausedCancelled") }
            catch {
                if Task.isCancelled { status = "Paused. Completed checkpoints will be reused."; publish(stage:"pausedCancelled") }
                else {
                    let value = error as NSError
                    status = "Stopped: \(value.domain) / \(value.code)."
                    publish(stage:"failed",error:error)
                }
            }
            running = false
            job = nil
        }
    }
    private func publish(stage:String,error:Error? = nil) {
        self.stage = stage
        let error = error.map { $0 as NSError }
        let mode = TranscriptionBenchmarkSample(rawValue:activeMode)?.rawValue ?? "invalidMode"
        let value = PreparationLabStatus(schema:1,mode:mode,requestedNamespace:runNamespace ?? "persistent",stage:stage,
            occurredAtUnixSeconds:Date().timeIntervalSince1970,idleTimerDisabledAtEvent:UIApplication.shared.isIdleTimerDisabled,
            errorDomain:error?.domain,errorCode:error?.code)
        try? JSONEncoder().encode(value).write(to:URL.documentsDirectory.appending(path:"PreparationLabStatus.json"),options:.atomic)
    }
    private func update(_ value: BenchmarkProgress) {
        status = "\(TranscriptionBenchmarkSample(rawValue: value.mode)?.displayName ?? value.mode): \(value.completed)/\(value.total) windows; \(value.stage); \(Int(value.elapsedSeconds)) seconds"
    }
    func pause() { job?.cancel() }
    func endUnattended() { job?.cancel(); publish(stage:"pausedCancelled"); status = "Unattended run stopped." }
}

struct TranscriptionLabView: View {
    @State private var model = TranscriptionLabModel()
    @Environment(\.scenePhase) private var scenePhase
    @State private var unattendedLeaseActive = false
    @State private var didAutoStart = false
    private let initialMode = CommandLine.arguments.first(where: { $0.hasPrefix("--transcription-mode=") })?.split(separator: "=").last.map(String.init)
    private var unattended: Bool { initialMode == "publicPride" && CommandLine.arguments.contains("--transcription-unattended") }
    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                Text("Transcription experiment").font(.title2)
                Text(model.status).monospacedDigit()
                if unattendedLeaseActive {
                    Text("Unattended public-book benchmark. This foreground lab stays awake for at most two hours.").font(.footnote)
                    Button("Stop unattended run") {
                        unattendedLeaseActive = false; model.endUnattended(); UIApplication.shared.isIdleTimerDisabled = false
                    }
                }
                Button("Prepare all public evaluation books / resume") { model.startPublicSamples() }.disabled(model.running || unattendedLeaseActive)
                Button("Run 8-hour MP3 / resume") { model.start("long") }.disabled(model.running || unattendedLeaseActive)
                Button("Run short MP3") { model.start("mp3") }.disabled(model.running || unattendedLeaseActive)
                Button("Run short M4B") { model.start("m4b") }.disabled(model.running || unattendedLeaseActive)
                Text("For the offline check, enable Airplane Mode and turn Wi-Fi off, then return here.").font(.footnote)
                Button("Run fresh offline sample") { model.start("offline") }.disabled(model.running || unattendedLeaseActive)
                Button("Pause") {
                    if unattendedLeaseActive { unattendedLeaseActive = false; model.endUnattended(); UIApplication.shared.isIdleTimerDisabled = false }
                    else { model.pause() }
                }.disabled(!model.running)
            }
            .padding()
        }
        .onAppear {
            guard !didAutoStart else { return }
            didAutoStart = true
            unattendedLeaseActive = unattended
            UIApplication.shared.isIdleTimerDisabled = scenePhase == .active && unattendedLeaseActive
            if initialMode == "public-all" { model.startPublicSamples() }
            else if let initialMode { model.start(initialMode) }
        }
        .onDisappear {
            let leased = unattendedLeaseActive
            unattendedLeaseActive = false; UIApplication.shared.isIdleTimerDisabled = false
            if leased { model.endUnattended() } else { model.pause() }
        }
        .task(id:unattendedLeaseActive) {
            guard unattendedLeaseActive else { return }
            do { try await Task.sleep(for:.seconds(7200)) } catch { return }
            guard unattendedLeaseActive else { return }
            unattendedLeaseActive = false; model.endUnattended(); UIApplication.shared.isIdleTimerDisabled = false
        }
        .onChange(of:model.stage) { _, stage in
            if stage == "pausedCancelled" || stage == "failed" { unattendedLeaseActive = false; UIApplication.shared.isIdleTimerDisabled = false }
        }
        .onChange(of: model.running) { _, running in
            UIApplication.shared.isIdleTimerDisabled = (running || unattendedLeaseActive) && scenePhase == .active
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active {
                let leased = unattendedLeaseActive
                unattendedLeaseActive = false; UIApplication.shared.isIdleTimerDisabled = false
                if leased { model.endUnattended() } else { model.pause() }
            } else { UIApplication.shared.isIdleTimerDisabled = model.running || unattendedLeaseActive }
        }
    }
}
#endif
