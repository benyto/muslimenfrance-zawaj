import type { SupabaseClient } from "@supabase/supabase-js";
import { z } from "zod";

export type EmailOtpAuth = Pick<SupabaseClient["auth"], "signInWithOtp" | "verifyOtp">;

const emailSchema = z.string().trim().email("Saisissez une adresse email valide.");

export function otpSettings(resendSeconds?: string) {
  const seconds = Number(resendSeconds);
  return {
    resendSeconds: Number.isInteger(seconds) && seconds >= 1 && seconds <= 3600 ? seconds : 60,
  };
}

export function normalizeOtpDigits(value: string) {
  return value.replace(/[٠-٩۰-۹]/g, (digit) => {
    const code = digit.charCodeAt(0);
    return String(code >= 0x06f0 ? code - 0x06f0 : code - 0x0660);
  });
}

export function validateEmail(value: string): string | null {
  const result = emailSchema.safeParse(value);
  return result.success ? null : "Saisissez une adresse email valide.";
}

export function validOtp(value: string) {
  return /^[0-9]{6,10}$/.test(normalizeOtpDigits(value).trim());
}

export function otpErrorMessage(error: unknown) {
  const details = error && typeof error === "object" ? error as { code?: string; status?: number } : {};
  if (details.status === 429 || details.code === "over_email_send_rate_limit" || details.code === "over_request_rate_limit") {
    return "Trop de tentatives. Patientez avant de réessayer.";
  }
  if (details.code === "otp_expired" || details.code === "otp_disabled") {
    return "Ce code est invalide ou a expiré. Demandez-en un nouveau.";
  }
  return "La connexion a échoué. Vérifiez votre connexion et réessayez.";
}

export async function requestEmailOtp(auth: EmailOtpAuth, email: string) {
  const address = emailSchema.parse(email);
  const { error } = await auth.signInWithOtp({ email: address, options: { shouldCreateUser: true } });
  if (error) throw error;
  return address;
}

export async function verifyEmailOtp(auth: EmailOtpAuth, email: string, token: string) {
  const code = normalizeOtpDigits(token).trim();
  if (!validOtp(code)) throw new Error("INVALID_OTP_FORMAT");
  const { data, error } = await auth.verifyOtp({ email: emailSchema.parse(email), token: code, type: "email" });
  if (error) throw error;
  if (!data.session) throw Object.assign(new Error("OTP_SESSION_MISSING"), { code: "otp_expired" });
}
