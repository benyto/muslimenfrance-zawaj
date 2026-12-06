import { after, before, describe, it } from "node:test";
import assert from "node:assert/strict";
import { admin, anonymousClient, cleanup, createMember, type Member } from "./helpers/world.js";

describe("multiple profile origins and language discovery", () => {
  let viewer: Member, author: Member, other: Member, pending: Member;
  before(async () => {
    viewer = await createMember({ label: "culture-viewer" });
    author = await createMember({ label: "culture-author" });
    other = await createMember({ label: "culture-other" });
    pending = await createMember({ label: "culture-pending", status: "pending" });
    const { error } = await admin.from("profiles").update({
      origin_country_codes: ["MA", "FR"], languages_spoken: ["Français", "Arabic", "Langue familiale"],
    }).eq("id", author.profileId);
    assert.ifError(error);
    assert.ifError((await admin.from("profiles").update({ origin_country_codes: ["DZ"], languages_spoken: ["en"] }).eq("id", other.profileId)).error);
  });
  after(cleanup);

  const search = async (filters: object) => {
    const { data, error } = await viewer.client.rpc("search_profiles", filters);
    assert.ifError(error);
    return data.map((row: { id: string }) => row.id) as string[];
  };

  it("exposes all origins and normalized languages through the authorized detail projection", async () => {
    const { data, error } = await viewer.client.rpc("get_profile_detail", { p_profile_id: author.profileId });
    assert.ifError(error);
    assert.deepEqual(data[0].origin_country_codes, ["MA", "FR"]);
    assert.equal(data[0].origin_country_code, "MA");
    assert.deepEqual(data[0].languages_spoken, ["fr", "ar", "Langue familiale"]);
  });

  it("includes all origin countries in the authorized discovery projection", async () => {
    const { data, error } = await viewer.client.rpc("search_profiles", { p_origin_country_codes: ["FR"] });
    assert.ifError(error);
    assert.deepEqual(data.find((row: { id: string }) => row.id === author.profileId)?.origin_country_codes, ["MA", "FR"]);
  });

  it("matches any origin and any language, and combines groups with AND", async () => {
    const origins = await search({ p_origin_country_codes: ["FR", "DZ"] });
    assert.ok(origins.includes(author.profileId));
    assert.ok(origins.includes(other.profileId));
    const combined = await search({ p_origin_country_codes: ["FR", "DZ"], p_languages_spoken: ["fr", "ar"] });
    assert.ok(combined.includes(author.profileId));
    assert.ok(!combined.includes(other.profileId));
    assert.ok(!(await search({ p_origin_country_codes: ["MA"], p_languages_spoken: ["en"] })).includes(author.profileId));
    assert.ok((await search({ p_origin_country_codes: [], p_languages_spoken: [] })).includes(author.profileId));
    assert.ok((await search({ p_origin_country_code: "FR" })).includes(author.profileId), "legacy search matches a secondary origin");
  });

  it("supports owner upserts with legacy languages and synchronization/clearing of origins", async () => {
    const { data: row, error } = await author.client.from("profiles").select("*").eq("id", author.profileId).single();
    assert.ifError(error);
    const saved = await author.client.from("profiles").upsert({
      user_id: author.userId, nickname: row.nickname, gender: row.gender, birthdate: row.birthdate,
      special_category_consent: true, languages_spoken: row.languages_spoken, origin_country_codes: ["DZ", "FR", "DZ"],
    }, { onConflict: "user_id" }).select().single();
    assert.ifError(saved.error);
    assert.deepEqual(saved.data.origin_country_codes, ["DZ", "FR"]);
    assert.equal(saved.data.origin_country_code, "DZ");
    assert.ifError((await author.client.from("profiles").update({ origin_country_code: "MA" }).eq("id", author.profileId)).error);
    const cleared = await author.client.from("profiles").update({ origin_country_codes: [] }).eq("id", author.profileId).select().single();
    assert.ifError(cleared.error);
    assert.deepEqual(cleared.data.origin_country_codes, []);
    assert.equal(cleared.data.origin_country_code, null);
  });

  it("rejects new free-text languages and malformed/oversized origin lists", async () => {
    assert.ok((await author.client.from("profiles").update({ languages_spoken: ["Invented new language"] }).eq("id", author.profileId)).error);
    assert.ok((await author.client.from("profiles").update({ origin_country_codes: ["BAD"] }).eq("id", author.profileId)).error);
    assert.ok((await author.client.from("profiles").update({ origin_country_codes: ["FR", "MA", "DZ", "TN", "DE", "ES", "IT", "PT", "BE", "NL", "TR"] }).eq("id", author.profileId)).error);
  });

  it("retains approved-profile and anonymous authorization checks", async () => {
    assert.ok((await pending.client.rpc("search_profiles", { p_languages_spoken: ["fr"] })).error);
    assert.ok((await anonymousClient().rpc("search_profiles", { p_origin_country_codes: ["MA"] })).error);
    assert.ok((await anonymousClient().rpc("get_profile_detail", { p_profile_id: author.profileId })).error);
  });
});
