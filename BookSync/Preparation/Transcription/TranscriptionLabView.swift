#if DEBUG
import SwiftUI
import UIKit

@MainActor
@Observable
private final class TranscriptionLabModel {
    var status = "Ready. Keep BookSync in the foreground during preparation."
    var running = false
    private var job: Task<Void, Never>?
    func start(_ mode: String) {
        guard !running else { return }
        running = true
        job = Task { [self] in
            do {
                let report = try await TranscriptionBenchmark().run(mode: mode) { [weak self] value in
                    await self?.update(value)
                }
                status = "Completed \(report.completed) windows in \(Int(report.invocationWallSeconds)) seconds."
            } catch SpeechProviderError.thermalPressure { status = "Paused for thermal pressure. Let the phone cool, then resume." }
            catch is CancellationError { status = "Paused. Completed checkpoints will be reused." }
            catch {
                let value = error as NSError
                status = "Stopped: \(value.domain) / \(value.code)."
            }
            running = false
            job = nil
        }
    }
    private func update(_ value: BenchmarkProgress) {
        status = "\(value.mode): \(value.completed)/\(value.total) windows; \(value.stage); \(Int(value.elapsedSeconds)) seconds"
    }
    func pause() { job?.cancel() }
}

struct TranscriptionLabView: View {
    @State private var model = TranscriptionLabModel()
    @Environment(\.scenePhase) private var scenePhase
    private let initialMode = CommandLine.arguments.first(where: { $0.hasPrefix("--transcription-mode=") })?.split(separator: "=").last.map(String.init)
    var body: some View {
        VStack(spacing: 24) {
            Text("Transcription experiment").font(.title2)
            Text(model.status).monospacedDigit()
            Button("Run 8-hour MP3 / resume") { model.start("long") }.disabled(model.running)
            Button("Run short MP3") { model.start("mp3") }.disabled(model.running)
            Button("Run short M4B") { model.start("m4b") }.disabled(model.running)
            Text("For the offline check, enable Airplane Mode and turn Wi-Fi off, then return here.").font(.footnote)
            Button("Run fresh offline sample") { model.start("offline") }.disabled(model.running)
            Button("Pause") { model.pause() }.disabled(!model.running)
        }
        .padding()
        .onAppear {
            if let initialMode { model.start(initialMode) }
        }
        .onDisappear { model.pause(); UIApplication.shared.isIdleTimerDisabled = false }
        .onChange(of: model.running) { _, running in
            UIApplication.shared.isIdleTimerDisabled = running && scenePhase == .active
        }
        .onChange(of: scenePhase) { _, phase in
            UIApplication.shared.isIdleTimerDisabled = phase == .active && model.running
            if phase != .active { model.pause() }
        }
    }
}
#endif
