import {
  deleteRecurring,
  updateRecurring,
} from "@/lib/actions/recurring-transactions"
import { apiRoute, readBody } from "@/lib/api/handler"
import { recurringSchema } from "@/lib/validations/recurring-transactions"

export const PUT = apiRoute(async ({ request, id }) =>
  updateRecurring(id, await readBody(request, recurringSchema))
)

export const DELETE = apiRoute(({ id }) => deleteRecurring(id))
