import BookSyncCore
import Foundation

public enum AlignmentError: Error { case invalidInput, resourceLimit, incompatibleArtifacts, incompleteTranscript }

public struct MatchingAudioToken: Equatable, Sendable {
    public let value: String
    public let unitIndex: Int
    public let range: AudioTimeRange
}

public enum MatchingTokens {
    public static let maximumAudioTokens = 6000
    public static let version = "english-matching-v1"

    public static func words(_ text: String) -> [String] {
        let folded = text.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive],
                                  locale: Locale(identifier: "en_US_POSIX"))
            .replacingOccurrences(of: "’", with: "'").replacingOccurrences(of: "ʼ", with: "'")
        var result: [String] = [], current = ""
        for index in folded.indices {
            let character = folded[index]
            let next = folded.index(after: index)
            if character.isLetter || character.isNumber {
                current.append(character)
            } else if character == "'", !current.isEmpty, next < folded.endIndex,
                      folded[next].isLetter || folded[next].isNumber {
                current.append(character)
            } else if !current.isEmpty {
                result.append(current); current = ""
            }
        }
        if !current.isEmpty { result.append(current) }
        return result
    }

    public static func audio(_ units: [TranscriptUnit]) throws -> [MatchingAudioToken] {
        guard units.count <= 10_000 else { throw AlignmentError.resourceLimit }
        var result: [MatchingAudioToken] = [], previousStart = 0.0
        for (index, unit) in units.enumerated() {
            guard unit.text.utf8.count <= 16_384 else { throw AlignmentError.resourceLimit }
            guard unit.range.start >= previousStart, !unit.key.isEmpty else { throw AlignmentError.invalidInput }
            previousStart = unit.range.start
            result += words(unit.text).map { MatchingAudioToken(value: $0, unitIndex: index, range: unit.range) }
            guard result.count <= maximumAudioTokens else { throw AlignmentError.resourceLimit }
        }
        return result
    }
}
