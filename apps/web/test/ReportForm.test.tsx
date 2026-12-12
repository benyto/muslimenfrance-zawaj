import { fireEvent, render, screen } from "@testing-library/react";
import { beforeEach, expect, it, vi } from "vitest";
import { ReportForm } from "~/components/discovery/ReportForm";
const mutation = vi.hoisted(() => ({
  mutate: vi.fn(),
  isPending: false,
  isError: false,
}));
vi.mock("~/lib/queries/useCreateReport", () => ({
  useCreateReport: () => mutation,
}));
beforeEach(() => {
  mutation.mutate.mockReset();
  mutation.isPending = false;
});
it("submits the received message target and bounds optional details", () => {
  render(
    <ReportForm profileId="peer" messageId="message-1" onDone={() => {}} />,
  );
  fireEvent.change(screen.getByRole("combobox"), {
    target: { value: "harassment" },
  });
  fireEvent.change(screen.getByRole("textbox"), {
    target: { value: "Details" },
  });
  expect(screen.getByRole("textbox").getAttribute("maxlength")).toBe("1000");
  fireEvent.click(
    screen.getByRole("button", { name: "Envoyer le signalement" }),
  );
  expect(mutation.mutate.mock.calls[0][0]).toEqual({
    contentType: "message",
    contentId: "message-1",
    reason: "harassment",
    description: "Details",
  });
});
