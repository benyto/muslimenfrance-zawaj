import {
  searchProfilesFiltersSchema,
  languageNameByCode,
  normalizeLanguages,
  worldCountryNameByCode,
  type SearchProfilesFilters,
} from "@rencontre/shared";

export type DiscoverFilters = Omit<SearchProfilesFilters, "limit" | "offset">;

const scalarKeys = [
  "gender", "communeInseeCode", "departmentCode", "regionCode", "relationshipGoal", "minAge", "maxAge",
] as const;
const arrayKeys = ["originCountryCodes", "languagesSpoken"] as const;

export function parseDiscoverFilters(params: URLSearchParams): DiscoverFilters {
  const filters: Record<string, unknown> = {};
  for (const key of scalarKeys) {
    const raw = params.get(key);
    if (!raw) continue;
    const parsed = searchProfilesFiltersSchema.shape[key].safeParse(
      key === "minAge" || key === "maxAge" ? Number(raw) : raw
    );
    if (parsed.success) filters[key] = parsed.data;
  }
  // Old bookmarked links used one originCountryCode; continue to accept those.
  const origins = [...params.getAll("originCountryCodes"), ...params.getAll("originCountryCode")];
  const countryCodes = [...new Set(origins.map((code) => code.trim().toUpperCase()))]
    .filter((code) => Object.hasOwn(worldCountryNameByCode, code)).sort().slice(0, 10);
  const languageCodes = normalizeLanguages(params.getAll("languagesSpoken"))
    .filter((code) => Object.hasOwn(languageNameByCode, code)).sort().slice(0, 10);
  if (countryCodes.length) filters.originCountryCodes = countryCodes;
  if (languageCodes.length) filters.languagesSpoken = languageCodes;
  return filters as DiscoverFilters;
}

export function writeDiscoverFilters(previous: URLSearchParams, next: DiscoverFilters): URLSearchParams {
  const params = new URLSearchParams(previous);
  params.delete("originCountryCode");
  for (const key of scalarKeys) {
    const value = next[key];
    params.delete(key);
    if (value !== undefined && value !== "") params.set(key, String(value));
  }
  for (const key of arrayKeys) {
    params.delete(key);
    for (const value of [...new Set(next[key] ?? [])].sort()) params.append(key, value);
  }
  return params;
}

export function activeFilterCount(filters: DiscoverFilters): number {
  return Object.values(filters).filter((value) =>
    Array.isArray(value) ? value.length > 0 : value !== undefined && value !== ""
  ).length;
}
