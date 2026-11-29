package com.workauto.work_auto.core

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.PowerManager

/**
 * 精准闹钟接收器：
 * 收到 AlarmManager 广播后立即短暂持锁，转交 KeepAliveService 启动打卡编排器。
 */
class AlarmReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != ACTION_TRIGGER_PUNCH) return

        val pm = context.getSystemService(Context.POWER_SERVICE) as PowerManager
        val wakeLock = pm.newWakeLock(
            PowerManager.PARTIAL_WAKE_LOCK,
            "WorkAuto:AlarmReceiverLock",
        )
        wakeLock.acquire(10_000L)

        try {
            val shift = ShiftType.fromString(intent.getStringExtra(AlarmScheduler.EXTRA_SHIFT))
            val slotKey = intent.getStringExtra(AlarmScheduler.EXTRA_SLOT_KEY)
            KeepAliveService.triggerRun(
                context = context.applicationContext,
                shift = shift,
                mode = RunMode.SCHEDULED,
                slotKey = slotKey,
            )
        } finally {
            if (wakeLock.isHeld) wakeLock.release()
        }
    }

    companion object {
        const val ACTION_TRIGGER_PUNCH = "com.workauto.action.ALARM_TRIGGER_PUNCH"
    }
}
