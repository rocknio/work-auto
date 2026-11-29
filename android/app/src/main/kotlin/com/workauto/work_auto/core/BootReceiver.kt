package com.workauto.work_auto.core

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import java.time.ZonedDateTime
import java.time.format.DateTimeFormatter
import java.util.concurrent.Executors

/**
 * 开机与系统时间变更自恢复接收器：
 * 1. 自动重新注册下一次精准闹钟并拉起前台保活服务；
 * 2. 开机后自动检测无障碍服务是否仍处于开启状态，并通过 Server酱 推送重启提醒。
 */
class BootReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.action ?: return
        val appCtx = context.applicationContext
        val nextTask = AlarmScheduler.reschedule(appCtx)

        if (action == Intent.ACTION_BOOT_COMPLETED) {
            val store = WorkAutoStore(appCtx)
            val config = store.getAppConfig()
            if (config.notifyOnBoot && config.serverChanSendKey.isNotBlank()) {
                val pendingResult = goAsync()
                executor.execute {
                    try {
                        // 等待 4 秒让系统完成无障碍服务自动绑定
                        Thread.sleep(4_000L)
                        val a11yOk = PermissionHelper.isAccessibilityServiceEnabled(appCtx)
                        val nowStr = ZonedDateTime.now().format(DateTimeFormatter.ofPattern("yyyy-MM-dd HH:mm:ss"))
                        val title = if (a11yOk) {
                            "🔄 备用机已重启（服务正常）"
                        } else {
                            "⚠️ 备用机已重启，请重开无障碍"
                        }
                        val desp = buildString {
                            appendLine("- **事件**：备用机已完成重启并自动恢复打卡闹钟")
                            appendLine("- **重启恢复时间**：$nowStr")
                            appendLine("- **无障碍服务状态**：${if (a11yOk) "✅ 已开启" else "❌ 未开启（重启后被系统关闭，请尽快重新开启！）"}")
                            appendLine("- **下次预计打卡**：${ScheduleEngine.formatTaskDisplay(nextTask)}")
                        }
                        ServerChanNotifier.send(config.serverChanSendKey, title, desp)
                    } catch (_: Throwable) {
                    } finally {
                        pendingResult.finish()
                    }
                }
            }
        }
    }

    companion object {
        private val executor = Executors.newSingleThreadExecutor()
    }
}
