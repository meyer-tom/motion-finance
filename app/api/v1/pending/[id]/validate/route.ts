import { revalidatePath } from "next/cache"
import { checkBudgetAlerts } from "@/lib/actions/budgets"
import { apiRoute, readBody } from "@/lib/api/handler"
import { validatePending } from "@/lib/api/queries"
import { validatePendingSchema } from "@/lib/api/schemas"

export const POST = apiRoute(async ({ request, id, userId }) => {
  const { date } = await readBody(request, validatePendingSchema)
  const transaction = await validatePending(userId, id, date)

  if (transaction.type === "EXPENSE") {
    await checkBudgetAlerts(userId)
  }
  for (const path of ["/transactions", "/dashboard", "/budgets"]) {
    revalidatePath(path)
  }
  return transaction
}, 201)
