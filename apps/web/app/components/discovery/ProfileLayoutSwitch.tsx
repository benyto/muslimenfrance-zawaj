import { useSyncExternalStore } from "react";
import { LayoutGrid, List } from "lucide-react";
export type ProfileLayout = "cards" | "rows";
let fallback: ProfileLayout = "cards";
const key = "rencontre.profile-list-layout";
function snapshot(): ProfileLayout {
  try {
    const value = localStorage.getItem(key);
    return value === "rows" ? "rows" : value === "cards" ? "cards" : fallback;
  } catch {
    return fallback;
  }
}
function subscribe(callback: () => void) {
  window.addEventListener("storage", callback);
  window.addEventListener("profile-layout", callback);
  return () => {
    window.removeEventListener("storage", callback);
    window.removeEventListener("profile-layout", callback);
  };
}
export function useProfileLayout() {
  const layout = useSyncExternalStore(
    subscribe,
    snapshot,
    () => "cards" as const,
  );
  function setLayout(value: ProfileLayout) {
    fallback = value;
    try {
      localStorage.setItem(key, value);
    } catch {
      /* Still usable without persistent storage. */
    }
    window.dispatchEvent(new Event("profile-layout"));
  }
  return [layout, setLayout] as const;
}
export function ProfileLayoutSwitch() {
  const [layout, setLayout] = useProfileLayout();
  return (
    <div
      role="group"
      aria-label="Affichage des profils"
      className="ml-auto inline-flex shrink-0 rounded-xl border border-line p-1"
    >
      {(
        [
          ["cards", LayoutGrid, "Cartes"],
          ["rows", List, "Liste"],
        ] as const
      ).map(([value, Icon, label]) => (
        <button
          key={value}
          type="button"
          title={label}
          aria-label={label}
          aria-pressed={layout === value}
          onClick={() => setLayout(value)}
          className={`inline-flex h-9 w-10 items-center justify-center rounded-lg ${layout === value ? "bg-primary-soft text-primary" : "text-muted hover:bg-sunken"}`}
        >
          <Icon className="h-5 w-5" aria-hidden="true" />
        </button>
      ))}
    </div>
  );
}
