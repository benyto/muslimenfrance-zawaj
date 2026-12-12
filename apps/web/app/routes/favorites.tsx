import { Heart } from "lucide-react";
import { ProfileCard } from "~/components/discovery/ProfileCard";
import {
  ProfileLayoutSwitch,
  useProfileLayout,
} from "~/components/discovery/ProfileLayoutSwitch";
import {
  useFavorites,
  useRemoveFavorite,
  type Favorite,
} from "~/lib/queries/useFavorites";
import { useProfileDetail } from "~/lib/queries/useProfileDetail";

export default function Favorites() {
  const { data, isLoading, isError, refetch } = useFavorites();
  const [layout] = useProfileLayout();
  return (
    <div className="flex flex-col gap-5">
      <div className="flex items-center justify-between gap-3">
        <h1 className="font-serif text-2xl">Favoris</h1>
        <ProfileLayoutSwitch />
      </div>
      {isLoading && <p role="status">Chargement…</p>}
      {isError && (
        <p role="alert">
          Impossible de charger les favoris.{" "}
          <button onClick={() => refetch()} className="underline">
            Réessayer
          </button>
        </p>
      )}
      {!isLoading && !isError && !data?.length && (
        <p className="text-muted">Aucun favori pour le moment.</p>
      )}
      <div
        className={
          layout === "rows"
            ? "flex flex-col gap-3"
            : "grid grid-cols-2 gap-4 sm:grid-cols-3 xl:grid-cols-4 2xl:grid-cols-5"
        }
      >
        {data?.map((favorite) => (
          <FavoriteCard
            key={favorite.favorited_profile_id}
            favorite={favorite}
            layout={layout}
          />
        ))}
      </div>
    </div>
  );
}
function FavoriteCard({
  favorite,
  layout,
}: {
  favorite: Favorite;
  layout: "cards" | "rows";
}) {
  const { data: detail } = useProfileDetail(favorite.favorited_profile_id);
  const remove = useRemoveFavorite();
  return (
    <div className="flex flex-col">
      <ProfileCard
        id={favorite.favorited_profile_id}
        href={`/profile/${favorite.favorited_profile_id}`}
        layout={layout}
        nickname={favorite.nickname ?? "Profil"}
        age={detail?.age}
        cityName={detail?.commune_nom ?? favorite.commune_nom ?? undefined}
        relationshipGoal={detail?.relationship_goal ?? null}
        origins={detail?.origin_country_codes}
        primaryPhotoKey={
          detail ? (detail.photo_keys?.[0] ?? null) : favorite.photo_key
        }
        actions={
          <button
            type="button"
            aria-label={`Retirer ${favorite.nickname} des favoris`}
            title="Retirer des favoris"
            onClick={() => remove.mutate(favorite.favorited_profile_id)}
            disabled={remove.isPending}
            className="inline-flex h-11 w-11 items-center justify-center rounded-full text-romantic hover:bg-romantic-soft disabled:opacity-50"
          >
            <Heart className="h-5 w-5" fill="currentColor" aria-hidden="true" />
          </button>
        }
      />
      {remove.isError && (
        <p role="alert" className="text-xs text-danger">
          Impossible de retirer ce favori. Réessayez.
        </p>
      )}
    </div>
  );
}
