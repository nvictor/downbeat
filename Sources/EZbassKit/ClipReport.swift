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
        /// Names of the keyswitches that apply, lowest key first, then slides and grace slides.
        public let techniques: [String]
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
            techniques + [
                bend == nil || techniques.contains("bend") ? nil : "bend", vibrato == nil ? nil : "vibrato",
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
    /// Passing notes of slides, which are not listed as notes.
    public let slideSteps: Int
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

        // At one tick, events keep their order in the file.
        let ordered = smf.events.enumerated().sorted { ($0.element.tick, $0.offset) < ($1.element.tick, $1.offset) }
            .map(\.element)
        let paired = Self.pair(ordered)
        let keys = paired.notes.filter { $0.pitch < Keyswitch.firstPlayedPitch }
        let sounding = paired.notes.filter { $0.pitch >= Keyswitch.firstPlayedPitch }

        // A passing note of a slide starts on the tick where its step key ends.
        let stepEnds = Set(keys.filter { Keyswitch.slideSteps.contains($0.pitch) }.map { $0.tick + $0.length })
        var steps = sounding.filter { stepEnds.contains($0.tick) }
        var played = sounding.filter { !stepEnds.contains($0.tick) }
        var pressure: [Int: [(tick: Int, value: Int)]] = [:]
        for event in ordered where event.bytes[0] & 0xF0 == 0xA0 {
            pressure[Int(event.bytes[1]), default: []].append((event.tick, Int(event.bytes[2])))
        }

        // A keyswitch may sit slightly before or after the note it belongs to.
        let slack = ppq / 16
        let slides = Self.slides(keys: keys, steps: steps, played: played, pressure: pressure, slack: slack)
        // A slide with no note after its steps arrives on the last of them.
        for arrival in slides.compactMap(\.arrival) {
            if let index = steps.firstIndex(of: arrival) { played.append(steps.remove(at: index)) }
        }
        played.sort { ($0.tick, $0.pitch, $0.channel) < ($1.tick, $1.pitch, $1.channel) }

        // EZbass writes a grace slide as a very short note just before the main one.
        let graceLength = ppq / 64
        var graces: [Int: String] = [:]
        var folded: Set<Int> = []
        for (index, grace) in played.enumerated() where grace.length <= graceLength {
            guard let main = played.indices.first(where: {
                played[$0].length > graceLength && played[$0].pitch != grace.pitch
                    && (1...graceLength).contains(played[$0].tick - grace.tick)
            }) else { continue }
            graces[main] = grace.pitch < played[main].pitch ? "grace slide up" : "grace slide down"
            folded.insert(index)
        }
        let graceNames = played.indices.filter { !folded.contains($0) }.map { graces[$0] }
        played = played.indices.filter { !folded.contains($0) }.map { played[$0] }

        var controllers: [Int: [(tick: Int, value: Int)]] = [:]
        var wheel: [(tick: Int, value: Int)] = []
        var unknown: [String: Int] = [:]
        var parameter = (high: -1, low: -1)
        for event in ordered {
            let bytes = event.bytes
            switch bytes[0] & 0xF0 {
            case 0x80, 0x90, 0xA0: break
            case 0xB0 where [1, 64, 67].contains(bytes[1]):
                controllers[Int(bytes[1]), default: []].append((event.tick, Int(bytes[2])))
            case 0xB0:
                if bytes[1] == 99 { parameter.high = Int(bytes[2]) }
                if bytes[1] == 98 { parameter.low = Int(bytes[2]) }
                // NRPN 1:1 names the two pitches of a legato among other ringing notes.
                if [6, 38, 98, 99].contains(bytes[1]), parameter.high == 1, parameter.low <= 1 { break }
                unknown["CC \(bytes[1])", default: 0] += 1
            case 0xC0: unknown["program change", default: 0] += 1
            case 0xD0: unknown["channel pressure", default: 0] += 1
            case 0xE0: wheel.append((event.tick, Int(bytes[2]) << 7 | Int(bytes[1])))
            default:
                if bytes[0] != 0xFF { unknown["system exclusive", default: 0] += 1 }
            }
        }

        // A keyswitch may sit slightly before or after the note it belongs to.
        func values(_ points: [(tick: Int, value: Int)], from start: Int, to end: Int) -> [Int] {
            let held = points.last { $0.tick <= start }.map { [$0.value] } ?? []
            return held + points.filter { $0.tick > start && $0.tick < end }.map(\.value)
        }
        // Envelopes drawn in EZbass rest a little above zero.
        func span(_ values: [Int]) -> Span? {
            guard let low = values.min(), let high = values.max(), high >= Self.envelopeFloor else { return nil }
            return Span(low: low, high: high)
        }

        var used: Set<Int> = []
        var slideNames: [Int: String] = [:]
        for (index, key) in keys.enumerated() where Keyswitch.slideSteps.contains(key.pitch) {
            if stepEnds.contains(key.tick + key.length) { used.insert(index) }
        }
        for slide in slides {
            guard let position = played.firstIndex(of: slide.note) else { continue }
            slideNames[position] = slide.name
            used.insert(slide.key)
        }
        let placed = Set(slides.map(\.key))

        let length = max(smf.bounds.end, played.map { $0.tick + 1 }.max() ?? 0)
        let layout = SMF.barLayout(ticksPerQuarter: ppq, signatures: smf.signatures, length: length)
        let tolerance = ppq / 32
        var inBar: [Int: [Note]] = [:]
        for (position, note) in played.enumerated() {
            let end = note.tick + note.length
            let active = keys.indices.filter { index in
                let key = keys[index]
                // Slides with passing notes are placed above.
                if Keyswitch.slideSteps.contains(key.pitch) { return false }
                if placed.contains(index) { return false }
                return key.tick <= note.tick + slack
                    && max(key.tick + key.length, key.tick + slack) > note.tick
            }
            used.formUnion(active)
            var names: [String] = []
            for index in active.sorted(by: { keys[$0].pitch < keys[$1].pitch }) {
                let name = Keyswitch.name(of: keys[index].pitch, noteVelocity: note.velocity)
                // Pressure on the slide key marks a legato slide.
                let smooth = keys[index].pitch == Keyswitch.slide
                    && pressure[Keyswitch.slide]?.contains { abs($0.tick - keys[index].tick) <= slack } == true
                let label = smooth ? "smooth slide" : name
                if !names.contains(label) { names.append(label) }
            }
            names += [slideNames[position], graceNames[position]].compactMap { $0 }
            // Pressure counts only from the note's own start: an earlier value belongs to an earlier note.
            let bend = (pressure[note.pitch] ?? []).filter { $0.tick >= note.tick && $0.tick < end }.map(\.value)
            guard let bar = layout.lastIndex(where: { $0.start <= note.tick + tolerance }) else { continue }
            let beat = ppq * 4 / layout[bar].meter.denominator
            inBar[bar, default: []].append(Note(
                position: (Double(note.tick - layout[bar].start) / Double(beat) * 1000).rounded() / 1000 + 1,
                beat: beats(note.tick), duration: beats(note.length), pitch: note.pitch, velocity: note.velocity,
                techniques: names,
                bend: bend.max() ?? 0 > 0 ? Span(low: bend.min()!, high: bend.max()!) : nil,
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
        slideSteps = steps.count
        unusedKeyswitches = unused
        unknownEvents = unknown
        unpairedNotes = paired.unpaired
    }

    /// A slide with passing notes, and the note it is named on.
    struct Slide {
        let key: Int
        let name: String
        let note: SMFNote
        /// Set when that note is one of the passing notes.
        let arrival: SMFNote?
    }

    /// Fading passing notes slide out of the note before. Otherwise the slide belongs to the
    /// note it arrives at: the one right after the key, or else the last passing note.
    static func slides(
        keys: [SMFNote], steps: [SMFNote], played: [SMFNote],
        pressure: [Int: [(tick: Int, value: Int)]], slack: Int
    ) -> [Slide] {
        keys.indices.compactMap { index in
            let key = keys[index]
            guard key.pitch == Keyswitch.slide else { return nil }
            let end = key.tick + key.length
            let passing = steps.filter { $0.tick >= key.tick && $0.tick <= end }.sorted { $0.tick < $1.tick }
            guard let first = passing.first, let last = passing.last else { return nil }
            // Pressure on the slide key holds the source pitch of a legato slide.
            let source = pressure[Keyswitch.slide]?.last { abs($0.tick - key.tick) <= slack }?.value
            let name = source == nil ? "slide" : "smooth slide"
            if last.velocity * 2 < first.velocity {
                let origin = played.last { $0.tick < key.tick && (source == nil || $0.pitch == source) }
                return origin.map { Slide(key: index, name: "slide out", note: $0, arrival: nil) }
            }
            // Two ticks of play: EZbass may end the key just after the note starts.
            if let target = played.first(where: { (end - 2...end + slack).contains($0.tick) }) {
                return Slide(key: index, name: name, note: target, arrival: nil)
            }
            return Slide(key: index, name: name, note: last, arrival: last)
        }
    }

    /// The lowest vibrato or damping value read as in use.
    static let envelopeFloor = 8

    /// Notes from events in order of time. EZbass can write the end of a note of no length
    /// before its start, so such a pair is turned around.
    static func pair(_ events: [SMFEvent]) -> (notes: [SMFNote], unpaired: Int) {
        var open: [Int: [(tick: Int, velocity: Int, channel: Int)]] = [:]
        var early: [Int: [Int]] = [:]
        var notes: [SMFNote] = []
        var unpaired = 0
        for event in events where (0x80...0x9F).contains(event.bytes[0]) {
            let channel = Int(event.bytes[0] & 0x0F) + 1
            let pitch = Int(event.bytes[1])
            let velocity = Int(event.bytes[2])
            let key = channel << 8 | pitch
            func add(_ start: Int, _ startVelocity: Int) {
                notes.append(SMFNote(
                    tick: start, length: event.tick - start, pitch: pitch, velocity: startVelocity, channel: channel
                ))
            }
            if event.bytes[0] >= 0x90 && velocity > 0 {
                if early[key]?.last == event.tick {
                    early[key]!.removeLast()
                    add(event.tick, velocity)
                } else {
                    open[key, default: []].append((event.tick, velocity, channel))
                }
            } else if open[key]?.isEmpty == false {
                let start = open[key]!.removeFirst()
                add(start.tick, start.velocity)
            } else {
                early[key, default: []].append(event.tick)
            }
        }
        unpaired += open.values.reduce(0) { $0 + $1.count } + early.values.reduce(0) { $0 + $1.count }
        notes.sort { ($0.tick, $0.pitch, $0.channel) < ($1.tick, $1.pitch, $1.channel) }
        return (notes, unpaired)
    }
}
