#if DEBUG
/// For working on the SDK itself: `@_spi(OfferzyDebug) import Offerzy`. Only in debug builds.
@_spi(OfferzyDebug)
public enum OfferzyDebug {
    /// Opens a wall somewhere else, such as "http://127.0.0.1:5176" in the simulator.
    public static func useWall(_ origin: String) {
        var trimmed = origin
        while trimmed.hasSuffix("/") { trimmed.removeLast() }
        WallURL.origin = trimmed
    }
}
#endif
