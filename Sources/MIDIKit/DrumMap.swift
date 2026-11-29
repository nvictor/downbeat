import Foundation

/// Names for the pitches of a drum kit, and groups of those names.
public struct DrumMap: Equatable, Sendable {
    /// Articulation name to pitch.
    public let articulations: [String: Int]
    /// Group name, such as `hi-hat`, to articulation names.
    public let voices: [String: [String]]

    /// Further pitches that sound an articulation, used to name notes.
    public let aliases: [Int: String]

    public init(articulations: [String: Int], voices: [String: [String]] = [:], aliases: [Int: String] = [:]) throws {
        var names: [Int: String] = [:]
        for (name, pitch) in articulations.sorted(by: { $0.key < $1.key }) {
            guard (0...127).contains(pitch) else {
                throw LayoutError(description: "drum map: \(name) must have a pitch of 0 to 127")
            }
            if let other = names.updateValue(name, forKey: pitch) {
                throw LayoutError(description: "drum map: \(other) and \(name) share pitch \(pitch)")
            }
        }
        for (voice, members) in voices {
            if let unknown = members.first(where: { articulations[$0] == nil }) {
                throw LayoutError(description: "drum map: voice \(voice) names unknown articulation \"\(unknown)\"")
            }
        }
        self.articulations = articulations
        self.voices = voices
        self.aliases = aliases.filter { names[$0.key] == nil && articulations[$0.value] != nil }
    }

    /// The pitches of the EZdrummer 3 Main Room library, from its note map. Other libraries
    /// may give a cymbal pitch to another cymbal. Pitch 49 is `crash-1`, although Main Room
    /// calls that pad Crash 2, so that earlier arrangements keep their sound.
    public static let ezdrummer: DrumMap = {
        // Each articulation with its pitch, then the pitches that sound it too.
        let groups: [String: [(name: String, pitches: [Int])]] = [
            "kick": [("kick", [36, 34, 35])],
            "snare": [
                ("snare-center", [38, 39, 66, 68, 69, 70, 125]), ("snare-rimshot", [40, 126]),
                ("snare-edge", [33]), ("snare-sidestick", [37, 67, 127]), ("snare-rim-only", [71, 76]),
            ],
            "toms": [
                ("racktom-1-center", [48]), ("racktom-1-rimshot", [82]), ("racktom-1-rim-only", [81]),
                ("racktom-2-center", [47]), ("racktom-2-rimshot", [80]), ("racktom-2-rim-only", [79]),
                ("racktom-3-center", [45]), ("racktom-3-rimshot", [78]), ("racktom-3-rim-only", [77]),
                ("floor-tom-1-center", [43]), ("floor-tom-1-rimshot", [75]), ("floor-tom-1-rim-only", [74]),
                ("floor-tom-2-center", [41]), ("floor-tom-2-rimshot", [73]), ("floor-tom-2-rim-only", [72]),
            ],
            "hi-hat": [
                ("hi-hat-tight-edge", [62]), ("hi-hat-tight-tip", [63]),
                ("hi-hat-closed-edge", [22, 65, 122]), ("hi-hat-closed-tip", [61, 11, 42, 119]),
                ("hi-hat-open-edge-0", [64, 120]), ("hi-hat-open-edge-1", [24]),
                ("hi-hat-open-edge-2", [25, 46, 123]), ("hi-hat-open-edge-3", [26]),
                ("hi-hat-open-edge-4", [60, 121]), ("hi-hat-open-edge-5", [124]),
                ("hi-hat-open-tip-0", [12]), ("hi-hat-open-tip-1", [13]), ("hi-hat-open-tip-2", [14]),
                ("hi-hat-open-tip-3", [15]), ("hi-hat-open-tip-4", [16]), ("hi-hat-open-tip-5", [17]),
            ],
            "hi-hat-foot": [("hi-hat-pedal-closed", [21, 10, 44]), ("hi-hat-pedal-open", [23])],
            "cymbals": [
                ("crash-1", [49, 28, 91]), ("crash-1-bow-tip", [27, 89]), ("crash-1-muted", [50, 94]),
                ("crash-2", [86, 55]), ("crash-2-bow-tip", [84, 87]), ("crash-2-muted", [83, 56]),
                ("crash-3", [57, 32, 103]), ("crash-3-bow-tip", [31, 101]), ("crash-3-muted", [58, 106, 107]),
                ("crash-4", [98]), ("crash-4-bow-tip", [96]), ("crash-4-muted", [95, 99]),
            ],
            "ride": [
                ("ride-bow", [51, 29, 104, 108, 111, 113, 116]),
                ("ride-bell", [53, 30, 85, 88, 90, 92, 93, 97, 100, 102, 105, 109, 112, 114, 117]),
                ("ride-edge", [59, 52, 110, 115]), ("ride-muted", [118, 54]),
            ],
        ]
        let all = groups.values.flatMap { $0 }
        return try! DrumMap(
            articulations: Dictionary(uniqueKeysWithValues: all.map { ($0.name, $0.pitches[0]) }),
            voices: groups.mapValues { $0.map(\.name) },
            aliases: Dictionary(uniqueKeysWithValues: all.flatMap { entry in
                entry.pitches.dropFirst().map { ($0, entry.name) }
            })
        )
    }()

    public func name(of pitch: Int) -> String? {
        articulations.first { $0.value == pitch }?.key ?? aliases[pitch]
    }

    /// The articulations named by `names`, each an articulation or a voice.
    public func expand(_ names: [String]) throws -> Set<String> {
        var result: Set<String> = []
        for name in names {
            if articulations[name] != nil {
                result.insert(name)
            } else if let members = voices[name] {
                result.formUnion(members)
            } else {
                throw LayoutError(description: "unknown articulation or voice \"\(name)\". Known: \(knownNames)")
            }
        }
        return result
    }

    var knownNames: String { Set(articulations.keys).union(voices.keys).sorted().joined(separator: ", ") }

    /// A built-in name, a path to a map file relative to `directory`, or a map object.
    static func read(_ value: Any, relativeTo directory: URL?, depth: Int = 0) throws -> DrumMap {
        if let text = value as? String {
            if text == "ezdrummer" { return .ezdrummer }
            guard text.hasSuffix(".json"), depth < 4 else {
                throw LayoutError(description: "drum map \"\(text)\" is neither \"ezdrummer\" nor a .json file")
            }
            let url = URL(fileURLWithPath: text, relativeTo: directory).standardizedFileURL
            guard let data = try? Data(contentsOf: url) else {
                throw LayoutError(description: "drum map \(url.path) cannot be read")
            }
            return try read(JSONReader.parse(data), relativeTo: url.deletingLastPathComponent(), depth: depth + 1)
        }
        var reader = try JSONReader(value, "drum map")
        let base = try reader.raw("extends").map { try read($0, relativeTo: directory, depth: depth + 1) }
        var articulations = base?.articulations ?? [:]
        var voices = base?.voices ?? [:]
        var aliases = base?.aliases ?? [:]
        if let value = reader.raw("articulations") {
            guard let added = value as? [String: Any] else { throw reader.fail("\"articulations\" must be an object") }
            var claimed: [Int: String] = [:]
            for (name, pitch) in added.sorted(by: { $0.key < $1.key }) {
                guard let pitch = JSONReader.integer(pitch) else { throw reader.fail("\(name) needs a whole number") }
                if let other = claimed.updateValue(name, forKey: pitch) {
                    throw LayoutError(description: "drum map: \(other) and \(name) share pitch \(pitch)")
                }
            }
            // A new name takes over its pitch from the extended map, in voices too.
            for (pitch, name) in claimed {
                for old in articulations.filter({ $0.value == pitch && added[$0.key] == nil }).keys {
                    articulations[old] = nil
                    voices = voices.mapValues { $0.map { $0 == old ? name : $0 } }
                    aliases = aliases.mapValues { $0 == old ? name : $0 }
                }
                aliases[pitch] = nil
                articulations[name] = pitch
            }
        }
        if let value = reader.raw("voices") {
            guard let added = value as? [String: [String]] else {
                throw reader.fail("\"voices\" must map names to lists of articulations")
            }
            voices.merge(added) { _, new in new }
        }
        try reader.finish()
        return try DrumMap(articulations: articulations, voices: voices, aliases: aliases)
    }

    /// Reads `ezdrummer` or the path of a map file.
    public static func load(_ nameOrPath: String) throws -> DrumMap {
        try read(nameOrPath, relativeTo: URL(fileURLWithPath: FileManager.default.currentDirectoryPath, isDirectory: true))
    }
}
