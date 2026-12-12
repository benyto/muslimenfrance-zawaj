import { beforeEach, expect, it, vi } from "vitest";
import { fireEvent, render, screen, waitFor } from "@testing-library/react";
import { createMemoryRouter, RouterProvider } from "react-router";
import { ProfileForm } from "~/components/profile/ProfileForm";
const state = vi.hoisted(() => ({
  profile: {} as Record<string, unknown>,
  save: vi.fn(),
  toast: vi.fn(),
}));
vi.mock("~/lib/queries/useMyProfile", () => ({
  useMyProfile: () => ({ data: state.profile, isLoading: false }),
}));
vi.mock("~/lib/queries/useUpsertProfile", () => ({
  useUpsertProfile: () => ({ mutate: state.save, isPending: false }),
}));
vi.mock("~/components/ui/toast", () => ({ useToast: () => state.toast }));
vi.mock("~/components/profile/CommuneAutocomplete", () => ({
  CommuneAutocomplete: () => null,
}));
beforeEach(() => {
  state.save.mockReset();
  state.toast.mockReset();
  state.profile = {
    id: "own",
    nickname: "Amira",
    gender: "female",
    birthdate: "1990-03-10",
    origin_country_codes: ["FR"],
    languages_spoken: ["fr"],
    interests: [],
    special_category_consent: true,
    special_category_consent_version: "2026-01-01",
  };
});
function show() {
  const router = createMemoryRouter([
    { path: "/", element: <ProfileForm completion={95} /> },
  ]);
  return render(<RouterProvider router={router} />);
}
it("country changes show missing current consent in the UI and save only after explicit acceptance", async () => {
  show();
  fireEvent.change(screen.getByLabelText("Pays d'origine"), {
    target: { value: "MA" },
  });
  fireEvent.click(
    screen.getByRole("button", { name: "Enregistrer mon profil" }),
  );
  await waitFor(() =>
    expect(screen.getByRole("alert").textContent).toContain("consentement"),
  );
  expect(state.save).not.toHaveBeenCalled();
  expect(state.toast).toHaveBeenCalledWith(
    expect.objectContaining({ tone: "error", title: "Profil non enregistré" }),
  );
  const consent = screen.getByRole("checkbox", {
    name: /J’accepte que les données/,
  });
  expect(consent.getAttribute("aria-invalid")).toBe("true");
  fireEvent.click(consent);
  fireEvent.click(
    screen.getByRole("button", { name: "Enregistrer mon profil" }),
  );
  await waitFor(() => expect(state.save).toHaveBeenCalledTimes(1));
  expect(state.save.mock.calls[0][0]).toEqual(
    expect.objectContaining({
      recordConsent: true,
      input: expect.objectContaining({
        originCountryCodes: ["FR", "MA"],
        specialCategoryConsent: true,
      }),
    }),
  );
  expect(screen.queryByRole("alert")).toBeNull();
});
it("other invalid fields are reported rather than escaping validation", async () => {
  state.profile.special_category_consent_version = "2026-11-15";
  show();
  fireEvent.change(screen.getByLabelText(/Prénom \/ pseudo/), {
    target: { value: "A" },
  });
  fireEvent.click(
    screen.getByRole("button", { name: "Enregistrer mon profil" }),
  );
  await waitFor(() => expect(screen.getByRole("alert")).toBeTruthy());
  expect(
    screen.getByLabelText(/Prénom \/ pseudo/).getAttribute("aria-invalid"),
  ).toBe("true");
  expect(state.save).not.toHaveBeenCalled();
});
it("current consent is preserved for ordinary profile edits", async () => {
  state.profile.special_category_consent_version = "2026-11-15";
  show();
  fireEvent.change(screen.getByLabelText("Pays d'origine"), {
    target: { value: "MA" },
  });
  fireEvent.click(
    screen.getByRole("button", { name: "Enregistrer mon profil" }),
  );
  await waitFor(() => expect(state.save).toHaveBeenCalledTimes(1));
  expect(state.save.mock.calls[0][0].recordConsent).toBe(false);
  expect(state.toast).not.toHaveBeenCalled();
});
