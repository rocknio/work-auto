package com.workauto.work_auto.core

import android.content.Context
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import java.time.LocalDate
import java.time.ZonedDateTime
import java.time.format.DateTimeFormatter
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean

/**
 * 打卡编排总控：
 * - 统一管理亮屏 WakeLock、拉起企业微信、驱动无障碍状态机、自动重试（最多 maxRetryCount 次）；
 * - 结束后释放 WakeLock 恢复自然息屏、记录防雷同历史与执行日志、推送 Server酱通知、重算下一次闹钟。
 */
object PunchOrchestrator {

    private val busy = AtomicBoolean(false)
    private val mainHandler = Handler(Looper.getMainLooper())
    private val ioExecutor = Executors.newSingleThreadExecutor()

    @Volatile
    private var screenWakeLock: PowerManager.WakeLock? = null

    @Volatile
    private var pendingRetryRunnable: Runnable? = null

    fun isBusy(): Boolean = busy.get()

    fun startRun(
        context: Context,
        shift: ShiftType,
        mode: RunMode,
        scheduledSlotKey: String? = null,
    ): Pair<Boolean, String> {
        val appCtx = context.applicationContext
        if (!busy.compareAndSet(false, true)) {
            return false to "已有打卡或演练任务正在运行中"
        }

        val store = WorkAutoStore(appCtx)
        val config = store.getAppConfig()
        val startedAt = System.currentTimeMillis()
        val allSteps = mutableListOf<String>()

        EventBus.emit(
            "run_started",
            mapOf("shift" to shift.name, "mode" to mode.name),
        )

        // 前置校验 1：企业微信是否已安装
        if (!PermissionHelper.isWeComInstalled(appCtx)) {
            val msg = "未检测到企业微信（包名：${config.wecomPackageName}）"
            finalizeRun(
                context = appCtx,
                config = config,
                shift = shift,
                mode = mode,
                scheduledSlotKey = scheduledSlotKey,
                startedAt = startedAt,
                attempts = 1,
                outcome = AttemptOutcome(
                    status = ExecutionStatus.FAILED_WECOM_NOT_INSTALLED,
                    summary = msg,
                    recognizedTexts = emptyList(),
                    steps = listOf(msg),
                    retryable = false,
                ),
            )
            return false to msg
        }

        // 前置校验 2：无障碍服务是否处于运行态
        val a11yService = WeComAccessibilityService.instance
        if (a11yService == null) {
            val msg = "无障碍服务未开启或已被系统回收，请先前往「设置与权限」重新开启"
            finalizeRun(
                context = appCtx,
                config = config,
                shift = shift,
                mode = mode,
                scheduledSlotKey = scheduledSlotKey,
                startedAt = startedAt,
                attempts = 1,
                outcome = AttemptOutcome(
                    status = ExecutionStatus.FAILED_ACCESSIBILITY_OFF,
                    summary = msg,
                    recognizedTexts = emptyList(),
                    steps = listOf(msg),
                    retryable = false,
                ),
            )
            return false to msg
        }

        acquireScreenWakeLock(appCtx)

        val maxAttempts = if (mode == RunMode.DRY_RUN) 1 else (config.maxRetryCount + 1)

        fun executeAttempt(attemptIndex: Int) {
            val service = WeComAccessibilityService.instance
            if (service == null) {
                finalizeRun(
                    context = appCtx,
                    config = config,
                    shift = shift,
                    mode = mode,
                    scheduledSlotKey = scheduledSlotKey,
                    startedAt = startedAt,
                    attempts = attemptIndex,
                    outcome = AttemptOutcome(
                        status = ExecutionStatus.FAILED_ACCESSIBILITY_OFF,
                        summary = "重试第 $attemptIndex 次时无障碍服务已断开",
                        recognizedTexts = emptyList(),
                        steps = allSteps + "无障碍服务已断开",
                        retryable = false,
                    ),
                )
                return
            }

            if (attemptIndex > 1) {
                allSteps.add("--- 开始第 $attemptIndex 次尝试 ---")
                EventBus.emit(
                    "run_step",
                    mapOf("shift" to shift.name, "mode" to mode.name, "step" to "正在进行第 $attemptIndex 次重试…"),
                )
            }

            // 亮屏并拉起企业微信
            WakeUpActivity.launchAndOpenWeCom(appCtx, config.wecomPackageName)

            service.startAttempt(shift = shift, mode = mode, config = config) { outcome ->
                allSteps.addAll(outcome.steps)

                if (outcome.retryable && attemptIndex < maxAttempts && busy.get()) {
                    val delaySec = config.retryDelaySeconds
                    allSteps.add("第 $attemptIndex 次尝试未成功（${outcome.summary}），$delaySec 秒后自动重试")
                    EventBus.emit(
                        "run_step",
                        mapOf(
                            "shift" to shift.name,
                            "mode" to mode.name,
                            "step" to "第 $attemptIndex 次未成功，${delaySec}秒后自动重试",
                        ),
                    )
                    val retryTask = Runnable {
                        pendingRetryRunnable = null
                        executeAttempt(attemptIndex + 1)
                    }
                    pendingRetryRunnable = retryTask
                    mainHandler.postDelayed(retryTask, delaySec * 1000L)
                } else {
                    finalizeRun(
                        context = appCtx,
                        config = config,
                        shift = shift,
                        mode = mode,
                        scheduledSlotKey = scheduledSlotKey,
                        startedAt = startedAt,
                        attempts = attemptIndex,
                        outcome = outcome.copy(steps = allSteps.toList()),
                    )
                }
            }
        }

        executeAttempt(1)
        return true to "已启动${shift.displayName()}${mode.displayName()}"
    }

    fun stopCurrentRun(): Boolean {
        if (!busy.get()) return false
        pendingRetryRunnable?.let { mainHandler.removeCallbacks(it) }
        pendingRetryRunnable = null
        WeComAccessibilityService.instance?.cancelActiveAttempt("已手动停止本次任务")
        releaseScreenWakeLock()
        busy.set(false)
        EventBus.emit("run_finished", mapOf("stopped" to true))
        return true
    }

    private fun finalizeRun(
        context: Context,
        config: AppConfig,
        shift: ShiftType,
        mode: RunMode,
        scheduledSlotKey: String?,
        startedAt: Long,
        attempts: Int,
        outcome: AttemptOutcome,
    ) {
        pendingRetryRunnable?.let { mainHandler.removeCallbacks(it) }
        pendingRetryRunnable = null
        releaseScreenWakeLock()

        val finishedAt = System.currentTimeMillis()
        val store = WorkAutoStore(context)
        val nowZdt = ZonedDateTime.now()

        // 1. 写入执行日志
        val log = ExecutionLog(
            id = "log_$finishedAt",
            timestamp = finishedAt,
            shift = shift,
            mode = mode,
            status = outcome.status,
            summary = outcome.summary,
            recognizedTexts = outcome.recognizedTexts,
            attempts = attempts,
            durationMs = (finishedAt - startedAt).coerceAtLeast(0L),
            steps = outcome.steps,
        )
        store.appendExecutionLog(log)

        // 2. 如果是正式定时/手动打卡且成功或跳过，记录到防雷同历史
        if (mode != RunMode.DRY_RUN &&
            (outcome.status == ExecutionStatus.SUCCESS || outcome.status == ExecutionStatus.SKIPPED_ALREADY_PUNCHED)
        ) {
            store.recordPunchHistory(
                PunchHistoryEntry(
                    date = LocalDate.now().toString(),
                    shift = shift,
                    minuteOfDay = nowZdt.hour * 60 + nowZdt.minute,
                    secondOfMinute = nowZdt.second,
                    status = outcome.status,
                    recordedAt = finishedAt,
                ),
            )
        }

        // 3. 定时任务执行后立即推进到下一班次（排除刚刚触发的 slotKey，防止同一窗口内重复触发）
        val nextTask = if (mode == RunMode.SCHEDULED) {
            val exclude = if (!scheduledSlotKey.isNullOrBlank()) {
                setOf(scheduledSlotKey)
            } else {
                setOf("${LocalDate.now()}:${shift.name}")
            }
            AlarmScheduler.reschedule(context, forceReroll = false, excludeSlotKeys = exclude)
        } else {
            store.getScheduledTask()
        }

        busy.set(false)
        KeepAliveService.syncState(context)
        EventBus.emit("run_finished", log.toMap())

        // 4. 按配置异步发送 Server酱（经典版）微信通知（演练模式不打扰微信）
        if (mode != RunMode.DRY_RUN && config.serverChanSendKey.isNotBlank()) {
            val shouldPush = if (outcome.status.isPositive()) config.notifyOnSuccess else config.notifyOnFailure
            if (shouldPush) {
                ioExecutor.execute {
                    val timeLabel = nowZdt.format(DateTimeFormatter.ofPattern("HH:mm:ss"))
                    val icon = when (outcome.status) {
                        ExecutionStatus.SUCCESS -> "✅"
                        ExecutionStatus.SKIPPED_ALREADY_PUNCHED -> "ℹ️"
                        ExecutionStatus.ABORTED_EARLY_LEAVE,
                        ExecutionStatus.ABORTED_OUTSIDE_RANGE -> "⚠️"
                        else -> "❌"
                    }
                    val title = "$icon ${shift.displayName()}${outcome.status.displayName()} $timeLabel"
                    val desp = buildString {
                        appendLine("- **班次**：${shift.displayName()}（${mode.displayName()}）")
                        appendLine("- **状态**：${outcome.status.displayName()}")
                        appendLine("- **时间**：${nowZdt.format(DateTimeFormatter.ofPattern("yyyy-MM-dd HH:mm:ss"))}")
                        appendLine("- **摘要**：${outcome.summary}")
                        appendLine("- **尝试次数**：$attempts 次（耗时 ${(finishedAt - startedAt) / 1000.0} 秒）")
                        if (outcome.recognizedTexts.isNotEmpty()) {
                            appendLine("- **页面识别文案**：${outcome.recognizedTexts.take(10).joinToString(" | ")}")
                        }
                        appendLine("- **下次预计打卡**：${ScheduleEngine.formatTaskDisplay(nextTask)}")
                    }
                    ServerChanNotifier.send(config.serverChanSendKey, title, desp)
                }
            }
        }
    }

    @Suppress("DEPRECATION")
    private fun acquireScreenWakeLock(context: Context) {
        releaseScreenWakeLock()
        val pm = context.getSystemService(Context.POWER_SERVICE) as PowerManager
        val lock = pm.newWakeLock(
            PowerManager.SCREEN_BRIGHT_WAKE_LOCK or PowerManager.ACQUIRE_CAUSES_WAKEUP,
            "WorkAuto:PunchScreenWakeLock",
        )
        lock.setReferenceCounted(false)
        // 最多持有 150 秒作为安全兜底，任务结束时立即提前释放
        lock.acquire(150_000L)
        screenWakeLock = lock
    }

    private fun releaseScreenWakeLock() {
        val lock = screenWakeLock ?: return
        screenWakeLock = null
        runCatching {
            if (lock.isHeld) lock.release()
        }
    }
}
