/// <reference types="vite/client" />

interface ImportMetaEnv {
  readonly VITE_SUPABASE_URL: string;
  readonly VITE_SUPABASE_PUBLISHABLE_KEY: string;
  readonly VITE_API_URL: string;
  readonly VITE_STRIPE_PUBLISHABLE_KEY: string;
  readonly VITE_SITE_URL: string;
  readonly VITE_AUTH_OTP_LENGTH?: string;
  readonly VITE_AUTH_OTP_RESEND_SECONDS?: string;
}

interface ImportMeta {
  readonly env: ImportMetaEnv;
}
