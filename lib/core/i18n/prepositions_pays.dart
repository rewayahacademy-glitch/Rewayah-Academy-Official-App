// H21 (directeur, 18/12/2026, fiche B) : « J'habite au Nigéria », « en
// Guinée », « aux Émirats arabes unis », « à Maurice ». Le francais choisit la
// preposition d'un pays par son genre, son nombre et son usage (une ile, une
// cite-Etat) : aucune regle ne la deduit du nom, elle se lit dans une table par
// code ISO 3166-1 alpha-2, celui de `pays_iso.dart`.
//
// Ce fichier ne porte aucun texte visible : il dit seulement la forme du lieu.
// Les mots (« au {pays} », « in the {pays} », « في {pays} ») sont dans
// `assets/i18n`, sous `nosEnseignants.fiche.lieu`.
//
// - Francais : `au` (masculin qui commence par une consonne), `aux` (pluriel,
//   et les « Iles ... »), `a` (ile ou cite sans article : « à Maurice », « à
//   Singapour », « à Oman »), `aLa` (« à la Barbade »), `aL` (« à l'Île de
//   Man »), sinon `en` (feminin, ou masculin qui commence par une voyelle :
//   « en Iran », « en Ouzbékistan »).
// - Anglais : « in », et « in the » pour les noms qui prennent l'article
//   (« in the United States », « in the Gambia ») : la forme `aux`, que le
//   texte anglais ecrit « in the {pays} ».
// - Arabe : « في » pour tous.
library;

/// La forme du lieu d'un pays, dans une phrase « J'habite ... ».
enum FormeLieu {
  /// « en {pays} » ; en anglais « in {pays} ».
  en,

  /// « au {pays} ».
  au,

  /// « aux {pays} » ; en anglais « in the {pays} ».
  aux,

  /// « à {pays} ».
  a,

  /// « à la {pays} ».
  aLa,

  /// « à l'{pays} ».
  aL,
}

/// Les pays masculins qui commencent par une consonne : « au ».
const Set<String> _au = <String>{
  'BD', 'BF', 'BI', 'BJ', 'BN', 'BR', 'BT', 'BW', 'BZ', 'CA', 'CG', 'CL', //
  'CM', 'CR', 'CV', 'DK', 'EH', 'GA', 'GB', 'GH', 'GL', 'GT', 'GY', 'HN', //
  'IO', 'JP', 'KE', 'KG', 'KH', 'KW', 'KZ', 'LA', 'LB', 'LI', 'LR', 'LS', //
  'LU', 'MA', 'ME', 'ML', 'MW', 'MX', 'MZ', 'NE', 'NG', 'NI', 'NP', 'PA', //
  'PE', 'PK', 'PT', 'PY', 'QA', 'RW', 'SD', 'SJ', 'SN', 'SR', 'SS', 'SV', //
  'TD', 'TG', 'TJ', 'TL', 'TM', 'VA', 'VE', 'VN', 'VU', 'YE', 'ZW', //
};

/// Les pays au pluriel et les archipels nommes « Iles ... » : « aux ».
const Set<String> _aux = <String>{
  'AE', 'AS', 'AX', 'BM', 'BQ', 'BS', 'CC', 'CK', 'FJ', 'FK', 'FO', 'HM', //
  'KM', 'KY', 'MH', 'MP', 'MV', 'NL', 'PH', 'PN', 'PW', 'SB', 'SC', 'TC', //
  'TF', 'UM', 'US', 'VG', 'VI', //
};

/// Les iles et les cites sans article : « à ».
const Set<String> _a = <String>{
  'AG', 'AI', 'AW', 'BH', 'BL', 'CU', 'CW', 'CY', 'DJ', 'GG', 'GI', 'GU', //
  'HK', 'JE', 'KI', 'KN', 'LC', 'MC', 'MF', 'MG', 'MO', 'MS', 'MT', 'MU', //
  'NR', 'NU', 'OM', 'PM', 'PR', 'RE', 'SG', 'SH', 'SM', 'ST', 'SX', 'TK', //
  'TO', 'TT', 'TV', 'TW', 'VC', 'WF', 'WS', 'YT', //
};

/// « à la » : les iles feminines des Antilles.
const Set<String> _aLa = <String>{'BB', 'DM', 'GD'};

/// « à l' » : les iles dont le nom commence par « Île ».
const Set<String> _aL = <String>{'BV', 'CX', 'IM', 'NF'};

/// Les noms anglais qui prennent l'article : « in the ».
const Set<String> _articleAnglais = <String>{
  'AE', 'AX', 'BS', 'CC', 'CD', 'CF', 'CK', 'DO', 'FK', 'FO', 'GB', 'GM', //
  'IM', 'IO', 'KM', 'KY', 'MH', 'MP', 'MV', 'NL', 'PH', 'SB', 'SC', 'TC', //
  'TF', 'UM', 'US', 'VG', 'VI', //
};

/// La forme du lieu, en francais, du pays de code ISO [code].
FormeLieu formeLieuFrancaise(String code) {
  final String c = code.trim().toUpperCase();
  if (_au.contains(c)) return FormeLieu.au;
  if (_aux.contains(c)) return FormeLieu.aux;
  if (_a.contains(c)) return FormeLieu.a;
  if (_aLa.contains(c)) return FormeLieu.aLa;
  if (_aL.contains(c)) return FormeLieu.aL;
  return FormeLieu.en;
}

/// La forme du lieu, en anglais : `aux` (« in the ») ou `en` (« in »).
FormeLieu formeLieuAnglaise(String code) =>
    _articleAnglais.contains(code.trim().toUpperCase())
    ? FormeLieu.aux
    : FormeLieu.en;
