import Foundation
import MIDIKit

/// How often each drum articulation appears in a set of MIDI files.
public struct DrumSurvey: Encodable, Sendable {
    public struct Library: Encodable, Sendable {
        public let library: String
        public let files: Int
        public let notes: Int
        /// Names from the drum map. A pitch without one is listed as `pitch 5`.
        public let articulations: [SurveyCount]
        /// A quieter stroke just before another of the same pitch. Both count as notes.
        public let flams: [SurveyCount]
        /// Aftertouch on a cymbal's pitches, or `choke all` for channel aftertouch.
        public let chokes: [SurveyCount]
        public let unknownEvents: [SurveyCount]
    }

    public let libraries: [Library]
    public let failed: [SurveyFailure]

    public init(folders: [URL], drumMap: DrumMap = .ezdrummer) throws {
        var failed: [SurveyFailure] = []
        libraries = try MIDILibraries.files(in: folders).map { library, paths in
            var articulations = SurveyTally()
            var flams = SurveyTally()
            var chokes = SurveyTally()
            var unknown = SurveyTally()
            var files = 0
            var total = 0
            for url in paths {
                let path = url.path
                let smf: SMF
                do {
                    smf = try SMF(data: Data(contentsOf: url))
                    guard smf.ticksPerQuarter > 0, smf.ticksPerQuarter < 0x8000 else {
                        throw LayoutError(description: "counts time in frames, which is not supported")
                    }
                } catch {
                    failed.append(SurveyFailure(file: path, error: "\(error)"))
                    continue
                }
                files += 1
                func name(_ pitch: Int) -> String { drumMap.name(of: pitch) ?? "pitch \(pitch)" }
                let notes = smf.pairedNotes().notes
                total += notes.count
                for note in notes { articulations.add(name(note.pitch), path) }
                let bars = MIDIReport.bars(
                    of: notes, ticksPerQuarter: smf.ticksPerQuarter, signatures: smf.signatures,
                    length: smf.bounds.end, drumMap: drumMap
                ).bars
                for note in bars.flatMap(\.notes) where note.flam != nil { flams.add(name(note.pitch), path) }

                // One choke sends aftertouch to every pitch of the cymbal at the same tick.
                var choked: Set<String> = []
                for event in smf.events {
                    let bytes = event.bytes
                    switch bytes[0] & 0xF0 {
                    case 0x80, 0x90: break
                    case 0xA0 where bytes[2] > 0:
                        let cymbal = name(Int(bytes[1]))
                            .replacingOccurrences(of: "-bow-tip", with: "")
                            .replacingOccurrences(of: "-muted", with: "")
                        if choked.insert("\(event.tick) \(cymbal)").inserted { chokes.add(cymbal, path) }
                    case 0xD0 where bytes[1] > 0: chokes.add("choke all", path)
                    case 0xA0, 0xD0: break
                    case 0xB0: unknown.add("CC \(bytes[1])", path)
                    case 0xC0: unknown.add("program change", path)
                    case 0xE0: unknown.add("pitch wheel", path)
                    default:
                        if bytes[0] != 0xFF { unknown.add("system exclusive", path) }
                    }
                }
            }
            return Library(
                library: library, files: files, notes: total, articulations: articulations.counts,
                flams: flams.counts, chokes: chokes.counts, unknownEvents: unknown.counts
            )
        }
        self.failed = failed
    }
}
