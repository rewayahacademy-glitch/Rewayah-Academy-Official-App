// COURRIELS-UX (pilote et garde-cap, 03/11/2026) : l'heure d'un e-mail se dit
// avec la VILLE de son fuseau, la meme que dans l'application (UX-030), jamais
// un nom de region ni le code IANA.
//
// Source : la table `commun.fuseaux` des fichiers `assets/i18n/fr.i18n.json` et
// `assets/i18n/ar.i18n.json`, lue par `lib/core/i18n/villes_fuseau.dart`
// (decision AR-FUSEAU-VILLE du 12/10/2026, sources dans
// `tool/libelles_sources.json`). Recopiee telle quelle : la fonction Edge ne lit
// pas les fichiers de l'application. Le test `courriel_test.ts` verifie que les
// deux tables restent egales. Hors de la table, comme dans l'application : le
// dernier segment de l'identifiant IANA (« Los Angeles »), isole (U+2068 ...
// U+2069) en arabe. L'application n'a que le francais et l'arabe : l'anglais,
// l'espagnol et le portugais reprennent les noms du francais (noms IANA lisibles).

export const VILLES_FUSEAU_FR: Record<string, string> = {
  'Europe/Paris': 'Paris',
  'Africa/Conakry': 'Conakry',
  'America/Toronto': 'Toronto',
  'Europe/London': 'London',
  'Asia/Riyadh': 'Riyadh',
  'America/Los_Angeles': 'Los Angeles',
  'Africa/Lagos': 'Lagos',
  'Africa/Abidjan': 'Abidjan',
  'America/New_York': 'New York',
  'Africa/Casablanca': 'Casablanca',
  'Asia/Tokyo': 'Tokyo',
  'America/Argentina/Buenos_Aires': 'Buenos Aires',
  'Africa/Dakar': 'Dakar',
  'Africa/Bamako': 'Bamako',
  'Africa/Nouakchott': 'Nouakchott',
  'Europe/Brussels': 'Brussels',
  'Africa/Algiers': 'Algiers',
  'Africa/Cairo': 'Cairo',
  'Africa/Tunis': 'Tunis',
  'America/Chicago': 'Chicago',
  'America/Montreal': 'Montreal',
  'America/Vancouver': 'Vancouver',
  'Asia/Amman': 'Amman',
  'Asia/Beirut': 'Beirut',
  'Asia/Dubai': 'Dubai',
  'Asia/Kuwait': 'Kuwait',
  'Asia/Qatar': 'Qatar',
  'Europe/Amsterdam': 'Amsterdam',
  'Europe/Berlin': 'Berlin',
  'Europe/Istanbul': 'Istanbul',
  'Europe/Lisbon': 'Lisbon',
  'Europe/Luxembourg': 'Luxembourg',
  'Europe/Madrid': 'Madrid',
  'Europe/Rome': 'Rome',
  'Europe/Zurich': 'Zurich',
}

export const VILLES_FUSEAU_AR: Record<string, string> = {
  'Europe/Paris': 'باريس',
  'Africa/Conakry': 'كوناكري',
  'America/Toronto': 'تورنتو',
  'Europe/London': 'لندن',
  'Asia/Riyadh': 'الرياض',
  'America/Los_Angeles': 'لوس أنجلوس',
  'Africa/Lagos': 'لاغوس',
  'Africa/Abidjan': 'أبيدجان',
  'America/New_York': 'نيويورك',
  'Africa/Casablanca': 'الدار البيضاء',
  'Asia/Tokyo': 'طوكيو',
  'America/Argentina/Buenos_Aires': 'بوينس آيرس',
  'Africa/Dakar': 'داكار',
  'Africa/Bamako': 'باماكو',
  'Africa/Nouakchott': 'نواكشوط',
  'Europe/Brussels': 'بروكسل',
  'Africa/Algiers': 'الجزائر',
  'Africa/Cairo': 'القاهرة',
  'Africa/Tunis': 'تونس',
  'America/Chicago': 'شيكاغو',
  'America/Montreal': 'مونتريال',
  'America/Vancouver': 'فانكوفر',
  'Asia/Amman': 'عمّان',
  'Asia/Beirut': 'بيروت',
  'Asia/Dubai': 'دبي',
  'Asia/Kuwait': 'الكويت',
  'Asia/Qatar': 'الدوحة',
  'Europe/Amsterdam': 'أمستردام',
  'Europe/Berlin': 'برلين',
  'Europe/Istanbul': 'إسطنبول',
  'Europe/Lisbon': 'لشبونة',
  'Europe/Luxembourg': 'لوكسمبورغ',
  'Europe/Madrid': 'مدريد',
  'Europe/Rome': 'روما',
  'Europe/Zurich': 'زيورخ',
}

/// Les villes qui ont un nom propre en espagnol ou en portugais ; les autres
/// s'ecrivent comme dans la table commune.
const VILLES_FUSEAU_PROPRES: Record<string, Record<string, string>> = {
  es: {
    'Africa/Conakry': 'Conakri', 'Europe/London': 'Londres', 'Asia/Riyadh': 'Riad', 'Africa/Abidjan': 'Abiyán',
    'America/New_York': 'Nueva York', 'Asia/Tokyo': 'Tokio', 'Africa/Nouakchott': 'Nuakchot',
    'Europe/Brussels': 'Bruselas', 'Africa/Algiers': 'Argel', 'Africa/Cairo': 'El Cairo', 'Africa/Tunis': 'Túnez',
    'Asia/Amman': 'Amán', 'Asia/Dubai': 'Dubái', 'Asia/Qatar': 'Catar', 'Europe/Amsterdam': 'Ámsterdam',
    'Europe/Berlin': 'Berlín', 'Europe/Istanbul': 'Estambul', 'Europe/Lisbon': 'Lisboa',
    'Europe/Luxembourg': 'Luxemburgo', 'Europe/Rome': 'Roma', 'Europe/Zurich': 'Zúrich',
  },
  pt: {
    'Africa/Conakry': 'Conacri', 'Europe/London': 'Londres', 'Asia/Riyadh': 'Riade', 'Africa/Abidjan': 'Abidjã',
    'America/New_York': 'Nova Iorque', 'Asia/Tokyo': 'Tóquio', 'Africa/Nouakchott': 'Nouakchott',
    'Europe/Brussels': 'Bruxelas', 'Africa/Algiers': 'Argel', 'Africa/Cairo': 'Cairo', 'Africa/Tunis': 'Tunes',
    'Asia/Amman': 'Amã', 'Asia/Beirut': 'Beirute', 'Asia/Qatar': 'Catar', 'Europe/Amsterdam': 'Amesterdão',
    'Europe/Berlin': 'Berlim', 'Europe/Istanbul': 'Istambul', 'Europe/Lisbon': 'Lisboa',
    'Europe/Luxembourg': 'Luxemburgo', 'Europe/Madrid': 'Madrid', 'Europe/Rome': 'Roma', 'Europe/Zurich': 'Zurique',
  },
}

/// La ville du fuseau `iana` dans la langue `langue` (code court : fr, ar, en,
/// es, pt) ; nul pour un identifiant vide ou mal forme.
export function villeDuFuseau(iana: unknown, langue: string): string | null {
  if (typeof iana !== 'string' || !/^[A-Za-z_]+(\/[A-Za-z0-9_+-]+)*$/.test(iana)) return null
  const table = langue === 'ar' ? VILLES_FUSEAU_AR : VILLES_FUSEAU_FR
  const connue = VILLES_FUSEAU_PROPRES[langue]?.[iana] ?? table[iana]
  if (connue) return connue
  const nom = iana.split('/').pop()!.replaceAll('_', ' ').trim()
  if (!nom) return null
  return langue === 'ar' ? `\u2068${nom}\u2069` : nom
}
