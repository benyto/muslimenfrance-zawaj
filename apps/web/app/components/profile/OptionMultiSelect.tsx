import { X } from "lucide-react";
import { Select } from "~/components/ui/form";

/** Native picker plus removable selections, shared by profile editing and search. */
export function OptionMultiSelect({
  value,
  onChange,
  options,
  placeholder,
  max = 10,
  ...props
}: {
  value: string[];
  onChange: (value: string[]) => void;
  options: readonly { code: string; name: string }[];
  placeholder: string;
  max?: number;
  id?: string;
  "aria-describedby"?: string;
  "aria-invalid"?: boolean;
}) {
  const names = new Map(options.map((option) => [option.code, option.name]));
  return (
    <div className="flex flex-col gap-2">
      <Select
        {...props}
        value=""
        disabled={value.length >= max}
        onChange={(event) => {
          const code = event.target.value;
          if (code && !value.includes(code) && value.length < max) onChange([...value, code]);
        }}
      >
        <option value="">{value.length >= max ? `${max} choix maximum` : placeholder}</option>
        {options.filter((option) => !value.includes(option.code)).map((option) => (
          <option key={option.code} value={option.code}>{option.name}</option>
        ))}
      </Select>
      {value.length > 0 && (
        <ul className="flex flex-wrap gap-2" aria-label="Sélections">
          {value.map((code) => (
            <li key={code}>
              <button
                type="button"
                onClick={() => onChange(value.filter((selected) => selected !== code))}
                aria-label={`Retirer ${names.get(code) ?? code}`}
                className="inline-flex min-h-9 items-center gap-1.5 rounded-full bg-primary-soft px-3 text-xs font-medium text-primary hover:bg-sunken"
              >
                {names.get(code) ?? `${code} (ancienne saisie)`}
                <X className="h-3.5 w-3.5" aria-hidden="true" />
              </button>
            </li>
          ))}
        </ul>
      )}
    </div>
  );
}
