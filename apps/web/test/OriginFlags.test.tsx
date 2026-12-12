import { fireEvent, render, screen, within } from "@testing-library/react";
import { MemoryRouter } from "react-router";
import { expect, it, vi } from "vitest";
import { OriginFlags } from "~/components/profile/OriginFlags";
import { ProfileCard } from "~/components/discovery/ProfileCard";
import { ProfileGallery } from "~/components/profile/ProfileGallery";
vi.mock("~/lib/queries/useConversations", () => ({
  useConversations: () => ({ data: [] }),
}));
vi.mock("~/lib/photo-urls", () => ({
  PhotoImg: () => null,
  usePhotoUrls: () => [],
}));
vi.mock("~/lib/queries/usePhotoAccess", () => ({
  useRequestPhotoAccess: () => ({ mutate: vi.fn() }),
}));
it("normalizes countries, ignores invalid values and describes every origin", () => {
  const view = render(
    <OriginFlags codes={["fr", " FR ", "MA", "ES", "TN", "bad", "ZZ"]} />,
  );
  expect(
    screen.getByRole("img", {
      name: "Origines : France, Maroc, Espagne, Tunisie",
    }),
  ).toBeTruthy();
  expect(view.container.querySelector(".fi-fr")).toBeTruthy();
  expect(screen.queryByText(/^\+\d+$/)).toBeNull();
  view.rerender(<OriginFlags codes={["FR", "MA", "ES", "TN"]} compact />);
  expect(screen.queryByText(/^\+\d+$/)).toBeNull();
  expect(view.container.querySelector(".fi-ma")).toBeTruthy();
  view.rerender(<OriginFlags codes={["ZZ", "bad"]} />);
  expect(screen.queryByRole("img")).toBeNull();
});
it("shows flags on cards and compact rows even without a photo", () => {
  const props = {
    id: "peer",
    nickname: "Alicia",
    age: 26,
    cityName: "Paris",
    relationshipGoal: null,
    primaryPhotoKey: null,
    origins: ["FR", "MA"],
  };
  const view = render(
    <MemoryRouter>
      <ProfileCard {...props} />
    </MemoryRouter>,
  );
  expect(view.container.querySelector(".fi-ma")).toBeTruthy();
  expect(
    screen.getByRole("img", { name: "Origines : France, Maroc" }).parentElement
      ?.textContent,
  ).toContain("Alicia");
  expect(screen.getByText("26 ans")).toBeTruthy();
  view.rerender(
    <MemoryRouter>
      <ProfileCard {...props} layout="rows" />
    </MemoryRouter>,
  );
  expect(screen.queryByText(/^\+\d+$/)).toBeNull();
  expect(
    screen.getByRole("img", { name: "Origines : France, Maroc" }),
  ).toBeTruthy();
});
it("keeps flags out of photo galleries", () => {
  const props = {
    profileId: "peer",
    nickname: "Alicia",
    photoKeys: [],
  };
  const view = render(<ProfileGallery {...props} />);
  expect(
    screen.queryByRole("img", { name: "Origines : France, Maroc" }),
  ).toBeNull();
  view.rerender(
    <ProfileGallery {...props} privatePhotoCount={1} accessStatus="pending" />,
  );
  fireEvent.click(
    screen.getByRole("button", { name: "Ouvrir la photo privée 1" }),
  );
  expect(
    within(screen.getByRole("dialog")).queryByRole("img", {
      name: "Origines : France, Maroc",
    }),
  ).toBeNull();
});
