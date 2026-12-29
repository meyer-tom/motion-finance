/**
 * L'app web enregistre une opération à minuit heure locale. L'API échange donc
 * des jours civils (YYYY-MM-DD) et les convertit toujours dans ce fuseau.
 */
export const APP_TIME_ZONE = "Europe/Paris"

const DAY_REGEX = /^\d{4}-\d{2}-\d{2}$/

const dayFormatter = new Intl.DateTimeFormat("en-CA", {
  timeZone: APP_TIME_ZONE,
  year: "numeric",
  month: "2-digit",
  day: "2-digit",
})

const offsetFormatter = new Intl.DateTimeFormat("en-US", {
  timeZone: APP_TIME_ZONE,
  hourCycle: "h23",
  year: "numeric",
  month: "numeric",
  day: "numeric",
  hour: "numeric",
  minute: "numeric",
  second: "numeric",
})

function offsetMs(instant: Date): number {
  const parts = Object.fromEntries(
    offsetFormatter.formatToParts(instant).map((p) => [p.type, Number(p.value)])
  )
  const local = Date.UTC(
    parts.year,
    parts.month - 1,
    parts.day,
    parts.hour,
    parts.minute,
    parts.second
  )
  return local - instant.getTime()
}

/** Vrai uniquement pour un jour qui existe (refuse 2026-02-30). */
export function isValidDay(day: string): boolean {
  if (!DAY_REGEX.test(day)) {
    return false
  }
  const date = new Date(`${day}T00:00:00Z`)
  return (
    !Number.isNaN(date.getTime()) && date.toISOString().slice(0, 10) === day
  )
}

/** Minuit local du jour donné. */
export function dayToDate(day: string): Date {
  const utcMidnight = new Date(`${day}T00:00:00Z`)
  const guess = new Date(utcMidnight.getTime() - offsetMs(utcMidnight))
  return new Date(utcMidnight.getTime() - offsetMs(guess))
}

export function dateToDay(date: Date): string {
  return dayFormatter.format(date)
}

export function today(): string {
  return dateToDay(new Date())
}

export function addDays(day: string, count: number): string {
  const date = new Date(`${day}T00:00:00Z`)
  date.setUTCDate(date.getUTCDate() + count)
  return date.toISOString().slice(0, 10)
}

/** Premier jour du mois situé `offset` mois après celui de `day`. */
export function monthStart(day: string, offset = 0): string {
  const [year, month] = day.split("-").map(Number)
  return new Date(Date.UTC(year, month - 1 + offset, 1))
    .toISOString()
    .slice(0, 10)
}

/** Intervalle [début, fin[ couvrant les jours `from` à `to` inclus. */
export function dayRange(from: string, to: string) {
  return { gte: dayToDate(from), lt: dayToDate(addDays(to, 1)) }
}
