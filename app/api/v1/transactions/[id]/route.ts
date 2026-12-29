import {
  deleteTransaction,
  updateTransaction,
} from "@/lib/actions/transactions"
import { apiRoute, readBody } from "@/lib/api/handler"
import { getTransaction } from "@/lib/api/queries"
import { transactionBodySchema } from "@/lib/api/schemas"

export const GET = apiRoute(({ id, userId }) => getTransaction(userId, id))

export const PUT = apiRoute(async ({ request, id, userId }) => {
  await updateTransaction(id, await readBody(request, transactionBodySchema))
  return getTransaction(userId, id)
})

export const DELETE = apiRoute(({ id }) => deleteTransaction(id))
