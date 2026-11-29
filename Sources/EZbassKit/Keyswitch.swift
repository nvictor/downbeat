/// The keys below the playing range, which change how notes are played.
public enum Keyswitch {
    /// The lowest MIDI pitch read as a played note.
    public static let firstPlayedPitch = 33

    /// Keys 13 to 20 were read from clips programmed in the EZbass Grid Editor. Keys 21 to 32
    /// are named as in the EZbass Key Switch Layout. Keys 12 and 18 have no known meaning.
    static let names = [
        13: "bend", 14: "up stroke", 15: "percussive mute", 16: "ghost note", 17: stepName,
        19: stepName, 20: "tapping", 21: "polyphony", 22: "harmonic", 23: "slap",
        24: "left-hand mute", 25: "down stroke", 26: "repeat", 27: "loud mute", 28: "ghost note",
        29: "slide down", 30: "slide", 31: "slide up", 32: "legato",
    ]

    private static let stepName = "slide step"

    /// Marks one passing note of a slide: 17 going down, 19 going up.
    static let slideSteps: Set<Int> = [17, 19]

    static let slide = 30

    /// Slap keys at this velocity or higher pop instead.
    static let popVelocity = 120

    public static func name(of pitch: Int, noteVelocity: Int) -> String {
        guard let name = names[pitch] else { return "key \(pitch)" }
        return name == "slap" && noteVelocity >= popVelocity ? "pop" : name
    }
}
