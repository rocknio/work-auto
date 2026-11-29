package com.workauto.work_auto.core

data class BootDecision(
    val shouldReschedule: Boolean,
    val shouldLaunchUi: Boolean,
    val shouldSendBootNotification: Boolean,
    val shouldRecordBootHandled: Boolean,
    val reason: String,
)

/**
 * 纯逻辑开机自启决策器（无 Android Context 依赖，可直接 JVM 单测）：
 * 1. 识别标准开机、锁屏直接启动、用户首次解锁与国产 ROM 快速开机广播；
 * 2. 基于 bootCount 对同一次开机的多条广播做去重，避免重复拉起主界面或重复推送通知；
 * 3. 区分时间/时区/覆盖安装等常规维护广播，保证闹钟不受 autoStartOnBoot 开关误伤。
 */
object BootPolicy {

    const val ACTION_BOOT_COMPLETED = "android.intent.action.BOOT_COMPLETED"
    const val ACTION_LOCKED_BOOT_COMPLETED = "android.intent.action.LOCKED_BOOT_COMPLETED"
    const val ACTION_USER_UNLOCKED = "android.intent.action.USER_UNLOCKED"
    const val ACTION_QUICKBOOT_POWERON = "android.intent.action.QUICKBOOT_POWERON"
    const val ACTION_HTC_QUICKBOOT_POWERON = "com.htc.intent.action.QUICKBOOT_POWERON"
    const val ACTION_TIME_SET = "android.intent.action.TIME_SET"
    const val ACTION_TIMEZONE_CHANGED = "android.intent.action.TIMEZONE_CHANGED"
    const val ACTION_MY_PACKAGE_REPLACED = "android.intent.action.MY_PACKAGE_REPLACED"

    private val BOOT_ACTIONS = setOf(
        ACTION_BOOT_COMPLETED,
        ACTION_LOCKED_BOOT_COMPLETED,
        ACTION_USER_UNLOCKED,
        ACTION_QUICKBOOT_POWERON,
        ACTION_HTC_QUICKBOOT_POWERON,
    )

    private val MAINTENANCE_ACTIONS = setOf(
        ACTION_TIME_SET,
        ACTION_TIMEZONE_CHANGED,
        ACTION_MY_PACKAGE_REPLACED,
    )

    fun isBootAction(action: String?): Boolean = action != null && action in BOOT_ACTIONS

    fun evaluate(
        action: String?,
        userUnlocked: Boolean,
        autoStartOnBoot: Boolean,
        launchAppOnBoot: Boolean,
        notifyOnBoot: Boolean,
        hasSendKey: Boolean,
        currentBootCount: Int,
        lastHandledBootCount: Int,
    ): BootDecision {
        if (action.isNullOrBlank()) {
            return BootDecision(
                shouldReschedule = false,
                shouldLaunchUi = false,
                shouldSendBootNotification = false,
                shouldRecordBootHandled = false,
                reason = "empty_action",
            )
        }

        if (!userUnlocked) {
            return BootDecision(
                shouldReschedule = false,
                shouldLaunchUi = false,
                shouldSendBootNotification = false,
                shouldRecordBootHandled = false,
                reason = "direct_boot_locked",
            )
        }

        if (action in MAINTENANCE_ACTIONS) {
            return BootDecision(
                shouldReschedule = true,
                shouldLaunchUi = false,
                shouldSendBootNotification = false,
                shouldRecordBootHandled = false,
                reason = "maintenance_reschedule",
            )
        }

        if (action !in BOOT_ACTIONS) {
            return BootDecision(
                shouldReschedule = false,
                shouldLaunchUi = false,
                shouldSendBootNotification = false,
                shouldRecordBootHandled = false,
                reason = "unsupported_action",
            )
        }

        if (!autoStartOnBoot) {
            return BootDecision(
                shouldReschedule = false,
                shouldLaunchUi = false,
                shouldSendBootNotification = false,
                shouldRecordBootHandled = false,
                reason = "auto_start_disabled",
            )
        }

        val alreadyHandledThisBoot =
            currentBootCount >= 0 && lastHandledBootCount == currentBootCount
        if (alreadyHandledThisBoot) {
            return BootDecision(
                shouldReschedule = false,
                shouldLaunchUi = false,
                shouldSendBootNotification = false,
                shouldRecordBootHandled = false,
                reason = "duplicate_boot_broadcast",
            )
        }

        return BootDecision(
            shouldReschedule = true,
            shouldLaunchUi = launchAppOnBoot,
            shouldSendBootNotification = notifyOnBoot && hasSendKey,
            shouldRecordBootHandled = true,
            reason = "boot_auto_start",
        )
    }
}
