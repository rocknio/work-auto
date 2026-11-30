package com.workauto.work_auto.core

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import com.workauto.work_auto.MainActivity
import com.workauto.work_auto.R

/**
 * 前台常驻保活服务：
 * 1. 保持常驻通知栏显示下一次打卡倒计时时间，降低国产 ROM 杀后台概率；
 * 2. 接收来自 AlarmReceiver 的触发命令，安全在后台拉起 PunchOrchestrator。
 */
class KeepAliveService : Service() {

    override fun onCreate() {
        super.onCreate()
        ensureChannel()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val action = intent?.action ?: ACTION_SYNC
        val store = WorkAutoStore(this)
        val config = store.getAppConfig()

        when (action) {
            ACTION_TRIGGER_PUNCH -> {
                val shift = ShiftType.fromString(intent?.getStringExtra(AlarmScheduler.EXTRA_SHIFT))
                val mode = RunMode.fromString(intent?.getStringExtra(EXTRA_RUN_MODE))
                val slotKey = intent?.getStringExtra(AlarmScheduler.EXTRA_SLOT_KEY)
                promoteForeground("正在执行${shift.displayName()}打卡（${mode.displayName()}）…")
                PunchOrchestrator.startRun(
                    context = applicationContext,
                    shift = shift,
                    mode = mode,
                    scheduledSlotKey = slotKey,
                )
                return START_STICKY
            }
            ACTION_STOP -> {
                stopForeground(STOP_FOREGROUND_REMOVE)
                stopSelf()
                return START_NOT_STICKY
            }
            else -> {
                if (!config.keepAliveEnabled && !PunchOrchestrator.isBusy()) {
                    stopForeground(STOP_FOREGROUND_REMOVE)
                    stopSelf()
                    return START_NOT_STICKY
                }
                val nextTask = store.getScheduledTask()
                val text = if (!config.enabled) {
                    "自动打卡已暂停"
                } else {
                    "下次打卡：${ScheduleEngine.formatTaskDisplay(nextTask)}"
                }
                promoteForeground(text)
                return START_STICKY
            }
        }
    }

    private fun promoteForeground(contentText: String) {
        val notification = buildNotification(contentText)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            startForeground(
                NOTIFICATION_ID,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE,
            )
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }
    }

    private fun buildNotification(contentText: String): Notification {
        val openIntent = PendingIntent.getActivity(
            this,
            0,
            Intent(this, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val accessibilityOk = PermissionHelper.isAccessibilityServiceEnabled(this)
        val title = if (accessibilityOk) "WorkAuto 守护运行中" else "WorkAuto ⚠️ 无障碍服务未开启"

        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_stat_workauto)
            .setColor(0xFF1D6FE2.toInt())
            .setContentTitle(title)
            .setContentText(contentText)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setContentIntent(openIntent)
            .build()
    }

    private fun ensureChannel() {
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val channel = NotificationChannel(
            CHANNEL_ID,
            "WorkAuto 打卡保活服务",
            NotificationManager.IMPORTANCE_LOW,
        ).apply {
            description = "显示下次自动打卡时间并保障定时任务在后台稳定触发"
            setShowBadge(false)
        }
        nm.createNotificationChannel(channel)
    }

    override fun onBind(intent: Intent?): IBinder? = null

    companion object {
        const val CHANNEL_ID = "workauto_keepalive"
        const val NOTIFICATION_ID = 10086
        const val ACTION_SYNC = "com.workauto.action.SYNC"
        const val ACTION_STOP = "com.workauto.action.STOP"
        const val ACTION_TRIGGER_PUNCH = "com.workauto.action.TRIGGER_PUNCH"
        const val EXTRA_RUN_MODE = "extra_run_mode"

        fun syncState(context: Context) {
            val appCtx = context.applicationContext
            val config = WorkAutoStore(appCtx).getAppConfig()
            val intent = Intent(appCtx, KeepAliveService::class.java)
            if (config.keepAliveEnabled || PunchOrchestrator.isBusy()) {
                intent.action = ACTION_SYNC
                runCatching { ContextCompat.startForegroundService(appCtx, intent) }
            } else {
                intent.action = ACTION_STOP
                runCatching { appCtx.stopService(intent) }
            }
        }

        fun triggerRun(
            context: Context,
            shift: ShiftType,
            mode: RunMode,
            slotKey: String? = null,
        ) {
            val appCtx = context.applicationContext
            val intent = Intent(appCtx, KeepAliveService::class.java).apply {
                action = ACTION_TRIGGER_PUNCH
                putExtra(AlarmScheduler.EXTRA_SHIFT, shift.name)
                putExtra(EXTRA_RUN_MODE, mode.name)
                if (slotKey != null) putExtra(AlarmScheduler.EXTRA_SLOT_KEY, slotKey)
            }
            runCatching { ContextCompat.startForegroundService(appCtx, intent) }
        }
    }
}
