import { useEffect, useRef, useState } from "react";
import { Link, useSearchParams } from "react-router";
import { CircleCheck, X } from "lucide-react";
import { ProfileForm } from "~/components/profile/ProfileForm";
import { PhotoManager } from "~/components/profile/PhotoManager";
import { PhotoAccessManager } from "~/components/profile/PhotoAccessManager";
import { ProfileDetailPanel } from "~/components/profile/ProfileDetailPanel";
import { useMyProfile } from "~/lib/queries/useMyProfile";
import { useCommuneByCode } from "~/lib/queries/useGeography";
import { usePhotos } from "~/lib/queries/usePhotos";
import {
  computeProfileCompletion,
  PROFILE_COMPLETION_THRESHOLD,
} from "~/lib/profile-completion";
import { Card } from "~/components/ui/primitives";

const statusLabels: Record<string, { label: string; className: string }> = {
  pending: {
    label: "En cours de vérification",
    className: "bg-warning-soft text-warning",
  },
  approved: {
    label: "Profil publié",
    className: "bg-success-soft text-success",
  },
  rejected: { label: "Profil refusé", className: "bg-danger-soft text-danger" },
  disabled: { label: "Profil désactivé", className: "bg-sunken text-muted" },
};

export default function MyProfile() {
  const [params] = useSearchParams();
  const edit = params.get("edit");
  const { data: profile } = useMyProfile();
  const { data: photos } = usePhotos(profile?.id);
  const { data: commune } = useCommuneByCode(profile?.commune_insee_code);
  const status = profile ? statusLabels[profile.moderation_status] : null;
  const completion = computeProfileCompletion(profile, photos?.length ?? 0);
  const isIncomplete = completion < PROFILE_COMPLETION_THRESHOLD;

  // Dismiss is per-visit, not persisted — the point is to get it out of the
  // way while you're actively editing, not to hide it forever after one
  // click. It comes back next time the page loads if the profile is still
  // under the threshold.
  const [bannerDismissed, setBannerDismissed] = useState(false);

  // After first creation, point the member to the separate photo editor.
  // Later saves preserve their scroll position and use the form's feedback.
  const profileState =
    profile === undefined ? "loading" : profile ? "exists" : "none";
  const previousProfileState = useRef(profileState);
  const [justCreated, setJustCreated] = useState(false);
  useEffect(() => {
    if (previousProfileState.current === "none" && profileState === "exists") {
      setJustCreated(true);
      window.scrollTo({ top: 0, behavior: "smooth" });
    }
    previousProfileState.current = profileState;
  }, [profileState]);
  const showPhotosPrompt = justCreated && photos?.length === 0;

  return (
    <div className="mx-auto flex w-full max-w-3xl flex-col gap-6">
      <div>
        <div className="flex items-center justify-between gap-3">
          <h1 className="text-xl font-semibold">Mon profil</h1>
        </div>
        {status && (
          <span
            className={`mt-2 inline-block rounded-full px-3 py-1 text-xs font-medium ${status.className}`}
          >
            {status.label}
          </span>
        )}
        {profile && profile.moderation_status !== "approved" && (
          <Link
            to="/verification"
            className="mt-2 block text-sm font-medium text-primary hover:underline"
          >
            Voir l&apos;état de ma vérification →
          </Link>
        )}
        {!profile && (
          <p className="mt-2 text-sm text-muted">
            Complétez votre profil pour commencer — il sera vérifié par notre
            équipe avant d&apos;être visible par les autres membres.
          </p>
        )}
      </div>
      {profile && showPhotosPrompt && (
        <Card className="flex items-start gap-3 border-success/40 bg-success-soft p-4">
          <CircleCheck
            className="mt-0.5 h-5 w-5 shrink-0 text-success"
            aria-hidden="true"
          />
          <div className="text-sm text-success">
            <p className="font-medium">Profil enregistré !</p>
            <p className="mt-0.5">
              Dernière étape : ouvrez « Modifier mes photos » pour ajouter vos
              photos. Notre équipe vérifiera ensuite votre profil et vous
              préviendra par email.
            </p>
          </div>
        </Card>
      )}
      {profile && isIncomplete && !bannerDismissed && !showPhotosPrompt && (
        <Card className="relative border-warning/40 bg-warning-soft p-4 pr-12">
          <p className="text-sm text-warning">
            Un profil plus complet augmente vos chances d&apos;être remarqué·e
            par les membres qui vous recherchent. Ouvrez « Modifier mon profil »
            pour compléter vos informations.
          </p>
          <button
            type="button"
            onClick={() => setBannerDismissed(true)}
            aria-label="Fermer"
            className="absolute right-3 top-3 inline-flex h-7 w-7 items-center justify-center rounded-md text-warning hover:bg-warning/10"
          >
            <X className="h-4 w-4" />
          </button>
        </Card>
      )}
      {profile && (
        <div className="flex flex-wrap gap-2">
          <Link
            to="/profile/me"
            className="inline-flex min-h-11 items-center rounded-xl border border-line px-4 text-sm"
          >
            Mon profil
          </Link>
          <Link
            to="/profile/me?edit=profile"
            className="inline-flex min-h-11 items-center rounded-xl bg-primary px-4 text-sm font-medium text-on-primary"
          >
            Modifier mon profil
          </Link>
          <Link
            to="/profile/me?edit=photos"
            className="inline-flex min-h-11 items-center rounded-xl border border-line px-4 text-sm"
          >
            Modifier mes photos
          </Link>
        </div>
      )}
      {profile && edit === "photos" ? (
        <>
          <PhotoManager profileId={profile.id} />
          <PhotoAccessManager />
        </>
      ) : !profile || edit === "profile" ? (
        <ProfileForm completion={completion} />
      ) : (
        <ProfileDetailPanel
          profileId={profile.id}
          hideActions
          ownerProfile={{
            ...profile,
            age:
              new Date().getUTCFullYear() -
              Number(profile.birthdate.slice(0, 4)) -
              (new Date().toISOString().slice(5, 10) <
              profile.birthdate.slice(5, 10)
                ? 1
                : 0),
            commune_nom: commune?.nom_standard ?? "",
            department_name: commune?.dep_nom ?? "",
            region_name: "",
            photo_keys: (photos ?? []).map((p) => p.storage_key),
            private_photo_count: 0,
            photo_access_status: "granted",
            bio: profile.bio_pending ?? profile.bio ?? "",
            looking_for:
              profile.looking_for_pending ?? profile.looking_for ?? "",
          }}
        />
      )}
    </div>
  );
}
