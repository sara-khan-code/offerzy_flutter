import UIKit

/// The Offerzy offerwall for iOS apps.
///
/// ```swift
/// Offerzy.open(placementKey: "your placement's public key", userId: account.id)  // on a button: one call does it all
/// ```
///
/// Or in steps, when the key and the user are known at different times:
///
/// ```swift
/// Offerzy.configure(placementKey: "your placement's public key")  // once, at launch
/// Offerzy.setUser(account.id)                                       // after the user signs in
/// Offerzy.show()                                                    // on a button
/// ```
///
/// Users are credited by Offerzy's postbacks to your server, never from the app.
@objc(Offerzy)
public final class Offerzy: NSObject {
    /// The SDK's version. Objective-C: `Offerzy.sdkVersion` (NSObject has its own `version`).
    @objc(sdkVersion) public static let version = "0.2.1"

    /// Sets the placement. Quick, never uses the network, and fine to call again. Any thread.
    @objc(configureWithPlacementKey:)
    public static func configure(placementKey: String) {
        Sdk.shared.configure(placementKey: placementKey)
    }

    /// Your own id for the user: it comes back in postbacks. `nil` when they sign out, which closes the wall. Any thread.
    @objc(setUser:)
    public static func setUser(_ userId: String?) {
        Sdk.shared.setUser(userId)
    }

    /// Hears when the wall opens and closes. Kept weakly: keep your own reference. Any thread.
    @objc public static weak var delegate: OfferzyDelegate? {
        get { Sdk.shared.delegate }
        set { Sdk.shared.delegate = newValue }
    }

    /// Opens the wall for `userId`, full screen, in one call: ``configure(placementKey:)``, ``setUser(_:)``, then
    /// ``show(from:options:)``. The same key works on iOS, Android and the web. Main thread only.
    ///
    /// - Parameters:
    ///   - placementKey: Your placement's public key (Integrations → Public key).
    ///   - userId: Your own id for the signed-in user: it comes back in postbacks.
    ///   - presenter: The view controller to present it from. `nil`: the top-most one of the app's active window.
    ///   - options: An offer to open it at, and your own values for postbacks.
    /// - Returns: `false` when nothing opened; ``OfferzyDelegate/offerzyDidFail(_:)`` says why.
    @discardableResult
    public static func open(placementKey: String, userId: String, from presenter: UIViewController? = nil, options: ShowOptions = ShowOptions()) -> Bool {
        configure(placementKey: placementKey)
        setUser(userId)
        return show(from: presenter, options: options)
    }

    /// Opens the wall, full screen. Main thread only. While the last one is still closing, the new one opens once
    /// that one is gone: ``OfferzyDelegate/offerzyDidClose()`` comes first, then ``OfferzyDelegate/offerzyDidOpen()``.
    ///
    /// - Parameters:
    ///   - presenter: The view controller to present it from. `nil`: the top-most one of the app's active window.
    ///   - options: An offer to open it at, and your own values for postbacks.
    /// - Returns: `false` when nothing opened; ``OfferzyDelegate/offerzyDidFail(_:)`` says why.
    @discardableResult
    public static func show(from presenter: UIViewController? = nil, options: ShowOptions = ShowOptions()) -> Bool {
        Sdk.shared.show(from: presenter, options: options)
    }

    /// Closes the wall if it's open. Any thread.
    @objc public static func close() {
        Sdk.shared.close()
    }

    /// Whether the wall is open. Any thread.
    @objc public static var isShowing: Bool { Sdk.shared.isShowing }

    /// How much the SDK writes to the console (category "Offerzy"). ``OfferzyLogLevel/error`` at first.
    @objc(setLogLevel:)
    public static func setLogLevel(_ level: OfferzyLogLevel) {
        Log.level = level
    }

    // Objective-C has no default arguments.

    @available(swift, obsoleted: 1)
    @objc(openWithPlacementKey:userId:)
    @discardableResult
    public static func objcOpen(placementKey: String, userId: String) -> Bool { open(placementKey: placementKey, userId: userId) }

    @available(swift, obsoleted: 1)
    @objc(openWithPlacementKey:userId:from:)
    @discardableResult
    public static func objcOpen(placementKey: String, userId: String, from presenter: UIViewController?) -> Bool {
        open(placementKey: placementKey, userId: userId, from: presenter)
    }

    @available(swift, obsoleted: 1)
    @objc(openWithPlacementKey:userId:from:options:)
    @discardableResult
    public static func objcOpen(placementKey: String, userId: String, from presenter: UIViewController?, options: ShowOptions) -> Bool {
        open(placementKey: placementKey, userId: userId, from: presenter, options: options)
    }

    @available(swift, obsoleted: 1)
    @objc(show)
    @discardableResult
    public static func objcShow() -> Bool { show() }

    @available(swift, obsoleted: 1)
    @objc(showFrom:)
    @discardableResult
    public static func objcShow(from presenter: UIViewController?) -> Bool { show(from: presenter) }

    @available(swift, obsoleted: 1)
    @objc(showFrom:options:)
    @discardableResult
    public static func objcShow(from presenter: UIViewController?, options: ShowOptions) -> Bool { show(from: presenter, options: options) }

    override private init() {}
}
