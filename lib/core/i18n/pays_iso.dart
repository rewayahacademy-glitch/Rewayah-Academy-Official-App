// La liste des pays de la planete (ISO 3166-1 alpha-2), avec leur nom dans
// les cinq langues de l'application, pour le formulaire des avis.
//
// Une table de donnees, pas des libelles d'ecran : le nom d'un pays est un nom
// propre, il suit la langue de l'interface comme `villes_fuseau.dart`. Le
// serveur ne recoit que le code a deux lettres. Les noms
// espagnols et portugais viennent du CLDR, relus.

import 'strings.g.dart';

/// Un pays : son code ISO et ses noms.
class PaysIso {
  /// Cree un pays.
  const PaysIso(this.code, this.fr, this.ar, this.en, this.es, this.pt);

  /// Le code ISO 3166-1 alpha-2, en majuscules.
  final String code;

  /// Le nom en francais.
  final String fr;

  /// Le nom en arabe.
  final String ar;

  /// Le nom en anglais.
  final String en;

  /// Le nom en espagnol.
  final String es;

  /// Le nom en portugais du Portugal.
  final String pt;

  /// Le nom dans la langue active de l'interface.
  String get nom => switch (LocaleSettings.currentLocale) {
    AppLocale.ar => ar,
    AppLocale.en => en,
    AppLocale.fr => fr,
    AppLocale.es => es,
    AppLocale.pt => pt,
  };
}

/// Tous les pays, dans l'ordre des codes.
final List<PaysIso> paysIso = List<PaysIso>.unmodifiable(<PaysIso>[
  for (final String ligne in _table.trim().split('\n'))
    PaysIso(
      ligne.split('|')[0],
      ligne.split('|')[1],
      ligne.split('|')[2],
      ligne.split('|')[3],
      ligne.split('|')[4],
      ligne.split('|')[5],
    ),
]);

final Map<String, PaysIso> _parCode = <String, PaysIso>{
  for (final PaysIso p in paysIso) p.code: p,
};

/// Le pays de [code], ou `null` si le code est inconnu.
PaysIso? paysDuCode(String? code) => _parCode[code?.toUpperCase()];

/// Le nom du pays de [code] dans la langue active ; le code lui-meme s'il est
/// inconnu (jamais un trou).
String nomDuPays(String code) => paysDuCode(code)?.nom ?? code;

/// PE-B8 : les autres noms courants d'un pays, que la recherche lit en plus de
/// ses noms officiels (jamais affiches) : le nom usuel (« Angleterre », «
/// بريطانيا »), le sigle (« USA », « UAE »), l'ancien nom (« Swaziland », «
/// Birmanie » pour Myanmar) ou le nom de la capitale qui sert de nom («
/// Kinshasa »). Liste ecrite a la main, a completer quand un candidat ne trouve
/// pas son pays.
List<String> motsAlternatifsDuPays(String code) =>
    _autresNoms[code.toUpperCase()] ?? const <String>[];

const Map<String, List<String>> _autresNoms = <String, List<String>>{
  'GB': <String>[
    'Angleterre',
    'England',
    'Grande-Bretagne',
    'Great Britain',
    'Britain',
    'UK',
    'Ecosse',
    'Scotland',
    'بريطانيا',
    'إنجلترا',
    'انكلترا',
  ],
  'US': <String>['USA', 'Amérique', 'America', 'أمريكا', 'امريكا'],
  'AE': <String>[
    'UAE',
    'Emirats',
    'Emirates',
    'Dubaï',
    'Dubai',
    'دبي',
    'الامارات',
  ],
  'SA': <String>[
    'KSA',
    'Saudi',
    'Arabie',
    'المملكة العربية السعودية',
    'السعوديه',
  ],
  'CI': <String>['Ivory Coast', 'Côte-d\'Ivoire', 'كوت ديفوار'],
  'CD': <String>[
    'RDC',
    'DRC',
    'Congo-Kinshasa',
    'Kinshasa',
    'Zaïre',
    'الكونغو الديمقراطية',
  ],
  'CG': <String>['Congo-Brazzaville', 'Brazzaville'],
  'NL': <String>['Hollande', 'Holland'],
  'CZ': <String>['République tchèque', 'Czech Republic'],
  'MM': <String>['Myanmar', 'Burma', 'Birmanie', 'بورما'],
  'SZ': <String>['Swaziland', 'سوازيلاند'],
  'MK': <String>['Macédoine', 'Macedonia'],
  'TR': <String>['Türkiye', 'Turkiye', 'تركيه'],
  'KR': <String>['Corée', 'Korea', 'كوريا'],
  'KP': <String>['Corée du Nord', 'North Korea'],
  'CV': <String>['Cabo Verde', 'كاب فيردي'],
  'TL': <String>['East Timor', 'Timor-Leste'],
  'PS': <String>['Gaza', 'غزة', 'الضفة الغربية'],
  'SY': <String>['سورية'],
  'MR': <String>['موريتانيا', 'شنقيط'],
  'VA': <String>['Saint-Siège', 'Holy See'],
  'RU': <String>['Russia', 'روسيا الاتحادية'],
  'DE': <String>['Germany', 'ألمانيا'],
  'BA': <String>['Bosnie', 'Bosnia'],
  'GM': <String>['Gambie', 'Gambia'],
  'GN': <String>['Guinée Conakry', 'Conakry', 'غينيا كوناكري'],
  'GW': <String>['Guinée Bissau', 'Bissau', 'غينيا بيساو'],
  'KM': <String>['Comores', 'Comoros', 'جزر القمر', 'القمر'],
};

/// La forme de recherche d'un texte : minuscules, sans accent, sans tiret ni
/// apostrophe, espaces simples. Les marques arabes (voyelles breves) et la
/// forme des lettres alif sont ramenees a l'alif nu.
String formeDeRecherche(String texte) {
  const Map<String, String> sansAccent = <String, String>{
    'à': 'a',
    'â': 'a',
    'ä': 'a',
    'á': 'a',
    'ã': 'a',
    'å': 'a',
    'ç': 'c',
    'é': 'e',
    'è': 'e',
    'ê': 'e',
    'ë': 'e',
    'í': 'i',
    'î': 'i',
    'ï': 'i',
    'ñ': 'n',
    'ó': 'o',
    'ô': 'o',
    'ö': 'o',
    'ø': 'o',
    'ú': 'u',
    'ù': 'u',
    'û': 'u',
    'ü': 'u',
    'œ': 'oe',
    'ÿ': 'y',
    'ć': 'c',
    'č': 'c',
    'š': 's',
    'ž': 'z',
    'ı': 'i',
    'ğ': 'g',
    'ș': 's',
    'ț': 't',
    'ł': 'l',
    '’': ' ',
    "'": ' ',
    '-': ' ',
    'أ': 'ا',
    'إ': 'ا',
    'آ': 'ا',
    'ى': 'ي',
    'ة': 'ه',
  };
  final StringBuffer sortie = StringBuffer();
  for (final String c in texte.trim().toLowerCase().split('')) {
    final int u = c.codeUnitAt(0);
    // Les marques de voyelles arabes (U+064B a U+0652) ne comptent pas.
    if (u >= 0x064B && u <= 0x0652) continue;
    sortie.write(sansAccent[c] ?? c);
  }
  return sortie.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// Les pays dont le nom (dans la langue active, ou l'autre) ou le code
/// contient [requete], tries par nom dans la langue active. Une requete vide
/// rend tous les pays.
List<PaysIso> chercherPays(String requete) {
  final String q = formeDeRecherche(requete);
  final List<PaysIso> trouves = paysIso
      .where(
        (PaysIso p) =>
            q.isEmpty ||
            formeDeRecherche(p.nom).contains(q) ||
            formeDeRecherche(p.fr).contains(q) ||
            formeDeRecherche(p.ar).contains(q) ||
            p.code.toLowerCase() == q,
      )
      .toList();
  trouves.sort(
    (PaysIso a, PaysIso b) =>
        formeDeRecherche(a.nom).compareTo(formeDeRecherche(b.nom)),
  );
  return trouves;
}

const String _table =
    '''AF|Afghanistan|أفغانستان|Afghanistan|Afganistán|Afeganistão
AX|Îles Åland|جزر أولاند|Åland Islands|Islas Åland|Ilhas Åland
AL|Albanie|ألبانيا|Albania|Albania|Albânia
DZ|Algérie|الجزائر|Algeria|Argelia|Argélia
AS|Samoa américaines|ساموا الأمريكية|American Samoa|Samoa Americana|Samoa Americana
AD|Andorre|أندورا|Andorra|Andorra|Andorra
AO|Angola|أنغولا|Angola|Angola|Angola
AI|Anguilla|أنغيلا|Anguilla|Anguila|Anguila
AQ|Antarctique|أنتاركتيكا|Antarctica|Antártida|Antártida
AG|Antigua-et-Barbuda|أنتيغوا وبربودا|Antigua and Barbuda|Antigua y Barbuda|Antígua e Barbuda
AR|Argentine|الأرجنتين|Argentina|Argentina|Argentina
AM|Arménie|أرمينيا|Armenia|Armenia|Arménia
AW|Aruba|أروبا|Aruba|Aruba|Aruba
AU|Australie|أستراليا|Australia|Australia|Austrália
AT|Autriche|النمسا|Austria|Austria|Áustria
AZ|Azerbaïdjan|أذربيجان|Azerbaijan|Azerbaiyán|Azerbaijão
BS|Bahamas|جزر البهاما|Bahamas|Bahamas|Baamas
BH|Bahreïn|البحرين|Bahrain|Baréin|Barém
BD|Bangladesh|بنغلاديش|Bangladesh|Bangladés|Bangladeche
BB|Barbade|بربادوس|Barbados|Barbados|Barbados
BY|Biélorussie|بيلاروسيا|Belarus|Bielorrusia|Bielorrússia
BE|Belgique|بلجيكا|Belgium|Bélgica|Bélgica
BZ|Belize|بليز|Belize|Belice|Belize
BJ|Bénin|بنين|Benin|Benín|Benim
BM|Bermudes|برمودا|Bermuda|Bermudas|Bermudas
BT|Bhoutan|بوتان|Bhutan|Bután|Butão
BO|Bolivie|بوليفيا|Bolivia|Bolivia|Bolívia
BQ|Pays-Bas caribéens|هولندا الكاريبية|Bonaire, Sint Eustatius and Saba|Caribe neerlandés|Países Baixos Caribenhos
BA|Bosnie-Herzégovine|البوسنة والهرسك|Bosnia and Herzegovina|Bosnia y Herzegovina|Bósnia e Herzegovina
BW|Botswana|بوتسوانا|Botswana|Botsuana|Botsuana
BV|Île Bouvet|جزيرة بوفيه|Bouvet Island|Isla Bouvet|Ilha Bouvet
BR|Brésil|البرازيل|Brazil|Brasil|Brasil
IO|Territoire britannique de l'océan Indien|إقليم المحيط الهندي البريطاني|British Indian Ocean Territory|Territorio Británico del Océano Índico|Território Britânico do Oceano Índico
BN|Brunei|بروناي|Brunei|Brunéi|Brunei
BG|Bulgarie|بلغاريا|Bulgaria|Bulgaria|Bulgária
BF|Burkina Faso|بوركينا فاسو|Burkina Faso|Burkina Faso|Burquina Faso
BI|Burundi|بوروندي|Burundi|Burundi|Burundi
CV|Cap-Vert|الرأس الأخضر|Cape Verde|Cabo Verde|Cabo Verde
KH|Cambodge|كمبوديا|Cambodia|Camboya|Camboja
CM|Cameroun|الكاميرون|Cameroon|Camerún|Camarões
CA|Canada|كندا|Canada|Canadá|Canadá
KY|Îles Caïmans|جزر كايمان|Cayman Islands|Islas Caimán|Ilhas Caimão
CF|République centrafricaine|جمهورية أفريقيا الوسطى|Central African Republic|República Centroafricana|República Centro-Africana
TD|Tchad|تشاد|Chad|Chad|Chade
CL|Chili|تشيلي|Chile|Chile|Chile
CN|Chine|الصين|China|China|China
CX|Île Christmas|جزيرة كريسماس|Christmas Island|Isla de Navidad|Ilha do Natal
CC|Îles Cocos|جزر كوكوس|Cocos (Keeling) Islands|Islas Cocos|Ilhas Cocos
CO|Colombie|كولومبيا|Colombia|Colombia|Colômbia
KM|Comores|جزر القمر|Comoros|Comoras|Comores
CG|Congo|الكونغو|Congo|Congo|Congo
CD|République démocratique du Congo|جمهورية الكونغو الديمقراطية|DR Congo|República Democrática del Congo|República Democrática do Congo
CK|Îles Cook|جزر كوك|Cook Islands|Islas Cook|Ilhas Cook
CR|Costa Rica|كوستاريكا|Costa Rica|Costa Rica|Costa Rica
CI|Côte d|Costa de Marfil|Costa do Marfim'Ivoire|ساحل العاج|Côte d|Côte d’Ivoire|Côte d’Ivoire (Costa do Marfim)'Ivoire
HR|Croatie|كرواتيا|Croatia|Croacia|Croácia
CU|Cuba|كوبا|Cuba|Cuba|Cuba
CW|Curaçao|كوراساو|Curaçao|Curazao|Curaçau
CY|Chypre|قبرص|Cyprus|Chipre|Chipre
CZ|Tchéquie|التشيك|Czechia|Chequia|Chéquia
DK|Danemark|الدنمارك|Denmark|Dinamarca|Dinamarca
DJ|Djibouti|جيبوتي|Djibouti|Yibuti|Jibuti
DM|Dominique|دومينيكا|Dominica|Dominica|Domínica
DO|République dominicaine|جمهورية الدومينيكان|Dominican Republic|República Dominicana|República Dominicana
EC|Équateur|الإكوادور|Ecuador|Ecuador|Equador
EG|Égypte|مصر|Egypt|Egipto|Egito
SV|Salvador|السلفادور|El Salvador|El Salvador|El Salvador
GQ|Guinée équatoriale|غينيا الاستوائية|Equatorial Guinea|Guinea Ecuatorial|Guiné Equatorial
ER|Érythrée|إريتريا|Eritrea|Eritrea|Eritreia
EE|Estonie|إستونيا|Estonia|Estonia|Estónia
SZ|Eswatini|إسواتيني|Eswatini|Esuatini|Essuatíni
ET|Éthiopie|إثيوبيا|Ethiopia|Etiopía|Etiópia
FK|Îles Malouines|جزر فوكلاند|Falkland Islands|Islas Malvinas|Ilhas Falkland
FO|Îles Féroé|جزر فارو|Faroe Islands|Islas Feroe|Ilhas Faroé
FJ|Fidji|فيجي|Fiji|Fiyi|Fiji
FI|Finlande|فنلندا|Finland|Finlandia|Finlândia
FR|France|فرنسا|France|Francia|França
GF|Guyane française|غويانا الفرنسية|French Guiana|Guayana Francesa|Guiana Francesa
PF|Polynésie française|بولينيزيا الفرنسية|French Polynesia|Polinesia Francesa|Polinésia Francesa
TF|Terres australes françaises|الأقاليم الجنوبية الفرنسية|French Southern Territories|Territorios Australes Franceses|Territórios Austrais Franceses
GA|Gabon|الغابون|Gabon|Gabón|Gabão
GM|Gambie|غامبيا|Gambia|Gambia|Gâmbia
GE|Géorgie|جورجيا|Georgia|Georgia|Geórgia
DE|Allemagne|ألمانيا|Germany|Alemania|Alemanha
GH|Ghana|غانا|Ghana|Ghana|Gana
GI|Gibraltar|جبل طارق|Gibraltar|Gibraltar|Gibraltar
GR|Grèce|اليونان|Greece|Grecia|Grécia
GL|Groenland|غرينلاند|Greenland|Groenlandia|Gronelândia
GD|Grenade|غرينادا|Grenada|Granada|Granada
GP|Guadeloupe|غوادلوب|Guadeloupe|Guadalupe|Guadalupe
GU|Guam|غوام|Guam|Guam|Guame
GT|Guatemala|غواتيمالا|Guatemala|Guatemala|Guatemala
GG|Guernesey|غيرنزي|Guernsey|Guernesey|Guernesey
GN|Guinée|غينيا|Guinea|Guinea|Guiné
GW|Guinée-Bissau|غينيا بيساو|Guinea-Bissau|Guinea-Bisáu|Guiné-Bissau
GY|Guyana|غيانا|Guyana|Guyana|Guiana
HT|Haïti|هايتي|Haiti|Haití|Haiti
HM|Îles Heard-et-MacDonald|جزيرة هيرد وجزر ماكدونالد|Heard Island and McDonald Islands|Islas Heard y McDonald|Ilhas Heard e McDonald
VA|Vatican|الفاتيكان|Vatican City|Ciudad del Vaticano|Cidade do Vaticano
HN|Honduras|هندوراس|Honduras|Honduras|Honduras
HK|Hong Kong|هونغ كونغ|Hong Kong|Hong Kong|Hong Kong
HU|Hongrie|المجر|Hungary|Hungría|Hungria
IS|Islande|آيسلندا|Iceland|Islandia|Islândia
IN|Inde|الهند|India|India|Índia
ID|Indonésie|إندونيسيا|Indonesia|Indonesia|Indonésia
IR|Iran|إيران|Iran|Irán|Irão
IQ|Irak|العراق|Iraq|Irak|Iraque
IE|Irlande|أيرلندا|Ireland|Irlanda|Irlanda
IM|Île de Man|جزيرة مان|Isle of Man|Isla de Man|Ilha de Man
IL|Israël|إسرائيل|Israel|Israel|Israel
IT|Italie|إيطاليا|Italy|Italia|Itália
JM|Jamaïque|جامايكا|Jamaica|Jamaica|Jamaica
JP|Japon|اليابان|Japan|Japón|Japão
JE|Jersey|جيرسي|Jersey|Jersey|Jersey
JO|Jordanie|الأردن|Jordan|Jordania|Jordânia
KZ|Kazakhstan|كازاخستان|Kazakhstan|Kazajistán|Cazaquistão
KE|Kenya|كينيا|Kenya|Kenia|Quénia
KI|Kiribati|كيريباتي|Kiribati|Kiribati|Quiribáti
KP|Corée du Nord|كوريا الشمالية|North Korea|Corea del Norte|Coreia do Norte
KR|Corée du Sud|كوريا الجنوبية|South Korea|Corea del Sur|Coreia do Sul
KW|Koweït|الكويت|Kuwait|Kuwait|Koweit
KG|Kirghizistan|قيرغيزستان|Kyrgyzstan|Kirguistán|Quirguistão
LA|Laos|لاوس|Laos|Laos|Laos
LV|Lettonie|لاتفيا|Latvia|Letonia|Letónia
LB|Liban|لبنان|Lebanon|Líbano|Líbano
LS|Lesotho|ليسوتو|Lesotho|Lesoto|Lesoto
LR|Libéria|ليبيريا|Liberia|Liberia|Libéria
LY|Libye|ليبيا|Libya|Libia|Líbia
LI|Liechtenstein|ليختنشتاين|Liechtenstein|Liechtenstein|Listenstaine
LT|Lituanie|ليتوانيا|Lithuania|Lituania|Lituânia
LU|Luxembourg|لوكسمبورغ|Luxembourg|Luxemburgo|Luxemburgo
MO|Macao|ماكاو|Macau|Macao|Macau
MG|Madagascar|مدغشقر|Madagascar|Madagascar|Madagáscar
MW|Malawi|مالاوي|Malawi|Malaui|Maláui
MY|Malaisie|ماليزيا|Malaysia|Malasia|Malásia
MV|Maldives|جزر المالديف|Maldives|Maldivas|Maldivas
ML|Mali|مالي|Mali|Mali|Mali
MT|Malte|مالطا|Malta|Malta|Malta
MH|Îles Marshall|جزر مارشال|Marshall Islands|Islas Marshall|Ilhas Marshall
MQ|Martinique|مارتينيك|Martinique|Martinica|Martinica
MR|Mauritanie|موريتانيا|Mauritania|Mauritania|Mauritânia
MU|Maurice|موريشيوس|Mauritius|Mauricio|Maurícias
YT|Mayotte|مايوت|Mayotte|Mayotte|Maiote
MX|Mexique|المكسيك|Mexico|México|México
FM|Micronésie|ميكرونيزيا|Micronesia|Micronesia|Micronésia
MD|Moldavie|مولدوفا|Moldova|Moldavia|Moldávia
MC|Monaco|موناكو|Monaco|Mónaco|Mónaco
MN|Mongolie|منغوليا|Mongolia|Mongolia|Mongólia
ME|Monténégro|الجبل الأسود|Montenegro|Montenegro|Montenegro
MS|Montserrat|مونتسرات|Montserrat|Montserrat|Monserrate
MA|Maroc|المغرب|Morocco|Marruecos|Marrocos
MZ|Mozambique|موزمبيق|Mozambique|Mozambique|Moçambique
MM|Birmanie|ميانمار|Myanmar|Birmania (Myanmar)|Birmânia (Mianmar)
NA|Namibie|ناميبيا|Namibia|Namibia|Namíbia
NR|Nauru|ناورو|Nauru|Nauru|Nauru
NP|Népal|نيبال|Nepal|Nepal|Nepal
NL|Pays-Bas|هولندا|Netherlands|Países Bajos|Países Baixos
NC|Nouvelle-Calédonie|كاليدونيا الجديدة|New Caledonia|Nueva Caledonia|Nova Caledónia
NZ|Nouvelle-Zélande|نيوزيلندا|New Zealand|Nueva Zelanda|Nova Zelândia
NI|Nicaragua|نيكاراغوا|Nicaragua|Nicaragua|Nicarágua
NE|Niger|النيجر|Niger|Níger|Níger
NG|Nigéria|نيجيريا|Nigeria|Nigeria|Nigéria
NU|Niue|نيوي|Niue|Niue|Niuê
NF|Île Norfolk|جزيرة نورفولك|Norfolk Island|Isla Norfolk|Ilha Norfolk
MK|Macédoine du Nord|مقدونيا الشمالية|North Macedonia|Macedonia del Norte|Macedónia do Norte
MP|Îles Mariannes du Nord|جزر ماريانا الشمالية|Northern Mariana Islands|Islas Marianas del Norte|Ilhas Marianas do Norte
NO|Norvège|النرويج|Norway|Noruega|Noruega
OM|Oman|عمان|Oman|Omán|Omã
PK|Pakistan|باكستان|Pakistan|Pakistán|Paquistão
PW|Palaos|بالاو|Palau|Palaos|Palau
PS|Palestine|فلسطين|Palestine|Palestina|Palestina
PA|Panama|بنما|Panama|Panamá|Panamá
PG|Papouasie-Nouvelle-Guinée|بابوا غينيا الجديدة|Papua New Guinea|Papúa Nueva Guinea|Papua-Nova Guiné
PY|Paraguay|باراغواي|Paraguay|Paraguay|Paraguai
PE|Pérou|بيرو|Peru|Perú|Peru
PH|Philippines|الفلبين|Philippines|Filipinas|Filipinas
PN|Îles Pitcairn|جزر بيتكيرن|Pitcairn|Islas Pitcairn|Ilhas Pitcairn
PL|Pologne|بولندا|Poland|Polonia|Polónia
PT|Portugal|البرتغال|Portugal|Portugal|Portugal
PR|Porto Rico|بورتوريكو|Puerto Rico|Puerto Rico|Porto Rico
QA|Qatar|قطر|Qatar|Catar|Catar
RE|La Réunion|لا ريونيون|Réunion|Reunión|Reunião
RO|Roumanie|رومانيا|Romania|Rumanía|Roménia
RU|Russie|روسيا|Russia|Rusia|Rússia
RW|Rwanda|رواندا|Rwanda|Ruanda|Ruanda
BL|Saint-Barthélemy|سان بارتيلمي|Saint Barthélemy|San Bartolomé|São Bartolomeu
SH|Sainte-Hélène|سانت هيلانة|Saint Helena|Santa Elena|Santa Helena
KN|Saint-Christophe-et-Niévès|سانت كيتس ونيفيس|Saint Kitts and Nevis|San Cristóbal y Nieves|São Cristóvão e Neves
LC|Sainte-Lucie|سانت لوسيا|Saint Lucia|Santa Lucía|Santa Lúcia
MF|Saint-Martin (partie française)|سان مارتن الفرنسية|Saint Martin (French part)|San Martín|São Martinho
PM|Saint-Pierre-et-Miquelon|سان بيير وميكلون|Saint Pierre and Miquelon|San Pedro y Miquelón|São Pedro e Miquelão
VC|Saint-Vincent-et-les-Grenadines|سانت فنسنت والغرينادين|Saint Vincent and the Grenadines|San Vicente y las Granadinas|São Vicente e Granadinas
WS|Samoa|ساموا|Samoa|Samoa|Samoa
SM|Saint-Marin|سان مارينو|San Marino|San Marino|São Marinho
ST|Sao Tomé-et-Principe|ساو تومي وبرينسيبي|Sao Tome and Principe|Santo Tomé y Príncipe|São Tomé e Príncipe
SA|Arabie saoudite|السعودية|Saudi Arabia|Arabia Saudí|Arábia Saudita
SN|Sénégal|السنغال|Senegal|Senegal|Senegal
RS|Serbie|صربيا|Serbia|Serbia|Sérvia
SC|Seychelles|سيشل|Seychelles|Seychelles|Seicheles
SL|Sierra Leone|سيراليون|Sierra Leone|Sierra Leona|Serra Leoa
SG|Singapour|سنغافورة|Singapore|Singapur|Singapura
SX|Saint-Martin (partie néerlandaise)|سينت مارتن الهولندية|Sint Maarten (Dutch part)|Sint Maarten|Sint Maarten
SK|Slovaquie|سلوفاكيا|Slovakia|Eslovaquia|Eslováquia
SI|Slovénie|سلوفينيا|Slovenia|Eslovenia|Eslovénia
SB|Îles Salomon|جزر سليمان|Solomon Islands|Islas Salomón|Ilhas Salomão
SO|Somalie|الصومال|Somalia|Somalia|Somália
ZA|Afrique du Sud|جنوب أفريقيا|South Africa|Sudáfrica|África do Sul
GS|Géorgie du Sud et îles Sandwich du Sud|جورجيا الجنوبية وجزر ساندويتش الجنوبية|South Georgia and the South Sandwich Islands|Islas Georgia del Sur y Sandwich del Sur|Ilhas Geórgia do Sul e Sandwich do Sul
SS|Soudan du Sud|جنوب السودان|South Sudan|Sudán del Sur|Sudão do Sul
ES|Espagne|إسبانيا|Spain|España|Espanha
LK|Sri Lanka|سريلانكا|Sri Lanka|Sri Lanka|Sri Lanca
SD|Soudan|السودان|Sudan|Sudán|Sudão
SR|Suriname|سورينام|Suriname|Surinam|Suriname
SJ|Svalbard et Jan Mayen|سفالبارد ويان ماين|Svalbard and Jan Mayen|Svalbard y Jan Mayen|Svalbard e Jan Mayen
SE|Suède|السويد|Sweden|Suecia|Suécia
CH|Suisse|سويسرا|Switzerland|Suiza|Suíça
SY|Syrie|سوريا|Syria|Siria|Síria
TW|Taïwan|تايوان|Taiwan|Taiwán|Taiwan
TJ|Tadjikistan|طاجيكستان|Tajikistan|Tayikistán|Tajiquistão
TZ|Tanzanie|تنزانيا|Tanzania|Tanzania|Tanzânia
TH|Thaïlande|تايلاند|Thailand|Tailandia|Tailândia
TL|Timor oriental|تيمور الشرقية|Timor-Leste|Timor-Leste|Timor-Leste
TG|Togo|توغو|Togo|Togo|Togo
TK|Tokelau|توكيلاو|Tokelau|Tokelau|Toquelau
TO|Tonga|تونغا|Tonga|Tonga|Tonga
TT|Trinité-et-Tobago|ترينيداد وتوباغو|Trinidad and Tobago|Trinidad y Tobago|Trindade e Tobago
TN|Tunisie|تونس|Tunisia|Túnez|Tunísia
TR|Turquie|تركيا|Turkey|Turquía|Turquia
TM|Turkménistan|تركمانستان|Turkmenistan|Turkmenistán|Turquemenistão
TC|Îles Turques-et-Caïques|جزر توركس وكايكوس|Turks and Caicos Islands|Islas Turcas y Caicos|Ilhas Turcas e Caicos
TV|Tuvalu|توفالو|Tuvalu|Tuvalu|Tuvalu
UG|Ouganda|أوغندا|Uganda|Uganda|Uganda
UA|Ukraine|أوكرانيا|Ukraine|Ucrania|Ucrânia
AE|Émirats arabes unis|الإمارات|United Arab Emirates|Emiratos Árabes Unidos|Emirados Árabes Unidos
GB|Royaume-Uni|المملكة المتحدة|United Kingdom|Reino Unido|Reino Unido
US|États-Unis|الولايات المتحدة|United States|Estados Unidos|Estados Unidos
UM|Îles mineures éloignées des États-Unis|جزر الولايات المتحدة الصغيرة النائية|United States Minor Outlying Islands|Islas menores alejadas de EE. UU.|Ilhas Menores Afastadas dos EUA
UY|Uruguay|أوروغواي|Uruguay|Uruguay|Uruguai
UZ|Ouzbékistan|أوزبكستان|Uzbekistan|Uzbekistán|Usbequistão
VU|Vanuatu|فانواتو|Vanuatu|Vanuatu|Vanuatu
VE|Venezuela|فنزويلا|Venezuela|Venezuela|Venezuela
VN|Viêt Nam|فيتنام|Vietnam|Vietnam|Vietname
VG|Îles Vierges britanniques|جزر فيرجن البريطانية|British Virgin Islands|Islas Vírgenes Británicas|Ilhas Virgens Britânicas
VI|Îles Vierges des États-Unis|جزر فيرجن الأمريكية|U.S. Virgin Islands|Islas Vírgenes de EE. UU.|Ilhas Virgens dos EUA
WF|Wallis-et-Futuna|واليس وفوتونا|Wallis and Futuna|Wallis y Futuna|Wallis e Futuna
EH|Sahara occidental|الصحراء الغربية|Western Sahara|Sáhara Occidental|Sara Ocidental
YE|Yémen|اليمن|Yemen|Yemen|Iémen
ZM|Zambie|زامبيا|Zambia|Zambia|Zâmbia
ZW|Zimbabwe|زيمبابوي|Zimbabwe|Zimbabue|Zimbabué
''';
