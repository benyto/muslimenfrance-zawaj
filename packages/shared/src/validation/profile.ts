import { z } from "zod";
import { worldCountryNameByCode } from "../constants/countries.js";
import { languageNameByCode, normalizeLanguages } from "../constants/languages.js";

const countryCode = z.string().trim().toUpperCase().refine((code) => Object.hasOwn(worldCountryNameByCode, code), "Pays inconnu");
const countryCodes = z.array(countryCode).max(10).transform((codes) => [...new Set(codes)]);
const languageCodes = z.array(z.string().refine((code) => Object.hasOwn(languageNameByCode, code), "Langue inconnue")).max(10).transform((codes) => [...new Set(codes)]);

// Mirrors the client-writable columns of public.profiles.
// moderation_status / moderated_by / moderated_at / deleted_at are never
// accepted here — those are only ever set by admin Edge Functions.
export const profileInputSchema = z.object({
  nickname: z.string().trim().min(2).max(50),
  bio: z.string().trim().max(1000).nullable().optional(),
  lookingFor: z.string().trim().max(1000).nullable().optional(),
  gender: z.enum(["male", "female"]),
  birthdate: z
    .string()
    .refine((value) => !Number.isNaN(Date.parse(value)), "Invalid date")
    .refine((value) => {
      const eighteenYearsAgo = new Date();
      eighteenYearsAgo.setFullYear(eighteenYearsAgo.getFullYear() - 18);
      return new Date(value) <= eighteenYearsAgo;
    }, "You must be at least 18 years old"),
  interests: z.array(z.string().trim().min(1).max(30)).max(20).default([]),

  height: z.number().int().min(100).max(250).nullable().optional(),
  weight: z.number().int().min(30).max(300).nullable().optional(),
  eyeColor: z.string().trim().max(20).nullable().optional(),
  hairColor: z.string().trim().max(20).nullable().optional(),
  bodyType: z.string().trim().max(20).nullable().optional(),

  educationLevel: z.string().trim().max(50).nullable().optional(),
  occupation: z.string().trim().max(100).nullable().optional(),
  employmentStatus: z.string().trim().max(30).nullable().optional(),
  incomeRange: z.string().trim().max(30).nullable().optional(),

  ethnicity: z.string().trim().max(50).nullable().optional(),
  religion: z.string().trim().max(30).nullable().optional(),
  religiosityLevel: z.string().trim().max(20).nullable().optional(),
  // Legacy free text is retained; the database rejects newly introduced unknown values.
  languagesSpoken: z.array(z.string().trim().min(1).max(30)).max(10).default([]).transform(normalizeLanguages),

  relationshipGoal: z.string().trim().max(30).nullable().optional(),
  smoker: z.string().trim().max(20).nullable().optional(),
  drinker: z.string().trim().max(20).nullable().optional(),
  hasChildren: z.boolean().nullable().optional(),
  wantsChildren: z.string().trim().max(20).nullable().optional(),

  communeInseeCode: z.string().trim().min(1).max(10).nullable().optional(),
  originCountryCodes: countryCodes.default([]),

  // Required explicit consent before religion/religiosity (GDPR Art. 9
  // special-category data) can be stored — enforced again by the
  // `profiles owner upsert` RLS policy's WITH CHECK clause.
  specialCategoryConsent: z.literal(true, { error: "Veuillez accepter le consentement relatif aux données sensibles avant d’enregistrer." }),
});

export type ProfileInput = z.infer<typeof profileInputSchema>;

export const searchProfilesFiltersSchema = z.object({
  gender: z.enum(["male", "female"]).optional(),
  communeInseeCode: z.string().trim().min(1).max(10).optional(),
  departmentCode: z.string().trim().min(1).max(5).optional(),
  regionCode: z.string().trim().min(1).max(5).optional(),
  relationshipGoal: z.string().max(30).optional(),
  originCountryCodes: countryCodes.optional(),
  languagesSpoken: languageCodes.optional(),
  minAge: z.number().int().min(18).max(120).optional(),
  maxAge: z.number().int().min(18).max(120).optional(),
  limit: z.number().int().min(1).max(48).default(24),
  offset: z.number().int().min(0).default(0),
});

export type SearchProfilesFilters = z.infer<typeof searchProfilesFiltersSchema>;
