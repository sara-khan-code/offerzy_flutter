import Foundation

/// What the wall tells the app (docs/sdk/build-spec.md in the Offerzy repository, section 3).
enum WallMessage: Equatable {
    /// It's up: time to take the loading screen down.
    case ready
    /// The user tapped Start: open this in Safari, and answer whether it did.
    case open(id: String?, url: String)
    /// The user tapped the X.
    case close
    /// A credit the user hasn't been told of.
    case reward(amount: Double, currency: String, offerName: String?)
    /// The colours at its top and bottom edges ("#rrggbb"), for the status bar and the home indicator.
    case chrome(background: String, bottom: String, lightIcons: Bool)
    /// It couldn't load its offers, and says so on screen itself.
    case failed(reason: String, message: String)
    /// Its answer to something the app asked.
    case reply(id: String, handled: Bool)

    /// Its type, for the log: never its contents.
    var kind: String {
        switch self {
        case .ready: return "ready"
        case .open: return "open"
        case .close: return "close"
        case .reward: return "reward"
        case .chrome: return "chrome"
        case .failed: return "error"
        case .reply: return "reply"
        }
    }

    private static let maxSize = 64 * 1024
    private static let maxText = 2048
    private static let colour = try! NSRegularExpression(pattern: "^#[0-9a-fA-F]{6}$")

    /// The message, or nil when it isn't one the SDK knows.
    static func parse(_ json: String?) -> WallMessage? {
        guard let json, !json.isEmpty, json.utf16.count <= maxSize,
              let object = try? JSONSerialization.jsonObject(with: Data(json.utf8)),
              let message = object as? [String: Any],
              number(message["offerzy"]) == 1
        else { return nil }
        let data = message["data"] as? [String: Any] ?? [:]
        let id = text(message["id"])
        switch text(message["type"]) {
        case "ready":
            return .ready
        case "open":
            return .open(id: id, url: text(data["url"]) ?? "")
        case "close":
            return .close
        case "reward":
            guard let amount = number(data["amount"]), amount > 0, amount.isFinite, let currency = text(data["currency"]) else { return nil }
            return .reward(amount: amount, currency: currency, offerName: text(data["offerName"]))
        case "chrome":
            guard let background = text(data["background"]), isColour(background) else { return nil }
            let bottom = text(data["bottom"]).flatMap { isColour($0) ? $0 : nil } ?? background
            return .chrome(background: background, bottom: bottom, lightIcons: flag(data["lightIcons"]))
        case "error":
            return .failed(reason: text(data["reason"]) ?? text(data["code"]) ?? "UNKNOWN", message: text(data["message"]) ?? "")
        case "reply":
            return id.map { .reply(id: $0, handled: flag(data["handled"])) }
        default:
            return nil
        }
    }

    /// A piece of text, or nil when it's missing, empty, too long or something else.
    private static func text(_ value: Any?) -> String? {
        guard let string = value as? String, !string.isEmpty, string.count <= maxText else { return nil }
        return string
    }

    /// A number, never a boolean (which Foundation also hands over as an NSNumber).
    private static func number(_ value: Any?) -> Double? {
        guard let value = value as? NSNumber, CFGetTypeID(value) != CFBooleanGetTypeID() else { return nil }
        return value.doubleValue
    }

    /// True only for a JSON `true`.
    private static func flag(_ value: Any?) -> Bool {
        guard let value = value as? NSNumber, CFGetTypeID(value) == CFBooleanGetTypeID() else { return false }
        return value.boolValue
    }

    private static func isColour(_ value: String) -> Bool {
        colour.firstMatch(in: value, range: NSRange(value.startIndex..., in: value)) != nil
    }
}
