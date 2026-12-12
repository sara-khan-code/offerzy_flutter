import Foundation

/// The wall's address, and the checks on what goes in it.
enum WallURL {
    private static let lock = NSLock()
    private static var current = "https://offerwall.offerzy.io"

    /// Where the wall lives. Only tests and debug builds change it (``OfferzyDebug``).
    static var origin: String {
        get { lock.lock(); defer { lock.unlock() }; return current }
        set { lock.lock(); current = newValue; lock.unlock() }
    }

    /// The dashboard's placeholder for the user's id, left in by mistake.
    private static let placeholder = try! NSRegularExpression(pattern: "^\\{?USER_ID\\}?$", options: .caseInsensitive)

    static func isKey(_ key: String) -> Bool {
        !key.isEmpty && key.count <= 100 && !key.contains { $0.isWhitespace || "/?#.".contains($0) }
    }

    static func isUserId(_ id: String) -> Bool {
        !id.isEmpty && id.count <= 100 && placeholder.firstMatch(in: id, range: NSRange(id.startIndex..., in: id)) == nil
    }

    static func make(key: String, userId: String, options: ShowOptions) -> String {
        let query: [(String, String?)] = [
            ("user_id", userId),
            ("sdk", "ios"),
            ("sdkv", Offerzy.version),
            ("offer", options.offerId),
            ("sub1", options.sub1),
            ("sub2", options.sub2),
            ("sub3", options.sub3),
            ("sub4", options.sub4),
            ("sub5", options.sub5),
        ]
        let pairs = query.compactMap { name, value in value.flatMap { $0.isEmpty ? nil : "\(name)=\(encode($0))" } }
        return "\(origin)/\(encode(key))?\(pairs.joined(separator: "&"))"
    }

    /// Everything but ASCII letters, digits and `-._*`, as Android's SDK encodes it, with %20 for a space.
    private static let plain = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._*")

    private static func encode(_ value: String) -> String {
        value.addingPercentEncoding(withAllowedCharacters: plain) ?? ""
    }
}
