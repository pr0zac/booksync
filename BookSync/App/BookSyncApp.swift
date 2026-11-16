import SwiftUI

@main
struct BookSyncApp: App {
    var body: some Scene {
        WindowGroup {
            #if DEBUG
            if CommandLine.arguments.contains("--transcription-lab") {
                TranscriptionLabView()
            } else if CommandLine.arguments.contains("--book-demo") {
                NavigationStack { OneBookDemoView() }
            } else { ContentView().onAppear { PreparationLabStatus.recordIdle() } }
            #else
            ContentView()
            #endif
        }
    }
}
