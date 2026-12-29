import {
  createRecurring,
  getRecurringTransactions,
} from "@/lib/actions/recurring-transactions"
import { apiRoute, readBody } from "@/lib/api/handler"
import { recurringSchema } from "@/lib/validations/recurring-transactions"

export const GET = apiRoute(() => getRecurringTransactions())

export const POST = apiRoute(
  async ({ request }) =>
    createRecurring(await readBody(request, recurringSchema)),
  201
)
