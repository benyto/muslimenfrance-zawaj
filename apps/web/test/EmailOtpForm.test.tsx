import { act, fireEvent, render, screen, waitFor } from "@testing-library/react";
import { afterEach, describe, expect, it, vi } from "vitest";
import { AuthApiError, type Session } from "@supabase/supabase-js";
import { EmailOtpForm } from "../app/components/auth/EmailOtpForm";
import type { EmailOtpAuth } from "../app/lib/auth/email-otp";

const session: Session = {
  access_token: "test-token", refresh_token: "test-refresh", expires_in: 3600, token_type: "bearer",
  user: { id: "user-1", aud: "authenticated", created_at: "2026-01-01T00:00:00Z", app_metadata: {}, user_metadata: {} },
};
function client() {
  const request = vi.fn<EmailOtpAuth["signInWithOtp"]>().mockResolvedValue({ data: { user: null, session: null }, error: null });
  const verify = vi.fn<EmailOtpAuth["verifyOtp"]>().mockResolvedValue({ data: { user: session.user, session }, error: null });
  return { request, verify, auth: { signInWithOtp: request, verifyOtp: verify } };
}
async function requestCode() {
  fireEvent.change(screen.getByLabelText("Email"), { target: { value: " member@example.test " } });
  fireEvent.click(screen.getByRole("button", { name: "Recevoir un code" }));
  return screen.findByLabelText("Code de vérification");
}

afterEach(() => vi.useRealTimers());

describe("web email OTP", () => {
  it("validates email before making an authentication request", () => {
    const backend = client(); render(<EmailOtpForm auth={backend.auth} />);
    fireEvent.change(screen.getByLabelText("Email"), { target: { value: "not-an-email" } });
    fireEvent.click(screen.getByRole("button", { name: "Recevoir un code" }));
    expect(screen.getByText("Saisissez une adresse email valide.")).toBeTruthy();
    expect(backend.request).not.toHaveBeenCalled();
  });

  it("requests a code without any redirect URL, then verifies it as an email OTP", async () => {
    const backend = client(); render(<EmailOtpForm auth={backend.auth} />);
    const input = await requestCode();
    expect(backend.request).toHaveBeenCalledWith({ email: "member@example.test", options: { shouldCreateUser: true } });
    expect(document.activeElement).toBe(input);
    fireEvent.change(input, { target: { value: "12345678" } });
    fireEvent.click(screen.getByRole("button", { name: "Valider le code" }));
    await waitFor(() => expect(backend.verify).toHaveBeenCalledWith({ email: "member@example.test", token: "12345678", type: "email" }));
  });

  it("accepts Arabic and Persian numerals from OTP keyboards", async () => {
    const backend = client(); render(<EmailOtpForm auth={backend.auth} />);
    const input = await requestCode();
    fireEvent.change(input, { target: { value: "١۲٣۴٥۶٧۸" } });
    expect((input as HTMLInputElement).value).toBe("12345678");
    fireEvent.click(screen.getByRole("button", { name: "Valider le code" }));
    await waitFor(() => expect(backend.verify).toHaveBeenCalledWith({ email: "member@example.test", token: "12345678", type: "email" }));
  });

  it("supports the configured code length and blocks incomplete codes", async () => {
    const backend = client(); render(<EmailOtpForm auth={backend.auth} codeLength={6} />);
    const input = await requestCode();
    fireEvent.change(input, { target: { value: "12345" } });
    fireEvent.click(screen.getByRole("button", { name: "Valider le code" }));
    expect(screen.getByText("Saisissez les 6 chiffres du code.")).toBeTruthy();
    expect(backend.verify).not.toHaveBeenCalled();
    fireEvent.change(input, { target: { value: "123456" } });
    fireEvent.click(screen.getByRole("button", { name: "Valider le code" }));
    await waitFor(() => expect(backend.verify).toHaveBeenCalledOnce());
  });

  it("shows expired-code errors while preserving the code-entry step", async () => {
    const backend = client();
    backend.verify.mockResolvedValueOnce({ data: { user: null, session: null }, error: new AuthApiError("private provider wording", 403, "otp_expired") });
    render(<EmailOtpForm auth={backend.auth} />);
    fireEvent.change(await requestCode(), { target: { value: "12345678" } });
    fireEvent.click(screen.getByRole("button", { name: "Valider le code" }));
    expect(await screen.findByRole("alert")).toHaveProperty("textContent", "Ce code est invalide ou a expiré. Demandez-en un nouveau.");
    expect(screen.getByLabelText("Code de vérification")).toBeTruthy();
    expect(screen.queryByText("private provider wording")).toBeNull();
  });

  it("does not treat a verification response without a session as success", async () => {
    const backend = client();
    backend.verify.mockResolvedValueOnce({ data: { user: null, session: null }, error: null });
    render(<EmailOtpForm auth={backend.auth} />);
    fireEvent.change(await requestCode(), { target: { value: "12345678" } });
    fireEvent.click(screen.getByRole("button", { name: "Valider le code" }));
    expect((await screen.findByRole("alert")).textContent).toContain("Ce code est invalide ou a expiré");
  });

  it("allows correcting the email and clears the previous code", async () => {
    const backend = client(); render(<EmailOtpForm auth={backend.auth} />);
    fireEvent.change(await requestCode(), { target: { value: "12345678" } });
    fireEvent.click(screen.getByRole("button", { name: "Changer d’adresse email" }));
    expect(screen.queryByLabelText("Code de vérification")).toBeNull();
    fireEvent.change(screen.getByLabelText("Email"), { target: { value: "other@example.test" } });
    fireEvent.click(screen.getByRole("button", { name: "Recevoir un code" }));
    const next = await screen.findByLabelText("Code de vérification");
    expect((next as HTMLInputElement).value).toBe("");
    expect(backend.request).toHaveBeenLastCalledWith({ email: "other@example.test", options: { shouldCreateUser: true } });
  });

  it("enforces the resend cooldown and resets it after a successful resend", async () => {
    vi.useFakeTimers();
    const backend = client(); render(<EmailOtpForm auth={backend.auth} />);
    fireEvent.change(screen.getByLabelText("Email"), { target: { value: "member@example.test" } });
    await act(async () => { fireEvent.click(screen.getByRole("button", { name: "Recevoir un code" })); });
    const waiting = screen.getByRole("button", { name: "Renvoyer dans 60 s" }) as HTMLButtonElement;
    expect(waiting.disabled).toBe(true);
    fireEvent.click(waiting); expect(backend.request).toHaveBeenCalledOnce();
    act(() => vi.advanceTimersByTime(60_000));
    await act(async () => { fireEvent.click(screen.getByRole("button", { name: "Renvoyer le code" })); });
    expect(backend.request).toHaveBeenCalledTimes(2);
    expect((screen.getByRole("button", { name: "Renvoyer dans 60 s" }) as HTMLButtonElement).disabled).toBe(true);
  });

  it("maps provider rate limits to a retry message", async () => {
    const backend = client();
    backend.request.mockResolvedValueOnce({ data: { user: null, session: null }, error: new AuthApiError("provider detail", 429, "over_email_send_rate_limit") });
    render(<EmailOtpForm auth={backend.auth} />);
    fireEvent.change(screen.getByLabelText("Email"), { target: { value: "member@example.test" } });
    fireEvent.click(screen.getByRole("button", { name: "Recevoir un code" }));
    expect((await screen.findByRole("alert")).textContent).toContain("Trop de tentatives");
    expect(screen.queryByLabelText("Code de vérification")).toBeNull();
  });

  it("blocks concurrent sends even when duplicate submit events arrive", async () => {
    const backend = client();
    let complete!: (result: Awaited<ReturnType<EmailOtpAuth["signInWithOtp"]>>) => void;
    backend.request.mockImplementationOnce(() => new Promise((resolve) => { complete = resolve; }));
    const { container } = render(<EmailOtpForm auth={backend.auth} />);
    fireEvent.change(screen.getByLabelText("Email"), { target: { value: "member@example.test" } });
    fireEvent.submit(container.querySelector("form")!); fireEvent.submit(container.querySelector("form")!);
    expect(backend.request).toHaveBeenCalledOnce();
    await act(async () => complete({ data: { user: null, session: null }, error: null }));
    expect(screen.getByLabelText("Code de vérification")).toBeTruthy();
  });
});
