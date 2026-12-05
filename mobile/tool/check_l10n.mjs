import { readFile } from 'node:fs/promises';
const load = async locale => JSON.parse(await readFile(new URL(`../lib/app/l10n/app_${locale}.arb`, import.meta.url), 'utf8'));
const source = await load('fr');
const keys = Object.keys(source).filter(key => !key.startsWith('@')).sort();
for (const locale of ['en', 'ar']) {
  const translated = await load(locale);
  const translatedKeys = Object.keys(translated).filter(key => !key.startsWith('@')).sort();
  if (JSON.stringify(keys) !== JSON.stringify(translatedKeys)) throw new Error(`Missing or extra localization keys in ${locale}`);
  for (const key of keys) {
    if (typeof translated[key] !== 'string' || !translated[key].trim()) throw new Error(`Empty ${locale}.${key}`);
    for (const placeholder of Object.keys(source[`@${key}`]?.placeholders ?? {})) {
      if (!translated[key].includes(`{${placeholder}`)) throw new Error(`Missing ${placeholder} in ${locale}.${key}`);
    }
  }
}
console.log(`Checked ${keys.length} localized strings in French, English and Arabic.`);
