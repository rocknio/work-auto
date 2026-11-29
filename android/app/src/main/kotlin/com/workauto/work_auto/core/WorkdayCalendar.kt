package com.workauto.work_auto.core

import org.json.JSONObject
import java.io.BufferedReader
import java.io.InputStreamReader
import java.net.HttpURLConnection
import java.net.URL
import java.time.DayOfWeek
import java.time.LocalDate

data class WorkdayResolution(
    val isWorkday: Boolean,
    val reason: String,
    val source: String = "WEEKDAY", // OVERRIDE_WORK | OVERRIDE_OFF | LEAVE | HOLIDAY | MAKEUP | WEEKEND | WEEKDAY
)

data class DaySchedulePreview(
    val date: String,
    val dayOfWeek: Int, // 1 (Mon) .. 7 (Sun)
    val isWorkday: Boolean,
    val reason: String,
    val source: String,
) {
    fun toMap(): Map<String, Any> = mapOf(
        "date" to date,
        "dayOfWeek" to dayOfWeek,
        "isWorkday" to isWorkday,
        "reason" to reason,
        "source" to source,
    )
}

/**
 * 工作日与法定节假日判定引擎。
 * 优先级：单日手动覆写 > 请假区间 > 中国法定节假日缓存(含调休补班) > 默认周一至周五。
 */
object WorkdayCalendar {

    private val BUILTIN_2026_CN_HOLIDAYS: Map<String, HolidayDay> = mapOf(
        // 2026 元旦
        "2026-01-01" to HolidayDay(true, "元旦"),
        "2026-01-02" to HolidayDay(true, "元旦"),
        "2026-01-03" to HolidayDay(true, "元旦"),
        "2026-01-04" to HolidayDay(false, "元旦补班"),
        // 2026 春节
        "2026-02-14" to HolidayDay(false, "春节补班"),
        "2026-02-15" to HolidayDay(true, "春节"),
        "2026-02-16" to HolidayDay(true, "春节"),
        "2026-02-17" to HolidayDay(true, "春节"),
        "2026-02-18" to HolidayDay(true, "春节"),
        "2026-02-19" to HolidayDay(true, "春节"),
        "2026-02-20" to HolidayDay(true, "春节"),
        "2026-02-21" to HolidayDay(true, "春节"),
        "2026-02-22" to HolidayDay(true, "春节"),
        "2026-02-23" to HolidayDay(true, "春节"),
        "2026-02-28" to HolidayDay(false, "春节补班"),
        // 2026 清明
        "2026-04-04" to HolidayDay(true, "清明节"),
        "2026-04-05" to HolidayDay(true, "清明节"),
        "2026-04-06" to HolidayDay(true, "清明节"),
        // 2026 劳动节
        "2026-05-01" to HolidayDay(true, "劳动节"),
        "2026-05-02" to HolidayDay(true, "劳动节"),
        "2026-05-03" to HolidayDay(true, "劳动节"),
        "2026-05-04" to HolidayDay(true, "劳动节"),
        "2026-05-05" to HolidayDay(true, "劳动节"),
        "2026-05-09" to HolidayDay(false, "劳动节补班"),
        // 2026 端午节
        "2026-06-19" to HolidayDay(true, "端午节"),
        "2026-06-20" to HolidayDay(true, "端午节"),
        "2026-06-21" to HolidayDay(true, "端午节"),
        // 2026 中秋节
        "2026-09-25" to HolidayDay(true, "中秋节"),
        "2026-09-26" to HolidayDay(true, "中秋节"),
        "2026-09-27" to HolidayDay(true, "中秋节"),
        // 2026 国庆节
        "2026-09-20" to HolidayDay(false, "国庆节补班"),
        "2026-10-01" to HolidayDay(true, "国庆节"),
        "2026-10-02" to HolidayDay(true, "国庆节"),
        "2026-10-03" to HolidayDay(true, "国庆节"),
        "2026-10-04" to HolidayDay(true, "国庆节"),
        "2026-10-05" to HolidayDay(true, "国庆节"),
        "2026-10-06" to HolidayDay(true, "国庆节"),
        "2026-10-07" to HolidayDay(true, "国庆节"),
        "2026-10-10" to HolidayDay(false, "国庆节补班"),
    )

    fun resolve(date: LocalDate, config: CalendarConfig): WorkdayResolution {
        val dateStr = date.toString()

        // 1. 单日手动覆写
        when (config.manualOverrides[dateStr]?.uppercase()) {
            "WORK" -> return WorkdayResolution(true, "手动设为上班", "OVERRIDE_WORK")
            "OFF" -> return WorkdayResolution(false, "手动设为休息", "OVERRIDE_OFF")
        }

        // 2. 请假区间
        for (range in config.leaveRanges) {
            val start = runCatching { LocalDate.parse(range.startDate) }.getOrNull() ?: continue
            val end = runCatching { LocalDate.parse(range.endDate) }.getOrNull() ?: continue
            if (!date.isBefore(start) && !date.isAfter(end)) {
                val label = if (range.note.isNotBlank()) "请假：${range.note}" else "请假区间"
                return WorkdayResolution(false, label, "LEAVE")
            }
        }

        // 3. 中国法定节假日与调休缓存
        if (config.useCnHolidays) {
            val yearStr = date.year.toString()
            val cachedYear = config.holidayCache[yearStr]
            val dayInfo = cachedYear?.get(dateStr)
                ?: if (yearStr == "2026" && cachedYear.isNullOrEmpty()) {
                    BUILTIN_2026_CN_HOLIDAYS[dateStr]
                } else {
                    null
                }
            if (dayInfo != null) {
                return if (dayInfo.isOffDay) {
                    WorkdayResolution(false, "法定节假日：${dayInfo.name}", "HOLIDAY")
                } else {
                    WorkdayResolution(true, "调休补班：${dayInfo.name}", "MAKEUP")
                }
            }
        }

        // 4. 默认周一至周五
        return when (date.dayOfWeek) {
            DayOfWeek.SATURDAY, DayOfWeek.SUNDAY -> WorkdayResolution(false, "周末休息", "WEEKEND")
            else -> WorkdayResolution(true, "常规工作日", "WEEKDAY")
        }
    }

    /**
     * 生成从 startDate 起连续 days 天的排班生效预览（复用统一优先级判定）。
     */
    fun previewDays(
        startDate: LocalDate,
        days: Int,
        config: CalendarConfig,
    ): List<DaySchedulePreview> {
        val safeDays = days.coerceIn(1, 31)
        return (0 until safeDays).map { offset ->
            val target = startDate.plusDays(offset.toLong())
            val res = resolve(target, config)
            DaySchedulePreview(
                date = target.toString(),
                dayOfWeek = target.dayOfWeek.value,
                isWorkday = res.isWorkday,
                reason = res.reason,
                source = res.source,
            )
        }
    }

    /**
     * 解析 holiday-cn JSON 格式：
     * { "year": 2026, "days": [ { "name": "元旦", "date": "2026-01-01", "isOffDay": true }, ... ] }
     */
    fun parseHolidayCnJson(rawJson: String): Map<String, HolidayDay> {
        val root = JSONObject(rawJson)
        val daysArray = root.optJSONArray("days") ?: return emptyMap()
        val result = mutableMapOf<String, HolidayDay>()
        for (i in 0 until daysArray.length()) {
            val item = daysArray.optJSONObject(i) ?: continue
            val date = item.optString("date", "").trim()
            if (date.isBlank()) continue
            val name = item.optString("name", "").trim()
            val isOffDay = item.optBoolean("isOffDay", true)
            result[date] = HolidayDay(isOffDay = isOffDay, name = name)
        }
        return result
    }

    /**
     * 从开源镜像拉取指定年份的中国法定节假日与调休数据。
     */
    fun fetchCnHolidays(year: Int): Result<Map<String, HolidayDay>> {
        val urls = listOf(
            "https://fastly.jsdelivr.net/gh/NateScarlet/holiday-cn@master/$year.json",
            "https://cdn.jsdelivr.net/gh/NateScarlet/holiday-cn@master/$year.json",
            "https://raw.githubusercontent.com/NateScarlet/holiday-cn/master/$year.json",
        )
        var lastError: Throwable? = null
        for (urlStr in urls) {
            try {
                val conn = (URL(urlStr).openConnection() as HttpURLConnection).apply {
                    requestMethod = "GET"
                    connectTimeout = 8_000
                    readTimeout = 10_000
                    setRequestProperty("User-Agent", "WorkAuto/1.0")
                }
                val code = conn.responseCode
                if (code in 200..299) {
                    val body = BufferedReader(InputStreamReader(conn.inputStream, Charsets.UTF_8))
                        .use { it.readText() }
                    conn.disconnect()
                    val parsed = parseHolidayCnJson(body)
                    if (parsed.isNotEmpty()) {
                        return Result.success(parsed)
                    }
                } else {
                    conn.disconnect()
                    lastError = IllegalStateException("HTTP $code from $urlStr")
                }
            } catch (e: Throwable) {
                lastError = e
            }
        }
        if (year == 2026) {
            return Result.success(BUILTIN_2026_CN_HOLIDAYS)
        }
        return Result.failure(lastError ?: IllegalStateException("节假日同步失败"))
    }
}
