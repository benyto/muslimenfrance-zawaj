import { beforeEach, describe, expect, it, vi } from "vitest";
import {
  fireEvent,
  render,
  screen,
  waitFor,
  within,
} from "@testing-library/react";
import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { ProfileGallery } from "~/components/profile/ProfileGallery";
const backend = vi.hoisted(() => ({ rpc: vi.fn(), signed: [] as string[][] }));
vi.mock("~/lib/supabase-client", () => ({ supabase: { rpc: backend.rpc } }));
vi.mock("~/lib/photo-urls", () => ({
  usePhotoUrls: (keys: string[]) => {
    backend.signed.push(keys);
    return keys.map((k) => `https://photos.test/${k}`);
  },
  PhotoImg: ({ photoKey, alt }: { photoKey: string; alt: string }) => (
    <img src={`https://photos.test/${photoKey}`} alt={alt} />
  ),
}));
function gallery(
  props: Partial<React.ComponentProps<typeof ProfileGallery>> = {},
) {
  const client = new QueryClient({
    defaultOptions: { queries: { retry: false }, mutations: { retry: false } },
  });
  return render(
    <QueryClientProvider client={client}>
      <ProfileGallery
        profileId="owner"
        nickname="Alicia"
        photoKeys={["public-photo"]}
        privatePhotoCount={2}
        accessStatus="none"
        {...props}
      />
    </QueryClientProvider>,
  );
}
beforeEach(() => {
  backend.rpc.mockReset().mockResolvedValue({ error: null });
  backend.signed.length = 0;
});
describe("private gallery parity", () => {
  it("includes locked slots in fullscreen without signing guessed private paths", async () => {
    gallery();
    expect(screen.getAllByText("Photo privée")).toHaveLength(2);
    expect(
      backend.signed.every((keys) => keys.every((k) => k === "public-photo")),
    ).toBe(true);
    fireEvent.click(
      screen.getByRole("button", { name: "Ouvrir la photo 1 de Alicia" }),
    );
    const dialog = screen.getByRole("dialog");
    fireEvent.click(
      within(dialog).getByRole("button", { name: "Photo suivante" }),
    );
    expect(within(dialog).getByText("Photo privée")).toBeTruthy();
    expect(within(dialog).queryByRole("img")).toBeNull();
    expect(within(dialog).getByText("2 / 3")).toBeTruthy();
    fireEvent.click(
      within(dialog).getByRole("button", {
        name: "Demander l’accès aux photos privées",
      }),
    );
    await waitFor(() =>
      expect(within(dialog).getByText("Demande envoyée")).toBeTruthy(),
    );
    expect(backend.rpc).toHaveBeenCalledExactlyOnceWith(
      "request_photo_access",
      { p_owner_profile_id: "owner" },
    );
    expect(
      within(dialog).queryByRole("button", {
        name: "Demander l’accès aux photos privées",
      }),
    ).toBeNull();
  });
  it("opens a private-only gallery and preserves pending state", () => {
    gallery({ photoKeys: [], accessStatus: "pending" });
    fireEvent.click(
      screen.getByRole("button", { name: "Ouvrir la photo privée 1" }),
    );
    const dialog = screen.getByRole("dialog");
    expect(within(dialog).getByText("1 / 2")).toBeTruthy();
    expect(within(dialog).getByText("Demande envoyée")).toBeTruthy();
    expect(within(dialog).queryByRole("img")).toBeNull();
    expect(backend.signed.every((keys) => keys.length === 0)).toBe(true);
  });
  it("keeps failed requests retryable without automatic duplicates", async () => {
    backend.rpc.mockResolvedValue({ error: new Error("offline") });
    gallery({ privatePhotoCount: 1 });
    fireEvent.click(
      screen.getByRole("button", {
        name: "Demander l’accès aux photos privées",
      }),
    );
    await waitFor(() => expect(screen.getByRole("alert")).toBeTruthy());
    expect(backend.rpc).toHaveBeenCalledTimes(1);
    expect(screen.queryByText("Demande envoyée")).toBeNull();
  });
  it("replaces locked slots after grant and removes images again after revocation", () => {
    const client = new QueryClient();
    const show = (granted: boolean) => (
      <QueryClientProvider client={client}>
        <ProfileGallery
          profileId="owner"
          nickname="Alicia"
          photoKeys={
            granted ? ["public-photo", "authorized-private"] : ["public-photo"]
          }
          privatePhotoCount={granted ? 0 : 1}
          accessStatus={granted ? "granted" : "pending"}
        />
      </QueryClientProvider>
    );
    const view = render(show(false));
    fireEvent.click(
      screen.getByRole("button", { name: "Ouvrir la photo privée 1" }),
    );
    view.rerender(show(true));
    expect(
      within(screen.getByRole("dialog")).getByRole("img").getAttribute("src"),
    ).toContain("authorized-private");
    view.rerender(show(false));
    expect(within(screen.getByRole("dialog")).queryByRole("img")).toBeNull();
    expect(
      within(screen.getByRole("dialog")).getByText("Photo privée"),
    ).toBeTruthy();
  });
});
