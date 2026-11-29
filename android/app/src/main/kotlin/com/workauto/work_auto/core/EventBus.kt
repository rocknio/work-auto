package com.workauto.work_auto.core

import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.EventChannel

/**
 * 原生到 Flutter 的轻量级实时事件总线（状态刷新、演练步骤实时流）。
 */
object EventBus {
    private val mainHandler = Handler(Looper.getMainLooper())
    @Volatile
    private var sink: EventChannel.EventSink? = null

    fun attach(eventSink: EventChannel.EventSink?) {
        sink = eventSink
    }

    fun emit(type: String, payload: Any? = null) {
        val current = sink ?: return
        val map = hashMapOf<String, Any?>(
            "type" to type,
            "timestamp" to System.currentTimeMillis(),
            "payload" to payload,
        )
        mainHandler.post {
            runCatching { current.success(map) }
        }
    }
}
