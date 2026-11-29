package com.workauto.work_auto.core

enum class PunchPageDecisionType {
    WAITING_LOCATION,
    OUTSIDE_RANGE,
    EARLY_LEAVE,
    ALREADY_PUNCHED,
    NEED_CLICK_PUNCH,
    STILL_NOT_ON_PUNCH_PAGE,
}

data class PunchPageDecision(
    val type: PunchPageDecisionType,
    val targetButtonLabel: String? = null,
    val detail: String = "",
)

/**
 * 企业微信“打卡”页面纯文本语义判定器（无 Android 依赖，便于单元测试与后续版本维护）。
 */
object PunchPageAnalyzer {

    private val LOCATION_PENDING_KEYWORDS = listOf(
        "定位中",
        "正在定位",
        "正在获取位置",
        "获取定位",
        "加载中",
    )

    private val OUTSIDE_RANGE_KEYWORDS = listOf(
        "外勤打卡",
        "不在打卡范围内",
        "未进入打卡范围",
        "无法打卡",
    )

    private val EARLY_LEAVE_KEYWORDS = listOf(
        "早退打卡",
        "确定早退",
        "当前为早退",
        "提前下班",
    )

    private val MORNING_DONE_KEYWORDS = listOf(
        "上班·正常",
        "上班正常",
        "上班已打卡",
        "上班打卡·正常",
        "极速打卡成功",
        "已上班打卡",
    )

    private val EVENING_DONE_KEYWORDS = listOf(
        "下班·正常",
        "下班正常",
        "下班已打卡",
        "下班打卡·正常",
        "已下班打卡",
    )

    private val UPDATE_PUNCH_KEYWORDS = listOf(
        "更新打卡",
        "重新打卡",
    )

    private val MORNING_BUTTON_CANDIDATES = listOf(
        "上班打卡",
        "正常上班打卡",
        "立即打卡",
    )

    private val EVENING_BUTTON_CANDIDATES = listOf(
        "下班打卡",
        "正常下班打卡",
        "加班打卡",
        "立即打卡",
    )

    /**
     * 判断当前界面是否已经进入企业微信“打卡”子页面。
     */
    fun isOnPunchPage(allTexts: List<String>): Boolean {
        val normalized = allTexts.map { it.trim() }.filter { it.isNotEmpty() }
        val hasPunchIndicators = normalized.any { text ->
            text.contains("上班打卡") ||
                text.contains("下班打卡") ||
                text.contains("更新打卡") ||
                text.contains("早退打卡") ||
                text.contains("外勤打卡") ||
                text.contains("上下班打卡") ||
                text.contains("打卡范围") ||
                text.contains("上班·正常") ||
                text.contains("下班·正常") ||
                text.contains("定位中") ||
                text.contains("打卡统计") ||
                text.contains("打卡规则")
        }
        return hasPunchIndicators
    }

    /**
     * 判断是否处于“打卡成功”弹窗或已确认打卡后的页面状态。
     */
    fun isPunchVerifiedSuccess(shift: ShiftType, allTexts: List<String>): Boolean {
        val joined = allTexts.joinToString("\n")
        if (joined.contains("打卡成功")) return true
        return when (shift) {
            ShiftType.MORNING -> MORNING_DONE_KEYWORDS.any { joined.contains(it) } ||
                (joined.contains("上班") && joined.contains("已打卡"))
            ShiftType.EVENING -> EVENING_DONE_KEYWORDS.any { joined.contains(it) } ||
                UPDATE_PUNCH_KEYWORDS.any { joined.contains(it) } ||
                (joined.contains("下班") && joined.contains("已打卡"))
        }
    }

    /**
     * 判断当前屏幕是否存在“确定早退”二次确认弹窗。
     */
    fun hasEarlyLeaveConfirmDialog(allTexts: List<String>): Boolean {
        val joined = allTexts.joinToString("\n")
        return joined.contains("早退") && (joined.contains("取消") || joined.contains("确定") || joined.contains("仍要打卡"))
    }

    /**
     * 在打卡页面中分析下一步决策（严格执行防外勤/防早退安全规则）。
     */
    fun analyze(
        shift: ShiftType,
        allTexts: List<String>,
        allowUpdateEveningPunch: Boolean,
    ): PunchPageDecision {
        val normalized = allTexts.map { it.trim() }.filter { it.isNotEmpty() }
        if (!isOnPunchPage(normalized)) {
            return PunchPageDecision(
                type = PunchPageDecisionType.STILL_NOT_ON_PUNCH_PAGE,
                detail = "尚未检测到打卡页面特征文案",
            )
        }

        val joined = normalized.joinToString("\n")

        // 1. 优先等待定位/加载完成
        val pendingKeyword = LOCATION_PENDING_KEYWORDS.firstOrNull { joined.contains(it) }
        if (pendingKeyword != null) {
            return PunchPageDecision(
                type = PunchPageDecisionType.WAITING_LOCATION,
                detail = "正在等待定位完成（识别到：$pendingKeyword）",
            )
        }

        // 2. 硬安全拦截：外勤打卡 / 不在范围
        val outsideKeyword = OUTSIDE_RANGE_KEYWORDS.firstOrNull { joined.contains(it) }
        if (outsideKeyword != null) {
            return PunchPageDecision(
                type = PunchPageDecisionType.OUTSIDE_RANGE,
                detail = "检测到不在公司打卡范围内（$outsideKeyword），已安全中止",
            )
        }

        // 3. 按班次判定状态与目标按钮
        return when (shift) {
            ShiftType.MORNING -> analyzeMorning(normalized, joined)
            ShiftType.EVENING -> analyzeEvening(normalized, joined, allowUpdateEveningPunch)
        }
    }

    private fun analyzeMorning(normalized: List<String>, joined: String): PunchPageDecision {
        val doneKeyword = MORNING_DONE_KEYWORDS.firstOrNull { joined.contains(it) }
        if (doneKeyword != null) {
            return PunchPageDecision(
                type = PunchPageDecisionType.ALREADY_PUNCHED,
                detail = "上班已确认打卡成功（识别到：$doneKeyword）",
            )
        }

        val btn = MORNING_BUTTON_CANDIDATES.firstOrNull { candidate ->
            normalized.any { text ->
                text != "上下班打卡" && (text == candidate || text.contains(candidate))
            }
        }
        if (btn != null) {
            return PunchPageDecision(
                type = PunchPageDecisionType.NEED_CLICK_PUNCH,
                targetButtonLabel = btn,
                detail = "未检测到自动打卡结果，准备兜底点击「$btn」",
            )
        }

        // 若已经出现独立的“下班打卡/早退打卡/更新打卡”按钮，说明上班卡早就完成了
        val hasEveningStageButton = normalized.any { text ->
            text != "上下班打卡" && (
                text.contains("下班打卡") ||
                    text.contains("早退打卡") ||
                    text.contains("更新打卡")
                )
        }
        if (hasEveningStageButton) {
            return PunchPageDecision(
                type = PunchPageDecisionType.ALREADY_PUNCHED,
                detail = "页面已进入下班打卡阶段，说明今日上班打卡已完成",
            )
        }

        return PunchPageDecision(
            type = PunchPageDecisionType.STILL_NOT_ON_PUNCH_PAGE,
            detail = "在打卡页未匹配到上班状态或上班打卡按钮",
        )
    }

    private fun analyzeEvening(
        normalized: List<String>,
        joined: String,
        allowUpdateEveningPunch: Boolean,
    ): PunchPageDecision {
        // 硬安全拦截：早退打卡
        val earlyKeyword = EARLY_LEAVE_KEYWORDS.firstOrNull { joined.contains(it) }
        if (earlyKeyword != null) {
            return PunchPageDecision(
                type = PunchPageDecisionType.EARLY_LEAVE,
                detail = "检测到早退提示（$earlyKeyword），严禁误触，已立即中止",
            )
        }

        val updateBtn = UPDATE_PUNCH_KEYWORDS.firstOrNull { candidate ->
            normalized.any { it == candidate || it.contains(candidate) }
        }
        val eveningDone = EVENING_DONE_KEYWORDS.firstOrNull { joined.contains(it) }

        if (updateBtn != null) {
            return if (allowUpdateEveningPunch) {
                PunchPageDecision(
                    type = PunchPageDecisionType.NEED_CLICK_PUNCH,
                    targetButtonLabel = updateBtn,
                    detail = "已存在下班打卡记录，按配置执行「$updateBtn」",
                )
            } else {
                PunchPageDecision(
                    type = PunchPageDecisionType.ALREADY_PUNCHED,
                    detail = "检测到「$updateBtn」（今日下班已打卡），按安全策略跳过不重复打",
                )
            }
        }

        if (eveningDone != null && !normalized.any { it != "上下班打卡" && it.contains("下班打卡") }) {
            return PunchPageDecision(
                type = PunchPageDecisionType.ALREADY_PUNCHED,
                detail = "今日下班已正常打卡（识别到：$eveningDone）",
            )
        }

        val btn = EVENING_BUTTON_CANDIDATES.firstOrNull { candidate ->
            normalized.any { text ->
                text != "上下班打卡" && (text == candidate || text.contains(candidate))
            }
        }
        if (btn != null) {
            return PunchPageDecision(
                type = PunchPageDecisionType.NEED_CLICK_PUNCH,
                targetButtonLabel = btn,
                detail = "定位就绪，准备点击「$btn」",
            )
        }

        return PunchPageDecision(
            type = PunchPageDecisionType.STILL_NOT_ON_PUNCH_PAGE,
            detail = "在打卡页未匹配到下班打卡按钮",
        )
    }
}
