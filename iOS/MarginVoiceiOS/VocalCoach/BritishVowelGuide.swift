import Foundation

struct VowelFocus: Sendable {
    let symbol: String
    let cue: String
    let supportsMeasurement: Bool
    let supportsDuration: Bool
}

struct BritishVowelGuide: Sendable {
    private static let steadyCues = [
        "ɑː": "Drop your jaw and keep your tongue low and slightly back for “ah”.",
        "ɪ": "Start from “ee”, then let your tongue relax slightly down and back. Keep the vowel short.",
        "iː": "Lift the front of your tongue near the roof of your mouth and gently spread your lips for “ee”.",
        "i": "Lift the front of your tongue for a light “ee”.",
        "æ": "Open your jaw and keep the front of your tongue low, as in “cat”.",
        "ɛ": "Keep your jaw slightly open and the front of your tongue midway up, as in “bed”.",
        "ɒ": "Drop your jaw slightly and round your lips loosely, as in “lot”.",
        "ɔː": "Round your lips and lift the back of your tongue a little, as in “thought”.",
        "ʊ": "Round your lips gently and keep the back of your tongue relaxed. Keep the vowel short.",
        "uː": "Round your lips gently and lift your tongue for “oo”.",
        "ɐ": "Relax your lips and keep your tongue low and near the middle, as in “cup”.",
        "ʌ": "Relax your lips and keep your tongue low and near the middle, as in “cup”.",
        "ɜː": "Keep your tongue in the middle and your lips relaxed, as in “bird”.",
        "ə": "Relax your tongue and jaw for a light “uh”."
    ]
    private static let glideCues = [
        "aɪ": "Begin with an open jaw, then lift the front of your tongue toward “ih”, as in “time”.",
        "aʊ": "Begin with an open jaw, then gently round your lips, as in “mouth”.",
        "eɪ": "Start with the front of your tongue midway up, then lift it slightly, as in “day”.",
        "əʊ": "Start in the middle of your mouth, then round your lips gently, as in “go”.",
        "ɔɪ": "Start with rounded lips, then lift the front of your tongue, as in “boy”.",
        "ɛə": "Start with a relaxed “eh”, then ease your tongue toward the centre.",
        "ɪə": "Start from “ih”, then ease your tongue toward the centre.",
        "ʊə": "Start with lightly rounded lips, then relax toward the centre."
    ]

    static let bundled = BritishVowelGuide(contentsOf: Bundle.main.url(
        forResource: "britfone.main.3.0.1", withExtension: "csv", subdirectory: "VocalCoachResources"
    ))

    private let entries: [String: VowelFocus]
    private let vowelStarts: Set<String>
    private let vowelEndings: Set<String>

    init(contentsOf url: URL?) {
        let dictionary = url.flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? ""
        var pronunciations: [String: [(vowel: String, steady: Bool, duration: Bool)]] = [:]
        var vowelStarts: Set<String> = []
        var vowelEndings: Set<String> = []
        for line in dictionary.split(whereSeparator: \.isNewline) {
            let fields = line.split(separator: ",", maxSplits: 1)
            guard fields.count == 2, let name = fields[0].split(separator: "(").first else { continue }
            let key = name.lowercased()
            let phones = fields[1].split(whereSeparator: \.isWhitespace)
            let vowels = phones.enumerated().compactMap { index, token -> (String, Bool)? in
                let ipa = String(token.drop(while: { $0 == "ˈ" || $0 == "ˌ" }))
                guard Self.steadyCues[ipa] != nil || Self.glideCues[ipa] != nil else { return nil }
                if index == 0 { vowelStarts.insert(key) }
                if index == phones.count - 1 { vowelEndings.insert(key) }
                return (ipa, token.hasPrefix("ˈ"))
            }
            guard let focus = vowels.first(where: { $0.1 }) ?? vowels.first else { continue }
            let steady = vowels.count == 1 && Self.steadyCues[focus.0] != nil
            // A voiced consonant can extend the periodic run beyond the vowel.
            let isolated = phones.allSatisfy { token in
                let phone = String(token.drop(while: { $0 == "ˈ" || $0 == "ˌ" }))
                return phone == focus.0 || ["p", "t", "k", "f", "θ", "s", "ʃ", "tʃ", "h"].contains(phone)
            }
            pronunciations[key, default: []].append((focus.0, steady, steady && isolated))
        }
        entries = pronunciations.compactMapValues { variants in
            guard let first = variants.first, variants.allSatisfy({ $0.vowel == first.vowel }),
                  let cue = Self.steadyCues[first.vowel] ?? Self.glideCues[first.vowel] else { return nil }
            return VowelFocus(symbol: first.vowel, cue: cue, supportsMeasurement: variants.allSatisfy(\.steady),
                              supportsDuration: variants.allSatisfy(\.duration))
        }
        self.vowelStarts = vowelStarts
        self.vowelEndings = vowelEndings
    }

    subscript(key: String) -> VowelFocus? { entries[key] }

    func linkingR(in prompt: PracticeSentence, after index: Int) -> String? {
        guard prompt.words.indices.contains(index + 1) else { return nil }
        let word = prompt.words[index]
        let next = prompt.words[index + 1]
        let gap = prompt.text[word.range.upperBound..<next.range.lowerBound]
        guard word.key.hasSuffix("r") || word.key.hasSuffix("re"),
              vowelEndings.contains(word.key), vowelStarts.contains(next.key),
              !gap.isEmpty, gap.allSatisfy({ $0 == " " || $0 == "\t" }) else { return nil }
        return "\(word.text) \(next.text)"
    }
}
