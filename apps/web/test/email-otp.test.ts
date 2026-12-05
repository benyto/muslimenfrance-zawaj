import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { describe, expect, it } from "vitest";
import { normalizeOtpDigits, otpSettings, validOtp } from "../app/lib/auth/email-otp";

describe("OTP settings and shared templates", () => {
  it("uses safe defaults for missing/malformed configuration", () => {
    expect(otpSettings()).toEqual({ length: 8, resendSeconds: 60 });
    expect(otpSettings("6x", "-1")).toEqual({ length: 8, resendSeconds: 60 });
    expect(otpSettings("8", "90")).toEqual({ length: 8, resendSeconds: 90 });
  });
  it("normalizes keyboards without accepting a malformed code", () => {
    expect(normalizeOtpDigits("١٢٣۴۵۶")).toBe("123456");
    expect(validOtp("123456", 6)).toBe(true);
    expect(validOtp("abc123456", 6)).toBe(false);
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
