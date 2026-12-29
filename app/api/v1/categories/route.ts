import { createCategory } from "@/lib/actions/categories"
import { apiRoute, readBody } from "@/lib/api/handler"
import { prisma } from "@/lib/db"
import { createCategorySchema } from "@/lib/validations/categories"

const select = {
  id: true,
  name: true,
  icon: true,
  color: true,
  type: true,
  isSystem: true,
  isHidden: true,
} as const

export const GET = apiRoute(({ userId }) =>
  prisma.category.findMany({
    where: { OR: [{ userId }, { isSystem: true }] },
    orderBy: [{ type: "asc" }, { name: "asc" }],
    select,
  })
)

export const POST = apiRoute(async ({ request, userId }) => {
  const body = await readBody(request, createCategorySchema)
  await createCategory(body)
  return prisma.category.findFirst({
    where: { userId, type: body.type, name: body.name },
    select,
  })
}, 201)
