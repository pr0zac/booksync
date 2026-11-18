import BookSyncAudio
import Foundation

struct PlayerPreferencesStore {
    private let defaults: UserDefaults
    private let key = "BookSync.PlaybackRate"
    init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    func loadRate() -> Double {
        guard let number = defaults.object(forKey: key) as? NSNumber,
              CFGetTypeID(number) != CFBooleanGetTypeID(),
              AudioPlayer.rates.contains(number.doubleValue) else { return 1 }
        return number.doubleValue
    }
    func save(rate: Double) {
        if AudioPlayer.rates.contains(rate) { defaults.set(rate, forKey: key) }
    }
}
