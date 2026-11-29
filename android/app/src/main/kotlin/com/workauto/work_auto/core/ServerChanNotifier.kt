package com.workauto.work_auto.core

import org.json.JSONObject
import java.io.BufferedReader
import java.io.InputStreamReader
import java.io.OutputStreamWriter
import java.net.HttpURLConnection
import java.net.URL
import java.net.URLEncoder

data class PushResult(
    val ok: Boolean,
    val message: String,
)

/**
 * Server酱（经典版 Turbo）个人微信消息推送：
 * POST https://sctapi.ftqq.com/{SENDKEY}.send
 */
object ServerChanNotifier {

    fun send(sendKey: String, title: String, desp: String): PushResult {
        val key = sendKey.trim()
        if (key.isBlank()) {
            return PushResult(false, "未配置 Server酱 SendKey")
        }
        val safeTitle = title.take(32)
        val endpoint = "https://sctapi.ftqq.com/$key.send"

        var lastMessage = "请求失败"
        for (attempt in 1..2) {
            try {
                val conn = (URL(endpoint).openConnection() as HttpURLConnection).apply {
                    requestMethod = "POST"
                    connectTimeout = 10_000
                    readTimeout = 15_000
                    doOutput = true
                    setRequestProperty("Content-Type", "application/x-www-form-urlencoded; charset=UTF-8")
                    setRequestProperty("User-Agent", "WorkAuto/1.0")
                }

                val formBody = buildString {
                    append("title=").append(URLEncoder.encode(safeTitle, "UTF-8"))
                    append("&desp=").append(URLEncoder.encode(desp, "UTF-8"))
                }

                OutputStreamWriter(conn.outputStream, Charsets.UTF_8).use { writer ->
                    writer.write(formBody)
                    writer.flush()
                }

                val statusCode = conn.responseCode
                val stream = if (statusCode in 200..299) conn.inputStream else conn.errorStream
                val body = stream?.let {
                    BufferedReader(InputStreamReader(it, Charsets.UTF_8)).use { r -> r.readText() }
                }.orEmpty()
                conn.disconnect()

                if (statusCode in 200..299) {
                    val json = runCatching { JSONObject(body) }.getOrNull()
                    val code = json?.optInt("code", -1) ?: -1
                    if (code == 0) {
                        return PushResult(true, "推送成功")
                    }
                    lastMessage = json?.optString("message")?.ifBlank { body } ?: "HTTP $statusCode: $body"
                } else {
                    lastMessage = "HTTP $statusCode: ${body.take(160)}"
                }
            } catch (e: Throwable) {
                lastMessage = e.message ?: e.javaClass.simpleName
            }
            if (attempt == 1) {
                try {
                    Thread.sleep(1500)
                } catch (_: InterruptedException) {
                    break
                }
            }
        }
        return PushResult(false, lastMessage)
    }
}
