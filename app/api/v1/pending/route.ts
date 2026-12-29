import { apiRoute, readBody, readQuery } from "@/lib/api/handler"
import { createPending, listPending } from "@/lib/api/queries"
import { pendingBodySchema, pendingQuerySchema } from "@/lib/api/schemas"

export const GET = apiRoute(({ request, userId }) =>
  listPending(userId, readQuery(request, pendingQuerySchema).accountId)
)

export const POST = apiRoute(
  async ({ request, userId }) =>
    createPending(userId, await readBody(request, pendingBodySchema)),
  201
)
