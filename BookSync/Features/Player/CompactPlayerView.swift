import SwiftUI

struct CompactPlayerView: View {
    @ObservedObject var model: IndependentUseModel
    let expand: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading) {
                    Text(model.audioTitle).font(.headline)
                    Text(formatAudioTime(model.time)).monospacedDigit()
                        .accessibilityLabel("Elapsed time").accessibilityValue(formatAudioTime(model.time))
                }
                Spacer()
                Button(action: expand) {
                    Label("Expand player", systemImage: "arrow.up.left.and.arrow.down.right")
                        .labelStyle(.iconOnly).frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
                }
            }
            PlayerTransport(model: model)
            if model.seeking { ProgressView("Seeking…") }
                else if model.startingPlayback { ProgressView("Starting playback…") }
        }.padding()
    }
}

struct PlayerTransport: View {
    @ObservedObject var model: IndependentUseModel
    var body: some View {
        HStack(spacing: 24) {
            Button { model.skipAudio(-15) } label: { Label("Back 15 seconds", systemImage: "gobackward.15") }
            Button { model.togglePlayback() } label: {
                Label(model.playing || model.startingPlayback || model.pendingListen ? "Pause" : "Play", systemImage: model.playing || model.startingPlayback || model.pendingListen ? "pause.fill" : "play.fill")
            }.disabled(!model.canTogglePlayback)
            Button { model.skipAudio(15) } label: { Label("Forward 15 seconds", systemImage: "goforward.15") }
        }
        .labelStyle(.iconOnly).font(.title2)
        .buttonStyle(.bordered).controlSize(.large)
        .frame(maxWidth: .infinity)
    }
}

func formatAudioTime(_ seconds: Double) -> String {
    Duration.seconds(seconds).formatted(.time(pattern: seconds >= 3600 ? .hourMinuteSecond : .minuteSecond))
}
