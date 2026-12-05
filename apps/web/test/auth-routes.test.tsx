import { render, screen } from "@testing-library/react";
import { MemoryRouter, Route, Routes, useLocation } from "react-router";
import { describe, expect, it } from "vitest";
import Verify from "../app/routes/auth/verify";

function Destination() {
  const location = useLocation();
  return <div data-testid="destination">{location.pathname}{location.search}</div>;
}
describe("old authentication callbacks", () => {
  it.each([["/messages", "/messages"], ["https://evil.example", "/discover"], ["//evil.example", "/discover"]])(
    "requests a fresh code and safely handles redirect %s", async (target, expected) => {
      render(<MemoryRouter initialEntries={[`/auth/verify?redirect=${encodeURIComponent(target)}#access_token=old-token`]}>
        <Routes><Route path="/auth/verify" element={<Verify />} /><Route path="/auth/login" element={<Destination />} /></Routes>
      </MemoryRouter>);
      const destination = await screen.findByTestId("destination");
      const location = new URL(destination.textContent!, "https://example.test");
      expect(location.pathname).toBe("/auth/login");
      expect(location.searchParams.get("reason")).toBe("email_code_required");
      expect(location.searchParams.get("redirect")).toBe(expected);
      expect(destination.textContent).not.toContain("old-token");
    }
  );
});
