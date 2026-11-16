import SwiftUI

struct ContentView: View {
    var body: some View {
        NavigationStack {
            VStack {
            ContentUnavailableView(
                "No books yet",
                systemImage: "book.and.headphones",
                description: Text("Pair an EPUB with its audiobook to keep your place.")
            )
            #if DEBUG
            NavigationLink("Open Alice demo") { OneBookDemoView() }
            NavigationLink("Transcription lab") { TranscriptionLabView() }
            #endif
            }
            .navigationTitle("BookSync")
        }
    }
}
