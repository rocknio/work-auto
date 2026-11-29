package com.workauto.work_auto

import android.os.Handler
import android.os.Looper
import com.workauto.work_auto.core.*
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.time.LocalDate
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {

    private val ioExecutor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, METHOD_CHANNEL)
            .setMethodCallHandler { call, result ->
                handleMethodCall(call, result)
            }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, EVENT_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    EventBus.attach(events)
                }

                override fun onCancel(arguments: Any?) {
                    EventBus.attach(null)
                }
            })

        // 每次打开主界面自动校验一次排程与前台保活状态
        AlarmScheduler.reschedule(applicationContext, forceReroll = false)
    }

    private fun handleMethodCall(call: MethodCall, result: MethodChannel.Result) {
        val store = WorkAutoStore(applicationContext)
        when (call.method) {
            "getDashboardState" -> {
                val config = store.getAppConfig()
                val calendar = store.getCalendarConfig()
                val nextTask = AlarmScheduler.reschedule(
                    applicationContext,
                    forceReroll = false,
                    emitEvent = false,
                )
                val today = LocalDate.now()
                val todayStatus = WorkdayCalendar.resolve(today, calendar)
                val upcomingDays = WorkdayCalendar.previewDays(today, 7, calendar)
                val response = hashMapOf<String, Any?>(
                    "config" to config.toMap(),
                    "calendar" to calendar.toMap(),
                    "nextTask" to nextTask?.toMap(),
                    "nextTaskLabel" to ScheduleEngine.formatTaskDisplay(nextTask),
                    "todayDate" to today.toString(),
                    "todayIsWorkday" to todayStatus.isWorkday,
                    "todayReason" to todayStatus.reason,
                    "upcomingDays" to upcomingDays.map { it.toMap() },
                    "lastBootRecoveredAt" to store.getLastBootRecoveredAt(),
                    "isRunning" to PunchOrchestrator.isBusy(),
                    "permissions" to PermissionHelper.getStatusMap(applicationContext),
                    "recentHistory" to store.getPunchHistory().take(15).map { it.toMap() },
                    "logs" to store.getExecutionLogs().map { it.toMap() },
                )
                result.success(response)
            }

            "saveAppConfig" -> {
                val map = call.arguments as? Map<*, *>
                if (map == null) {
                    result.error("INVALID_ARG", "AppConfig 不能为空", null)
                    return
                }
                val newConfig = AppConfig.fromMap(map)
                store.saveAppConfig(newConfig)
                val nextTask = AlarmScheduler.reschedule(applicationContext, forceReroll = false)
                result.success(
                    hashMapOf(
                        "nextTask" to nextTask?.toMap(),
                        "nextTaskLabel" to ScheduleEngine.formatTaskDisplay(nextTask),
                    ),
                )
            }

            "saveCalendarConfig" -> {
                val map = call.arguments as? Map<*, *>
                if (map == null) {
                    result.error("INVALID_ARG", "CalendarConfig 不能为空", null)
                    return
                }
                val newCal = CalendarConfig.fromMap(map)
                store.saveCalendarConfig(newCal)
                val nextTask = AlarmScheduler.reschedule(applicationContext, forceReroll = false)
                result.success(
                    hashMapOf(
                        "nextTask" to nextTask?.toMap(),
                        "nextTaskLabel" to ScheduleEngine.formatTaskDisplay(nextTask),
                    ),
                )
            }

            "syncCnHolidays" -> {
                val year = (call.argument<Number>("year"))?.toInt() ?: LocalDate.now().year
                ioExecutor.execute {
                    val fetchResult = WorkdayCalendar.fetchCnHolidays(year)
                    mainHandler.post {
                        if (fetchResult.isSuccess) {
                            val days = fetchResult.getOrThrow()
                            val currentCal = store.getCalendarConfig()
                            val updatedCache = currentCal.holidayCache.toMutableMap()
                            updatedCache[year.toString()] = days
                            val updatedCal = currentCal.copy(
                                holidayCache = updatedCache,
                                lastHolidaySyncAt = System.currentTimeMillis(),
                            )
                            store.saveCalendarConfig(updatedCal)
                            val nextTask = AlarmScheduler.reschedule(applicationContext, forceReroll = false)
                            result.success(
                                hashMapOf(
                                    "ok" to true,
                                    "message" to "已同步 $year 年法定节假日与调休共 ${days.size} 条",
                                    "calendar" to updatedCal.toMap(),
                                    "nextTask" to nextTask?.toMap(),
                                    "nextTaskLabel" to ScheduleEngine.formatTaskDisplay(nextTask),
                                ),
                            )
                        } else {
                            result.success(
                                hashMapOf(
                                    "ok" to false,
                                    "message" to (fetchResult.exceptionOrNull()?.message ?: "同步失败"),
                                ),
                            )
                        }
                    }
                }
            }

            "rerollNextSchedule" -> {
                val nextTask = AlarmScheduler.reschedule(applicationContext, forceReroll = true)
                result.success(
                    hashMapOf(
                        "nextTask" to nextTask?.toMap(),
                        "nextTaskLabel" to ScheduleEngine.formatTaskDisplay(nextTask),
                    ),
                )
            }

            "skipToday" -> {
                val shiftArg = call.argument<String>("shift")?.uppercase() ?: "ALL"
                val todayStr = LocalDate.now().toString()
                val currentCal = store.getCalendarConfig()
                val updatedSkipped = currentCal.skippedSlots.toMutableSet()
                when (shiftArg) {
                    "MORNING" -> updatedSkipped.add("$todayStr:MORNING")
                    "EVENING" -> updatedSkipped.add("$todayStr:EVENING")
                    "UNSKIP_MORNING" -> updatedSkipped.remove("$todayStr:MORNING")
                    "UNSKIP_EVENING" -> updatedSkipped.remove("$todayStr:EVENING")
                    "CLEAR_TODAY" -> {
                        updatedSkipped.remove("$todayStr:MORNING")
                        updatedSkipped.remove("$todayStr:EVENING")
                    }
                    else -> {
                        updatedSkipped.add("$todayStr:MORNING")
                        updatedSkipped.add("$todayStr:EVENING")
                    }
                }
                val updatedCal = currentCal.copy(skippedSlots = updatedSkipped)
                store.saveCalendarConfig(updatedCal)
                val nextTask = AlarmScheduler.reschedule(applicationContext, forceReroll = false)
                result.success(
                    hashMapOf(
                        "calendar" to updatedCal.toMap(),
                        "nextTask" to nextTask?.toMap(),
                        "nextTaskLabel" to ScheduleEngine.formatTaskDisplay(nextTask),
                    ),
                )
            }

            "runDryRun" -> {
                val shift = ShiftType.fromString(call.argument<String>("shift"))
                val (started, msg) = PunchOrchestrator.startRun(
                    context = applicationContext,
                    shift = shift,
                    mode = RunMode.DRY_RUN,
                )
                result.success(hashMapOf("started" to started, "message" to msg))
            }

            "runManualPunch" -> {
                val shift = ShiftType.fromString(call.argument<String>("shift"))
                val (started, msg) = PunchOrchestrator.startRun(
                    context = applicationContext,
                    shift = shift,
                    mode = RunMode.MANUAL_RUN,
                )
                result.success(hashMapOf("started" to started, "message" to msg))
            }

            "stopCurrentRun" -> {
                result.success(PunchOrchestrator.stopCurrentRun())
            }

            "sendTestServerChan" -> {
                val sendKey = call.argument<String>("sendKey")?.trim().orEmpty()
                ioExecutor.execute {
                    val pushRes = ServerChanNotifier.send(
                        sendKey = sendKey,
                        title = "✅ WorkAuto 推送测试成功",
                        desp = "这是一条来自 **WorkAuto 企业微信打卡助手** 的 Server酱（经典版）测试消息。\n\n收到本消息即表示你的 SendKey 配置无误，后续打卡结果和异常告警都会推送到此微信。",
                    )
                    mainHandler.post {
                        result.success(
                            hashMapOf(
                                "ok" to pushRes.ok,
                                "message" to pushRes.message,
                            ),
                        )
                    }
                }
            }

            "getPermissionsStatus" -> {
                result.success(PermissionHelper.getStatusMap(applicationContext))
            }

            "openPermissionSettings" -> {
                val type = call.argument<String>("type") ?: ""
                result.success(PermissionHelper.openPermissionSettings(applicationContext, type))
            }

            "getExecutionLogs" -> {
                result.success(store.getExecutionLogs().map { it.toMap() })
            }

            "clearExecutionLogs" -> {
                store.clearExecutionLogs()
                result.success(true)
            }

            else -> result.notImplemented()
        }
    }

    override fun onDestroy() {
        ioExecutor.shutdown()
        super.onDestroy()
    }

    companion object {
        private const val METHOD_CHANNEL = "com.workauto/bridge"
        private const val EVENT_CHANNEL = "com.workauto/events"
    }
}
