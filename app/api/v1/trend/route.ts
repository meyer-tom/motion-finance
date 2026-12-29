import { apiRoute, readQuery } from "@/lib/api/handler"
import { getTrend } from "@/lib/api/queries"
import { trendQuerySchema } from "@/lib/api/schemas"

export const GET = apiRoute(({ request, userId }) =>
  getTrend(userId, readQuery(request, trendQuerySchema))
)
