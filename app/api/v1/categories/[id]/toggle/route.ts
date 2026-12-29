import { toggleCategoryVisibility } from "@/lib/actions/categories"
import { apiRoute } from "@/lib/api/handler"

export const POST = apiRoute(({ id }) => toggleCategoryVisibility(id))
