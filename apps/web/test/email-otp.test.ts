import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { describe, expect, it } from "vitest";
import { normalizeOtpDigits, otpSettings, validOtp } from "../app/lib/auth/email-otp";

describe("OTP settings and shared templates", () => {
  it("uses safe defaults for missing/malformed configuration", () => {
    expect(otpSettings()).toEqual({ resendSeconds: 60 });
    expect(otpSettings("-1")).toEqual({ resendSeconds: 60 });
    expect(otpSettings("90")).toEqual({ resendSeconds: 90 });
  });
  it("normalizes keyboards without accepting a malformed code", () => {
    expect(normalizeOtpDigits("١٢٣۴۵۶")).toBe("123456");
    for (const length of [6, 8, 10]) expect(validOtp("1".repeat(length))).toBe(true);
    for (const value of ["12345", "12345678901", "abc123456"]) expect(validOtp(value)).toBe(false);
    expect(validOtp("abc123456")).toBe(false);
  });
  it("sends OTP-only content for both configured auth templates", () => {
    const template = readFileSync(resolve(process.cwd(), "../../supabase/templates/magic_link.html"), "utf8");
    const config = readFileSync(resolve(process.cwd(), "../../supabase/config.toml"), "utf8");
    expect(template).toContain("{{ .Token }}");
    expect(template).not.toMatch(/ConfirmationURL|TokenHash|href=/);
    expect(config).toContain("[auth.email.template.magic_link]");
    expect(config).toContain("[auth.email.template.confirmation]");
  });
});
