import { Link, Navigate, useSearchParams } from "react-router";
import { supabase } from "~/lib/supabase-client";
import { useSession } from "~/lib/auth/useSession";
import { safeRedirect } from "~/lib/auth/safe-redirect";
import { otpSettings } from "~/lib/auth/email-otp";
import { EmailOtpForm } from "~/components/auth/EmailOtpForm";
import { StarMark } from "~/components/ui/star";

const settings = otpSettings(import.meta.env.VITE_AUTH_OTP_LENGTH, import.meta.env.VITE_AUTH_OTP_RESEND_SECONDS);

export default function Login() {
  const [searchParams] = useSearchParams();
  const { session, loading } = useSession();
  if (loading) return null;
  if (session) return <Navigate to={safeRedirect(searchParams.get("redirect"))} replace />;

  return (
    <div className="mx-auto flex min-h-dvh max-w-sm flex-col justify-center px-6 py-10">
      <Link to="/" className="mb-8 flex items-center gap-2 self-center">
        <StarMark className="h-6 w-6 text-accent" />
        <span className="font-serif text-xl text-ink">Rencontre</span>
      </Link>
      <h1 className="text-center font-serif text-2xl text-ink">Connexion</h1>
      <p className="mt-2 text-center text-sm text-muted">
        Pas de mot de passe — recevez un code de vérification par email.
      </p>
      {(searchParams.get("reason") === "email_code_required" || searchParams.get("error") === "link_expired") && (
        <p role="status" className="mt-6 rounded-xl bg-warning-soft p-3 text-center text-sm text-warning">
          La connexion utilise désormais un code reçu par email. Saisissez votre adresse pour recevoir un nouveau code.
        </p>
      )}
      <div className="mt-8">
        <EmailOtpForm auth={supabase.auth} codeLength={settings.length} resendSeconds={settings.resendSeconds} />
      </div>
      <p className="mt-5 text-center text-xs text-muted">
        En continuant, vous acceptez nos{" "}
        <Link to="/cgu" className="underline underline-offset-2 hover:text-ink">conditions d&apos;utilisation</Link>{" "}
        et notre <Link to="/confidentialite" className="underline underline-offset-2 hover:text-ink">politique de confidentialité</Link>.
      </p>
    </div>
  );
}
