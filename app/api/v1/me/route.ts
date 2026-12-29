import { updateProfile } from "@/lib/actions/settings"
import { apiRoute, readBody } from "@/lib/api/handler"
import { prisma } from "@/lib/db"
import { updateProfileSchema } from "@/lib/validations/settings"

const getProfile = (id: string) =>
  prisma.user.findUnique({
    where: { id },
    select: {
      id: true,
      email: true,
      firstName: true,
      lastName: true,
      image: true,
      currency: true,
    },
  })

export const GET = apiRoute(({ userId }) => getProfile(userId))

export const PUT = apiRoute(async ({ request, userId }) => {
  await updateProfile(await readBody(request, updateProfileSchema))
  return getProfile(userId)
})
