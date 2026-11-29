package com.workauto.work_auto.core

import kotlin.math.abs
import kotlin.random.Random

data class RandomizedTime(
    val minuteOfDay: Int,
    val secondOfMinute: Int,
)

/**
 * 防雷同随机时间生成器：
 * 1. 强制与同班次最近 N 次不在同一分钟；
 * 2. 强制与上一次至少相差 minDiffFromLastMinutes 分钟；
 * 3. 在满足条件的候选中采用双随机均值（偏向中段但覆盖全范围）抽取，并生成精确到秒的时间；
 * 4. 窗口过窄导致候选不足时按优先级优雅降级，永不死循环。
 */
object RandomTimeGenerator {

    fun generate(
        startMinutes: Int,
        endMinutes: Int,
        recentHistoryMinutes: List<Int>,
        antiRepeatWindowSize: Int = 5,
        minDiffFromLastMinutes: Int = 3,
        random: Random = Random.Default,
    ): RandomizedTime {
        val safeStart = startMinutes.coerceIn(0, 1439)
        val safeEnd = endMinutes.coerceIn(safeStart, 1439)

        if (safeStart == safeEnd) {
            return RandomizedTime(safeStart, random.nextInt(0, 60))
        }

        val allCandidates = (safeStart..safeEnd).toList()
        val recentSlice = recentHistoryMinutes.take(antiRepeatWindowSize.coerceAtLeast(1))
        val recentSet = recentSlice.toSet()
        val lastMinute = recentSlice.firstOrNull()

        val tier1 = allCandidates.filter { minute ->
            minute !in recentSet &&
                (lastMinute == null || abs(minute - lastMinute) >= minDiffFromLastMinutes)
        }
        val tier2 = if (tier1.isEmpty()) {
            allCandidates.filter { minute ->
                lastMinute == null || abs(minute - lastMinute) >= minDiffFromLastMinutes
            }
        } else {
            emptyList()
        }
        val tier3 = if (tier1.isEmpty() && tier2.isEmpty()) {
            allCandidates.filter { minute -> lastMinute == null || minute != lastMinute }
        } else {
            emptyList()
        }

        val pool = when {
            tier1.isNotEmpty() -> tier1
            tier2.isNotEmpty() -> tier2
            tier3.isNotEmpty() -> tier3
            else -> allCandidates
        }

        val chosenMinute = pickWeightedNatural(pool, random)
        // 如果正好落在窗口上限分钟，秒数置 0，保证绝对不越过窗口结束时间
        val chosenSecond = if (chosenMinute == safeEnd) 0 else random.nextInt(0, 60)
        return RandomizedTime(chosenMinute, chosenSecond)
    }

    private fun pickWeightedNatural(pool: List<Int>, random: Random): Int {
        if (pool.size == 1) return pool.first()
        val r1 = random.nextInt(pool.size)
        val r2 = random.nextInt(pool.size)
        val index = (r1 + r2) / 2
        return pool[index.coerceIn(0, pool.lastIndex)]
    }
}
