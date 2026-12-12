import Foundation

/// Where a link goes.
enum Route: Equatable {
    /// The wall itself: it loads in the web view.
    case stay
    /// A web page: Safari, over the wall.
    case browser
    /// An email address or phone number: the phone's own app for it.
    case system
    /// Anything else (other apps' links, files, plain http): nowhere.
    case drop
}

enum URLRouter {
    static func route(_ url: String, wall: String) -> Route {
        let link = url.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let colon = link.firstIndex(of: ":") else { return .drop }
        let scheme = link[..<colon].lowercased()
        if scheme == "mailto" || scheme == "tel" { return .system }
        let rest = link[colon...]
        guard rest.hasPrefix("://") else { return .drop }
        // Up to the path, however the link ends it. One with a user name in it ("wall@elsewhere") is never the wall's.
        let host = rest.dropFirst(3).prefix { !"/\\?#".contains($0) }.lowercased()
        if host.isEmpty { return .drop }
        if "\(scheme)://\(host)" == wall.lowercased() { return .stay }
        return scheme == "https" ? .browser : .drop
    }
}
