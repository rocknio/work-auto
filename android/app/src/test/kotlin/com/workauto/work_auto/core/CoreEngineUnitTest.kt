package com.workauto.work_auto.core

import org.junit.Assert.*
import org.junit.Test
import java.time.LocalDate
import java.time.ZoneId
import java.time.ZonedDateTime
import kotlin.math.abs
import kotlin.random.Random

class CoreEngineUnitTest {

    @Test
    fun randomTimeGenerator_avoidsRecentFiveAndMinDiffFromLast() {
        val recent = listOf(528, 522, 533, 520, 524) // 最近一次 528 (08:48)
        val rng = Random(42)

        repeat(100) {
            val picked = RandomTimeGenerator.generate(
                startMinutes = 520,
                endMinutes = 535,
                recentHistoryMinutes = recent,
                antiRepeatWindowSize = 5,
                minDiffFromLastMinutes = 3,
                random = rng,
            )
            assertTrue("应在窗口内", picked.minuteOfDay in 520..535)
            assertFalse("不得与近5次重复", picked.minuteOfDay in recent)
            assertTrue(
                "与上一次至少相差3分钟",
                abs(picked.minuteOfDay - recent.first()) >= 3,
            )
            if (picked.minuteOfDay == 535) {
                assertEquals(0, picked.secondOfMinute)
            } else {
                assertTrue(picked.secondOfMinute in 0..59)
            }
        }
    }

    @Test
    fun randomTimeGenerator_gracefullyDegradesWhenWindowTooNarrow() {
        val picked = RandomTimeGenerator.generate(
            startMinutes = 520,
            endMinutes = 522,
            recentHistoryMinutes = listOf(521, 520, 522),
            antiRepeatWindowSize = 5,
            minDiffFromLastMinutes = 3,
            random = Random(7),
        )
        assertTrue(picked.minuteOfDay in 520..522)
        assertNotEquals("即使降级也优先避开紧邻上一次同一分钟", 521, picked.minuteOfDay)
    }

    @Test
    fun workdayCalendar_respectsPriorityOverrideLeaveHolidayWeekend() {
        val config = CalendarConfig(
            useCnHolidays = true,
            holidayCache = mapOf(
                "2026" to mapOf(
                    "2026-10-01" to HolidayDay(true, "国庆节"),
                    "2026-10-10" to HolidayDay(false, "国庆节补班"),
                ),
            ),
            manualOverrides = mapOf(
                "2026-10-01" to "WORK", // 覆写节假日为上班
                "2026-10-12" to "OFF",  // 覆写周一为休息
            ),
            leaveRanges = listOf(
                LeaveRange("1", "2026-10-10", "2026-10-11", "年假"),
            ),
        )

        // 手动覆写 > 节假日
        assertTrue(WorkdayCalendar.resolve(LocalDate.of(2026, 10, 1), config).isWorkday)
        // 手动覆写 > 常规工作日
        assertFalse(WorkdayCalendar.resolve(LocalDate.of(2026, 10, 12), config).isWorkday)
        // 请假区间 > 调休补班
        assertFalse(WorkdayCalendar.resolve(LocalDate.of(2026, 10, 10), config).isWorkday)
        // 正常周六休息
        assertFalse(WorkdayCalendar.resolve(LocalDate.of(2026, 11, 28), config).isWorkday)
        // 正常周一上班
        assertTrue(WorkdayCalendar.resolve(LocalDate.of(2026, 11, 30), config).isWorkday)
    }

    @Test
    fun scheduleEngine_skipsNonWorkdaysAndSkippedSlotsAndPreservesStableTask() {
        val zone = ZoneId.of("Asia/Shanghai")
        // 2026-11-28 是周六 10:00
        val saturdayNow = ZonedDateTime.of(2026, 11, 28, 10, 0, 0, 0, zone)
        val config = AppConfig()
        val calendar = CalendarConfig(
            skippedSlots = setOf("2026-11-30:MORNING"), // 跳过周一上班
        )

        val task = ScheduleEngine.computeNextTask(
            now = saturdayNow,
            config = config,
            calendar = calendar,
            existingTask = null,
            recentHistoryProvider = { emptyList() },
            random = Random(99),
        )

        assertNotNull(task)
        // 周六周日跳过，周一上班被跳过，应该排到周一下班
        assertEquals("2026-11-30", task!!.date)
        assertEquals(ShiftType.EVENING, task.shift)
        assertTrue(task.minuteOfDay in config.evening.startMinutes..config.evening.endMinutes)

        // 再次计算且不强制 reroll，应该稳定保留原随机时间
        val stable = ScheduleEngine.computeNextTask(
            now = saturdayNow.plusMinutes(5),
            config = config,
            calendar = calendar,
            existingTask = task,
            recentHistoryProvider = { emptyList() },
            forceReroll = false,
            random = Random(12345),
        )
        assertEquals(task.triggerEpochMillis, stable!!.triggerEpochMillis)
    }

    @Test
    fun punchPageAnalyzer_blocksEarlyLeaveAndOutsideRangeAndHandlesMorningEvening() {
        // 下班遇到早退必须严禁点击
        val early = PunchPageAnalyzer.analyze(
            shift = ShiftType.EVENING,
            allTexts = listOf("上下班打卡", "早退打卡", "17:30:12", "已进入打卡范围"),
            allowUpdateEveningPunch = false,
        )
        assertEquals(PunchPageDecisionType.EARLY_LEAVE, early.type)

        // 不在打卡范围必须拦截
        val outside = PunchPageAnalyzer.analyze(
            shift = ShiftType.EVENING,
            allTexts = listOf("上下班打卡", "外勤打卡", "不在打卡范围内"),
            allowUpdateEveningPunch = false,
        )
        assertEquals(PunchPageDecisionType.OUTSIDE_RANGE, outside.type)

        // 上班已自动打卡成功
        val morningDone = PunchPageAnalyzer.analyze(
            shift = ShiftType.MORNING,
            allTexts = listOf("上下班打卡", "上班·正常", "08:47", "下班打卡"),
            allowUpdateEveningPunch = false,
        )
        assertEquals(PunchPageDecisionType.ALREADY_PUNCHED, morningDone.type)

        // 上班未自动打上，需要兜底点击上班打卡
        val morningNeedClick = PunchPageAnalyzer.analyze(
            shift = ShiftType.MORNING,
            allTexts = listOf("上下班打卡", "上班打卡", "08:50:12", "已进入打卡范围"),
            allowUpdateEveningPunch = false,
        )
        assertEquals(PunchPageDecisionType.NEED_CLICK_PUNCH, morningNeedClick.type)
        assertEquals("上班打卡", morningNeedClick.targetButtonLabel)

        // 下班已打过出现“更新打卡”，默认跳过
        val eveningUpdateSkip = PunchPageAnalyzer.analyze(
            shift = ShiftType.EVENING,
            allTexts = listOf("上下班打卡", "下班·正常", "更新打卡"),
            allowUpdateEveningPunch = false,
        )
        assertEquals(PunchPageDecisionType.ALREADY_PUNCHED, eveningUpdateSkip.type)

        // 下班正常可点击
        val eveningClick = PunchPageAnalyzer.analyze(
            shift = ShiftType.EVENING,
            allTexts = listOf("上下班打卡", "上班·正常", "下班打卡", "18:12:04"),
            allowUpdateEveningPunch = false,
        )
        assertEquals(PunchPageDecisionType.NEED_CLICK_PUNCH, eveningClick.type)
        assertEquals("下班打卡", eveningClick.targetButtonLabel)
    }

    @Test
    fun workdayCalendar_previewDaysReturnsAccurateSourcesForSevenDays() {
        val config = CalendarConfig(
            useCnHolidays = true,
            manualOverrides = mapOf("2026-11-29" to "WORK"),
            leaveRanges = listOf(LeaveRange("lv1", "2026-12-01", "2026-12-02", "年假")),
        )
        val preview = WorkdayCalendar.previewDays(LocalDate.of(2026, 11, 29), 7, config)
        assertEquals(7, preview.size)
        // 2026-11-29 周日被手动覆写为上班
        assertTrue(preview[0].isWorkday)
        assertEquals("OVERRIDE_WORK", preview[0].source)
        // 2026-11-30 周一常规工作日
        assertTrue(preview[1].isWorkday)
        assertEquals("WEEKDAY", preview[1].source)
        // 2026-12-01 / 12-02 请假区间
        assertFalse(preview[2].isWorkday)
        assertEquals("LEAVE", preview[2].source)
        assertFalse(preview[3].isWorkday)
        assertEquals("LEAVE", preview[3].source)
        // 2026-12-05 周六
        assertFalse(preview[6].isWorkday)
        assertEquals("WEEKEND", preview[6].source)
    }

    @Test
    fun bootPolicy_handlesDirectBootDedupAutoStartAndMaintenanceActions() {
        // 锁屏未解锁（Direct-Boot）时不应读加密存储或恢复
        val locked = BootPolicy.evaluate(
            action = BootPolicy.ACTION_LOCKED_BOOT_COMPLETED,
            userUnlocked = false,
            autoStartOnBoot = true,
            launchAppOnBoot = true,
            notifyOnBoot = true,
            hasSendKey = true,
            currentBootCount = 10,
            lastHandledBootCount = 9,
        )
        assertFalse(locked.shouldReschedule)
        assertEquals("direct_boot_locked", locked.reason)

        // 首次收到开机广播且开启自启 + 拉起主界面
        val firstBoot = BootPolicy.evaluate(
            action = BootPolicy.ACTION_BOOT_COMPLETED,
            userUnlocked = true,
            autoStartOnBoot = true,
            launchAppOnBoot = true,
            notifyOnBoot = true,
            hasSendKey = true,
            currentBootCount = 10,
            lastHandledBootCount = 9,
        )
        assertTrue(firstBoot.shouldReschedule)
        assertTrue(firstBoot.shouldLaunchUi)
        assertTrue(firstBoot.shouldSendBootNotification)
        assertTrue(firstBoot.shouldRecordBootHandled)

        // 同一次开机再次收到 QUICKBOOT / USER_UNLOCKED，必须去重
        val duplicateBoot = BootPolicy.evaluate(
            action = BootPolicy.ACTION_QUICKBOOT_POWERON,
            userUnlocked = true,
            autoStartOnBoot = true,
            launchAppOnBoot = true,
            notifyOnBoot = true,
            hasSendKey = true,
            currentBootCount = 10,
            lastHandledBootCount = 10,
        )
        assertFalse(duplicateBoot.shouldReschedule)
        assertEquals("duplicate_boot_broadcast", duplicateBoot.reason)

        // 关闭开机自启后，开机广播不恢复；但系统时间变化广播仍应重算排程
        val disabled = BootPolicy.evaluate(
            action = BootPolicy.ACTION_BOOT_COMPLETED,
            userUnlocked = true,
            autoStartOnBoot = false,
            launchAppOnBoot = true,
            notifyOnBoot = true,
            hasSendKey = true,
            currentBootCount = 11,
            lastHandledBootCount = 10,
        )
        assertFalse(disabled.shouldReschedule)
        assertEquals("auto_start_disabled", disabled.reason)

        val timeChanged = BootPolicy.evaluate(
            action = BootPolicy.ACTION_TIME_SET,
            userUnlocked = true,
            autoStartOnBoot = false,
            launchAppOnBoot = false,
            notifyOnBoot = true,
            hasSendKey = true,
            currentBootCount = 11,
            lastHandledBootCount = 10,
        )
        assertTrue(timeChanged.shouldReschedule)
        assertFalse(timeChanged.shouldLaunchUi)
        assertFalse(timeChanged.shouldSendBootNotification)
        assertFalse(timeChanged.shouldRecordBootHandled)
    }
}
