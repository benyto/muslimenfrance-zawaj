// Run with the repository's Node >=22.22.0. No third-party dependencies.
import { readFile, writeFile } from 'node:fs/promises';
import { worldCountries } from '../../packages/shared/src/constants/countries.ts';
import { languages } from '../../packages/shared/src/constants/languages.ts';
import { SPECIAL_CATEGORY_CONSENT_TEXT, SPECIAL_CATEGORY_CONSENT_VERSION } from '../../packages/shared/src/constants/consent.ts';
const locales = ['fr', 'en', 'ar'];
const display = (code, type, fallback) => Object.fromEntries(locales.map(locale => {
  const name = new Intl.DisplayNames([locale], {type, fallback: 'none'}).of(code);
  return [locale, locale === 'fr' ? fallback : name ?? fallback];
}));
const catalog = {
  countries: worldCountries.map(({code, name}) => ({code, labels: display(code, 'region', name)})),
  languages: languages.map(({code, name}) => ({code, labels: display(code, 'language', name)})),
  consent: {version: SPECIAL_CATEGORY_CONSENT_VERSION, text: SPECIAL_CATEGORY_CONSENT_TEXT},
};
const target = new URL('../assets/catalogs/reference_catalog.json', import.meta.url);
const content = JSON.stringify(catalog, null, 2) + '\n';
if (process.argv.includes('--check')) {
  if (await readFile(target, 'utf8') !== content) throw new Error('Mobile catalog is stale. Run node mobile/tool/sync_catalogs.mjs.');
} else await writeFile(target, content);
console.log(`Synced ${catalog.countries.length} countries and ${catalog.languages.length} languages.`);
