import { Navigate, useSearchParams } from "react-router";
import { safeRedirect } from "~/lib/auth/safe-redirect";

// Keep the old URL reachable, but never redeem URL tokens. New emails contain
// only an OTP; visitors with an old bookmark/link can request a fresh code.
export default function Verify() {
  const [searchParams] = useSearchParams();
  const params = new URLSearchParams({
    reason: "email_code_required",
    redirect: safeRedirect(searchParams.get("redirect")),
  });
  return <Navigate to={`/auth/login?${params}`} replace />;
}
