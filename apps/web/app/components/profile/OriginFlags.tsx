import "flag-icons/css/flag-icons.min.css";
import { worldCountryNameByCode } from "@rencontre/shared";

export function OriginFlags({
  codes = [],
  compact = false,
}: {
  codes?: readonly string[] | null;
  compact?: boolean;
}) {
  const countries = [
    ...new Set((codes ?? []).map((code) => code.trim().toUpperCase())),
  ].filter(
    (code) =>
      /^[A-Z]{2}$/.test(code) && Object.hasOwn(worldCountryNameByCode, code),
  );
  if (!countries.length) return null;
  const label = `Origines : ${countries.map((code) => worldCountryNameByCode[code]).join(", ")}`;
  return (
    <span
      role="img"
      aria-label={label}
      title={label}
      className="inline-flex max-w-full flex-wrap items-center gap-1 align-middle text-muted"
    >
      {countries.map((code) => (
        <span
          key={code}
          aria-hidden="true"
          className={`fi fi-${code.toLowerCase()} rounded-sm ${compact ? "text-base" : "text-xl"}`}
        />
      ))}

    </span>
  );
}
