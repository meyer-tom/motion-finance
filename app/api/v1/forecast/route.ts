import { apiRoute } from "@/lib/api/handler"
import { getForecast } from "@/lib/api/queries"

export const GET = apiRoute(({ userId }) => getForecast(userId))
