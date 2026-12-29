import { deleteCategory, updateCategory } from "@/lib/actions/categories"
import { apiRoute, readBody } from "@/lib/api/handler"
import { updateCategorySchema } from "@/lib/validations/categories"

export const PUT = apiRoute(async ({ request, id }) =>
  updateCategory(id, await readBody(request, updateCategorySchema))
)

export const DELETE = apiRoute(async ({ id }) => {
  await deleteCategory(id)
})
