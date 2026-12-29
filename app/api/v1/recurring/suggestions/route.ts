import { getSuggestedRecurring } from "@/lib/actions/recurring-transactions"
import { apiRoute } from "@/lib/api/handler"

export const GET = apiRoute(() => getSuggestedRecurring())
