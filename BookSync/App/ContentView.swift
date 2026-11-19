import SwiftUI

struct ContentView: View {
    private static let actionTint = Color(uiColor: UIColor { traits in
        if traits.userInterfaceStyle == .dark {
            return UIColor(red: 0.57, green: 0.75, blue: 1, alpha: 1)
        }
        return UIColor(red: 0, green: 0.27, blue: 0.58, alpha: 1)
    })

    var body: some View { LibraryView().tint(Self.actionTint) }
}
