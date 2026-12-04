import 'dart:ui' show Locale, PlatformDispatcher;

import 'fuseaux_iana_pays.dart';
import 'indicatifs_telephoniques.dart';

/// Les fuseaux IANA courants des familles de l'academie, avec leur pays (ISO).
/// Une liste volontairement courte : un fuseau absent ne preremplit rien, la
/// personne choisit son pays elle-meme.
const Map<String, String> _paysParFuseau = <String, String>{
  'Europe/Paris': 'FR',
  'Europe/Brussels': 'BE',
  'Europe/London': 'GB',
  'America/Toronto': 'CA',
  'America/New_York': 'US',
  'America/Los_Angeles': 'US',
  'Africa/Casablanca': 'MA',
  'Africa/Dakar': 'SN',
  'Africa/Abidjan': 'CI',
  'Asia/Riyadh': 'SA',
  'Europe/Zurich': 'CH',
  'Europe/Luxembourg': 'LU',
  'Europe/Berlin': 'DE',
  'Europe/Madrid': 'ES',
  'Europe/Rome': 'IT',
  'Europe/Amsterdam': 'NL',
  'Europe/Lisbon': 'PT',
  'Europe/Istanbul': 'TR',
  'America/Montreal': 'CA',
  'America/Vancouver': 'CA',
  'America/Chicago': 'US',
  'Africa/Algiers': 'DZ',
  'Africa/Tunis': 'TN',
  'Africa/Cairo': 'EG',
  'Asia/Dubai': 'AE',
  'Asia/Qatar': 'QA',
  'Asia/Kuwait': 'KW',
  'Asia/Amman': 'JO',
  'Asia/Beirut': 'LB',
};

/// Le pays (ISO) a proposer pour l'indicatif du numero WhatsApp : celui de la
/// langue de l'appareil quand il porte un pays, sinon celui du [fuseau]. `null`
/// quand rien ne se lit : le champ attend alors le choix de la personne. Jamais
/// un pays sans indicatif connu.
String? paysPourIndicatif({String? fuseau, Locale? locale}) {
  final String? depuisLangue = (locale ?? PlatformDispatcher.instance.locale)
      .countryCode
      ?.toUpperCase();
  if (depuisLangue != null && indicatifDuPays(depuisLangue) != null) {
    return depuisLangue;
  }
  final String? depuisFuseau = _paysParFuseau[fuseau];
  return depuisFuseau != null && indicatifDuPays(depuisFuseau) != null
      ? depuisFuseau
      : null;
}

/// Le pays (ISO 3166-1 alpha-2) du [fuseau] IANA de la personne, d'apres la
/// table standard embarquee ([paysDesFuseaux], `zone.tab`), sans aucun appel
/// au serveur. `null` pour un fuseau absent, vide, generique (UTC, Etc/*) ou
/// ancien nom d'un fuseau qui sert plusieurs pays : aucun pays, aucun drapeau
/// (DRAPEAUX-ENSEIGNANTS, decision du directeur du 03/12/2026 : un seul pays,
/// celui du fuseau horaire).
String? paysDuFuseau(String? fuseau) {
  final String? f = fuseau?.trim();
  return f == null || f.isEmpty ? null : paysDesFuseaux[f];
}
