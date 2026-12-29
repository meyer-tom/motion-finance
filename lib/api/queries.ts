import type { Prisma } from "@prisma/client"
import { getDashboardData } from "@/lib/actions/dashboard"
import {
  dateToDay,
  dayRange,
  dayToDate,
  monthStart,
  today,
} from "@/lib/api/dates"
import { ApiError } from "@/lib/api/errors"
import type { PendingInput, TransactionQuery } from "@/lib/api/schemas"
import { prisma } from "@/lib/db"
import { assertOwnedRefs } from "@/lib/ownership"

const labelSelect = { id: true, name: true, icon: true, color: true } as const

const transactionInclude = {
  category: { select: labelSelect },
  account: { select: labelSelect },
  toAccount: { select: labelSelect },
} as const

const pendingInclude = {
  category: { select: labelSelect },
  account: { select: labelSelect },
} as const

type TransactionRow = Prisma.TransactionGetPayload<{
  include: typeof transactionInclude
}>
type PendingRow = Prisma.PendingTransactionGetPayload<{
  include: typeof pendingInclude
}>

/** Évite les restes binaires (0.1 + 0.2) dans les montants renvoyés. */
function toCents(value: number): number {
  return Math.round(value * 100) / 100
}

/** Opérations touchant un compte, virements reçus compris. */
function onAccount(accountId?: string): Prisma.TransactionWhereInput {
  return accountId ? { OR: [{ accountId }, { toAccountId: accountId }] } : {}
}

function serializeTransaction(tx: TransactionRow) {
  return {
    id: tx.id,
    type: tx.type,
    title: tx.title,
    amount: Number(tx.amount),
    date: dateToDay(tx.date),
    description: tx.description,
    tags: tx.tags,
    category: tx.category,
    account: tx.account,
    toAccount: tx.toAccount,
  }
}

function serializePending(item: PendingRow) {
  return {
    id: item.id,
    type: item.type,
    title: item.title,
    amount: Number(item.amount),
    description: item.description,
    tags: item.tags,
    category: item.category,
    account: item.account,
  }
}

// ─────────────────────────────────────────────
// Opérations
// ─────────────────────────────────────────────

export async function getTransaction(userId: string, id: string) {
  const tx = await prisma.transaction.findFirst({
    where: { id, userId },
    include: transactionInclude,
  })
  if (!tx) {
    throw new ApiError(404, "Opération introuvable")
  }
  return serializeTransaction(tx)
}

export async function listTransactions(
  userId: string,
  query: TransactionQuery
) {
  const contains = { contains: query.search, mode: "insensitive" } as const

  const rows = await prisma.transaction.findMany({
    where: {
      userId,
      type: query.type,
      categoryId: query.categoryId,
      date: {
        ...(query.from ? { gte: dayToDate(query.from) } : {}),
        ...(query.to ? { lt: dayRange(query.to, query.to).lt } : {}),
      },
      AND: [
        onAccount(query.accountId),
        query.search
          ? {
              OR: [
                { title: contains },
                { description: contains },
                { category: { name: contains } },
              ],
            }
          : {},
      ],
    },
    orderBy: [{ date: "desc" }, { id: "desc" }],
    take: query.limit + 1,
    ...(query.cursor ? { cursor: { id: query.cursor }, skip: 1 } : {}),
    include: transactionInclude,
  })

  const items = rows.slice(0, query.limit)
  return {
    items: items.map(serializeTransaction),
    nextCursor: rows.length > query.limit ? (items.at(-1)?.id ?? null) : null,
  }
}

// ─────────────────────────────────────────────
// Opérations en attente
// ─────────────────────────────────────────────

export async function listPending(userId: string, accountId?: string) {
  const items = await prisma.pendingTransaction.findMany({
    where: { userId, accountId },
    orderBy: [{ createdAt: "desc" }, { id: "desc" }],
    include: pendingInclude,
  })
  return items.map(serializePending)
}

export async function createPending(userId: string, data: PendingInput) {
  await assertOwnedRefs(userId, data)
  const item = await prisma.pendingTransaction.create({
    data: { ...data, userId },
    include: pendingInclude,
  })
  return serializePending(item)
}

export async function updatePending(
  userId: string,
  id: string,
  data: PendingInput
) {
  await assertOwnedRefs(userId, data)
  const { count } = await prisma.pendingTransaction.updateMany({
    where: { id, userId },
    data: { ...data, description: data.description ?? null },
  })
  if (count === 0) {
    throw new ApiError(404, "Opération en attente introuvable")
  }
  const item = await prisma.pendingTransaction.findUniqueOrThrow({
    where: { id },
    include: pendingInclude,
  })
  return serializePending(item)
}

export async function deletePending(userId: string, id: string) {
  const { count } = await prisma.pendingTransaction.deleteMany({
    where: { id, userId },
  })
  if (count === 0) {
    throw new ApiError(404, "Opération en attente introuvable")
  }
}

/**
 * Transforme une opération en attente en opération réelle. La suppression passe
 * en premier : deux validations simultanées ne peuvent pas créer de doublon.
 */
export async function validatePending(userId: string, id: string, day: string) {
  return await prisma.$transaction(async (db) => {
    const item = await db.pendingTransaction.findFirst({
      where: { id, userId },
    })
    const { count } = await db.pendingTransaction.deleteMany({
      where: { id, userId },
    })
    if (!item || count === 0) {
      throw new ApiError(404, "Opération en attente introuvable")
    }
    const tx = await db.transaction.create({
      data: {
        userId,
        accountId: item.accountId,
        type: item.type,
        title: item.title,
        amount: item.amount,
        date: dayToDate(day),
        description: item.description,
        categoryId: item.categoryId,
        tags: item.tags,
      },
      include: transactionInclude,
    })
    return serializeTransaction(tx)
  })
}

// ─────────────────────────────────────────────
// Synthèse
// ─────────────────────────────────────────────

async function pendingNet(userId: string, accountId?: string) {
  const sums = await prisma.pendingTransaction.groupBy({
    by: ["type"],
    where: { userId, accountId },
    _sum: { amount: true },
    _count: true,
  })
  const amount = (type: string) =>
    Number(sums.find((s) => s.type === type)?._sum.amount ?? 0)
  return {
    count: sums.reduce((total, s) => total + s._count, 0),
    net: toCents(amount("INCOME") - amount("EXPENSE")),
  }
}

export async function getSummary(
  userId: string,
  { from, to, accountId }: { from: string; to: string; accountId?: string }
) {
  const date = dayRange(from, to)

  const [byType, byCategory, pending] = await Promise.all([
    prisma.transaction.groupBy({
      by: ["type"],
      where: { userId, date, ...onAccount(accountId) },
      _sum: { amount: true },
    }),
    prisma.transaction.groupBy({
      by: ["type", "categoryId"],
      // Un virement n'est ni un revenu ni une dépense
      where: { userId, date, accountId, type: { not: "TRANSFER" } },
      _sum: { amount: true },
      _count: true,
    }),
    pendingNet(userId, accountId),
  ])

  const categories = await prisma.category.findMany({
    where: {
      id: { in: byCategory.flatMap((g) => g.categoryId ?? []) },
    },
    select: labelSelect,
  })
  const categoryById = new Map(categories.map((c) => [c.id, c]))
  const total = (type: string) =>
    Number(byType.find((g) => g.type === type)?._sum.amount ?? 0)

  return {
    income: total("INCOME"),
    expenses: total("EXPENSE"),
    transfers: total("TRANSFER"),
    categories: byCategory
      .map((g) => ({
        type: g.type,
        category: categoryById.get(g.categoryId ?? "") ?? null,
        count: g._count,
        total: Number(g._sum.amount ?? 0),
      }))
      .sort((a, b) => b.total - a.total),
    pending,
  }
}

/** Solde attendu en fin de mois : récurrentes à venir et opérations en attente. */
export async function getForecast(userId: string) {
  const [dashboard, pending] = await Promise.all([
    getDashboardData("month"),
    pendingNet(userId),
  ])
  return {
    balance: toCents(dashboard.totalBalance),
    forecast: toCents(dashboard.forecastedBalance + pending.net),
    pending,
  }
}

/** Revenus et dépenses des derniers mois, mois sans opération compris. */
export async function getTrend(
  userId: string,
  { months, accountId }: { months: number; accountId?: string }
) {
  const current = today()
  const rows = await prisma.transaction.findMany({
    where: {
      userId,
      accountId,
      type: { not: "TRANSFER" },
      date: {
        gte: dayToDate(monthStart(current, 1 - months)),
        lt: dayToDate(monthStart(current, 1)),
      },
    },
    select: { type: true, amount: true, date: true },
  })

  const totals = new Map(
    Array.from({ length: months }, (_, index) => [
      monthStart(current, index + 1 - months).slice(0, 7),
      { income: 0, expenses: 0 },
    ])
  )
  for (const row of rows) {
    const month = totals.get(dateToDay(row.date).slice(0, 7))
    if (month) {
      month[row.type === "INCOME" ? "income" : "expenses"] += Number(row.amount)
    }
  }
  return [...totals].map(([month, { income, expenses }]) => ({
    month,
    income: toCents(income),
    expenses: toCents(expenses),
  }))
}
