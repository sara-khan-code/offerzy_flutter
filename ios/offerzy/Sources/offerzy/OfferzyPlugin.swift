import Flutter
import UIKit

/// The Offerzy iOS SDK (copied into OfferzySDK/ by scripts/vendor-ios-sdk.sh), for Dart.
public class OfferzyPlugin: NSObject, FlutterPlugin, OfferzyHostApi, OfferzyDelegate {
  private let events = WallEvents()

  public static func register(with registrar: FlutterPluginRegistrar) {
    let instance = OfferzyPlugin()
    OfferzyHostApiSetup.setUp(binaryMessenger: registrar.messenger(), api: instance)
    WallEventsStreamHandler.register(with: registrar.messenger(), streamHandler: instance.events)
    // The SDK holds its delegate weakly; Flutter keeps the plugin for as long as the engine runs.
    registrar.publish(instance)
    Offerzy.delegate = instance
  }

  func configure(placementKey: String) throws {
    Offerzy.configure(placementKey: placementKey)
  }

  func setUser(userId: String?) throws {
    Offerzy.setUser(userId)
  }

  /// A plain async function runs off the main thread, whoever calls it: the SDK's show needs the main one.
  func show(options: ShowOptionsMessage) async throws -> Bool {
    let showOptions = ShowOptions(
      offerId: options.offerId, sub1: options.sub1, sub2: options.sub2, sub3: options.sub3, sub4: options.sub4, sub5: options.sub5
    )
    return await MainActor.run { Offerzy.show(options: showOptions) }
  }

  func close() throws {
    Offerzy.close()
  }

  func isShowing() throws -> Bool {
    Offerzy.isShowing
  }

  func setLogLevel(level: String) throws {
    switch level {
    case "none": Offerzy.setLogLevel(.none)
    case "info": Offerzy.setLogLevel(.info)
    case "debug": Offerzy.setLogLevel(.debug)
    default: Offerzy.setLogLevel(.error)
    }
  }

  func nativeVersion() throws -> String {
    Offerzy.version
  }

  /// Only in a debug build: the SDK is compiled into this module, so its wall address can be set directly.
  func debugUseWall(origin: String) throws {
    #if DEBUG
    OfferzyDebug.useWall(origin)
    #endif
  }

  // MARK: What the wall does, to Dart as one stream, in order

  public func offerzyDidOpen() {
    events.send(WallEventMessage(type: "opened"))
  }

  public func offerzyDidClose() {
    events.send(WallEventMessage(type: "closed"))
  }

  public func offerzyDidReward(_ reward: OfferzyReward) {
    events.send(WallEventMessage(type: "reward", amount: reward.amount, currency: reward.currency, offerName: reward.offerName))
  }

  public func offerzyDidFail(_ error: OfferzyError) {
    events.send(WallEventMessage(type: "error", code: error.codeName, message: error.message, retryable: error.isRetryable))
  }
}

/// The event stream's native end: what Dart is listening with, while it is.
private final class WallEvents: WallEventsStreamHandler {
  private var sink: PigeonEventSink<WallEventMessage>?

  override func onListen(withArguments arguments: Any?, sink: PigeonEventSink<WallEventMessage>) {
    self.sink = sink
  }

  override func onCancel(withArguments arguments: Any?) {
    sink = nil
  }

  /// The SDK calls its delegate on the main thread, as the sink needs.
  func send(_ event: WallEventMessage) {
    sink?.success(event)
  }
}
