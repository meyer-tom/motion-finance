import { createAccount, getAccounts } from "@/lib/actions/accounts"
import { apiRoute, readBody } from "@/lib/api/handler"
import { createAccountSchema } from "@/lib/validations/accounts"

export const GET = apiRoute(() => getAccounts())

export const POST = apiRoute(
  async ({ request }) =>
    createAccount(await readBody(request, createAccountSchema)),
  201
)
