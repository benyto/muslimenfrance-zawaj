import { after, before, describe, it } from "node:test";
import assert from "node:assert/strict";
import { api, cleanup, createMember, grantSubscription, anonymousClient, type Member } from "./helpers/world.js";

describe("conversation message counts", () => {
  let alice: Member, bob: Member, outsider: Member;
  before(async () => {
    alice = await createMember({ label: "counts-alice" });
    bob = await createMember({ label: "counts-bob" });
    outsider = await createMember({ label: "counts-outsider" });
    await grantSubscription(alice); await grantSubscription(bob);
    for (const [sender, recipient] of [[alice, bob], [bob, alice], [alice, bob]]) {
      const response = await api(sender, "POST", "/messages", { recipientProfileId: recipient.profileId, content: "Counts test" });
      assert.equal(response.status, 200);
    }
  });
  after(cleanup);
  it("counts both directions and only unread incoming messages", async () => {
    const a = await alice.client.rpc("get_my_conversations");
    const b = await bob.client.rpc("get_my_conversations");
    assert.ifError(a.error); assert.ifError(b.error);
    assert.equal(a.data!.length, 1); assert.equal(b.data!.length, 1);
    assert.equal(Number(a.data![0].message_count), 3); assert.equal(Number(b.data![0].message_count), 3);
    assert.equal(Number(a.data![0].unread_count), 1); assert.equal(Number(b.data![0].unread_count), 2);
    const read = await bob.client.from("messages").update({ is_read: true }).eq("recipient_profile_id", bob.profileId);
    assert.ifError(read.error);
    const afterRead = await bob.client.rpc("get_my_conversations");
    assert.ifError(afterRead.error);
    assert.equal(Number(afterRead.data![0].message_count), 3); assert.equal(Number(afterRead.data![0].unread_count), 0);
  });
  it("never exposes another participant's conversations or counts", async () => {
    const rows = await outsider.client.rpc("get_my_conversations");
    assert.ifError(rows.error); assert.deepEqual(rows.data, []);
  });
  it("preserves one-directional ignore filtering", async () => {
    const ignored = await alice.client.from("profile_ignores").insert({ ignorer_profile_id: alice.profileId, ignored_profile_id: bob.profileId });
    assert.ifError(ignored.error);
    const hidden = await alice.client.rpc("get_my_conversations");
    const visible = await bob.client.rpc("get_my_conversations");
    assert.ifError(hidden.error); assert.ifError(visible.error);
    assert.deepEqual(hidden.data, []); assert.equal(Number(visible.data![0].message_count), 3);
  });
  it("keeps anonymous callers out", async () => {
    const result = await anonymousClient().rpc("get_my_conversations");
    assert.ok(result.error);
  });
});
