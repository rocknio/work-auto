package com.workauto.work_auto.core

import java.time.Instant
import java.time.LocalDate
import java.time.LocalTime
import java.time.ZoneId
import java.time.ZonedDateTime
import kotlin.random.Random

/**
 * 排程计算引擎（纯逻辑，易于单元测试）：
 * 根据当前时间、主配置、节假日/请假规则及最近打卡历史，计算下一个精确到秒的打卡任务。
 */
object ScheduleEngine {

    private const val MAX_LOOKAHEAD_DAYS = 60L
    private const val MIN_FUTURE_LEAD_SECONDS = 15L

    fun computeNextTask(
        now: ZonedDateTime,
        config: AppConfig,
        calendar: CalendarConfig,
        existingTask: ScheduledTask?,
        recentHistoryProvider: (ShiftType) -> List<Int>,
        forceReroll: Boolean = false,
        excludeSlotKeys: Set<String> = emptySet(),
        random: Random = Random.Default,
    ): ScheduledTask? {
        if (!config.enabled) return null
        if (!config.morning.enabled && !config.evening.enabled) return null

        val zone = now.zone
        val today = now.toLocalDate()
        val earliestTrigger = now.plusSeconds(MIN_FUTURE_LEAD_SECONDS)

        for (dayOffset in 0L..MAX_LOOKAHEAD_DAYS) {
            val candidateDate = today.plusDays(dayOffset)
            val workday = WorkdayCalendar.resolve(candidateDate, calendar)
            if (!workday.isWorkday) continue

            val shifts = listOf(ShiftType.MORNING, ShiftType.EVENING)
            for (shift in shifts) {
                val window = config.windowFor(shift)
                if (!window.enabled) continue

                val slotKey = "${candidateDate}:${shift.name}"
                if (slotKey in calendar.skippedSlots || slotKey in excludeSlotKeys) continue

                val windowStart = candidateDate.atTime(
                    LocalTime.of(window.startMinutes / 60, window.startMinutes % 60, 0),
                ).atZone(zone)
                val windowEnd = candidateDate.atTime(
                    LocalTime.of(window.endMinutes / 60, window.endMinutes % 60, 0),
                ).atZone(zone)

                // 如果窗口结束时间已经不晚于最早可触发时间，跳过这个班次
                if (!windowEnd.isAfter(earliestTrigger)) continue

                // 稳定性保留：如果已有同一天同班次的未过期任务，且仍在当前窗口内，直接保留不跳变
                if (!forceReroll &&
                    existingTask != null &&
                    existingTask.date == candidateDate.toString() &&
                    existingTask.shift == shift &&
                    existingTask.triggerEpochMillis > earliestTrigger.toInstant().toEpochMilli() &&
                    existingTask.minuteOfDay in window.startMinutes..window.endMinutes
                ) {
                    return existingTask
                }

                // 如果当前已处于窗口内，则把起始分钟收窄到当前之后，避免生成过去的时间
                val effectiveStart = if (earliestTrigger.isAfter(windowStart)) {
                    val minOfDay = earliestTrigger.hour * 60 + earliestTrigger.minute +
                        if (earliestTrigger.second > 0) 1 else 0
                    minOfDay.coerceIn(window.startMinutes, window.endMinutes)
                } else {
                    window.startMinutes
                }

                val recentMinutes = recentHistoryProvider(shift)
                val picked = RandomTimeGenerator.generate(
                    startMinutes = effectiveStart,
                    endMinutes = window.endMinutes,
                    recentHistoryMinutes = recentMinutes,
                    antiRepeatWindowSize = config.antiRepeatWindowSize,
                    minDiffFromLastMinutes = config.minDiffFromLastMinutes,
                    random = random,
                )

                var triggerZdt = candidateDate.atTime(
                    LocalTime.of(picked.minuteOfDay / 60, picked.minuteOfDay % 60, picked.secondOfMinute),
                ).atZone(zone)

                if (!triggerZdt.isAfter(earliestTrigger)) {
                    triggerZdt = earliestTrigger
                }

                return ScheduledTask(
                    date = candidateDate.toString(),
                    shift = shift,
                    triggerEpochMillis = triggerZdt.toInstant().toEpochMilli(),
                    minuteOfDay = triggerZdt.hour * 60 + triggerZdt.minute,
                    secondOfMinute = triggerZdt.second,
                    generatedAt = now.toInstant().toEpochMilli(),
                )
            }
        }
        return null
    }

    fun formatTaskDisplay(task: ScheduledTask?, zone: ZoneId = ZoneId.systemDefault()): String {
        if (task == null) return "暂无待执行打卡任务"
        val today = LocalDate.now(zone)
        val taskDate = runCatching { LocalDate.parse(task.date) }.getOrNull()
        val dayPrefix = when (taskDate) {
            today -> "今天"
            today.plusDays(1) -> "明天"
            else -> task.date
        }
        val zdt = Instant.ofEpochMilli(task.triggerEpochMillis).atZone(zone)
        val timeStr = String.format("%02d:%02d:%02d", zdt.hour, zdt.minute, zdt.second)
        return "$dayPrefix $timeStr（${task.shift.displayName()}）"
    }
}
