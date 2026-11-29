package com.workauto.work_auto.core

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject

/**
 * 原生本地持久化存储（SharedPreferences + JSON），
 * 无需拉起 Flutter 引擎即可在后台广播/服务中读写全部配置、历史、节假日与日志。
 */
class WorkAutoStore(context: Context) {

    private val prefs = context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    @Synchronized
    fun getAppConfig(): AppConfig {
        val raw = prefs.getString(KEY_APP_CONFIG, null) ?: return AppConfig()
        return runCatching { AppConfig.fromJson(JSONObject(raw)) }.getOrDefault(AppConfig())
    }

    @Synchronized
    fun saveAppConfig(config: AppConfig) {
        prefs.edit().putString(KEY_APP_CONFIG, config.toJson().toString()).apply()
    }

    @Synchronized
    fun getCalendarConfig(): CalendarConfig {
        val raw = prefs.getString(KEY_CALENDAR_CONFIG, null) ?: return CalendarConfig()
        return runCatching { CalendarConfig.fromJson(JSONObject(raw)) }.getOrDefault(CalendarConfig())
    }

    @Synchronized
    fun saveCalendarConfig(config: CalendarConfig) {
        prefs.edit().putString(KEY_CALENDAR_CONFIG, config.toJson().toString()).apply()
    }

    @Synchronized
    fun getScheduledTask(): ScheduledTask? {
        val raw = prefs.getString(KEY_SCHEDULED_TASK, null) ?: return null
        return runCatching { ScheduledTask.fromJson(JSONObject(raw)) }.getOrNull()
    }

    @Synchronized
    fun saveScheduledTask(task: ScheduledTask?) {
        if (task == null) {
            prefs.edit().remove(KEY_SCHEDULED_TASK).apply()
        } else {
            prefs.edit().putString(KEY_SCHEDULED_TASK, task.toJson().toString()).apply()
        }
    }

    @Synchronized
    fun getPunchHistory(): List<PunchHistoryEntry> {
        val raw = prefs.getString(KEY_PUNCH_HISTORY, null) ?: return emptyList()
        return runCatching {
            val arr = JSONArray(raw)
            buildList {
                for (i in 0 until arr.length()) {
                    val obj = arr.optJSONObject(i) ?: continue
                    add(PunchHistoryEntry.fromJson(obj))
                }
            }
        }.getOrDefault(emptyList())
    }

    @Synchronized
    fun getRecentMinutesForShift(shift: ShiftType, limit: Int): List<Int> {
        return getPunchHistory()
            .asSequence()
            .filter { it.shift == shift }
            .sortedByDescending { it.recordedAt }
            .take(limit)
            .map { it.minuteOfDay }
            .toList()
    }

    @Synchronized
    fun recordPunchHistory(entry: PunchHistoryEntry) {
        val current = getPunchHistory().toMutableList()
        current.add(0, entry)
        val trimmed = current.take(MAX_HISTORY_ITEMS)
        val arr = JSONArray().apply { trimmed.forEach { put(it.toJson()) } }
        prefs.edit().putString(KEY_PUNCH_HISTORY, arr.toString()).apply()
    }

    @Synchronized
    fun getExecutionLogs(): List<ExecutionLog> {
        val raw = prefs.getString(KEY_EXECUTION_LOGS, null) ?: return emptyList()
        return runCatching {
            val arr = JSONArray(raw)
            buildList {
                for (i in 0 until arr.length()) {
                    val obj = arr.optJSONObject(i) ?: continue
                    add(ExecutionLog.fromJson(obj))
                }
            }
        }.getOrDefault(emptyList())
    }

    @Synchronized
    fun appendExecutionLog(log: ExecutionLog) {
        val current = getExecutionLogs().toMutableList()
        current.add(0, log)
        val trimmed = current.take(MAX_LOG_ITEMS)
        val arr = JSONArray().apply { trimmed.forEach { put(it.toJson()) } }
        prefs.edit().putString(KEY_EXECUTION_LOGS, arr.toString()).apply()
    }

    @Synchronized
    fun clearExecutionLogs() {
        prefs.edit().remove(KEY_EXECUTION_LOGS).apply()
    }

    @Synchronized
    fun getLastHandledBootCount(): Int = prefs.getInt(KEY_LAST_BOOT_COUNT, -1)

    @Synchronized
    fun getLastBootRecoveredAt(): Long = prefs.getLong(KEY_LAST_BOOT_RECOVERED_AT, 0L)

    @Synchronized
    fun recordBootRecovery(bootCount: Int, timestampMs: Long) {
        prefs.edit()
            .putInt(KEY_LAST_BOOT_COUNT, bootCount)
            .putLong(KEY_LAST_BOOT_RECOVERED_AT, timestampMs)
            .apply()
    }

    companion object {
        private const val PREFS_NAME = "workauto_prefs"
        private const val KEY_APP_CONFIG = "app_config"
        private const val KEY_CALENDAR_CONFIG = "calendar_config"
        private const val KEY_SCHEDULED_TASK = "scheduled_task"
        private const val KEY_PUNCH_HISTORY = "punch_history"
        private const val KEY_EXECUTION_LOGS = "execution_logs"
        private const val KEY_LAST_BOOT_COUNT = "last_boot_count"
        private const val KEY_LAST_BOOT_RECOVERED_AT = "last_boot_recovered_at"
        private const val MAX_HISTORY_ITEMS = 60
        private const val MAX_LOG_ITEMS = 100
    }
}
