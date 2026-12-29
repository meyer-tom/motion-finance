import { apiRoute, readQuery } from "@/lib/api/handler"
import { getSummary } from "@/lib/api/queries"
import { summaryQuerySchema } from "@/lib/api/schemas"

export const GET = apiRoute(({ request, userId }) =>
  getSummary(userId, readQuery(request, summaryQuerySchema))
)
