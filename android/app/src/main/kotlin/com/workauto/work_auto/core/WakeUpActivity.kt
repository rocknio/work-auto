package com.workauto.work_auto.core

import android.app.KeyguardManager
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.view.WindowManager
import android.app.Activity

/**
 * 透明亮屏唤醒 Activity：
 * 在息屏或无密码锁屏状态下，系统允许带 showWhenLocked + turnScreenOn 的 Activity 亮屏并解除滑动锁屏，
 * 然后立刻拉起企业微信并自动结束自身。
 */
class WakeUpActivity : Activity() {

    private val handler = Handler(Looper.getMainLooper())
    private var launched = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
        } else {
            @Suppress("DEPRECATION")
            window.addFlags(
                WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                    WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON or
                    WindowManager.LayoutParams.FLAG_DISMISS_KEYGUARD,
            )
        }
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)

        val km = getSystemService(Context.KEYGUARD_SERVICE) as? KeyguardManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && km != null && km.isKeyguardLocked) {
            runCatching { km.requestDismissKeyguard(this, null) }
        }
    }

    override fun onResume() {
        super.onResume()
        if (launched) return
        launched = true

        val targetPackage = intent.getStringExtra(EXTRA_TARGET_PACKAGE)
            ?.ifBlank { null }
            ?: "com.tencent.wework"

        handler.postDelayed({
            launchWeCom(targetPackage)
            handler.postDelayed({
                if (!isFinishing) finish()
            }, 400L)
        }, 500L)
    }

    private fun launchWeCom(pkg: String) {
        val launchIntent = packageManager.getLaunchIntentForPackage(pkg)
        if (launchIntent != null) {
            launchIntent.addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_RESET_TASK_IF_NEEDED or
                    Intent.FLAG_ACTIVITY_REORDER_TO_FRONT,
            )
            runCatching { startActivity(launchIntent) }
        }
    }

    override fun onDestroy() {
        handler.removeCallbacksAndMessages(null)
        super.onDestroy()
    }

    companion object {
        const val EXTRA_TARGET_PACKAGE = "extra_target_package"

        fun launchAndOpenWeCom(context: Context, targetPackage: String) {
            val intent = Intent(context, WakeUpActivity::class.java).apply {
                addFlags(
                    Intent.FLAG_ACTIVITY_NEW_TASK or
                        Intent.FLAG_ACTIVITY_CLEAR_TOP or
                        Intent.FLAG_ACTIVITY_NO_ANIMATION,
                )
                putExtra(EXTRA_TARGET_PACKAGE, targetPackage)
            }
            val started = runCatching {
                context.startActivity(intent)
                true
            }.getOrDefault(false)

            if (!started) {
                val fallback = context.packageManager.getLaunchIntentForPackage(targetPackage)
                fallback?.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                if (fallback != null) {
                    runCatching { context.startActivity(fallback) }
                }
            }
        }
    }
}
