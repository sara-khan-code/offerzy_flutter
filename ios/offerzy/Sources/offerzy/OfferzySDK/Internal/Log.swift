import Foundation
import os

/// The console, up to the level the app asked for. Never user ids or whole links.
enum Log {
    private static let logger = Logger(subsystem: "io.offerzy.sdk", category: "Offerzy")
    private static let lock = NSLock()
    private static var current = OfferzyLogLevel.error

    static var level: OfferzyLogLevel {
        get { lock.lock(); defer { lock.unlock() }; return current }
        set { lock.lock(); current = newValue; lock.unlock() }
    }

    static func error(_ message: String) {
        if level >= .error { logger.error("\(message, privacy: .public)") }
    }

    static func info(_ message: String) {
        if level >= .info { logger.info("\(message, privacy: .public)") }
    }

    static func debug(_ message: String) {
        if level >= .debug { logger.debug("\(message, privacy: .public)") }
    }
}
