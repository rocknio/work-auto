package com.workauto.work_auto.core

import android.accessibilityservice.AccessibilityService
import android.accessibilityservice.GestureDescription
import android.graphics.Path
import android.graphics.Rect
import android.os.Handler
import android.os.Looper
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo
import java.time.LocalTime
import java.time.format.DateTimeFormatter
import kotlin.random.Random

data class AttemptOutcome(
    val status: ExecutionStatus,
    val summary: String,
    val recognizedTexts: List<String>,
    val steps: List<String>,
    val retryable: Boolean,
)

/**
 * 企业微信无障碍自动化服务：
 * - 实现完整的有限状态机（等待启动 → 上班自动打卡缓冲 → 进工作台 → 滑动找打卡 → 等定位 → 防呆核验/点击 → 结果确认 → 回桌面）
 * - 支持 Dry-Run 演练模式：完整走一遍路径并采集识别到的页面文案和判定结论，绝不真正点击打卡按钮。
 */
class WeComAccessibilityService : AccessibilityService() {

    private enum class Phase {
        IDLE,
        WAIT_WECOM_FOREGROUND,
        WAIT_MORNING_AUTO_PUNCH,
        NAVIGATE_TO_WORKBENCH,
        FIND_AND_OPEN_PUNCH_ENTRY,
        WAIT_PUNCH_PAGE_AND_ACT,
        VERIFY_AFTER_CLICK,
        CLEANUP_AND_FINISH,
    }

    private data class ActiveAttempt(
        val shift: ShiftType,
        val mode: RunMode,
        val config: AppConfig,
        val onComplete: (AttemptOutcome) -> Unit,
        var phase: Phase = Phase.WAIT_WECOM_FOREGROUND,
        var phaseEnteredAt: Long = System.currentTimeMillis(),
        var scrollCount: Int = 0,
        var lastScrollAt: Long = 0L,
        var clickedLabel: String? = null,
        var lastTexts: List<String> = emptyList(),
        val steps: MutableList<String> = mutableListOf(),
    )

    private val handler = Handler(Looper.getMainLooper())
    private var activeAttempt: ActiveAttempt? = null
    private val timeFmt = DateTimeFormatter.ofPattern("HH:mm:ss")

    private val tickRunnable = object : Runnable {
        override fun run() {
            val attempt = activeAttempt ?: return
            try {
                processTick(attempt)
            } catch (e: Throwable) {
                addStep(attempt, "状态机异常：${e.message}")
                finishAttempt(
                    attempt = attempt,
                    status = ExecutionStatus.FAILED_UNKNOWN,
                    summary = "自动化执行异常：${e.message}",
                    retryable = true,
                )
                return
            }
            if (activeAttempt === attempt) {
                handler.postDelayed(this, POLL_INTERVAL_MS)
            }
        }
    }

    override fun onServiceConnected() {
        super.onServiceConnected()
        instance = this
        KeepAliveService.syncState(applicationContext)
        EventBus.emit("accessibility_state", mapOf("enabled" to true))
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        // 状态机由固定节拍轮询驱动，避免频繁窗口刷新引发重复点击；此处无需额外阻塞操作
    }

    override fun onInterrupt() {
        cancelActiveAttempt("无障碍服务被系统中断")
    }

    override fun onDestroy() {
        cancelActiveAttempt("无障碍服务已停止")
        if (instance === this) {
            instance = null
        }
        KeepAliveService.syncState(applicationContext)
        EventBus.emit("accessibility_state", mapOf("enabled" to false))
        super.onDestroy()
    }

    fun startAttempt(
        shift: ShiftType,
        mode: RunMode,
        config: AppConfig,
        onComplete: (AttemptOutcome) -> Unit,
    ) {
        handler.post {
            cancelActiveAttemptInternal()
            val attempt = ActiveAttempt(
                shift = shift,
                mode = mode,
                config = config,
                onComplete = onComplete,
            )
            addStep(attempt, "启动${shift.displayName()}流程（${mode.displayName()}），等待企业微信进入前台")
            activeAttempt = attempt
            handler.postDelayed(tickRunnable, 500L)
        }
    }

    fun cancelActiveAttempt(reason: String = "用户手动中止") {
        handler.post {
            val current = activeAttempt ?: return@post
            addStep(current, reason)
            finishAttempt(
                attempt = current,
                status = ExecutionStatus.FAILED_UNKNOWN,
                summary = reason,
                retryable = false,
            )
        }
    }

    private fun cancelActiveAttemptInternal() {
        handler.removeCallbacks(tickRunnable)
        activeAttempt = null
    }

    private fun processTick(attempt: ActiveAttempt) {
        val now = System.currentTimeMillis()
        val elapsedInPhase = now - attempt.phaseEnteredAt
        val root = rootInActiveWindow
        val currentPkg = root?.packageName?.toString().orEmpty()

        val allTexts = if (root != null) collectVisibleTexts(root) else emptyList()
        if (allTexts.isNotEmpty()) {
            attempt.lastTexts = allTexts
        }

        // 先尝试关闭常见非阻断弹窗（如企业微信升级提醒/稍后再说），严禁关闭早退弹窗
        if (root != null && currentPkg == attempt.config.wecomPackageName) {
            if (!PunchPageAnalyzer.hasEarlyLeaveConfirmDialog(allTexts)) {
                dismissHarmlessPopups(root, attempt)
            }
        }

        when (attempt.phase) {
            Phase.IDLE -> Unit

            Phase.WAIT_WECOM_FOREGROUND -> {
                if (currentPkg == attempt.config.wecomPackageName) {
                    addStep(attempt, "企业微信已进入前台")
                    if (attempt.shift == ShiftType.MORNING && attempt.mode != RunMode.DRY_RUN) {
                        enterPhase(
                            attempt,
                            Phase.WAIT_MORNING_AUTO_PUNCH,
                            "等待 ${attempt.config.morningAutoWaitSeconds} 秒让企业微信触发自动/极速打卡",
                        )
                    } else {
                        enterPhase(attempt, Phase.NAVIGATE_TO_WORKBENCH, "准备进入「工作台」")
                    }
                } else if (elapsedInPhase > 14_000L) {
                    finishAttempt(
                        attempt = attempt,
                        status = ExecutionStatus.FAILED_TIMEOUT,
                        summary = "等待企业微信启动超时（当前前台包名：${currentPkg.ifBlank { "未知" }}）",
                        retryable = true,
                    )
                }
            }

            Phase.WAIT_MORNING_AUTO_PUNCH -> {
                val waitMs = attempt.config.morningAutoWaitSeconds * 1000L
                if (elapsedInPhase >= waitMs) {
                    enterPhase(attempt, Phase.NAVIGATE_TO_WORKBENCH, "自动打卡等待结束，进入「工作台 → 打卡」核验结果")
                }
            }

            Phase.NAVIGATE_TO_WORKBENCH -> {
                if (root == null) {
                    if (elapsedInPhase > 10_000L) {
                        finishAttempt(attempt, ExecutionStatus.FAILED_TIMEOUT, "无法获取企业微信窗口内容", true)
                    }
                    return
                }

                // 如果本来就已经停留在“打卡”页，直接跳过导航
                if (PunchPageAnalyzer.isOnPunchPage(allTexts)) {
                    enterPhase(attempt, Phase.WAIT_PUNCH_PAGE_AND_ACT, "当前已在打卡页面，开始解析页面状态")
                    return
                }

                // 如果已经在工作台内直接看到了“打卡”图标，直接进入找入口阶段
                if (findNodeByText(root, listOf("打卡"), exactFirst = true) != null &&
                    allTexts.any { it.contains("工作台") || it.contains("汇报") || it.contains("审批") }
                ) {
                    enterPhase(attempt, Phase.FIND_AND_OPEN_PUNCH_ENTRY, "当前已在工作台，查找「打卡」入口")
                    return
                }

                val workbenchTab = findNodeByText(root, listOf("工作台"), exactFirst = true)
                if (workbenchTab != null) {
                    addStep(attempt, "点击底部「工作台」标签")
                    clickNodeWithFallback(workbenchTab)
                    enterPhase(attempt, Phase.FIND_AND_OPEN_PUNCH_ENTRY, "已点击工作台，等待加载并查找「打卡」")
                } else if (elapsedInPhase > 3_000L && elapsedInPhase < 9_000L) {
                    // 可能上次停留在某个二级页面，尝试按一次返回键回到主界面
                    addStep(attempt, "未找到「工作台」标签，尝试返回上一级页面")
                    performGlobalAction(GLOBAL_ACTION_BACK)
                    attempt.phaseEnteredAt = now - 500L
                } else if (elapsedInPhase >= 11_000L) {
                    finishAttempt(attempt, ExecutionStatus.FAILED_TIMEOUT, "未能在企业微信首页找到「工作台」入口", true)
                }
            }

            Phase.FIND_AND_OPEN_PUNCH_ENTRY -> {
                if (root == null) {
                    if (elapsedInPhase > 12_000L) {
                        finishAttempt(attempt, ExecutionStatus.FAILED_TIMEOUT, "工作台窗口读取超时", true)
                    }
                    return
                }

                if (PunchPageAnalyzer.isOnPunchPage(allTexts)) {
                    enterPhase(attempt, Phase.WAIT_PUNCH_PAGE_AND_ACT, "已进入打卡页面，开始核验状态")
                    return
                }

                val punchEntry = findNodeByText(root, listOf("打卡", "考勤打卡", "上下班打卡"), exactFirst = true)
                if (punchEntry != null) {
                    addStep(attempt, "找到「打卡」入口，执行点击")
                    clickNodeWithFallback(punchEntry)
                    enterPhase(attempt, Phase.WAIT_PUNCH_PAGE_AND_ACT, "等待打卡页面与定位信息加载")
                    return
                }

                // 首屏未找到，最多自动向下滑动 3 屏查找
                if (attempt.scrollCount < 3 && now - attempt.lastScrollAt > 1_800L && elapsedInPhase > 1_200L) {
                    attempt.scrollCount += 1
                    attempt.lastScrollAt = now
                    addStep(attempt, "工作台首屏未见「打卡」，向下滚动第 ${attempt.scrollCount} 次查找")
                    performVerticalSwipeUp()
                } else if (elapsedInPhase > 14_000L) {
                    finishAttempt(
                        attempt = attempt,
                        status = ExecutionStatus.FAILED_TIMEOUT,
                        summary = "在工作台滚动查找「打卡」入口超时",
                        retryable = true,
                    )
                }
            }

            Phase.WAIT_PUNCH_PAGE_AND_ACT -> {
                if (root == null) {
                    if (elapsedInPhase > attempt.config.locationWaitTimeoutSeconds * 1000L) {
                        finishAttempt(attempt, ExecutionStatus.FAILED_TIMEOUT, "打卡页面内容读取超时", true)
                    }
                    return
                }

                val decision = PunchPageAnalyzer.analyze(
                    shift = attempt.shift,
                    allTexts = allTexts,
                    allowUpdateEveningPunch = attempt.config.allowUpdateEveningPunch,
                )

                val timeoutMs = attempt.config.locationWaitTimeoutSeconds * 1000L
                when (decision.type) {
                    PunchPageDecisionType.STILL_NOT_ON_PUNCH_PAGE -> {
                        if (elapsedInPhase > timeoutMs) {
                            if (attempt.mode == RunMode.DRY_RUN) {
                                finishAttempt(
                                    attempt = attempt,
                                    status = ExecutionStatus.DRY_RUN_DONE,
                                    summary = "演练结束（未识别到标准打卡按钮）：${decision.detail}",
                                    retryable = false,
                                )
                            } else {
                                finishAttempt(
                                    attempt = attempt,
                                    status = ExecutionStatus.FAILED_TIMEOUT,
                                    summary = "等待打卡页就绪超时：${decision.detail}",
                                    retryable = true,
                                )
                            }
                        }
                    }

                    PunchPageDecisionType.WAITING_LOCATION -> {
                        if (elapsedInPhase > timeoutMs) {
                            finishAttempt(
                                attempt = attempt,
                                status = if (attempt.mode == RunMode.DRY_RUN) {
                                    ExecutionStatus.DRY_RUN_DONE
                                } else {
                                    ExecutionStatus.FAILED_TIMEOUT
                                },
                                summary = "定位加载超过 ${attempt.config.locationWaitTimeoutSeconds} 秒：${decision.detail}",
                                retryable = attempt.mode != RunMode.DRY_RUN,
                            )
                        }
                    }

                    PunchPageDecisionType.OUTSIDE_RANGE -> {
                        addStep(attempt, decision.detail)
                        finishAttempt(
                            attempt = attempt,
                            status = if (attempt.mode == RunMode.DRY_RUN) {
                                ExecutionStatus.DRY_RUN_DONE
                            } else {
                                ExecutionStatus.ABORTED_OUTSIDE_RANGE
                            },
                            summary = if (attempt.mode == RunMode.DRY_RUN) {
                                "【演练拦截成功】${decision.detail}"
                            } else {
                                decision.detail
                            },
                            retryable = false,
                        )
                    }

                    PunchPageDecisionType.EARLY_LEAVE -> {
                        addStep(attempt, decision.detail)
                        finishAttempt(
                            attempt = attempt,
                            status = if (attempt.mode == RunMode.DRY_RUN) {
                                ExecutionStatus.DRY_RUN_DONE
                            } else {
                                ExecutionStatus.ABORTED_EARLY_LEAVE
                            },
                            summary = if (attempt.mode == RunMode.DRY_RUN) {
                                "【演练拦截成功】${decision.detail}"
                            } else {
                                decision.detail
                            },
                            retryable = false,
                        )
                    }

                    PunchPageDecisionType.ALREADY_PUNCHED -> {
                        addStep(attempt, decision.detail)
                        val status = when {
                            attempt.mode == RunMode.DRY_RUN -> ExecutionStatus.DRY_RUN_DONE
                            attempt.shift == ShiftType.MORNING -> ExecutionStatus.SUCCESS
                            else -> ExecutionStatus.SKIPPED_ALREADY_PUNCHED
                        }
                        finishAttempt(
                            attempt = attempt,
                            status = status,
                            summary = if (attempt.mode == RunMode.DRY_RUN) {
                                "【演练识别完成】${decision.detail}"
                            } else {
                                decision.detail
                            },
                            retryable = false,
                        )
                    }

                    PunchPageDecisionType.NEED_CLICK_PUNCH -> {
                        val label = decision.targetButtonLabel.orEmpty()
                        if (attempt.mode == RunMode.DRY_RUN) {
                            addStep(attempt, "【演练模式】已定位到可点击目标「$label」，按演练规则不执行点击")
                            finishAttempt(
                                attempt = attempt,
                                status = ExecutionStatus.DRY_RUN_DONE,
                                summary = "演练通过：成功进入打卡页并识别到目标按钮「$label」（未实际打卡）",
                                retryable = false,
                            )
                            return
                        }

                        val targetNode = findNodeByText(root, listOf(label), exactFirst = false)
                        if (targetNode == null) {
                            if (elapsedInPhase > timeoutMs) {
                                finishAttempt(
                                    attempt = attempt,
                                    status = ExecutionStatus.FAILED_TIMEOUT,
                                    summary = "识别到文案「$label」但未能定位对应点击节点",
                                    retryable = true,
                                )
                            }
                            return
                        }

                        attempt.clickedLabel = label
                        addStep(attempt, "${decision.detail}，正在点击「$label」")
                        clickNodeWithFallback(targetNode)
                        enterPhase(attempt, Phase.VERIFY_AFTER_CLICK, "已点击「$label」，等待打卡结果核验")
                    }
                }
            }

            Phase.VERIFY_AFTER_CLICK -> {
                if (root != null && PunchPageAnalyzer.hasEarlyLeaveConfirmDialog(allTexts)) {
                    addStep(attempt, "点击后弹出早退确认框，立即点击「取消」并中止")
                    findNodeByText(root, listOf("取消", "暂不打卡", "关闭"), exactFirst = true)
                        ?.let { clickNodeWithFallback(it) }
                    finishAttempt(
                        attempt = attempt,
                        status = ExecutionStatus.ABORTED_EARLY_LEAVE,
                        summary = "触发早退二次确认弹窗，已自动取消并中止",
                        retryable = false,
                    )
                    return
                }

                // 点击“更新打卡”时可能出现“确定更新”确认框（仅在用户开启允许更新时才会走到这里）
                if (root != null && attempt.config.allowUpdateEveningPunch &&
                    allTexts.any { it.contains("更新") } &&
                    allTexts.any { it == "确定" || it == "确认" }
                ) {
                    findNodeByText(root, listOf("确定", "确认"), exactFirst = true)?.let {
                        addStep(attempt, "确认更新打卡弹窗")
                        clickNodeWithFallback(it)
                    }
                }

                if (elapsedInPhase >= 2_200L && PunchPageAnalyzer.isPunchVerifiedSuccess(attempt.shift, allTexts)) {
                    addStep(attempt, "核验成功：页面已显示打卡成功/正常状态")
                    finishAttempt(
                        attempt = attempt,
                        status = ExecutionStatus.SUCCESS,
                        summary = "${attempt.shift.displayName()}打卡成功（已点击「${attempt.clickedLabel ?: "打卡"}」并核验通过）",
                        retryable = false,
                    )
                } else if (elapsedInPhase >= 9_000L) {
                    finishAttempt(
                        attempt = attempt,
                        status = ExecutionStatus.FAILED_TIMEOUT,
                        summary = "点击「${attempt.clickedLabel ?: "打卡"}」后未能确认成功状态",
                        retryable = true,
                    )
                }
            }

            Phase.CLEANUP_AND_FINISH -> Unit
        }
    }

    private fun enterPhase(attempt: ActiveAttempt, next: Phase, note: String) {
        attempt.phase = next
        attempt.phaseEnteredAt = System.currentTimeMillis()
        addStep(attempt, note)
    }

    private fun addStep(attempt: ActiveAttempt, message: String) {
        val ts = LocalTime.now().format(timeFmt)
        val line = "[$ts] $message"
        attempt.steps.add(line)
        EventBus.emit(
            "run_step",
            mapOf(
                "shift" to attempt.shift.name,
                "mode" to attempt.mode.name,
                "step" to line,
            ),
        )
    }

    private fun finishAttempt(
        attempt: ActiveAttempt,
        status: ExecutionStatus,
        summary: String,
        retryable: Boolean,
    ) {
        if (activeAttempt !== attempt) return
        attempt.phase = Phase.CLEANUP_AND_FINISH
        handler.removeCallbacks(tickRunnable)
        activeAttempt = null

        val snapshotTexts = attempt.lastTexts
            .map { it.trim() }
            .filter { it.isNotEmpty() }
            .distinct()
            .take(30)

        // 收尾：如果不是马上要重试，停顿 2.5 秒后返回桌面，保持自然体验
        val settleDelay = if (retryable) 800L else 2_500L
        handler.postDelayed({
            if (!retryable) {
                addStep(attempt, "停顿收尾完成，模拟按 Home 返回桌面")
                performGlobalAction(GLOBAL_ACTION_HOME)
            } else {
                addStep(attempt, "准备重试，先返回桌面复位企业微信状态")
                performGlobalAction(GLOBAL_ACTION_HOME)
            }
            attempt.onComplete(
                AttemptOutcome(
                    status = status,
                    summary = summary,
                    recognizedTexts = snapshotTexts,
                    steps = attempt.steps.toList(),
                    retryable = retryable,
                ),
            )
        }, settleDelay)
    }

    private fun dismissHarmlessPopups(root: AccessibilityNodeInfo, attempt: ActiveAttempt) {
        val dismissLabels = listOf("以后再说", "暂不升级", "稍后再说", "我知道了")
        val node = findNodeByText(root, dismissLabels, exactFirst = true)
        if (node != null) {
            addStep(attempt, "自动关闭干扰弹窗")
            clickNodeWithFallback(node)
        }
    }

    private fun collectVisibleTexts(root: AccessibilityNodeInfo): List<String> {
        val texts = mutableListOf<String>()
        val stack = ArrayDeque<AccessibilityNodeInfo>()
        stack.add(root)
        var visited = 0
        while (stack.isNotEmpty() && visited < 400) {
            val node = stack.removeLast()
            visited++
            val t = node.text?.toString()?.trim()
            if (!t.isNullOrEmpty()) texts.add(t)
            val d = node.contentDescription?.toString()?.trim()
            if (!d.isNullOrEmpty() && d != t) texts.add(d)

            for (i in 0 until node.childCount) {
                val child = node.getChild(i) ?: continue
                if (child.isVisibleToUser) {
                    stack.add(child)
                }
            }
        }
        return texts
    }

    private fun findNodeByText(
        root: AccessibilityNodeInfo,
        candidates: List<String>,
        exactFirst: Boolean,
    ): AccessibilityNodeInfo? {
        val allNodes = mutableListOf<AccessibilityNodeInfo>()
        val stack = ArrayDeque<AccessibilityNodeInfo>()
        stack.add(root)
        var visited = 0
        while (stack.isNotEmpty() && visited < 450) {
            val node = stack.removeLast()
            visited++
            if (node.isVisibleToUser) {
                allNodes.add(node)
                for (i in 0 until node.childCount) {
                    node.getChild(i)?.let { stack.add(it) }
                }
            }
        }

        if (exactFirst) {
            for (keyword in candidates) {
                val exact = allNodes.firstOrNull { node ->
                    val t = node.text?.toString()?.trim()
                    val d = node.contentDescription?.toString()?.trim()
                    t == keyword || d == keyword
                }
                if (exact != null) return exact
            }
        }

        for (keyword in candidates) {
            val partial = allNodes.firstOrNull { node ->
                val t = node.text?.toString()?.trim().orEmpty()
                val d = node.contentDescription?.toString()?.trim().orEmpty()
                t.contains(keyword) || d.contains(keyword)
            }
            if (partial != null) return partial
        }
        return null
    }

    private fun clickNodeWithFallback(node: AccessibilityNodeInfo) {
        var clickable: AccessibilityNodeInfo? = node
        var depth = 0
        while (clickable != null && !clickable.isClickable && depth < 5) {
            clickable = clickable.parent
            depth++
        }
        if (clickable != null && clickable.isClickable) {
            val ok = clickable.performAction(AccessibilityNodeInfo.ACTION_CLICK)
            if (ok) return
        }

        val rect = Rect()
        node.getBoundsInScreen(rect)
        if (!rect.isEmpty) {
            val jitterX = Random.nextInt(-6, 7)
            val jitterY = Random.nextInt(-6, 7)
            val x = (rect.centerX() + jitterX).coerceIn(rect.left + 1, rect.right.coerceAtLeast(rect.left + 1))
            val y = (rect.centerY() + jitterY).coerceIn(rect.top + 1, rect.bottom.coerceAtLeast(rect.top + 1))
            tapAt(x.toFloat(), y.toFloat())
        }
    }

    private fun tapAt(x: Float, y: Float) {
        val path = Path().apply { moveTo(x, y) }
        val duration = Random.nextLong(65L, 115L)
        val stroke = GestureDescription.StrokeDescription(path, 0L, duration)
        val gesture = GestureDescription.Builder().addStroke(stroke).build()
        dispatchGesture(gesture, null, null)
    }

    private fun performVerticalSwipeUp() {
        val metrics = resources.displayMetrics
        val x = metrics.widthPixels * 0.5f
        val startY = metrics.heightPixels * 0.72f
        val endY = metrics.heightPixels * 0.28f
        val path = Path().apply {
            moveTo(x, startY)
            lineTo(x, endY)
        }
        val stroke = GestureDescription.StrokeDescription(path, 0L, 380L)
        val gesture = GestureDescription.Builder().addStroke(stroke).build()
        dispatchGesture(gesture, null, null)
    }

    companion object {
        private const val POLL_INTERVAL_MS = 700L

        @Volatile
        var instance: WeComAccessibilityService? = null
            private set

        fun isRunning(): Boolean = instance != null
    }
}
