import { describe, it } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { languages, languageLabel, normalizeLanguages, profileInputSchema, searchProfilesFiltersSchema } from "@rencontre/shared";
import { parseDiscoverFilters, writeDiscoverFilters, activeFilterCount } from "../../web/app/lib/discover-filters.js";

const input = {
  nickname: "Test", gender: "female", birthdate: "1990-01-01", specialCategoryConsent: true,
};

describe("profile origins and language contracts", () => {
  it("normalizes known languages, deduplicates aliases and preserves historic free text", () => {
    assert.deepEqual(normalizeLanguages(["Français", " french ", "FR", "Arabe", "darija", "Langue familiale", ""]),
      ["fr", "ar", "ary", "Langue familiale"]);
    assert.equal(languageLabel("fr"), "Français");
    assert.equal(languageLabel("Langue familiale"), "Langue familiale");
    assert.equal(languageLabel("constructor"), "constructor");
    assert.deepEqual(normalizeLanguages(["constructor", "__proto__"]), ["constructor", "__proto__"]);
  });

  it("accepts multiple real countries, normalizes codes, and permits clearing them", () => {
    assert.deepEqual(profileInputSchema.parse({ ...input, originCountryCodes: ["ma", "FR", "MA"] }).originCountryCodes, ["MA", "FR"]);
    assert.deepEqual(profileInputSchema.parse(input).originCountryCodes, []);
    assert.equal(profileInputSchema.safeParse({ ...input, originCountryCodes: ["ZZ"] }).success, false);
    assert.equal(profileInputSchema.safeParse({ ...input, originCountryCodes: Array(11).fill("MA") }).success, false);
  });

  it("restricts search languages to the catalog, with bounded lists", () => {
    assert.equal(searchProfilesFiltersSchema.safeParse({ languagesSpoken: ["invented"] }).success, false);
    assert.equal(searchProfilesFiltersSchema.safeParse({ languagesSpoken: ["constructor"] }).success, false);
    assert.equal(searchProfilesFiltersSchema.safeParse({ languagesSpoken: languages.slice(0, 11).map((l) => l.code) }).success, false);
    assert.deepEqual(searchProfilesFiltersSchema.parse({ languagesSpoken: ["ar", "fr", "ar"] }).languagesSpoken, ["ar", "fr"]);
  });

  it("keeps catalog language codes and labels aligned with SQL normalization", () => {
    const migration = readFileSync(new URL("../../../supabase/migrations/20261205100000_profile_origins_and_languages.sql", import.meta.url), "utf8");
    for (const language of languages) {
      assert.deepEqual(normalizeLanguages([language.code, language.name]), [language.code]);
      assert.ok(migration.includes(`when '${language.code}' then '${language.code}'`), language.code);
    }
  });
});

describe("discovery filter URLs", () => {
  it("round-trips multiple choices while retaining unrelated URL state", () => {
    const params = writeDiscoverFilters(new URLSearchParams("preview=profile-1&originCountryCode=DZ"), {
      originCountryCodes: ["MA", "FR"], languagesSpoken: ["fr", "ar"], minAge: 25,
    });
    assert.equal(params.get("preview"), "profile-1");
    assert.equal(params.has("originCountryCode"), false);
    assert.deepEqual(parseDiscoverFilters(params), { minAge: 25, originCountryCodes: ["FR", "MA"], languagesSpoken: ["ar", "fr"] });
    assert.equal(activeFilterCount(parseDiscoverFilters(params)), 3);
  });

  it("accepts old bookmarks and ignores malformed or unknown filter values", () => {
    assert.deepEqual(parseDiscoverFilters(new URLSearchParams("originCountryCode=ma&languagesSpoken=Français&languagesSpoken=bogus&gender=bogus&minAge=NaN&maxAge=12")),
      { originCountryCodes: ["MA"], languagesSpoken: ["fr"] });
  });

  it("clears every filter without dropping the preview and does not count empty lists", () => {
    const params = writeDiscoverFilters(new URLSearchParams("preview=1&originCountryCode=MA&originCountryCodes=FR&languagesSpoken=fr&gender=male"), {});
    assert.equal(params.toString(), "preview=1");
    assert.equal(activeFilterCount({ originCountryCodes: [], languagesSpoken: [] }), 0);
  });
});
