import SwiftUI

struct ContentView: View {
    var body: some View {
        NavigationStack {
            ContentUnavailableView(
                "No books yet",
                systemImage: "book.and.headphones",
                description: Text("Pair an EPUB with its audiobook to keep your place.")
            )
            .navigationTitle("BookSync")
        }
    }
}
