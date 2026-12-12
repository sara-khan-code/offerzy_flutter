import Foundation

/// What the wall does, on the main thread. ``offerzyDidOpen()`` comes first and ``offerzyDidClose()`` last,
/// exactly once each time the wall is shown. Implement only what you need.
@objc(OfferzyDelegate)
public protocol OfferzyDelegate: AnyObject {
    /// The wall's screen is up (its offers may still be loading).
    @objc optional func offerzyDidOpen()

    /// The wall is gone, whatever closed it. A good time to refresh the user's balance.
    @objc optional func offerzyDidClose()

    /// An offer was credited, to show the user. **Don't credit them from here:** your server's postback
    /// does that, and may arrive a little later. Only comes while the wall is open.
    @objc optional func offerzyDidReward(_ reward: OfferzyReward)

    /// The wall couldn't open or load.
    @objc optional func offerzyDidFail(_ error: OfferzyError)
}

/// What a user earned, in your placement's currency.
@objc(OfferzyReward)
public final class OfferzyReward: NSObject {
    @objc public let amount: Double
    /// The currency's name, as your placement has it: "Coins".
    @objc public let currency: String
    @objc public let offerName: String?

    init(amount: Double, currency: String, offerName: String?) {
        self.amount = amount
        self.currency = currency
        self.offerName = offerName
    }

    override public var description: String { "OfferzyReward(\(amount) \(currency), \(offerName ?? "nil"))" }
}

@objc(OfferzyErrorCode)
public enum OfferzyErrorCode: Int, CustomStringConvertible {
    /// ``Offerzy/configure(placementKey:)`` hasn't been called.
    case notConfigured
    /// ``Offerzy/setUser(_:)`` hasn't been called, or the user signed out.
    case userNotSet
    /// The user id is empty, over 100 characters, or still a placeholder.
    case invalidUserId
    /// No live placement has this key.
    case invalidKey
    /// The phone has no internet connection.
    case offline
    /// The wall didn't load. The user sees a Try again button.
    case loadFailed
    /// There's no view controller on screen to show the wall from.
    case noViewController
    /// The wall is open already.
    case alreadyShowing
    /// Something else; the message says what.
    case internalError

    /// The code's name, the same on every platform: "LOAD_FAILED".
    public var name: String {
        switch self {
        case .notConfigured: return "NOT_CONFIGURED"
        case .userNotSet: return "USER_NOT_SET"
        case .invalidUserId: return "INVALID_USER_ID"
        case .invalidKey: return "INVALID_KEY"
        case .offline: return "OFFLINE"
        case .loadFailed: return "LOAD_FAILED"
        case .noViewController: return "NO_VIEW_CONTROLLER"
        case .alreadyShowing: return "ALREADY_SHOWING"
        case .internalError: return "INTERNAL"
        }
    }

    public var description: String { name }
}

/// Why the wall couldn't open or load. Bridges to `NSError` in the domain "io.offerzy.sdk".
@objc(OfferzyError)
public final class OfferzyError: NSObject, Error, CustomNSError {
    @objc public let code: OfferzyErrorCode
    /// For you, not for your users.
    @objc public let message: String

    init(code: OfferzyErrorCode, message: String) {
        self.code = code
        self.message = message
    }

    /// Whether trying again later may work.
    @objc public var isRetryable: Bool { [.offline, .loadFailed, .noViewController].contains(code) }

    /// The code's name, as ``OfferzyErrorCode/name`` gives it.
    @objc public var codeName: String { code.name }

    override public var description: String { "\(code.name): \(message)" }

    public static var errorDomain: String { "io.offerzy.sdk" }
    public var errorCode: Int { code.rawValue }
    public var errorUserInfo: [String: Any] { [NSLocalizedDescriptionKey: message, "code": code.name, "retryable": isRetryable] }
}

/// An offer to open the wall at, and values of your own for postbacks.
@objc(OfferzyShowOptions)
public final class ShowOptions: NSObject {
    /// Opens the wall at this offer (ofzy_offer_…).
    @objc public let offerId: String?
    /// Values of your own that come back in postbacks, up to 255 characters each.
    @objc public let sub1: String?
    @objc public let sub2: String?
    @objc public let sub3: String?
    @objc public let sub4: String?
    @objc public let sub5: String?

    @objc public init(offerId: String? = nil, sub1: String? = nil, sub2: String? = nil, sub3: String? = nil, sub4: String? = nil, sub5: String? = nil) {
        self.offerId = offerId
        self.sub1 = sub1
        self.sub2 = sub2
        self.sub3 = sub3
        self.sub4 = sub4
        self.sub5 = sub5
    }

    @objc override public convenience init() {
        self.init(offerId: nil)
    }
}

@objc(OfferzyLogLevel)
public enum OfferzyLogLevel: Int, Comparable {
    case none, error, info, debug

    public static func < (a: OfferzyLogLevel, b: OfferzyLogLevel) -> Bool { a.rawValue < b.rawValue }
}
