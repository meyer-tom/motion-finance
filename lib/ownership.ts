import { prisma } from "@/lib/db"

interface OwnedRefs {
  accountId: string
  categoryId?: string | null
  toAccountId?: string | null
}

/**
 * Vérifie que les comptes et la catégorie visés appartiennent à l'utilisateur
 * (ou que la catégorie est une catégorie système).
 */
export async function assertOwnedRefs(
  userId: string,
  { accountId, toAccountId, categoryId }: OwnedRefs
): Promise<void> {
  const accountIds = [...new Set([accountId, toAccountId ?? accountId])]

  const [accountCount, category] = await Promise.all([
    prisma.financialAccount.count({
      where: { id: { in: accountIds }, userId },
    }),
    categoryId
      ? prisma.category.findFirst({
          where: { id: categoryId, OR: [{ userId }, { isSystem: true }] },
          select: { id: true },
        })
      : null,
  ])

  if (accountCount !== accountIds.length) {
    throw new Error("Compte introuvable")
  }
  if (categoryId && !category) {
    throw new Error("Catégorie introuvable")
  }
}
