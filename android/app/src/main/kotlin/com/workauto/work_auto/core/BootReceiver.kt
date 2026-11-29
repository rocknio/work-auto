package com.workauto.work_auto.core

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.UserManager
import android.provider.Settings
import com.workauto.work_auto.MainActivity
import java.time.ZonedDateTime
import java.time.format.DateTimeFormatter
import java.util.concurrent.Executors

/**
 * 开机自启与系统时间变更自恢复接收器：
 * 1. Direct-Boot 安全：未解锁前不读取加密存储，待解锁或 BOOT_COMPLETED 后统一恢复；
 * 2. 基于系统 BOOT_COUNT 对同一次开机的多条广播（BOOT_COMPLETED / QUICKBOOT / USER_UNLOCKED）做去重；
 * 3. 按用户开关决定是否自动恢复保活服务与精准闹钟、是否自动拉起主界面，并推送重启无障碍状态提醒。
 */
class BootReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.action ?: return
        val appCtx = context.applicationContext
        val userManager = appCtx.getSystemService(Context.USER_SERVICE) as? UserManager
        val isUserUnlocked = userManager?.isUserUnlocked ?: true

        if (!isUserUnlocked) {
            return
        }

        val store = WorkAutoStore(appCtx)
        val config = store.getAppConfig()
        val currentBootCount = readBootCount(appCtx)
        val decision = BootPolicy.evaluate(
            action = action,
            userUnlocked = isUserUnlocked,
            autoStartOnBoot = config.autoStartOnBoot,
            launchAppOnBoot = config.launchAppOnBoot,
            notifyOnBoot = config.notifyOnBoot,
            hasSendKey = config.serverChanSendKey.isNotBlank(),
            currentBootCount = currentBootCount,
            lastHandledBootCount = store.getLastHandledBootCount(),
        )

        if (!decision.shouldReschedule) {
            return
        }

        val nextTask = AlarmScheduler.reschedule(appCtx)

        if (decision.shouldRecordBootHandled) {
            store.recordBootRecovery(currentBootCount, System.currentTimeMillis())
        }

        if (decision.shouldLaunchUi) {
            launchMainActivity(appCtx)
        }

        if (decision.shouldSendBootNotification) {
            val pendingResult = goAsync()
            executor.execute {
                try {
                    // 等待 4 秒让系统完成无障碍服务自动绑定
                    Thread.sleep(4_000L)
                    val a11yOk = PermissionHelper.isAccessibilityServiceEnabled(appCtx)
                    val nowStr = ZonedDateTime.now()
                        .format(DateTimeFormatter.ofPattern("yyyy-MM-dd HH:mm:ss"))
                    val title = if (a11yOk) {
                        "🔄 备用机已重启（服务正常）"
                    } else {
                        "⚠️ 备用机已重启，请重开无障碍"
                    }
                    val desp = buildString {
                        appendLine("- **事件**：备用机已完成重启并自动恢复打卡闹钟与保活服务")
                        appendLine("- **重启恢复时间**：$nowStr")
                        if (decision.shouldLaunchUi) {
                            appendLine("- **开机拉起主界面**：已尝试自动打开 WorkAuto")
                        }
                        appendLine(
                            "- **无障碍服务状态**：${if (a11yOk) "✅ 已开启" else "❌ 未开启（重启后被系统关闭，请尽快重新开启！）"}",
                        )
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

    private fun readBootCount(context: Context): Int {
        return runCatching {
            Settings.Global.getInt(context.contentResolver, Settings.Global.BOOT_COUNT, -1)
        }.getOrDefault(-1)
    }

    private fun launchMainActivity(context: Context) {
        val launchIntent = Intent(context, MainActivity::class.java).apply {
            addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP,
            )
            putExtra(EXTRA_LAUNCHED_ON_BOOT, true)
        }
        runCatching { context.startActivity(launchIntent) }
    }

    companion object {
        const val EXTRA_LAUNCHED_ON_BOOT = "extra_launched_on_boot"
        private val executor = Executors.newSingleThreadExecutor()
    }
}
