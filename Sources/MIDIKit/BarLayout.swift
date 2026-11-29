extension SMF {
    /// The time signatures of the file, in order of time.
    public var signatures: [(tick: Int, meter: Meter)] {
        events.sorted { $0.tick < $1.tick }.compactMap { event in
            guard event.bytes.starts(with: [0xFF, 0x58]), event.bytes.count >= 4,
                  event.bytes[2] > 0, event.bytes[3] <= 5 else { return nil }
            return (event.tick, Meter(numerator: Int(event.bytes[2]), denominator: 1 << Int(event.bytes[3])))
        }
    }

    /// The start and meter of every bar before `length`.
    public static func barLayout(
        ticksPerQuarter ppq: Int, signatures: [(tick: Int, meter: Meter)], length: Int
    ) -> [(start: Int, meter: Meter)] {
        var layout: [(start: Int, meter: Meter)] = []
        var start = 0
        while start < length && layout.count < 100_000 {
            let meter = signatures.last { $0.tick <= start }?.meter ?? .common
            layout.append((start, meter))
            start += max(meter.numerator * ppq * 4 / meter.denominator, 1)
        }
        return layout
    }
}
