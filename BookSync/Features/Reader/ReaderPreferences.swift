import Foundation
import ReadiumNavigator
import ReadiumShared
import UIKit

enum ReaderTheme: String, CaseIterable, Codable {
    case system, light, dark
}

struct ReaderPreferences: Codable, Equatable {
    var fontScale = 1.0
    var theme: ReaderTheme = .system

    var isSupported: Bool {
        (0.8...2.0).contains(fontScale) && abs(fontScale * 10 - (fontScale * 10).rounded()) < 0.0001
    }

    func resolvedTheme(for style: UIUserInterfaceStyle) -> Theme {
        theme == .dark || (theme == .system && style == .dark) ? .dark : .light
    }

    func epub(for style: UIUserInterfaceStyle) -> EPUBPreferences {
        EPUBPreferences(columnCount: .one, fontSize: fontScale, scroll: false, spread: .never, theme: resolvedTheme(for: style))
    }
}

@MainActor final class ReaderPreferencesStore {
    private let defaults: UserDefaults
    private let key = "BookSync.Reader.Appearance"
    init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    func load() -> ReaderPreferences {
        guard let data = defaults.data(forKey: key),
              let value = try? JSONDecoder().decode(ReaderPreferences.self, from: data),
              value.isSupported else { return ReaderPreferences() }
        return value
    }

    func save(_ preferences: ReaderPreferences) {
        guard preferences.isSupported, let data = try? JSONEncoder().encode(preferences) else { return }
        defaults.set(data, forKey: key)
    }
}

struct ReaderChapter: Identifiable {
    let id: String
    let title: String
    let link: Link?
    let children: [ReaderChapter]

    static func contents(_ links: [Link], parent: String = "") -> [ReaderChapter] {
        links.enumerated().map { index, link in
            let id = "\(parent)/\(index)"
            return ReaderChapter(id: id, title: link.title ?? link.href,
                                 link: link.href == "#" || link.href.isEmpty ? nil : link,
                                 children: contents(link.children, parent: id))
        }
    }
}
