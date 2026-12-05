// Shared profile/discovery vocabulary. Codes are stable identifiers, labels are French.
// Keep the SQL normalization map in the culture migration in step when extending it.
export const languages = [
  {
    "code": "fr",
    "name": "Français"
  },
  {
    "code": "ar",
    "name": "Arabe"
  },
  {
    "code": "en",
    "name": "Anglais"
  },
  {
    "code": "ber",
    "name": "Amazigh (berbère)"
  },
  {
    "code": "kab",
    "name": "Kabyle"
  },
  {
    "code": "rif",
    "name": "Rifain (tarifit)"
  },
  {
    "code": "shi",
    "name": "Chleuh (tachelhit)"
  },
  {
    "code": "ary",
    "name": "Arabe marocain (darija)"
  },
  {
    "code": "de",
    "name": "Allemand"
  },
  {
    "code": "es",
    "name": "Espagnol"
  },
  {
    "code": "it",
    "name": "Italien"
  },
  {
    "code": "pt",
    "name": "Portugais"
  },
  {
    "code": "tr",
    "name": "Turc"
  },
  {
    "code": "nl",
    "name": "Néerlandais"
  },
  {
    "code": "ur",
    "name": "Ourdou"
  },
  {
    "code": "fa",
    "name": "Persan (farsi)"
  },
  {
    "code": "ps",
    "name": "Pachto"
  },
  {
    "code": "ku",
    "name": "Kurde"
  },
  {
    "code": "bn",
    "name": "Bengali"
  },
  {
    "code": "hi",
    "name": "Hindi"
  },
  {
    "code": "pa",
    "name": "Pendjabi"
  },
  {
    "code": "ta",
    "name": "Tamoul"
  },
  {
    "code": "so",
    "name": "Somali"
  },
  {
    "code": "wo",
    "name": "Wolof"
  },
  {
    "code": "ff",
    "name": "Peul"
  },
  {
    "code": "bm",
    "name": "Bambara"
  },
  {
    "code": "snk",
    "name": "Soninké"
  },
  {
    "code": "ha",
    "name": "Haoussa"
  },
  {
    "code": "sw",
    "name": "Swahili"
  },
  {
    "code": "ln",
    "name": "Lingala"
  },
  {
    "code": "am",
    "name": "Amharique"
  },
  {
    "code": "ti",
    "name": "Tigrigna"
  },
  {
    "code": "id",
    "name": "Indonésien"
  },
  {
    "code": "ms",
    "name": "Malais"
  },
  {
    "code": "sq",
    "name": "Albanais"
  },
  {
    "code": "bs",
    "name": "Bosnien"
  },
  {
    "code": "ru",
    "name": "Russe"
  },
  {
    "code": "uk",
    "name": "Ukrainien"
  },
  {
    "code": "pl",
    "name": "Polonais"
  },
  {
    "code": "ro",
    "name": "Roumain"
  },
  {
    "code": "el",
    "name": "Grec"
  },
  {
    "code": "zh",
    "name": "Chinois (mandarin)"
  },
  {
    "code": "ja",
    "name": "Japonais"
  },
  {
    "code": "ko",
    "name": "Coréen"
  },
  {
    "code": "vi",
    "name": "Vietnamien"
  },
  {
    "code": "th",
    "name": "Thaï"
  },
  {
    "code": "sv",
    "name": "Suédois"
  },
  {
    "code": "da",
    "name": "Danois"
  },
  {
    "code": "no",
    "name": "Norvégien"
  },
  {
    "code": "fi",
    "name": "Finnois"
  },
  {
    "code": "he",
    "name": "Hébreu"
  },
  {
    "code": "ht",
    "name": "Créole haïtien"
  },
  {
    "code": "fsl",
    "name": "Langue des signes française"
  }
] as const;

export const languageNameByCode: Record<string, string> = Object.fromEntries(
  languages.map(({ code, name }) => [code, name])
);

const aliases: Record<string, string> = {
  "fr": "fr",
  "francais": "fr",
  "french": "fr",
  "ar": "ar",
  "arabe": "ar",
  "arabic": "ar",
  "en": "en",
  "anglais": "en",
  "english": "en",
  "ber": "ber",
  "amazigh (berbere)": "ber",
  "amazigh": "ber",
  "berbere": "ber",
  "tamazight": "ber",
  "berber": "ber",
  "kab": "kab",
  "kabyle": "kab",
  "rif": "rif",
  "rifain (tarifit)": "rif",
  "rifain": "rif",
  "tarifit": "rif",
  "shi": "shi",
  "chleuh (tachelhit)": "shi",
  "chleuh": "shi",
  "tachelhit": "shi",
  "ary": "ary",
  "arabe marocain (darija)": "ary",
  "darija": "ary",
  "arabe marocain": "ary",
  "de": "de",
  "allemand": "de",
  "german": "de",
  "es": "es",
  "espagnol": "es",
  "spanish": "es",
  "it": "it",
  "italien": "it",
  "italian": "it",
  "pt": "pt",
  "portugais": "pt",
  "portuguese": "pt",
  "tr": "tr",
  "turc": "tr",
  "turkish": "tr",
  "nl": "nl",
  "neerlandais": "nl",
  "dutch": "nl",
  "ur": "ur",
  "ourdou": "ur",
  "urdu": "ur",
  "fa": "fa",
  "persan (farsi)": "fa",
  "persan": "fa",
  "farsi": "fa",
  "persian": "fa",
  "ps": "ps",
  "pachto": "ps",
  "pashto": "ps",
  "ku": "ku",
  "kurde": "ku",
  "kurdish": "ku",
  "bn": "bn",
  "bengali": "bn",
  "bangla": "bn",
  "hi": "hi",
  "hindi": "hi",
  "pa": "pa",
  "pendjabi": "pa",
  "punjabi": "pa",
  "panjabi": "pa",
  "ta": "ta",
  "tamoul": "ta",
  "tamil": "ta",
  "so": "so",
  "somali": "so",
  "wo": "wo",
  "wolof": "wo",
  "ff": "ff",
  "peul": "ff",
  "fulani": "ff",
  "fulfulde": "ff",
  "pulaar": "ff",
  "bm": "bm",
  "bambara": "bm",
  "snk": "snk",
  "soninke": "snk",
  "ha": "ha",
  "haoussa": "ha",
  "hausa": "ha",
  "sw": "sw",
  "swahili": "sw",
  "ln": "ln",
  "lingala": "ln",
  "am": "am",
  "amharique": "am",
  "amharic": "am",
  "ti": "ti",
  "tigrigna": "ti",
  "tigrinya": "ti",
  "id": "id",
  "indonesien": "id",
  "indonesian": "id",
  "ms": "ms",
  "malais": "ms",
  "malay": "ms",
  "sq": "sq",
  "albanais": "sq",
  "albanian": "sq",
  "bs": "bs",
  "bosnien": "bs",
  "bosnian": "bs",
  "ru": "ru",
  "russe": "ru",
  "russian": "ru",
  "uk": "uk",
  "ukrainien": "uk",
  "ukrainian": "uk",
  "pl": "pl",
  "polonais": "pl",
  "polish": "pl",
  "ro": "ro",
  "roumain": "ro",
  "romanian": "ro",
  "el": "el",
  "grec": "el",
  "greek": "el",
  "zh": "zh",
  "chinois (mandarin)": "zh",
  "chinois": "zh",
  "mandarin": "zh",
  "chinese": "zh",
  "ja": "ja",
  "japonais": "ja",
  "japanese": "ja",
  "ko": "ko",
  "coreen": "ko",
  "korean": "ko",
  "vi": "vi",
  "vietnamien": "vi",
  "vietnamese": "vi",
  "th": "th",
  "thai": "th",
  "sv": "sv",
  "suedois": "sv",
  "swedish": "sv",
  "da": "da",
  "danois": "da",
  "danish": "da",
  "no": "no",
  "norvegien": "no",
  "norwegian": "no",
  "fi": "fi",
  "finnois": "fi",
  "finnish": "fi",
  "he": "he",
  "hebreu": "he",
  "hebrew": "he",
  "ht": "ht",
  "creole haitien": "ht",
  "haitian creole": "ht",
  "fsl": "fsl",
  "langue des signes francaise": "fsl",
  "lsf": "fsl"
};

// Unknown historic free-text values survive until their owner replaces/removes them.
export function normalizeLanguage(value: string): string {
  const trimmed = value.trim();
  const key = trimmed.normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase();
  return Object.hasOwn(aliases, key) ? aliases[key] : trimmed;
}

export function languageLabel(value: string): string {
  const code = normalizeLanguage(value);
  return Object.hasOwn(languageNameByCode, code) ? languageNameByCode[code] : value;
}

export function normalizeLanguages(values: readonly string[]): string[] {
  return [...new Set(values.map(normalizeLanguage).filter(Boolean))];
}
