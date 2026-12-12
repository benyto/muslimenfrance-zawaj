import { fireEvent, render, screen } from "@testing-library/react";
import { beforeEach, expect, it } from "vitest";
import { ProfileLayoutSwitch } from "~/components/discovery/ProfileLayoutSwitch";
beforeEach(() =>
  localStorage.setItem("rencontre.profile-list-layout", "cards"),
);
it("shares icon-only view choices between mounted screens and persists navigation", () => {
  const view = render(
    <>
      <ProfileLayoutSwitch />
      <ProfileLayoutSwitch />
    </>,
  );
  fireEvent.click(screen.getAllByRole("button", { name: "Liste" })[0]);
  expect(
    screen
      .getAllByRole("button", { name: "Liste" })
      .every((b) => b.getAttribute("aria-pressed") === "true"),
  ).toBe(true);
  expect(localStorage.getItem("rencontre.profile-list-layout")).toBe("rows");
  view.unmount();
  render(<ProfileLayoutSwitch />);
  expect(
    screen.getByRole("button", { name: "Liste" }).getAttribute("aria-pressed"),
  ).toBe("true");
});
