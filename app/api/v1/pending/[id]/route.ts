import { apiRoute, readBody } from "@/lib/api/handler"
import { deletePending, updatePending } from "@/lib/api/queries"
import { pendingBodySchema } from "@/lib/api/schemas"

export const PUT = apiRoute(async ({ request, id, userId }) =>
  updatePending(userId, id, await readBody(request, pendingBodySchema))
)

export const DELETE = apiRoute(({ id, userId }) => deletePending(userId, id))
