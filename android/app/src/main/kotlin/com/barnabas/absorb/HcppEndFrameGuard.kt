package com.barnabas.absorb

import android.os.Build
import android.view.SurfaceControl
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.FlutterJNI
import io.flutter.embedding.engine.FlutterOverlaySurface
import io.flutter.embedding.engine.mutatorsstack.FlutterMutatorsStack
import io.flutter.plugin.platform.PlatformViewsController2

/**
 * Flutter 3.47's HCPP PlatformViewsController2.onEndFrame() dereferences
 * flutterView without checking whether the view detached while the posted
 * end-of-frame task was still queued. The Java NPE becomes a JNI exception in
 * FlutterJNI.endFrame2() and native throws SIGABRT via CheckException.
 *
 * Flutter 3.50+ added the null guard upstream; until the toolchain moves there,
 * this proxy delegates to the real controller and contains only the detach-race
 * failure so the next attached view keeps working.
 */
internal object HcppEndFrameGuard {
    fun install(engine: FlutterEngine) {
        if (Build.VERSION.SDK_INT < 34) return
        try {
            val jniField = FlutterEngine::class.java.getDeclaredField("flutterJNI")
            jniField.isAccessible = true
            val jni = jniField.get(engine) as FlutterJNI
            jni.setPlatformViewsController2(Guard(engine.platformViewsController2))
        } catch (_: Throwable) {
            // Best effort: newer engines guard this themselves.
        }
    }

    private class Guard(
        private val real: PlatformViewsController2,
    ) : PlatformViewsController2() {
        override fun createTransaction(): SurfaceControl.Transaction = real.createTransaction()

        override fun swapTransactions() {
            real.swapTransactions()
        }

        override fun applyTransactions() {
            real.applyTransactions()
        }

        override fun onEndFrame() {
            try {
                real.onEndFrame()
            } catch (_: RuntimeException) {
                // The FlutterView detached after the frame was posted; drop it.
            }
        }

        override fun createOverlaySurface(): FlutterOverlaySurface = real.createOverlaySurface()

        override fun destroyOverlaySurface() {
            real.destroyOverlaySurface()
        }

        override fun showOverlaySurface() {
            real.showOverlaySurface()
        }

        override fun hideOverlaySurface() {
            real.hideOverlaySurface()
        }

        override fun onDisplayPlatformView(
            viewId: Int,
            x: Int,
            y: Int,
            width: Int,
            height: Int,
            viewWidth: Int,
            viewHeight: Int,
            mutatorsStack: FlutterMutatorsStack,
        ) {
            real.onDisplayPlatformView(
                viewId, x, y, width, height, viewWidth, viewHeight, mutatorsStack,
            )
        }

        override fun hidePlatformView(viewId: Int) {
            real.hidePlatformView(viewId)
        }
    }
}
