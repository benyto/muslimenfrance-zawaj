vi.mock("~/lib/queries/useGeography", () => ({ useCommuneByCode: () => ({ data: { nom_standard: "Paris", dep_nom: "Paris" } }) }));
import { fireEvent, render, screen } from "@testing-library/react";
import { MemoryRouter } from "react-router";
import { expect, it, vi } from "vitest";
import MyProfile from "~/routes/profile/me";
vi.mock("~/lib/queries/useMyProfile", () => ({
  useMyProfile: () => ({
    data: {
      id: "own",
      nickname: "Amira",
      birthdate: "1990-03-10",
      moderation_status: "pending",
      bio: "Bio",
      looking_for: "Recherche",
    },
  }),
}));
vi.mock("~/lib/queries/usePhotos", () => ({
  usePhotos: () => ({ data: [{ storage_key: "own/private" }] }),
}));
vi.mock("~/lib/profile-completion", () => ({
  computeProfileCompletion: () => 95,
  PROFILE_COMPLETION_THRESHOLD: 90,
}));
vi.mock("~/components/profile/ProfileForm", () => ({
  ProfileForm: () => <div>Profile editor</div>,
}));
vi.mock("~/components/profile/PhotoManager", () => ({
  PhotoManager: () => <div>Photo editor</div>,
}));
vi.mock("~/components/profile/PhotoAccessManager", () => ({
  PhotoAccessManager: () => <div>Access manager</div>,
}));
vi.mock("~/components/profile/ProfileDetailPanel", () => ({
  ProfileDetailPanel: ({
    ownerProfile,
  }: {
    ownerProfile: { photo_keys: string[] };
  }) => <div>Saved profile {ownerProfile.photo_keys[0]}</div>,
}));
it("shows saved owner data then opens profile and photo editors separately, even before approval", () => {
  render(
    <MemoryRouter initialEntries={["/profile/me"]}>
      <MyProfile />
    </MemoryRouter>,
  );
  expect(screen.getByText("Saved profile own/private")).toBeTruthy();
  expect(screen.queryByText("Photo editor")).toBeNull();
  fireEvent.click(screen.getByRole("link", { name: "Modifier mon profil" }));
  expect(screen.getByText("Profile editor")).toBeTruthy();
  expect(screen.queryByText("Photo editor")).toBeNull();
  fireEvent.click(screen.getByRole("link", { name: "Modifier mes photos" }));
  expect(screen.getByText("Photo editor")).toBeTruthy();
  expect(screen.getByText("Access manager")).toBeTruthy();
  expect(screen.queryByText("Profile editor")).toBeNull();
});
