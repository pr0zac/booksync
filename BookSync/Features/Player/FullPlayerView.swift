import BookSyncAudio
import SwiftUI

struct FullPlayerView: View {
    @ObservedObject var model: IndependentUseModel
    let collapse: () -> Void
    @State private var draft: Double?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack(alignment: .top) {
                    Text(model.audioTitle).font(.title2.bold())
                    Spacer()
                    Button(action: collapse) {
                        Label("Collapse player", systemImage: "arrow.down.right.and.arrow.up.left")
                            .labelStyle(.iconOnly).frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
                    }
                }
                VStack {
                    Slider(value: Binding(get: { draft ?? model.time }, set: { draft = $0 }), in: 0...model.duration) { editing in
                        if editing {
                            if draft == nil { draft = model.time }
                        } else if let seconds = draft {
                            model.seekAudio(to: seconds); draft = nil
                        }
                    }
                    .accessibilityLabel("Audio position")
                    .accessibilityValue(formatAudioTime(draft ?? model.time))
                    .accessibilityAdjustableAction { direction in
                        switch direction {
                        case .increment: model.skipAudio(15)
                        case .decrement: model.skipAudio(-15)
                        @unknown default: break
                        }
                    }
                    HStack {
                        Text(formatAudioTime(draft ?? model.time)).accessibilityLabel("Elapsed time")
                            .accessibilityValue(formatAudioTime(draft ?? model.time))
                        Spacer()
                        Text(formatAudioTime(model.duration)).accessibilityLabel("Duration")
                            .accessibilityValue(formatAudioTime(model.duration))
                    }.monospacedDigit()
                }
                PlayerTransport(model: model)
                if model.seeking { ProgressView("Seeking…") }
                else if model.startingPlayback { ProgressView("Starting playback…") }
                Menu {
                    ForEach(AudioPlayer.rates, id: \.self) { value in
                        Button { model.setPlaybackRate(value) } label: {
                            if model.playbackRate == value { Label(speed(value), systemImage: "checkmark") }
                            else { Text(speed(value)) }
                        }
                    }
                } label: {
                    Label(speed(model.playbackRate), systemImage: "speedometer")
                }
                .accessibilityLabel("Playback speed").accessibilityValue(speed(model.playbackRate))
                if let notice = model.rateNotice { Text(notice).font(.footnote) }
                Divider()
                Text("Chapters").font(.headline)
                if model.loadingChapters { ProgressView("Loading chapters…") }
                else if model.chaptersUnavailable { Text("Chapter information could not be loaded. Use the timeline to navigate.") }
                else if model.audioChapters.isEmpty { Text("This audiobook has no chapters.") }
                else {
                    ForEach(model.audioChapters) { chapter in
                        Button { model.seekAudio(to: chapter.start) } label: {
                            HStack { Text(chapter.title); Spacer(); Text(formatAudioTime(chapter.start)).monospacedDigit() }
                                .frame(minHeight: 44).contentShape(Rectangle())
                        }
                    }
                }
            }.padding()
        }
    }

    private func speed(_ value: Double) -> String { value.formatted() + "×" }
}
