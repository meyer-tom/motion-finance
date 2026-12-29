import { toggleRecurring } from "@/lib/actions/recurring-transactions"
import { apiRoute } from "@/lib/api/handler"

export const POST = apiRoute(({ id }) => toggleRecurring(id))
