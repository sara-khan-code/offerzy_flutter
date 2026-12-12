package io.offerzy.flutter

import android.app.Activity
import android.content.Context
import android.content.pm.ApplicationInfo
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.offerzy.LogLevel
import io.offerzy.Offerzy
import io.offerzy.OfferzyError
import io.offerzy.OfferzyListener
import io.offerzy.OfferzyReward
import io.offerzy.ShowOptions

/** The Offerzy Android SDK (io.offerzy:offerwall), for Dart. */
class OfferzyPlugin : FlutterPlugin, ActivityAware, OfferzyHostApi {
  private var context: Context? = null
  private var activity: Activity? = null
  private var sink: PigeonEventSink<WallEventMessage>? = null

  /** Everything the wall does, to Dart as one stream, in order. */
  private val listener = object : OfferzyListener {
    override fun onOpened() = emit(WallEventMessage(type = "opened"))

    override fun onClosed() = emit(WallEventMessage(type = "closed"))

    override fun onReward(reward: OfferzyReward) =
      emit(WallEventMessage(type = "reward", amount = reward.amount, currency = reward.currency, offerName = reward.offerName))

    override fun onError(error: OfferzyError) =
      emit(WallEventMessage(type = "error", code = error.code.name, message = error.message, retryable = error.isRetryable))
  }

  private val events = object : WallEventsStreamHandler() {
    override fun onListen(p0: Any?, sink: PigeonEventSink<WallEventMessage>) {
      this@OfferzyPlugin.sink = sink
    }

    override fun onCancel(p0: Any?) {
      sink = null
    }
  }

  override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
    context = binding.applicationContext
    OfferzyHostApi.setUp(binding.binaryMessenger, this)
    WallEventsStreamHandler.register(binding.binaryMessenger, events)
    Offerzy.setListener(listener)
  }

  override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
    // Only this engine's own listener: another engine (an add-to-app host) may have set its own since.
    Offerzy.removeListener(listener)
    OfferzyHostApi.setUp(binding.binaryMessenger, null)
    sink = null
    context = null
  }

  override fun onAttachedToActivity(binding: ActivityPluginBinding) {
    activity = binding.activity
  }

  override fun onDetachedFromActivityForConfigChanges() {
    activity = null
  }

  override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {
    activity = binding.activity
  }

  override fun onDetachedFromActivity() {
    activity = null
  }

  override fun configure(placementKey: String) {
    Offerzy.configure(context ?: return, placementKey)
  }

  override fun setUser(userId: String?) {
    Offerzy.setUser(userId)
  }

  /** On the main thread: Pigeon runs it there. */
  override suspend fun show(options: ShowOptionsMessage): Boolean {
    val host = activity
    if (host == null) {
      // The SDK can't say this itself: it needs an activity to be asked at all.
      emit(WallEventMessage(type = "error", code = "NO_ACTIVITY", message = "No activity is on screen to show the wall from.", retryable = true))
      return false
    }
    return Offerzy.show(host, ShowOptions(options.offerId, options.sub1, options.sub2, options.sub3, options.sub4, options.sub5))
  }

  override fun close() {
    Offerzy.close()
  }

  override fun isShowing(): Boolean = Offerzy.isShowing

  override fun setLogLevel(level: String) {
    Offerzy.setLogLevel(
      when (level) {
        "none" -> LogLevel.NONE
        "info" -> LogLevel.INFO
        "debug" -> LogLevel.DEBUG
        else -> LogLevel.ERROR
      },
    )
  }

  override fun nativeVersion(): String = Offerzy.VERSION

  /** Only in an app built for debugging: the SDK's wall address, set through its internal class. */
  override fun debugUseWall(origin: String) {
    val app = context ?: return
    if (app.applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE == 0) return
    val wall = Class.forName("io.offerzy.internal.WallUrl")
    wall.getMethod("setOrigin", String::class.java).invoke(wall.getField("INSTANCE").get(null), origin.trimEnd('/'))
  }

  private fun emit(event: WallEventMessage) {
    // The SDK calls its listener on the main thread, as the sink needs.
    sink?.success(event)
  }
}
