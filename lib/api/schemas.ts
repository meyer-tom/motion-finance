import { z } from "zod"
import { dayToDate, isValidDay, today } from "@/lib/api/dates"
import { transactionSchema } from "@/lib/validations/transaction"

const CUID_REGEX = /^c[a-z0-9]{24}$/

const day = z
  .string("La date est requise")
  .refine(isValidDay, "Date invalide (AAAA-MM-JJ)")
const pastDay = day.refine(
  (value) => value <= today(),
  "La date ne peut pas être dans le futur"
)
const accountId = z.string().regex(CUID_REGEX, "Compte invalide").optional()

/** Même règles que le formulaire web, avec un jour civil à la place d'un instant. */
export const transactionBodySchema = z
  .looseObject({ date: day })
  .transform(
    (body) =>
      ({ ...body, date: dayToDate(body.date) }) as z.input<
        typeof transactionSchema
      >
  )
  .pipe(transactionSchema)

export const pendingBodySchema = z.object({
  type: z.enum(["EXPENSE", "INCOME"], "Type invalide"),
  title: z
    .string("Le titre est requis")
    .trim()
    .min(1, "Le titre est requis")
    .max(100, "100 caractères maximum"),
  amount: z
    .number("Le montant est requis")
    .positive("Le montant doit être positif")
    .max(10_000_000, "Montant maximum : 10 000 000"),
  accountId: z
    .string("Le compte est requis")
    .regex(CUID_REGEX, "Compte invalide"),
  categoryId: z
    .string("La catégorie est requise")
    .regex(CUID_REGEX, "Catégorie invalide"),
  description: z.string().max(255, "255 caractères maximum").optional(),
  tags: z.array(z.string().max(30)).max(10, "Maximum 10 tags").default([]),
})

export const validatePendingSchema = z.object({ date: pastDay })

export const transactionQuerySchema = z.object({
  from: day.optional(),
  to: day.optional(),
  accountId,
  type: z.enum(["EXPENSE", "INCOME", "TRANSFER"], "Type invalide").optional(),
  categoryId: z.string().regex(CUID_REGEX, "Catégorie invalide").optional(),
  search: z.string().trim().max(100).optional(),
  cursor: z.string().regex(CUID_REGEX, "Curseur invalide").optional(),
  limit: z.coerce.number().int().min(1).max(100).default(50),
})

export const pendingQuerySchema = z.object({ accountId })

export const summaryQuerySchema = z
  .object({ from: day, to: day, accountId })
  .refine((q) => q.from <= q.to, "Période invalide")

export const trendQuerySchema = z.object({
  months: z.coerce.number().int().min(1).max(24).default(6),
  accountId,
})

export type PendingInput = z.infer<typeof pendingBodySchema>
export type TransactionQuery = z.infer<typeof transactionQuerySchema>
