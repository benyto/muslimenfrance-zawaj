import { render, screen, within } from "@testing-library/react";
import { MemoryRouter } from "react-router";
import { beforeEach, describe, expect, it, vi } from "vitest";
import { ProfileDiscussion } from "../app/components/messaging/ProfileDiscussion";
import { ProfileCard } from "../app/components/discovery/ProfileCard";

const query = vi.hoisted(() => ({ data: undefined as Record<string, unknown>[] | undefined, isError: false }));
vi.mock("~/lib/queries/useConversations", () => ({ useConversations: () => query }));
vi.mock("~/lib/photo-urls", () => ({ PhotoImg: () => null }));
const existing = { conversation_id: "conversation-1", other_profile_id: "peer", message_count: 7, unread_count: 2 };
function discussion() { return render(<MemoryRouter><ProfileDiscussion profileId="peer" /></MemoryRouter>); }
beforeEach(() => { query.data = undefined; query.isError = false; });
describe("compact profile discussion", () => {
  it("shows numeric counts with accessible descriptions and a resume icon", () => {
    query.data = [existing]; discussion();
    expect(screen.getByText("7")).toBeTruthy();
    expect(screen.getByText("2")).toBeTruthy();
    const action = screen.getByRole("link", { name: "Reprendre la discussion · 7 messages · 2 nouveaux" });
    expect(action.getAttribute("href")).toBe("/messages/peer");
    expect(action.getAttribute("title")).toBe("Reprendre la discussion · 7 messages · 2 nouveaux");
    expect(screen.queryByText("Reprendre la discussion")).toBeNull();
  });
  it("uses a start icon and omits the redundant zero-unread badge", () => {
    query.data = []; discussion();
    expect(screen.getAllByText("0")).toHaveLength(1);
    expect(screen.getByRole("link", { name: "Commencer une discussion · 0 messages · 0 nouveaux" })).toBeTruthy();
    expect(screen.queryByText("Commencer une discussion")).toBeNull();
  });
  it("treats a legacy empty conversation as a new discussion", () => {
    query.data = [{ ...existing, message_count: 0, unread_count: 0 }]; discussion();
    expect(screen.getByRole("link", { name: /^Commencer une discussion/ })).toBeTruthy();
  });
  it("does not invent zero counts while loading or after an error", () => {
    const view = discussion();
    expect(screen.queryByText("0")).toBeNull();
    expect(screen.getByRole("link", { name: "Discussion" })).toBeTruthy();
    query.isError = true; query.data = [];
    view.rerender(<MemoryRouter><ProfileDiscussion profileId="peer" /></MemoryRouter>);
    expect(screen.queryByText("0")).toBeNull();
    expect(screen.getByRole("link", { name: "Discussion" })).toBeTruthy();
  });
  it("keeps existing conversations usable before the counts migration", () => {
    query.data = [{ ...existing, message_count: undefined }]; discussion();
    expect(screen.queryByText("0")).toBeNull();
    expect(screen.getByText("2")).toBeTruthy();
    expect(screen.getByRole("link", { name: "Reprendre la discussion · 2 nouveaux" })).toBeTruthy();
  });
  it("updates the compact counts when the shared query refreshes", () => {
    query.data = []; const view = discussion();
    query.data = [existing];
    view.rerender(<MemoryRouter><ProfileDiscussion profileId="peer" /></MemoryRouter>);
    expect(screen.getByText("7")).toBeTruthy();
    query.data = [{ ...existing, unread_count: 0 }];
    view.rerender(<MemoryRouter><ProfileDiscussion profileId="peer" /></MemoryRouter>);
    expect(screen.queryByText("2")).toBeNull();
    expect(screen.getByRole("link", { name: "Reprendre la discussion · 7 messages · 0 nouveaux" })).toBeTruthy();
  });
  it("shows only the unread count with the chat icon in profile lists", () => {
    query.data = [existing];
    const view = render(<MemoryRouter><ProfileDiscussion profileId="peer" listOnly /></MemoryRouter>);
    expect(screen.queryByText("7")).toBeNull();
    expect(screen.getByText("2")).toBeTruthy();
    const link = screen.getByRole("link", { name: "Reprendre la discussion · 2 nouveaux" });
    expect(link.querySelectorAll("svg")).toHaveLength(1);
    query.data = [{ ...existing, unread_count: 0 }];
    view.rerender(<MemoryRouter><ProfileDiscussion profileId="peer" listOnly /></MemoryRouter>);
    expect(screen.queryByText("0")).toBeNull();
    expect(screen.queryByText("7")).toBeNull();
    expect(screen.getByRole("link", { name: "Reprendre la discussion" })).toBeTruthy();
  });
  it("hides list chat controls until an existing conversation is known", () => {
    const view = render(<MemoryRouter><ProfileDiscussion profileId="peer" listOnly /></MemoryRouter>);
    expect(screen.queryByRole("link")).toBeNull();
    query.data = [];
    view.rerender(<MemoryRouter><ProfileDiscussion profileId="peer" listOnly /></MemoryRouter>);
    expect(screen.queryByRole("link")).toBeNull();
    query.data = [{ ...existing, message_count: 0, unread_count: 0 }];
    view.rerender(<MemoryRouter><ProfileDiscussion profileId="peer" listOnly /></MemoryRouter>);
    expect(screen.queryByRole("link")).toBeNull();
  });
  it("keeps the profile preview and discussion as separate, valid links", () => {
    query.data = [existing];
    const view = render(<MemoryRouter initialEntries={["/discover?origin=MA"]}><ProfileCard id="peer" nickname="Yasmine" age={28} cityName="Paris" relationshipGoal={null} primaryPhotoKey={null} /></MemoryRouter>);
    const preview = screen.getByRole("link", { name: /Yasmine/ });
    expect(preview.getAttribute("href")).toBe("/discover?origin=MA&preview=peer");
    expect(within(preview).queryByRole("link")).toBeNull();
    expect(screen.getByRole("link", { name: /^Reprendre la discussion/ }).getAttribute("href")).toBe("/messages/peer");
    expect(view.container.querySelector("a a")).toBeNull();
  });
});
