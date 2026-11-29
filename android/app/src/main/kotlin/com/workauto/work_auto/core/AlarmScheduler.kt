package com.workauto.work_auto.core

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import com.workauto.work_auto.MainActivity
import java.time.ZonedDateTime

/**
 * 精准闹钟调度器：
 * 负责计算下一次任务、注册/取消 AlarmManager 精准闹钟，并同步更新前台保活服务通知文案。
 */
object AlarmScheduler {

    private const val REQUEST_CODE_PUNCH_ALARM = 202601
    const val EXTRA_SHIFT = "extra_shift"
    const val EXTRA_DATE = "extra_date"
    const val EXTRA_SLOT_KEY = "extra_slot_key"

    fun reschedule(
        context: Context,
        forceReroll: Boolean = false,
        excludeSlotKeys: Set<String> = emptySet(),
        emitEvent: Boolean = true,
    ): ScheduledTask? {
        val appContext = context.applicationContext
        val store = WorkAutoStore(appContext)
        val config = store.getAppConfig()
        val calendar = store.getCalendarConfig()
        val existing = store.getScheduledTask()

        val nextTask = ScheduleEngine.computeNextTask(
            now = ZonedDateTime.now(),
            config = config,
            calendar = calendar,
            existingTask = existing,
            recentHistoryProvider = { shift ->
                store.getRecentMinutesForShift(shift, config.antiRepeatWindowSize)
            },
            forceReroll = forceReroll,
            excludeSlotKeys = excludeSlotKeys,
        )

        val changed = nextTask != existing
        if (changed) {
            store.saveScheduledTask(nextTask)
        }

        if (nextTask == null) {
            cancelAlarm(appContext)
        } else {
            registerExactAlarm(appContext, nextTask)
        }

        KeepAliveService.syncState(appContext)
        if (emitEvent && (changed || forceReroll)) {
            EventBus.emit("schedule_updated", nextTask?.toMap())
        }
        return nextTask
    }

    fun cancelAlarm(context: Context) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = Intent(context, AlarmReceiver::class.java)
        val pending = PendingIntent.getBroadcast(
            context,
            REQUEST_CODE_PUNCH_ALARM,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        alarmManager.cancel(pending)
    }

    private fun registerExactAlarm(context: Context, task: ScheduledTask) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = Intent(context, AlarmReceiver::class.java).apply {
            action = AlarmReceiver.ACTION_TRIGGER_PUNCH
            putExtra(EXTRA_SHIFT, task.shift.name)
            putExtra(EXTRA_DATE, task.date)
            putExtra(EXTRA_SLOT_KEY, task.slotKey())
        }
        val triggerIntent = PendingIntent.getBroadcast(
            context,
            REQUEST_CODE_PUNCH_ALARM,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val showIntent = PendingIntent.getActivity(
            context,
            REQUEST_CODE_PUNCH_ALARM + 1,
            Intent(context, MainActivity::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val canUseExact = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            alarmManager.canScheduleExactAlarms()
        } else {
            true
        }

        try {
            if (canUseExact) {
                // 使用 setAlarmClock 在国产 ROM Doze 深度休眠下唤醒优先级最高
                val clockInfo = AlarmManager.AlarmClockInfo(task.triggerEpochMillis, showIntent)
                alarmManager.setAlarmClock(clockInfo, triggerIntent)
            } else {
                alarmManager.setAndAllowWhileIdle(
                    AlarmManager.RTC_WAKEUP,
                    task.triggerEpochMillis,
                    triggerIntent,
                )
            }
        } catch (_: SecurityException) {
            alarmManager.setAndAllowWhileIdle(
                AlarmManager.RTC_WAKEUP,
                task.triggerEpochMillis,
                triggerIntent,
            )
        }
    }
}
