import { useEffect, useRef, useState } from "react";
import { CircleCheck } from "lucide-react";
import { Button } from "~/components/ui/button";
import { Field, Input } from "~/components/ui/form";
import {
  normalizeOtpDigits, otpErrorMessage, requestEmailOtp, validateEmail, validOtp, verifyEmailOtp,
  type EmailOtpAuth,
} from "~/lib/auth/email-otp";

export function EmailOtpForm({ auth, codeLength = 8, resendSeconds = 60 }: {
  auth: EmailOtpAuth;
  codeLength?: number;
  resendSeconds?: number;
}) {
  const [email, setEmail] = useState("");
  const [sentEmail, setSentEmail] = useState<string | null>(null);
  const [code, setCode] = useState("");
  const [busy, setBusy] = useState<"send" | "verify" | "resend" | null>(null);
  const [errors, setErrors] = useState<{ email?: string; code?: string; general?: string }>({});
  const [resendAt, setResendAt] = useState(0);
  const [now, setNow] = useState(Date.now);
  const inFlight = useRef(false);
  const mounted = useRef(false);
  const codeInput = useRef<HTMLInputElement>(null);
  const remaining = Math.max(0, Math.ceil((resendAt - now) / 1000));

  useEffect(() => {
    mounted.current = true;
    return () => { mounted.current = false; };
  }, []);

  useEffect(() => {
    if (!sentEmail) return;
    codeInput.current?.focus();
  }, [sentEmail]);

  useEffect(() => {
    if (!sentEmail || resendAt <= Date.now()) return;
    const update = () => {
      setNow(Date.now());
      if (Date.now() >= resendAt) window.clearInterval(timer);
    };
    const timer = window.setInterval(update, 1000);
    document.addEventListener("visibilitychange", update);
    return () => {
      window.clearInterval(timer);
      document.removeEventListener("visibilitychange", update);
    };
  }, [sentEmail, resendAt]);

  async function send(resend = false) {
    if (inFlight.current || (resend && Date.now() < resendAt)) return;
    const address = resend ? sentEmail! : email;
    const error = validateEmail(address);
    if (error) { setErrors({ email: error }); return; }
    inFlight.current = true;
    setBusy(resend ? "resend" : "send");
    setErrors({});
    try {
      const normalizedEmail = await requestEmailOtp(auth, address);
      if (!mounted.current) return;
      setSentEmail(normalizedEmail);
      setEmail(normalizedEmail);
      setCode("");
      const time = Date.now();
      setNow(time);
      setResendAt(time + resendSeconds * 1000);
    } catch (error) {
      if (mounted.current) setErrors({ general: otpErrorMessage(error) });
    } finally {
      inFlight.current = false;
      if (mounted.current) setBusy(null);
    }
  }

  async function verify() {
    if (inFlight.current || !sentEmail) return;
    if (!validOtp(code, codeLength)) {
      setErrors({ code: `Saisissez les ${codeLength} chiffres du code.` });
      return;
    }
    inFlight.current = true;
    setBusy("verify");
    setErrors({});
    try {
      await verifyEmailOtp(auth, sentEmail, code, codeLength);
      // useSession observes the SDK's auth event and performs the safe redirect.
      if (mounted.current) setCode("");
    } catch (error) {
      if (mounted.current) setErrors({ general: otpErrorMessage(error) });
    } finally {
      inFlight.current = false;
      if (mounted.current) setBusy(null);
    }
  }

  return (
    <form
      noValidate
      className="flex flex-col gap-4"
      onSubmit={(event) => { event.preventDefault(); void (sentEmail ? verify() : send()); }}
    >
      {sentEmail && (
        <div className="flex flex-col items-center gap-2 rounded-2xl bg-primary-soft p-5 text-center" role="status">
          <CircleCheck className="h-7 w-7 text-primary" aria-hidden="true" />
          <h2 className="font-serif text-lg text-ink">Vérifiez votre boîte mail</h2>
          <p className="text-sm text-muted">
            Saisissez le code envoyé à <span className="font-medium text-ink" dir="ltr">{sentEmail}</span>.
          </p>
          <p className="text-sm text-muted">Utilisez le dernier code reçu, une seule fois. Une nouvelle demande, même sur un autre appareil, remplace le code précédent.</p>
        </div>
      )}
      {errors.general && <p role="alert" className="rounded-xl bg-danger-soft p-3 text-sm text-danger">{errors.general}</p>}
      {sentEmail ? (
        <Field label="Code de vérification" error={errors.code} hint={`Code à ${codeLength} chiffres reçu par email.`}>
          {(props) => (
            <Input
              {...props}
              ref={codeInput}
              type="text"
              dir="ltr"
              inputMode="numeric"
              autoComplete="one-time-code"
              autoCorrect="off"
              spellCheck={false}
              required
              maxLength={codeLength}
              value={code}
              disabled={busy !== null}
              className="text-center font-mono text-xl tracking-[0.3em]"
              onChange={(event) => setCode(normalizeOtpDigits(event.target.value).replace(/[^0-9]/g, "").slice(0, codeLength))}
            />
          )}
        </Field>
      ) : (
        <Field label="Email" error={errors.email}>
          {(props) => (
            <Input {...props} type="email" required autoFocus autoComplete="email" placeholder="vous@exemple.fr"
              dir="ltr" value={email} disabled={busy !== null} onChange={(event) => setEmail(event.target.value)} />
          )}
        </Field>
      )}
      <Button type="submit" size="lg" loading={busy === "send" || busy === "verify"} disabled={busy !== null}>
        {busy === "send" ? "Envoi..." : busy === "verify" ? "Vérification..." : sentEmail ? "Valider le code" : "Recevoir un code"}
      </Button>
      {sentEmail && (
        <>
          <Button type="button" variant="secondary" loading={busy === "resend"} disabled={busy !== null || remaining > 0} onClick={() => void send(true)}>
            {remaining > 0 ? `Renvoyer dans ${remaining} s` : "Renvoyer le code"}
          </Button>
          <Button type="button" variant="ghost" disabled={busy !== null} onClick={() => { setSentEmail(null); setCode(""); setErrors({}); }}>
            Changer d’adresse email
          </Button>
        </>
      )}
    </form>
  );
}
