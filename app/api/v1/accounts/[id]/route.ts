import { deleteAccount, updateAccount } from "@/lib/actions/accounts"
import { ApiError } from "@/lib/api/errors"
import { apiRoute, readBody } from "@/lib/api/handler"
import { prisma } from "@/lib/db"
import { updateAccountSchema } from "@/lib/validations/accounts"

export const PUT = apiRoute(async ({ request, id }) =>
  updateAccount(id, await readBody(request, updateAccountSchema))
)

export const DELETE = apiRoute(async ({ id, userId }) => {
  // La base refuse de supprimer un compte encore utilisé par une récurrente
  const recurringCount = await prisma.recurringTransaction.count({
    where: { accountId: id, userId },
  })
  if (recurringCount > 0) {
    throw new ApiError(
      409,
      "Supprimez d'abord les opérations récurrentes de ce compte"
    )
  }
  await deleteAccount(id)
})
