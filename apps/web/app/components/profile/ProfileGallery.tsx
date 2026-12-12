import { useState } from "react";
import { Clock, Expand, Lock, LockOpen } from "lucide-react";
import { PhotoImg, usePhotoUrls } from "~/lib/photo-urls";
import { useRequestPhotoAccess } from "~/lib/queries/usePhotoAccess";
import { PhotoLightbox } from "~/components/ui/lightbox";

export function ProfileGallery({
  profileId,
  nickname,
  photoKeys,
  privatePhotoCount = 0,
  accessStatus,
  own = false,
}: {
  profileId: string;
  nickname: string;
  photoKeys: string[];
  privatePhotoCount?: number;
  accessStatus?: string;
  own?: boolean;
}) {
  const [index, setIndex] = useState<number | null>(null);
  const request = useRequestPhotoAccess();
  const thumbs = usePhotoUrls(photoKeys, "thumb");
  const display = usePhotoUrls(photoKeys, "display", index !== null);
  const hidden = Math.max(0, privatePhotoCount);
  const total = photoKeys.length + hidden;
  const pending =
    accessStatus === "pending" ||
    (request.isSuccess && request.variables === profileId);
  const canRequest = !own && accessStatus === "none" && !pending;
  function locked() {
    return (
      <div className="flex max-h-[75dvh] w-[min(80vw,28rem)] flex-col items-center justify-center gap-3 overflow-y-auto rounded-2xl bg-raised p-4 text-center text-ink">
        <Lock className="h-9 w-9 shrink-0 text-muted" aria-hidden="true" />
        <p className="font-medium">Photo privée</p>
        <p className="text-xs text-muted">
          {own
            ? "Visible uniquement des membres autorisés."
            : pending
              ? "Demande envoyée"
              : "Demandez l’accès pour voir cette photo."}
        </p>
        {pending ? (
          <Clock className="h-5 w-5 text-muted" aria-label="Accès en attente" />
        ) : (
          canRequest && (
            <button
              type="button"
              onClick={() => request.mutate(profileId)}
              disabled={request.isPending}
              aria-label="Demander l’accès aux photos privées"
              title="Demander l’accès"
              className="inline-flex h-11 w-11 shrink-0 items-center justify-center rounded-full bg-primary-soft text-primary disabled:opacity-50"
            >
              <LockOpen className="h-5 w-5" aria-hidden="true" />
            </button>
          )
        )}
        {request.isError && (
          <p role="alert" className="text-xs text-danger">
            Impossible d’envoyer la demande. Réessayez.
          </p>
        )}
      </div>
    );
  }
  if (!total)
    return (
      <div className="relative flex aspect-video items-center justify-center rounded-xl bg-sunken text-muted">
        Aucune photo
      </div>
    );
  return (
    <>
      <div
        className="grid grid-cols-2 gap-2 sm:grid-cols-3"
        aria-label="Galerie photos"
      >
        {photoKeys.map((key, i) => (
          <button
            key={key}
            type="button"
            aria-label={`Ouvrir la photo ${i + 1} de ${nickname}`}
            onClick={() => setIndex(i)}
            className="relative aspect-square overflow-hidden rounded-xl focus-visible:outline focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-focus"
          >
            <PhotoImg
              photoKey={key}
              variant="thumb"
              alt={`Photo ${i + 1} de ${nickname}`}
              className="h-full w-full object-cover transition-transform hover:scale-105"
            />
          </button>
        ))}
        {Array.from({ length: hidden }, (_, i) => (
          <div
            key={`private-${i}`}
            className="relative aspect-square overflow-hidden rounded-xl border border-dashed border-line-strong bg-sunken"
          >
            <button
              type="button"
              aria-label={`Ouvrir la photo privée ${i + 1}`}
              onClick={() => setIndex(photoKeys.length + i)}
              className="flex h-full w-full flex-col items-center justify-center gap-2 p-2 pb-10 text-muted"
            >
              <Lock className="h-6 w-6" aria-hidden="true" />
              <span className="text-xs font-medium">Photo privée</span>
            </button>
            <div className="absolute bottom-1 right-1">
              {pending ? (
                <Clock
                  className="m-2 h-5 w-5 text-muted"
                  aria-label="Demande envoyée"
                />
              ) : (
                canRequest && (
                  <button
                    type="button"
                    onClick={() => request.mutate(profileId)}
                    disabled={request.isPending}
                    aria-label="Demander l’accès aux photos privées"
                    title="Demander l’accès"
                    className="inline-flex h-9 w-9 items-center justify-center rounded-full bg-primary-soft text-primary disabled:opacity-50"
                  >
                    <LockOpen className="h-5 w-5" aria-hidden="true" />
                  </button>
                )
              )}
            </div>
          </div>
        ))}
      </div>
      {request.isError && index === null && (
        <p role="alert" className="text-xs text-danger">
          Impossible d’envoyer la demande. Réessayez.
        </p>
      )}
      <div className="flex items-center justify-between text-xs text-muted">
        <span>
          {total} photo{total > 1 ? "s" : ""}
        </span>
        <button
          type="button"
          onClick={() => setIndex(0)}
          aria-label="Ouvrir la galerie"
          title="Ouvrir la galerie"
          className="inline-flex h-11 w-11 items-center justify-center rounded-full hover:bg-sunken"
        >
          <Expand className="h-5 w-5" aria-hidden="true" />
        </button>
      </div>
      <PhotoLightbox
        photos={photoKeys.map((_, i) => display[i] ?? thumbs[i] ?? "")}
        privatePhotoCount={hidden}
        privatePhoto={locked()}
        index={index ?? 0}
        onIndexChange={setIndex}
        open={index !== null}
        onOpenChange={(open) => {
          if (!open) setIndex(null);
        }}
      />
    </>
  );
}
