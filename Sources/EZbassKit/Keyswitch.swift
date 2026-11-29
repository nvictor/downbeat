/// The keys below the playing range, which change how notes are played.
public enum Keyswitch {
    /// The lowest MIDI pitch read as a played note.
    public static let firstPlayedPitch = 33

    /// Names from the EZbass Key Switch Layout. The MIDI numbers assume that the layout's
    /// `A-1` is 21. Keys 12 to 20 are not in the layout.
    static let names = [
        21: "polyphony", 22: "harmonic", 23: "slap", 24: "left-hand mute", 25: "down stroke",
        26: "repeat", 27: "loud mute", 28: "ghost note", 29: "slide down", 30: "slide",
        31: "slide up", 32: "legato",
    ]

    /// Slap keys at this velocity or higher pop instead.
    static let popVelocity = 120

    public static func name(of pitch: Int, noteVelocity: Int) -> String {
        guard let name = names[pitch] else { return "key \(pitch)" }
        return name == "slap" && noteVelocity >= popVelocity ? "pop" : name
    }
}
