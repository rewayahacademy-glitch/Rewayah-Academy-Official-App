// Les indicatifs telephoniques des pays (`CAND-04`, `CAND-F12`), pour que la
// personne **choisisse** l'indicatif dans la liste des pays (recherche en
// francais ou en arabe, `pays_iso.dart`) au lieu de le taper.
//
// Une table de donnees : le code ISO du pays et l'indicatif de l'UIT, sans le
// « + ». Elle ne contient que des indicatifs que le serveur reconnait
// (`private.indicatifs_telephoniques`, migration
// `20261022000600_cand_l3_inscription_import_rapprochement.sql`) : un test les
// lit dans la migration et echoue si un indicatif d'ici manque la-bas. Un
// indicatif absent n'est jamais devine. Le pays de Bouvet (`BV`) n'a aucun
// indicatif et n'est donc jamais propose.
//
// Les pays du plan nord-americain partagent `1` ; la zone locale (514, 809...)
// fait partie du numero saisi.

import 'pays_iso.dart';
import 'strings.g.dart';

/// Les indicatifs dont le numero **garde** son 0 de debut : l'Italie, la Cote
/// d'Ivoire, le Gabon, le Benin, le Congo-Brazzaville et le Burkina Faso
/// (comme le serveur, qui ne les refuse pas).
const Set<String> indicatifsQuiGardentLeZero = <String>{
  '39',
  '225',
  '241',
  '229',
  // NUMERO-LONGUEUR-PAYS (15/12/2026) : au Congo-Brazzaville, tout mobile
  // commence par 0 (9 chiffres, `06...`) ; au Burkina Faso, certains mobiles
  // commencent par 0 (8 chiffres).
  '242',
  '226',
};

/// Le nombre de chiffres, indicatif compris, d'un numero plausible : celui que
/// le serveur accepte pour un numero en forme internationale.
const int chiffresMinimum = 8;

/// Voir [chiffresMinimum].
const int chiffresMaximum = 15;

/// L'indicatif (sans « + ») du pays [iso], ou `null` s'il n'en a pas.
String? indicatifDuPays(String? iso) => _parPays[iso?.toUpperCase()];

/// PE-B8 (20/11/2026) : les territoires qui ont leur indicatif sans etre dans
/// la liste ISO 3166-1 de `pays_iso.dart`. Le Kosovo (+383) : reconnu par le
/// serveur (`private.indicatifs_telephoniques`), absent de la liste des pays
/// parce que son code `XK` n'est pas un code ISO officiel et que le serveur
/// refuserait `XK` comme pays de residence. Il n'existe donc **que pour
/// l'indicatif** : le serveur ne recoit jamais `XK`, seulement le numero
/// `+383...`.
const List<PaysIso> paysHorsIsoAvecIndicatif = <PaysIso>[
  PaysIso('XK', 'Kosovo', 'كوسوفو', 'Kosovo'),
];

/// Les pays qui ont un indicatif, dans l'ordre de `pays_iso.dart`, puis
/// [paysHorsIsoAvecIndicatif].
final List<PaysIso> paysAvecIndicatif = List<PaysIso>.unmodifiable(<PaysIso>[
  ...paysIso.where((PaysIso p) => _parPays.containsKey(p.code)),
  ...paysHorsIsoAvecIndicatif,
]);

/// Le pays de [code] parmi [paysAvecIndicatif] (Kosovo compris), ou `null`.
PaysIso? paysTelephoneDuCode(String? code) {
  final String? c = code?.toUpperCase();
  for (final PaysIso p in paysAvecIndicatif) {
    if (p.code == c) return p;
  }
  return null;
}

/// Le nom, dans la langue active, du pays de [code] parmi
/// [paysAvecIndicatif] ; le code lui-meme s'il est inconnu.
String nomPaysTelephone(String code) => paysTelephoneDuCode(code)?.nom ?? code;

/// PE-B8 (retours terrain R38, F20 : « le pays existe bien dans la liste, ne
/// pas s'arreter aux premieres propositions ») : les pays de
/// [paysAvecIndicatif] que trouve [saisie]. Ceux dont un nom COMMENCE par la
/// saisie passent d'abord, puis ceux dont un MOT commence par elle ; dans
/// chaque groupe, par nom dans la langue active.
///
/// La recherche lit le nom francais, arabe et anglais (un candidat dont
/// l'application est en arabe tape souvent « Morocco »), les autres noms
/// courants ([motsAlternatifsDuPays] : « Angleterre », « USA »), chaque mot
/// sans l'article arabe (« جزائر » trouve « الجزائر »), le code ISO et
/// l'indicatif (« 212 », « +212 »). Un mot interieur trouve son pays
/// (« congo » trouve les deux Congo, « marin » Saint-Marin) ; un bout de mot
/// non (« ma » ne trouve pas l'Allemagne). Avant ce lot, seul le debut du nom
/// francais ou arabe comptait : « جزائر », « Morocco » ou « Angleterre » ne
/// trouvaient rien.
List<PaysIso> chercherPaysTelephone(String saisie) {
  final String cle = formeDeRecherche(saisie.replaceAll('+', ''));
  int ordre(PaysIso a, PaysIso b) =>
      formeDeRecherche(a.nom).compareTo(formeDeRecherche(b.nom));
  if (cle.isEmpty) {
    return <PaysIso>[...paysAvecIndicatif]..sort(ordre);
  }
  if (RegExp(r'^[0-9]+$').hasMatch(cle)) {
    return <PaysIso>[
      for (final PaysIso p in paysAvecIndicatif)
        if ((indicatifDuPays(p.code) ?? '').startsWith(cle)) p,
    ]..sort(ordre);
  }
  List<String> noms(PaysIso p) => <String>[
    p.fr,
    p.ar,
    p.en,
    ...motsAlternatifsDuPays(p.code),
  ];
  bool nomCommence(PaysIso p) => noms(p).any(
    (String n) =>
        _sansArticle(formeDeRecherche(n)).any((String f) => f.startsWith(cle)),
  );
  bool motCommence(PaysIso p) =>
      noms(p)
          .any((String n) => _motsDe(n).any((String m) => m.startsWith(cle)));
  final List<PaysIso> debut = <PaysIso>[];
  final List<PaysIso> mot = <PaysIso>[];
  for (final PaysIso p in paysAvecIndicatif) {
    if (nomCommence(p) || p.code.toLowerCase() == cle) {
      debut.add(p);
    } else if (motCommence(p)) {
      mot.add(p);
    }
  }
  return <PaysIso>[...debut..sort(ordre), ...mot..sort(ordre)];
}

/// Un nom en forme de recherche, et le meme sans l'article arabe « ال ».
Iterable<String> _sansArticle(String forme) sync* {
  yield forme;
  if (forme.startsWith('ال') && forme.length > 2) yield forme.substring(2);
}

/// Les mots d'un nom, en forme de recherche, chacun aussi sans l'article
/// arabe « ال » (« الجزائر » donne « الجزائر » et « جزائر »).
Iterable<String> _motsDe(String nom) sync* {
  for (final String m in formeDeRecherche(nom).split(' ')) {
    yield* _sansArticle(m);
  }
}

/// L'indicatif tel qu'on l'affiche (par exemple « +33 »), isole pour que le
/// signe plus reste en tete dans un texte ecrit de droite a gauche.
String indicatifAffiche(String indicatif) => '\u2066+$indicatif\u2069';

/// Le numero **international** (`+` puis l'indicatif et le numero) que le
/// serveur attend, ou `null` quand [saisie] ne se lit pas comme un numero sans
/// indicatif.
///
/// - les chiffres arabo-indiens et persans sont lus comme des chiffres ;
/// - les espaces, points, tirets, barres obliques et parentheses sont ignores ;
/// - le 0 de debut (le « 0 » national : `06...` pour la France) est retire,
///   sauf pour [indicatifsQuiGardentLeZero] ;
/// - un « + », une lettre, ou un numero qui repete un 0 apres celui-la ne se
///   lit pas : la personne doit le corriger, rien n'est devine ;
/// - le numero complet compte de [chiffresMinimum] a [chiffresMaximum] chiffres ;
/// - NUMERO-LONGUEUR-PAYS (15/12/2026) : le numero national a une longueur
///   admise pour le pays ([longueurNationale]) ; un « +221 » suivi de 10
///   chiffres est refuse, le Senegal en a 9 ([longueurRefusee] dit pourquoi).
String? telephoneInternational({
  required String indicatif,
  required String saisie,
}) {
  final String? national = _nationalLu(indicatif: indicatif, saisie: saisie);
  if (national == null) return null;
  final int total = indicatif.length + national.length;
  if (total < chiffresMinimum || total > chiffresMaximum) {
    return null;
  }
  if (!longueurNationaleAdmise(indicatif, national.length)) {
    return null;
  }
  return '+$indicatif$national';
}

/// NUMERO-LONGUEUR-PAYS (directeur, 15/12/2026) : les longueurs qu'un numero
/// national peut avoir dans un pays, de [min] a [max] chiffres (un pays a
/// longueur fixe a `min == max`).
typedef LongueurNationale = ({int min, int max});

/// La longueur admise d'un numero national pour [indicatif] (sans « + »), ou
/// `null` quand l'indicatif n'est pas dans la table : la regle globale
/// ([chiffresMinimum], [chiffresMaximum]) reste alors la seule.
LongueurNationale? longueurNationale(String indicatif) =>
    _longueursNationales[indicatif];

/// Vrai quand un numero national de [chiffres] chiffres tient dans la
/// longueur admise pour [indicatif] (toujours vrai pour un indicatif absent
/// de la table).
bool longueurNationaleAdmise(String indicatif, int chiffres) {
  final LongueurNationale? l = longueurNationale(indicatif);
  return l == null || (chiffres >= l.min && chiffres <= l.max);
}

/// Un numero dont la longueur ne correspond pas a son pays : le nombre de
/// chiffres lus et la longueur attendue.
typedef LongueurRefusee = ({int chiffres, LongueurNationale attendue});

/// Pourquoi [telephoneInternational] refuse [saisie] quand c'est sa longueur :
/// le numero se lit (chiffres seulement, 0 national retire comme la-bas) mais
/// son nombre de chiffres ne tient pas dans [longueurNationale]. `null` quand
/// le numero ne se lit pas pour une autre raison, quand il a la bonne
/// longueur, ou quand l'indicatif n'est pas dans la table.
LongueurRefusee? longueurRefusee({
  required String indicatif,
  required String saisie,
}) {
  final LongueurNationale? attendue = longueurNationale(indicatif);
  if (attendue == null) return null;
  final String? national = _nationalLu(indicatif: indicatif, saisie: saisie);
  if (national == null) return null;
  final int n = national.length;
  if (n >= attendue.min && n <= attendue.max) return null;
  return (chiffres: n, attendue: attendue);
}

/// Un numero deja enregistre (`+221700000000`) dont la longueur ne correspond
/// pas a son pays : l'indicatif reconnu, le nombre de chiffres du numero
/// national et la longueur attendue. `null` quand le numero est conforme, ne
/// commence pas par « + » suivi de chiffres, ou quand son indicatif n'est pas
/// dans la table.
({String indicatif, int chiffres, LongueurNationale attendue})?
longueurEnregistreeRefusee(String numero) {
  final String brut = numero.replaceAll(RegExp(r'[\s\u00A0\u202F.\-()]'), '');
  if (!RegExp(r'^\+[0-9]+$').hasMatch(brut)) return null;
  final String chiffres = brut.substring(1);
  // Les indicatifs de l'UIT ne sont jamais le debut d'un autre : le premier
  // qui correspond (1 a 3 chiffres) est le bon.
  for (int k = 1; k <= 3 && k < chiffres.length; k++) {
    final String indicatif = chiffres.substring(0, k);
    final LongueurNationale? attendue = longueurNationale(indicatif);
    if (attendue == null) continue;
    final int n = chiffres.length - k;
    if (n >= attendue.min && n <= attendue.max) return null;
    return (indicatif: indicatif, chiffres: n, attendue: attendue);
  }
  return null;
}

/// Le nom, dans la langue active, du pays de [indicatif] quand un seul pays
/// le porte (« Sénégal » pour 221) ; l'indicatif affiche (« +1 », « +7 »)
/// quand plusieurs pays le partagent.
String paysDeLIndicatif(String indicatif) {
  final List<PaysIso> pays = <PaysIso>[
    for (final PaysIso p in paysAvecIndicatif)
      if (indicatifDuPays(p.code) == indicatif) p,
  ];
  return pays.length == 1 ? pays.single.nom : indicatifAffiche(indicatif);
}

/// La phrase vraie d'un numero refuse pour sa longueur : « Ce numero a 10
/// chiffres ; un numero de ce pays (Senegal) en a 9. »
String phraseLongueurRefusee(LongueurRefusee refus, {required String pays}) {
  final r = t.inscription.telephone;
  final LongueurNationale a = refus.attendue;
  return a.min == a.max
      ? r.longueurFixe(n: refus.chiffres, pays: pays, attendu: a.min)
      : r.longueurPlage(n: refus.chiffres, pays: pays, min: a.min, max: a.max);
}

/// La longueur admise du numero national, par indicatif (UIT-T E.164 et
/// plans de numerotation nationaux publies a l'UIT), 0 national retire sauf
/// pour [indicatifsQuiGardentLeZero], ou il compte. Une ligne : `indicatif`,
/// `min` et `max` chiffres. Les pays a longueur variable (Allemagne,
/// Autriche, Finlande, Italie...) ont la plage entiere ; un doute sur un
/// petit pays se regle par une plage large plutot que par un refus a tort.
/// Tout indicatif de [_parPays] a sa ligne (un test le verifie). Revue du
/// 15/12/2026 : chaque plage couvre au moins les longueurs des numeros fixes
/// et mobiles de libphonenumber (`PhoneNumberMetadata.xml`,
/// `possibleLengths` national) ; aucune n'est plus etroite. La regle globale
/// (de [chiffresMinimum] a [chiffresMaximum], indicatif compris) borne
/// toujours le total : l'Allemagne (5 a 15) ne depasse pas 15 chiffres en
/// tout.
final Map<String, LongueurNationale> _longueursNationales =
    <String, LongueurNationale>{
      for (final String ligne in _tableLongueurs.trim().split(RegExp(r'\s+')))
        ligne.split('|')[0]: (
          min: int.parse(ligne.split('|')[1]),
          max: int.parse(ligne.split('|')[2]),
        ),
    };

const String _tableLongueurs = '''
1|10|10 7|10|10 20|8|10 27|5|9 30|10|10 31|9|11 32|8|9 33|9|9 34|9|9
36|8|9 39|6|12 40|6|9 41|9|9 43|4|13 44|9|10 45|8|8 46|7|10 47|8|8
48|7|9 49|5|15 51|8|9 52|10|10 53|6|10 54|10|11 55|10|11 56|9|9 57|8|10
58|10|10 60|8|10 61|9|9 62|7|12 63|6|10 64|8|10 65|8|8 66|8|9 81|9|10
82|5|10 84|9|10 86|7|11 90|10|10 91|10|10 92|8|10 93|9|9 94|9|9
95|6|10 98|6|10 211|9|9 212|9|9 213|8|9 216|8|8 218|8|9 220|7|9
221|9|9 222|8|8 223|8|8 224|8|9 225|10|10 226|8|8 227|8|8 228|8|8
229|10|10 230|7|8 231|7|9 232|8|8 233|9|9 234|7|10 235|8|8 236|8|8
237|9|9 238|7|7 239|7|7 240|9|9 241|7|8 242|9|9 243|7|10 244|9|9
245|7|9 246|7|7 248|7|7 249|9|9 250|8|9 251|9|9 252|6|9 253|8|8
254|7|9 255|9|9 256|9|9 257|8|8 258|8|9 260|9|9 261|9|9 262|9|9
263|7|9 264|8|9 265|7|9 266|8|8 267|7|8 268|8|8 269|7|7 290|4|5
291|7|7 297|7|7 298|6|6 299|6|6 350|8|8 351|9|9 352|4|11 353|7|10
354|7|9 355|8|9 356|8|8 357|8|8 358|5|12 359|6|9 370|8|8 371|8|8
372|7|8 373|8|8 374|8|8 375|9|9 376|6|9 377|8|9 378|6|10 380|9|9
381|7|12 382|8|8 383|8|12 385|8|9 386|8|8 387|8|9 389|8|8 420|9|9
421|6|9 423|7|9 500|5|5 501|7|7 502|8|8 503|8|8 504|8|8 505|8|8
506|8|8 507|7|8 508|6|9 509|8|8 590|9|9 591|8|8 592|7|7 593|8|9
594|9|9 595|7|9 596|9|9 597|6|7 598|8|8 599|7|8 670|7|8 672|5|6
673|7|7 674|7|7 675|7|8 676|5|7 677|5|7 678|5|7 679|7|7 680|7|7
681|6|6 682|5|5 683|4|7 685|5|10 686|5|8 687|6|6 688|5|7 689|8|8
690|4|7 691|7|7 692|7|7 850|6|10 852|8|8 853|8|8 855|8|9 856|8|10
880|6|10 886|8|9 960|7|7 961|7|8 962|8|9 963|8|9 964|8|10 965|8|8
966|8|9 967|7|9 968|8|8 970|8|9 971|8|9 972|8|12 973|8|8 974|7|8
975|7|8 976|8|10 977|8|10 992|9|9 993|8|8 994|9|9 995|9|9 996|9|9
998|9|9
''';

/// Le numero national lu dans [saisie] : chiffres seulement (arabo-indiens
/// et persans compris), separateurs ignores, 0 national retire sauf pour
/// [indicatifsQuiGardentLeZero] ; `null` quand il ne se lit pas.
String? _nationalLu({required String indicatif, required String saisie}) {
  final StringBuffer chiffres = StringBuffer();
  for (final int c in saisie.runes) {
    if (c >= 0x30 && c <= 0x39) {
      chiffres.writeCharCode(c);
    } else if (c >= 0x0660 && c <= 0x0669) {
      chiffres.writeCharCode(0x30 + c - 0x0660);
    } else if (c >= 0x06F0 && c <= 0x06F9) {
      chiffres.writeCharCode(0x30 + c - 0x06F0);
    } else if (!_separateurs.contains(c)) {
      return null;
    }
  }
  String national = chiffres.toString();
  final bool garde = indicatifsQuiGardentLeZero.contains(indicatif);
  if (!garde && national.startsWith('0')) {
    national = national.substring(1);
  }
  if (national.isEmpty || (!garde && national.startsWith('0'))) {
    return null;
  }
  return national;
}

/// Ce qui separe les groupes de chiffres d'un numero et ne compte pas : espace,
/// espace insecable (fine ou non), point, tiret, barre oblique, parentheses, et
/// les marques de direction du texte.
const Set<int> _separateurs = <int>{
  0x20,
  0xA0,
  0x202F,
  0x2E,
  0x2D,
  0x2F,
  0x28,
  0x29,
  0x200E,
  0x200F,
  0x202A,
  0x202B,
  0x202C,
  0x202D,
  0x202E,
  0x2066,
  0x2067,
  0x2068,
  0x2069,
};

final Map<String, String> _parPays = <String, String>{
  for (final String ligne in _table.trim().split(RegExp(r'\s+')))
    ligne.split('|')[0]: ligne.split('|')[1],
  // Le Kosovo, hors de la liste ISO (paysHorsIsoAvecIndicatif).
  'XK': '383',
};

const String _table = '''
AF|93 AX|358 AL|355 DZ|213 AS|1 AD|376 AO|244 AI|1 AQ|672 AG|1 AR|54
AM|374 AW|297 AU|61 AT|43 AZ|994 BS|1 BH|973 BD|880 BB|1 BY|375 BE|32
BZ|501 BJ|229 BM|1 BT|975 BO|591 BQ|599 BA|387 BW|267 BR|55 IO|246
BN|673 BG|359 BF|226 BI|257 CV|238 KH|855 CM|237 CA|1 KY|1 CF|236
TD|235 CL|56 CN|86 CX|61 CC|61 CO|57 KM|269 CG|242 CD|243 CK|682
CR|506 CI|225 HR|385 CU|53 CW|599 CY|357 CZ|420 DK|45 DJ|253 DM|1 DO|1
EC|593 EG|20 SV|503 GQ|240 ER|291 EE|372 SZ|268 ET|251 FK|500 FO|298
FJ|679 FI|358 FR|33 GF|594 PF|689 TF|262 GA|241 GM|220 GE|995 DE|49
GH|233 GI|350 GR|30 GL|299 GD|1 GP|590 GU|1 GT|502 GG|44 GN|224 GW|245
GY|592 HT|509 HM|672 VA|39 HN|504 HK|852 HU|36 IS|354 IN|91 ID|62
IR|98 IQ|964 IE|353 IM|44 IL|972 IT|39 JM|1 JP|81 JE|44 JO|962 KZ|7
KE|254 KI|686 KP|850 KR|82 KW|965 KG|996 LA|856 LV|371 LB|961 LS|266
LR|231 LY|218 LI|423 LT|370 LU|352 MO|853 MG|261 MW|265 MY|60 MV|960
ML|223 MT|356 MH|692 MQ|596 MR|222 MU|230 YT|262 MX|52 FM|691 MD|373
MC|377 MN|976 ME|382 MS|1 MA|212 MZ|258 MM|95 NA|264 NR|674 NP|977
NL|31 NC|687 NZ|64 NI|505 NE|227 NG|234 NU|683 NF|672 MK|389 MP|1
NO|47 OM|968 PK|92 PW|680 PS|970 PA|507 PG|675 PY|595 PE|51 PH|63
PN|64 PL|48 PT|351 PR|1 QA|974 RE|262 RO|40 RU|7 RW|250 BL|590 SH|290
KN|1 LC|1 MF|590 PM|508 VC|1 WS|685 SM|378 ST|239 SA|966 SN|221 RS|381
SC|248 SL|232 SG|65 SX|1 SK|421 SI|386 SB|677 SO|252 ZA|27 GS|500
SS|211 ES|34 LK|94 SD|249 SR|597 SJ|47 SE|46 CH|41 SY|963 TW|886
TJ|992 TZ|255 TH|66 TL|670 TG|228 TK|690 TO|676 TT|1 TN|216 TR|90
TM|993 TC|1 TV|688 UG|256 UA|380 AE|971 GB|44 US|1 UM|1 UY|598 UZ|998
VU|678 VE|58 VN|84 VG|1 VI|1 WF|681 EH|212 YE|967 ZM|260 ZW|263
''';
