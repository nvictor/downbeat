import Foundation
import MIDIKit

/// An EZbass MIDI file, bar by bar, with the keyswitches and controllers applied to its notes.
public struct ClipReport: Encodable, Sendable {
    /// The lowest and highest value of a controller or pressure while a note sounds.
    public struct Span: Encodable, Equatable, Sendable {
        public let low: Int
        public let high: Int
    }

    public struct Note: Encodable, Equatable, Sendable {
        /// The beat of the bar, from 1.
        public let position: Double
        /// Quarter notes from the start of the file.
        public let beat: Double
        public let duration: Double
        public let pitch: Int
        public let velocity: Int
        /// Names of the keyswitches that apply, lowest key first.
        public let keyswitches: [String]
        /// Poly pressure on this pitch, which EZbass reads as pitch bend.
        public let bend: Span?
        /// CC 1.
        public let vibrato: Span?
        /// CC 67.
        public let damping: Span?
        /// CC 64 is 64 or higher.
        public let sustain: Bool
        /// The pitch wheel leaves the middle while the note sounds.
        public let pitchWheel: Bool

        /// Everything that shapes the note. Empty for a plain note.
        public var articulations: [String] {
            keyswitches + [
                bend == nil ? nil : "bend", vibrato == nil ? nil : "vibrato",
                damping == nil ? nil : "damping", sustain ? "sustain" : nil,
                pitchWheel ? "pitch wheel" : nil,
            ].compactMap { $0 }
        }
    }

    public struct Bar: Encodable, Sendable {
        public let bar: Int
        public let notes: [Note]
    }

    public let file: String
    public let bars: [Bar]
    /// Keyswitches that apply to no note, by name.
    public let unusedKeyswitches: [String: Int]
    /// Events whose meaning is not known, by kind.
    public let unknownEvents: [String: Int]
    public let unpairedNotes: Int

    public var notes: [Note] { bars.flatMap(\.notes) }

    public init(data: Data, file: String) throws {
        let smf = try SMF(data: data)
        let ppq = smf.ticksPerQuarter
        guard ppq > 0, ppq < 0x8000 else {
            throw LayoutError(description: "\(file) counts time in frames, which is not supported")
        }
        func beats(_ tick: Int) -> Double { (Double(tick) / Double(ppq) * 1_000_000).rounded() / 1_000_000 }

        let paired = smf.pairedNotes()
        let keys = paired.notes.filter { $0.pitch < Keyswitch.firstPlayedPitch }
        let played = paired.notes.filter { $0.pitch >= Keyswitch.firstPlayedPitch }
        let ordered = smf.events.enumerated().sorted { ($0.element.tick, $0.offset) < ($1.element.tick, $1.offset) }
            .map(\.element)

        var controllers: [Int: [(tick: Int, value: Int)]] = [:]
        var pressure: [Int: [(tick: Int, value: Int)]] = [:]
        var wheel: [(tick: Int, value: Int)] = []
        var unknown: [String: Int] = [:]
        for event in ordered {
            let bytes = event.bytes
            switch bytes[0] & 0xF0 {
            case 0x80, 0x90: break
            case 0xA0: pressure[Int(bytes[1]), default: []].append((event.tick, Int(bytes[2])))
            case 0xB0 where [1, 64, 67].contains(bytes[1]):
                controllers[Int(bytes[1]), default: []].append((event.tick, Int(bytes[2])))
            case 0xB0: unknown["CC \(bytes[1])", default: 0] += 1
            case 0xC0: unknown["program change", default: 0] += 1
            case 0xD0: unknown["channel pressure", default: 0] += 1
            case 0xE0: wheel.append((event.tick, Int(bytes[2]) << 7 | Int(bytes[1])))
            default:
                if bytes[0] != 0xFF { unknown["system exclusive", default: 0] += 1 }
            }
        }

        // A keyswitch may sit slightly before or after the note it belongs to.
        let slack = ppq / 16
        var used: Set<Int> = []
        func values(_ points: [(tick: Int, value: Int)], from start: Int, to end: Int) -> [Int] {
            let held = points.last { $0.tick <= start }.map { [$0.value] } ?? []
            return held + points.filter { $0.tick > start && $0.tick < end }.map(\.value)
        }
        func span(_ values: [Int]) -> Span? {
            guard let low = values.min(), let high = values.max(), high > 0 else { return nil }
            return Span(low: low, high: high)
        }

        let length = max(smf.bounds.end, played.map { $0.tick + 1 }.max() ?? 0)
        let layout = SMF.barLayout(ticksPerQuarter: ppq, signatures: smf.signatures, length: length)
        let tolerance = ppq / 32
        var inBar: [Int: [Note]] = [:]
        for note in played {
            let end = note.tick + note.length
            let active = keys.indices.filter { index in
                let key = keys[index]
                return key.tick <= note.tick + slack
                    && max(key.tick + key.length, key.tick + slack) > note.tick
            }
            used.formUnion(active)
            var names: [String] = []
            for index in active.sorted(by: { keys[$0].pitch < keys[$1].pitch }) {
                let name = Keyswitch.name(of: keys[index].pitch, noteVelocity: note.velocity)
                if !names.contains(name) { names.append(name) }
            }
            // Pressure counts only from the note's own start: an earlier value belongs to an earlier note.
            let bend = (pressure[note.pitch] ?? []).filter { $0.tick >= note.tick && $0.tick < end }.map(\.value)
            guard let bar = layout.lastIndex(where: { $0.start <= note.tick + tolerance }) else { continue }
            let beat = ppq * 4 / layout[bar].meter.denominator
            inBar[bar, default: []].append(Note(
                position: (Double(note.tick - layout[bar].start) / Double(beat) * 1000).rounded() / 1000 + 1,
                beat: beats(note.tick), duration: beats(note.length), pitch: note.pitch, velocity: note.velocity,
                keyswitches: names,
                bend: bend.isEmpty ? nil : Span(low: bend.min()!, high: bend.max()!),
                vibrato: span(values(controllers[1] ?? [], from: note.tick, to: end)),
                damping: span(values(controllers[67] ?? [], from: note.tick, to: end)),
                sustain: values(controllers[64] ?? [], from: note.tick, to: end).contains { $0 >= 64 },
                pitchWheel: values(wheel, from: note.tick, to: end).contains { $0 != 8192 }
            ))
        }

        var unused: [String: Int] = [:]
        for index in keys.indices where !used.contains(index) {
            unused[Keyswitch.name(of: keys[index].pitch, noteVelocity: 0), default: 0] += 1
        }

        self.file = file
        bars = layout.indices.map { Bar(bar: $0 + 1, notes: inBar[$0] ?? []) }
        unusedKeyswitches = unused
        unknownEvents = unknown
        unpairedNotes = paired.unpaired
    }
}
