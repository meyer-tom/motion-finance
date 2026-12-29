import { createTransaction } from "@/lib/actions/transactions"
import { apiRoute, readBody, readQuery } from "@/lib/api/handler"
import { getTransaction, listTransactions } from "@/lib/api/queries"
import {
  transactionBodySchema,
  transactionQuerySchema,
} from "@/lib/api/schemas"

export const GET = apiRoute(({ request, userId }) =>
  listTransactions(userId, readQuery(request, transactionQuerySchema))
)

export const POST = apiRoute(async ({ request, userId }) => {
  const body = await readBody(request, transactionBodySchema)
  const { id } = await createTransaction(body)
  return getTransaction(userId, id)
}, 201)
