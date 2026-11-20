package com.readora.app

import java.time.ZonedDateTime

object CheckinReminderClock {
    const val HOUR = 21

    fun next(at: ZonedDateTime): ZonedDateTime {
        val today = at.toLocalDate().atTime(HOUR, 0).atZone(at.zone)
        return if (today.isAfter(at)) today else today.plusDays(1)
    }

    fun due(now: ZonedDateTime, expectedDay: Long, qualifiedDay: String?): Boolean =
        now.toLocalDate().toEpochDay() == expectedDay &&
            now.hour >= HOUR &&
            qualifiedDay != now.toLocalDate().toString()
}