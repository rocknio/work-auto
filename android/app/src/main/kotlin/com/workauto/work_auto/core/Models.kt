package com.workauto.work_auto.core

import org.json.JSONArray
import org.json.JSONObject

enum class ShiftType {
    MORNING,
    EVENING;

    fun displayName(): String = when (this) {
        MORNING -> "上班"
        EVENING -> "下班"
    }

    companion object {
        fun fromString(raw: String?): ShiftType = when (raw?.uppercase()) {
            "EVENING" -> EVENING
            else -> MORNING
        }
    }
}

enum class RunMode {
    SCHEDULED,
    MANUAL_RUN,
    DRY_RUN;

    fun displayName(): String = when (this) {
        SCHEDULED -> "定时任务"
        MANUAL_RUN -> "手动执行"
        DRY_RUN -> "演练模式"
    }

    companion object {
        fun fromString(raw: String?): RunMode = when (raw?.uppercase()) {
            "MANUAL_RUN" -> MANUAL_RUN
            "DRY_RUN" -> DRY_RUN
            else -> SCHEDULED
        }
    }
}

enum class ExecutionStatus {
    SUCCESS,
    SKIPPED_ALREADY_PUNCHED,
    ABORTED_EARLY_LEAVE,
    ABORTED_OUTSIDE_RANGE,
    FAILED_ACCESSIBILITY_OFF,
    FAILED_WECOM_NOT_INSTALLED,
    FAILED_TIMEOUT,
    FAILED_UNKNOWN,
    DRY_RUN_DONE;

    fun isPositive(): Boolean =
        this == SUCCESS || this == SKIPPED_ALREADY_PUNCHED || this == DRY_RUN_DONE

    fun displayName(): String = when (this) {
        SUCCESS -> "打卡成功"
        SKIPPED_ALREADY_PUNCHED -> "已打卡跳过"
        ABORTED_EARLY_LEAVE -> "防早退中止"
        ABORTED_OUTSIDE_RANGE -> "防外勤中止"
        FAILED_ACCESSIBILITY_OFF -> "无障碍未开启"
        FAILED_WECOM_NOT_INSTALLED -> "未安装企业微信"
        FAILED_TIMEOUT -> "页面超时失败"
        FAILED_UNKNOWN -> "执行异常"
        DRY_RUN_DONE -> "演练完成"
    }

    companion object {
        fun fromString(raw: String?): ExecutionStatus =
            entries.firstOrNull { it.name == raw?.uppercase() } ?: FAILED_UNKNOWN
    }
}

data class ShiftWindow(
    val enabled: Boolean,
    val startMinutes: Int,
    val endMinutes: Int,
) {
    fun toJson(): JSONObject = JSONObject().apply {
        put("enabled", enabled)
        put("startMinutes", startMinutes)
        put("endMinutes", endMinutes)
    }

    fun toMap(): Map<String, Any> = mapOf(
        "enabled" to enabled,
        "startMinutes" to startMinutes,
        "endMinutes" to endMinutes,
    )

    companion object {
        fun fromJson(obj: JSONObject?, defaultStart: Int, defaultEnd: Int): ShiftWindow {
            if (obj == null) return ShiftWindow(true, defaultStart, defaultEnd)
            val start = obj.optInt("startMinutes", defaultStart).coerceIn(0, 1439)
            val end = obj.optInt("endMinutes", defaultEnd).coerceIn(start, 1439)
            return ShiftWindow(
                enabled = obj.optBoolean("enabled", true),
                startMinutes = start,
                endMinutes = end,
            )
        }

        fun fromMap(map: Map<*, *>?, defaultStart: Int, defaultEnd: Int): ShiftWindow {
            if (map == null) return ShiftWindow(true, defaultStart, defaultEnd)
            val start = (map["startMinutes"] as? Number)?.toInt()?.coerceIn(0, 1439) ?: defaultStart
            val end = (map["endMinutes"] as? Number)?.toInt()?.coerceIn(start, 1439) ?: defaultEnd
            val enabled = (map["enabled"] as? Boolean) ?: true
            return ShiftWindow(enabled, start, end)
        }
    }
}

data class AppConfig(
    val enabled: Boolean = true,
    val morning: ShiftWindow = ShiftWindow(true, 8 * 60 + 40, 8 * 60 + 55),
    val evening: ShiftWindow = ShiftWindow(true, 18 * 60 + 5, 18 * 60 + 25),
    val antiRepeatWindowSize: Int = 5,
    val minDiffFromLastMinutes: Int = 3,
    val allowUpdateEveningPunch: Boolean = false,
    val keepAliveEnabled: Boolean = true,
    val serverChanSendKey: String = "",
    val notifyOnSuccess: Boolean = true,
    val notifyOnFailure: Boolean = true,
    val notifyOnBoot: Boolean = true,
    val wecomPackageName: String = "com.tencent.wework",
    val morningAutoWaitSeconds: Int = 8,
    val locationWaitTimeoutSeconds: Int = 15,
    val maxRetryCount: Int = 2,
    val retryDelaySeconds: Int = 30,
    val themeMode: String = "system", // "system" | "light" | "dark"
    val autoStartOnBoot: Boolean = true,
    val launchAppOnBoot: Boolean = false,
) {
    fun windowFor(shift: ShiftType): ShiftWindow = when (shift) {
        ShiftType.MORNING -> morning
        ShiftType.EVENING -> evening
    }

    fun toJson(): JSONObject = JSONObject().apply {
        put("enabled", enabled)
        put("morning", morning.toJson())
        put("evening", evening.toJson())
        put("antiRepeatWindowSize", antiRepeatWindowSize)
        put("minDiffFromLastMinutes", minDiffFromLastMinutes)
        put("allowUpdateEveningPunch", allowUpdateEveningPunch)
        put("keepAliveEnabled", keepAliveEnabled)
        put("serverChanSendKey", serverChanSendKey)
        put("notifyOnSuccess", notifyOnSuccess)
        put("notifyOnFailure", notifyOnFailure)
        put("notifyOnBoot", notifyOnBoot)
        put("wecomPackageName", wecomPackageName)
        put("morningAutoWaitSeconds", morningAutoWaitSeconds)
        put("locationWaitTimeoutSeconds", locationWaitTimeoutSeconds)
        put("maxRetryCount", maxRetryCount)
        put("retryDelaySeconds", retryDelaySeconds)
        put("themeMode", themeMode)
        put("autoStartOnBoot", autoStartOnBoot)
        put("launchAppOnBoot", launchAppOnBoot)
    }

    fun toMap(): Map<String, Any> = mapOf(
        "enabled" to enabled,
        "morning" to morning.toMap(),
        "evening" to evening.toMap(),
        "antiRepeatWindowSize" to antiRepeatWindowSize,
        "minDiffFromLastMinutes" to minDiffFromLastMinutes,
        "allowUpdateEveningPunch" to allowUpdateEveningPunch,
        "keepAliveEnabled" to keepAliveEnabled,
        "serverChanSendKey" to serverChanSendKey,
        "notifyOnSuccess" to notifyOnSuccess,
        "notifyOnFailure" to notifyOnFailure,
        "notifyOnBoot" to notifyOnBoot,
        "wecomPackageName" to wecomPackageName,
        "morningAutoWaitSeconds" to morningAutoWaitSeconds,
        "locationWaitTimeoutSeconds" to locationWaitTimeoutSeconds,
        "maxRetryCount" to maxRetryCount,
        "retryDelaySeconds" to retryDelaySeconds,
        "themeMode" to themeMode,
        "autoStartOnBoot" to autoStartOnBoot,
        "launchAppOnBoot" to launchAppOnBoot,
    )

    companion object {
        private fun normalizeThemeMode(raw: String?): String = when (raw?.lowercase()) {
            "light" -> "light"
            "dark" -> "dark"
            else -> "system"
        }

        fun fromJson(obj: JSONObject?): AppConfig {
            if (obj == null) return AppConfig()
            return AppConfig(
                enabled = obj.optBoolean("enabled", true),
                morning = ShiftWindow.fromJson(obj.optJSONObject("morning"), 520, 535),
                evening = ShiftWindow.fromJson(obj.optJSONObject("evening"), 1085, 1105),
                antiRepeatWindowSize = obj.optInt("antiRepeatWindowSize", 5).coerceIn(1, 20),
                minDiffFromLastMinutes = obj.optInt("minDiffFromLastMinutes", 3).coerceIn(0, 30),
                allowUpdateEveningPunch = obj.optBoolean("allowUpdateEveningPunch", false),
                keepAliveEnabled = obj.optBoolean("keepAliveEnabled", true),
                serverChanSendKey = obj.optString("serverChanSendKey", "").trim(),
                notifyOnSuccess = obj.optBoolean("notifyOnSuccess", true),
                notifyOnFailure = obj.optBoolean("notifyOnFailure", true),
                notifyOnBoot = obj.optBoolean("notifyOnBoot", true),
                wecomPackageName = obj.optString("wecomPackageName", "com.tencent.wework").ifBlank {
                    "com.tencent.wework"
                },
                morningAutoWaitSeconds = obj.optInt("morningAutoWaitSeconds", 8).coerceIn(3, 30),
                locationWaitTimeoutSeconds = obj.optInt("locationWaitTimeoutSeconds", 15).coerceIn(5, 45),
                maxRetryCount = obj.optInt("maxRetryCount", 2).coerceIn(0, 5),
                retryDelaySeconds = obj.optInt("retryDelaySeconds", 30).coerceIn(10, 120),
                themeMode = normalizeThemeMode(obj.optString("themeMode", "system")),
                autoStartOnBoot = obj.optBoolean("autoStartOnBoot", true),
                launchAppOnBoot = obj.optBoolean("launchAppOnBoot", false),
            )
        }

        fun fromMap(map: Map<*, *>): AppConfig {
            return AppConfig(
                enabled = (map["enabled"] as? Boolean) ?: true,
                morning = ShiftWindow.fromMap(map["morning"] as? Map<*, *>, 520, 535),
                evening = ShiftWindow.fromMap(map["evening"] as? Map<*, *>, 1085, 1105),
                antiRepeatWindowSize = (map["antiRepeatWindowSize"] as? Number)?.toInt()?.coerceIn(1, 20) ?: 5,
                minDiffFromLastMinutes = (map["minDiffFromLastMinutes"] as? Number)?.toInt()?.coerceIn(0, 30) ?: 3,
                allowUpdateEveningPunch = (map["allowUpdateEveningPunch"] as? Boolean) ?: false,
                keepAliveEnabled = (map["keepAliveEnabled"] as? Boolean) ?: true,
                serverChanSendKey = (map["serverChanSendKey"] as? String)?.trim() ?: "",
                notifyOnSuccess = (map["notifyOnSuccess"] as? Boolean) ?: true,
                notifyOnFailure = (map["notifyOnFailure"] as? Boolean) ?: true,
                notifyOnBoot = (map["notifyOnBoot"] as? Boolean) ?: true,
                wecomPackageName = (map["wecomPackageName"] as? String)?.trim().orEmpty().ifBlank {
                    "com.tencent.wework"
                },
                morningAutoWaitSeconds = (map["morningAutoWaitSeconds"] as? Number)?.toInt()?.coerceIn(3, 30) ?: 8,
                locationWaitTimeoutSeconds = (map["locationWaitTimeoutSeconds"] as? Number)?.toInt()?.coerceIn(5, 45) ?: 15,
                maxRetryCount = (map["maxRetryCount"] as? Number)?.toInt()?.coerceIn(0, 5) ?: 2,
                retryDelaySeconds = (map["retryDelaySeconds"] as? Number)?.toInt()?.coerceIn(10, 120) ?: 30,
                themeMode = normalizeThemeMode(map["themeMode"] as? String),
                autoStartOnBoot = (map["autoStartOnBoot"] as? Boolean) ?: true,
                launchAppOnBoot = (map["launchAppOnBoot"] as? Boolean) ?: false,
            )
        }
    }
}

data class HolidayDay(
    val isOffDay: Boolean,
    val name: String,
) {
    fun toJson(): JSONObject = JSONObject().apply {
        put("isOffDay", isOffDay)
        put("name", name)
    }

    fun toMap(): Map<String, Any> = mapOf(
        "isOffDay" to isOffDay,
        "name" to name,
    )

    companion object {
        fun fromJson(obj: JSONObject): HolidayDay = HolidayDay(
            isOffDay = obj.optBoolean("isOffDay", true),
            name = obj.optString("name", ""),
        )

        fun fromMap(map: Map<*, *>): HolidayDay = HolidayDay(
            isOffDay = (map["isOffDay"] as? Boolean) ?: true,
            name = (map["name"] as? String) ?: "",
        )
    }
}

data class LeaveRange(
    val id: String,
    val startDate: String, // YYYY-MM-DD
    val endDate: String,   // YYYY-MM-DD
    val note: String = "",
) {
    fun toJson(): JSONObject = JSONObject().apply {
        put("id", id)
        put("startDate", startDate)
        put("endDate", endDate)
        put("note", note)
    }

    fun toMap(): Map<String, Any> = mapOf(
        "id" to id,
        "startDate" to startDate,
        "endDate" to endDate,
        "note" to note,
    )

    companion object {
        fun fromJson(obj: JSONObject): LeaveRange = LeaveRange(
            id = obj.optString("id", "lv_${System.currentTimeMillis()}"),
            startDate = obj.optString("startDate", ""),
            endDate = obj.optString("endDate", ""),
            note = obj.optString("note", ""),
        )

        fun fromMap(map: Map<*, *>): LeaveRange = LeaveRange(
            id = (map["id"] as? String)?.ifBlank { null } ?: "lv_${System.currentTimeMillis()}",
            startDate = (map["startDate"] as? String)?.trim() ?: "",
            endDate = (map["endDate"] as? String)?.trim() ?: "",
            note = (map["note"] as? String)?.trim() ?: "",
        )
    }
}

data class CalendarConfig(
    val useCnHolidays: Boolean = true,
    val holidayCache: Map<String, Map<String, HolidayDay>> = emptyMap(),
    val manualOverrides: Map<String, String> = emptyMap(), // date -> "WORK" | "OFF"
    val leaveRanges: List<LeaveRange> = emptyList(),
    val skippedSlots: Set<String> = emptySet(), // "YYYY-MM-DD:MORNING"
    val lastHolidaySyncAt: Long = 0L,
) {
    fun toJson(): JSONObject = JSONObject().apply {
        put("useCnHolidays", useCnHolidays)
        put("holidayCache", JSONObject().apply {
            holidayCache.forEach { (year, days) ->
                put(year, JSONObject().apply {
                    days.forEach { (date, info) -> put(date, info.toJson()) }
                })
            }
        })
        put("manualOverrides", JSONObject().apply {
            manualOverrides.forEach { (date, mode) -> put(date, mode) }
        })
        put("leaveRanges", JSONArray().apply {
            leaveRanges.forEach { put(it.toJson()) }
        })
        put("skippedSlots", JSONArray().apply {
            skippedSlots.sorted().forEach { put(it) }
        })
        put("lastHolidaySyncAt", lastHolidaySyncAt)
    }

    fun toMap(): Map<String, Any> = mapOf(
        "useCnHolidays" to useCnHolidays,
        "holidayCache" to holidayCache.mapValues { (_, days) ->
            days.mapValues { (_, info) -> info.toMap() }
        },
        "manualOverrides" to manualOverrides,
        "leaveRanges" to leaveRanges.map { it.toMap() },
        "skippedSlots" to skippedSlots.sorted(),
        "lastHolidaySyncAt" to lastHolidaySyncAt,
    )

    companion object {
        fun fromJson(obj: JSONObject?): CalendarConfig {
            if (obj == null) return CalendarConfig()
            val cacheMap = mutableMapOf<String, Map<String, HolidayDay>>()
            val cacheObj = obj.optJSONObject("holidayCache")
            if (cacheObj != null) {
                val yearKeys = cacheObj.keys()
                while (yearKeys.hasNext()) {
                    val year = yearKeys.next()
                    val yearObj = cacheObj.optJSONObject(year) ?: continue
                    val dayMap = mutableMapOf<String, HolidayDay>()
                    val dayKeys = yearObj.keys()
                    while (dayKeys.hasNext()) {
                        val date = dayKeys.next()
                        val dayObj = yearObj.optJSONObject(date) ?: continue
                        dayMap[date] = HolidayDay.fromJson(dayObj)
                    }
                    cacheMap[year] = dayMap
                }
            }

            val overrides = mutableMapOf<String, String>()
            val overridesObj = obj.optJSONObject("manualOverrides")
            if (overridesObj != null) {
                val keys = overridesObj.keys()
                while (keys.hasNext()) {
                    val date = keys.next()
                    val v = overridesObj.optString(date, "").uppercase()
                    if (v == "WORK" || v == "OFF") overrides[date] = v
                }
            }

            val leaves = mutableListOf<LeaveRange>()
            val leavesArr = obj.optJSONArray("leaveRanges")
            if (leavesArr != null) {
                for (i in 0 until leavesArr.length()) {
                    val item = leavesArr.optJSONObject(i) ?: continue
                    val range = LeaveRange.fromJson(item)
                    if (range.startDate.isNotBlank() && range.endDate.isNotBlank()) {
                        leaves.add(range)
                    }
                }
            }

            val skipped = mutableSetOf<String>()
            val skippedArr = obj.optJSONArray("skippedSlots")
            if (skippedArr != null) {
                for (i in 0 until skippedArr.length()) {
                    val slot = skippedArr.optString(i, "")
                    if (slot.isNotBlank()) skipped.add(slot)
                }
            }

            return CalendarConfig(
                useCnHolidays = obj.optBoolean("useCnHolidays", true),
                holidayCache = cacheMap,
                manualOverrides = overrides,
                leaveRanges = leaves,
                skippedSlots = skipped,
                lastHolidaySyncAt = obj.optLong("lastHolidaySyncAt", 0L),
            )
        }

        fun fromMap(map: Map<*, *>): CalendarConfig {
            val cacheMap = mutableMapOf<String, Map<String, HolidayDay>>()
            val rawCache = map["holidayCache"] as? Map<*, *>
            rawCache?.forEach { (yearKey, daysVal) ->
                val year = yearKey?.toString() ?: return@forEach
                val daysMap = daysVal as? Map<*, *> ?: return@forEach
                val parsedDays = mutableMapOf<String, HolidayDay>()
                daysMap.forEach { (dateKey, infoVal) ->
                    val date = dateKey?.toString() ?: return@forEach
                    val infoMap = infoVal as? Map<*, *> ?: return@forEach
                    parsedDays[date] = HolidayDay.fromMap(infoMap)
                }
                cacheMap[year] = parsedDays
            }

            val overrides = mutableMapOf<String, String>()
            (map["manualOverrides"] as? Map<*, *>)?.forEach { (k, v) ->
                val date = k?.toString() ?: return@forEach
                val mode = v?.toString()?.uppercase() ?: return@forEach
                if (mode == "WORK" || mode == "OFF") overrides[date] = mode
            }

            val leaves = (map["leaveRanges"] as? List<*>)?.mapNotNull { item ->
                val itemMap = item as? Map<*, *> ?: return@mapNotNull null
                val r = LeaveRange.fromMap(itemMap)
                if (r.startDate.isNotBlank() && r.endDate.isNotBlank()) r else null
            } ?: emptyList()

            val skipped = (map["skippedSlots"] as? List<*>)
                ?.mapNotNull { it?.toString()?.takeIf { s -> s.isNotBlank() } }
                ?.toSet()
                ?: emptySet()

            return CalendarConfig(
                useCnHolidays = (map["useCnHolidays"] as? Boolean) ?: true,
                holidayCache = cacheMap,
                manualOverrides = overrides,
                leaveRanges = leaves,
                skippedSlots = skipped,
                lastHolidaySyncAt = (map["lastHolidaySyncAt"] as? Number)?.toLong() ?: 0L,
            )
        }
    }
}

data class ScheduledTask(
    val date: String, // YYYY-MM-DD
    val shift: ShiftType,
    val triggerEpochMillis: Long,
    val minuteOfDay: Int,
    val secondOfMinute: Int,
    val generatedAt: Long,
) {
    fun slotKey(): String = "$date:${shift.name}"

    fun formattedTime(): String {
        val h = minuteOfDay / 60
        val m = minuteOfDay % 60
        return String.format("%02d:%02d:%02d", h, m, secondOfMinute)
    }

    fun toJson(): JSONObject = JSONObject().apply {
        put("date", date)
        put("shift", shift.name)
        put("triggerEpochMillis", triggerEpochMillis)
        put("minuteOfDay", minuteOfDay)
        put("secondOfMinute", secondOfMinute)
        put("generatedAt", generatedAt)
    }

    fun toMap(): Map<String, Any> = mapOf(
        "date" to date,
        "shift" to shift.name,
        "triggerEpochMillis" to triggerEpochMillis,
        "minuteOfDay" to minuteOfDay,
        "secondOfMinute" to secondOfMinute,
        "generatedAt" to generatedAt,
    )

    companion object {
        fun fromJson(obj: JSONObject?): ScheduledTask? {
            if (obj == null) return null
            val date = obj.optString("date", "")
            val trigger = obj.optLong("triggerEpochMillis", 0L)
            if (date.isBlank() || trigger <= 0L) return null
            return ScheduledTask(
                date = date,
                shift = ShiftType.fromString(obj.optString("shift")),
                triggerEpochMillis = trigger,
                minuteOfDay = obj.optInt("minuteOfDay", 0),
                secondOfMinute = obj.optInt("secondOfMinute", 0),
                generatedAt = obj.optLong("generatedAt", 0L),
            )
        }
    }
}

data class PunchHistoryEntry(
    val date: String,
    val shift: ShiftType,
    val minuteOfDay: Int,
    val secondOfMinute: Int,
    val status: ExecutionStatus,
    val recordedAt: Long,
) {
    fun toJson(): JSONObject = JSONObject().apply {
        put("date", date)
        put("shift", shift.name)
        put("minuteOfDay", minuteOfDay)
        put("secondOfMinute", secondOfMinute)
        put("status", status.name)
        put("recordedAt", recordedAt)
    }

    fun toMap(): Map<String, Any> = mapOf(
        "date" to date,
        "shift" to shift.name,
        "minuteOfDay" to minuteOfDay,
        "secondOfMinute" to secondOfMinute,
        "status" to status.name,
        "recordedAt" to recordedAt,
    )

    companion object {
        fun fromJson(obj: JSONObject): PunchHistoryEntry = PunchHistoryEntry(
            date = obj.optString("date", ""),
            shift = ShiftType.fromString(obj.optString("shift")),
            minuteOfDay = obj.optInt("minuteOfDay", 0),
            secondOfMinute = obj.optInt("secondOfMinute", 0),
            status = ExecutionStatus.fromString(obj.optString("status")),
            recordedAt = obj.optLong("recordedAt", 0L),
        )
    }
}

data class ExecutionLog(
    val id: String,
    val timestamp: Long,
    val shift: ShiftType,
    val mode: RunMode,
    val status: ExecutionStatus,
    val summary: String,
    val recognizedTexts: List<String>,
    val attempts: Int,
    val durationMs: Long,
    val steps: List<String>,
) {
    fun toJson(): JSONObject = JSONObject().apply {
        put("id", id)
        put("timestamp", timestamp)
        put("shift", shift.name)
        put("mode", mode.name)
        put("status", status.name)
        put("summary", summary)
        put("recognizedTexts", JSONArray().apply { recognizedTexts.forEach { put(it) } })
        put("attempts", attempts)
        put("durationMs", durationMs)
        put("steps", JSONArray().apply { steps.forEach { put(it) } })
    }

    fun toMap(): Map<String, Any> = mapOf(
        "id" to id,
        "timestamp" to timestamp,
        "shift" to shift.name,
        "mode" to mode.name,
        "status" to status.name,
        "summary" to summary,
        "recognizedTexts" to recognizedTexts,
        "attempts" to attempts,
        "durationMs" to durationMs,
        "steps" to steps,
    )

    companion object {
        fun fromJson(obj: JSONObject): ExecutionLog {
            val texts = mutableListOf<String>()
            val textsArr = obj.optJSONArray("recognizedTexts")
            if (textsArr != null) {
                for (i in 0 until textsArr.length()) {
                    texts.add(textsArr.optString(i, ""))
                }
            }
            val stepsList = mutableListOf<String>()
            val stepsArr = obj.optJSONArray("steps")
            if (stepsArr != null) {
                for (i in 0 until stepsArr.length()) {
                    stepsList.add(stepsArr.optString(i, ""))
                }
            }
            return ExecutionLog(
                id = obj.optString("id", "log_${System.currentTimeMillis()}"),
                timestamp = obj.optLong("timestamp", 0L),
                shift = ShiftType.fromString(obj.optString("shift")),
                mode = RunMode.fromString(obj.optString("mode")),
                status = ExecutionStatus.fromString(obj.optString("status")),
                summary = obj.optString("summary", ""),
                recognizedTexts = texts,
                attempts = obj.optInt("attempts", 1),
                durationMs = obj.optLong("durationMs", 0L),
                steps = stepsList,
            )
        }
    }
}
