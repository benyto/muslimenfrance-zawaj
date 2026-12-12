import { OriginFlags } from "~/components/profile/OriginFlags";
import type { ReactNode } from "react";
import { Link, useSearchParams } from "react-router";
import { MapPin } from "lucide-react";
import { relationshipGoalLabels } from "@rencontre/shared";
import { PhotoImg } from "~/lib/photo-urls";
import { ProfileDiscussion } from "~/components/messaging/ProfileDiscussion";
import { StarMark } from "~/components/ui/star";

export function ProfileCard({
  id,
  nickname,
  age,
  cityName,
  relationshipGoal,
  primaryPhotoKey,
  origins = [],
  layout = "cards",
  href,
  actions,
}: {
  id: string;
  nickname: string;
  age?: number;
  layout?: "cards" | "rows";
  href?: string;
  actions?: ReactNode;
  cityName: string | undefined;
  relationshipGoal: string | null;
  primaryPhotoKey: string | null;
  origins?: readonly string[] | null;
}) {
  // Preserve the current filters when opening a preview — the old link built
  // `/discover?preview=x` from scratch and dropped every other search param.
  const [searchParams] = useSearchParams();
  const next = new URLSearchParams(searchParams);
  next.set("preview", id);

  return (
    <article className="flex flex-col overflow-hidden rounded-2xl border border-line bg-raised transition-shadow hover:shadow-md">
      <Link
        to={href ?? `/discover?${next}`}
        className={
          layout === "rows"
            ? "group flex items-start gap-3 p-3"
            : "group flex flex-1 flex-col"
        }
      >
        <div
          className={
            layout === "rows"
              ? "relative h-24 w-20 shrink-0 overflow-hidden rounded-xl bg-primary-soft"
              : "relative aspect-[4/5] w-full overflow-hidden bg-primary-soft"
          }
        >
          {primaryPhotoKey ? (
            <PhotoImg
              photoKey={primaryPhotoKey}
              variant="thumb"
              alt={`Photo de ${nickname}`}
              loading="lazy"
              className="h-full w-full object-cover transition-transform duration-300 group-hover:scale-[1.04]"
            />
          ) : (
            // Replaces a `?` glyph that sat at ~1.5:1 contrast and read as broken.
            <span className="flex h-full w-full items-center justify-center">
              <StarMark className="h-12 w-12 text-accent/25" />
            </span>
          )}
        </div>

        <div
          className={
            layout === "rows"
              ? "flex min-w-0 flex-1 flex-col gap-1"
              : "flex flex-1 flex-col gap-1 p-3"
          }
        >
          <div className="flex flex-wrap items-center gap-x-2 gap-y-1">
            <p className="font-serif text-base leading-tight text-ink">
              {nickname}
            </p>
            <OriginFlags codes={origins} compact={layout === "rows"} />
          </div>
          {age !== undefined && (
            <p className="tabular text-sm text-muted">{age} ans</p>
          )}
          {cityName && (
            <p className="flex items-center gap-1 text-xs text-muted">
              <MapPin className="h-3 w-3 shrink-0" aria-hidden="true" />
              <span className="truncate">{cityName}</span>
            </p>
          )}
          {relationshipGoal && (
            <span className="mt-auto inline-flex w-fit rounded-full bg-accent-soft px-2 py-0.5 text-[11px] font-medium text-accent-ink">
              {relationshipGoalLabels[relationshipGoal] ?? relationshipGoal}
            </span>
          )}
        </div>
      </Link>
      <div className="flex flex-wrap items-center justify-end gap-1 px-3 pb-3 pt-1 empty:hidden">
        <ProfileDiscussion profileId={id} listOnly />
        {actions}
      </div>
    </article>
  );
}
