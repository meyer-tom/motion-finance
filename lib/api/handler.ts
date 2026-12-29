import { headers } from "next/headers"
import type { z } from "zod"
import { ApiError } from "@/lib/api/errors"
import { getAuthSession } from "@/lib/auth/session"

const NOT_FOUND_REGEX = /introuvable$/
const CONFLICT_REGEX = /existe déjà/

interface ApiContext {
  id: string
  request: Request
  userId: string
}

interface RouteParams {
  params: Promise<{ id?: string } | undefined>
}

function toResponse(error: unknown): Response {
  if (error instanceof ApiError) {
    return Response.json({ error: error.message }, { status: error.status })
  }
  // Les Server Actions réutilisées ici signalent ces cas par leur message.
  if (error instanceof Error && error.name === "Error") {
    if (NOT_FOUND_REGEX.test(error.message)) {
      return Response.json({ error: error.message }, { status: 404 })
    }
    if (CONFLICT_REGEX.test(error.message)) {
      return Response.json({ error: error.message }, { status: 409 })
    }
  }
  console.error("[API]", error)
  return Response.json({ error: "Erreur interne" }, { status: 500 })
}

/**
 * Enveloppe commune des routes /api/v1 : session, erreurs et réponse JSON.
 * Seul l'en-tête Authorization est accepté : un cookie de navigateur ne donne
 * pas accès à l'API, ce qui écarte les requêtes forgées depuis un autre site.
 */
export function apiRoute(
  run: (context: ApiContext) => Promise<unknown>,
  status = 200
) {
  return async (
    request: Request,
    { params }: RouteParams
  ): Promise<Response> => {
    try {
      const authorization = (await headers()).get("authorization")
      const session = authorization?.toLowerCase().startsWith("bearer ")
        ? await getAuthSession()
        : null
      if (!session) {
        throw new ApiError(401, "Non authentifié")
      }
      // Next.js ne fournit pas de paramètres aux routes sans segment dynamique
      const id = (await params)?.id ?? ""
      const data = await run({ request, id, userId: session.user.id })
      return data === undefined
        ? new Response(null, { status: 204 })
        : Response.json({ data }, { status })
    } catch (error) {
      return toResponse(error)
    }
  }
}

function parse<T extends z.ZodType>(schema: T, value: unknown): z.infer<T> {
  const parsed = schema.safeParse(value)
  if (!parsed.success) {
    throw new ApiError(400, parsed.error.issues[0].message)
  }
  return parsed.data
}

export async function readBody<T extends z.ZodType>(
  request: Request,
  schema: T
): Promise<z.infer<T>> {
  let body: unknown
  try {
    body = await request.json()
  } catch {
    throw new ApiError(400, "Corps JSON invalide")
  }
  return parse(schema, body)
}

export function readQuery<T extends z.ZodType>(
  request: Request,
  schema: T
): z.infer<T> {
  const { searchParams } = new URL(request.url)
  return parse(schema, Object.fromEntries(searchParams))
}
