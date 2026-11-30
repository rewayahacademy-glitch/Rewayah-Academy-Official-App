import '../theme/app_typography.dart' show AppFontFamily;
import 'ressource_livre.dart';

/// Le catalogue des ressources lourdes des livres (lot LIVRES-1, directeur,
/// 30/11/2026). Une ligne par fichier : son identite, son empreinte sha256
/// (sa version) et sa taille, relues sur le fichier du depot par
/// `test/core/livres/catalogue_livres_test.dart`. Un fichier change sans que
/// sa ligne change : le test echoue.
///
/// Les deux polices du Coran. Tant que `pubspec.yaml` les declare dans sa
/// section `fonts`, le moteur web les telecharge avant la premiere image et
/// ce catalogue ne charge rien (`PolicesLivres`). Une fois deplacees dans la
/// section `assets` (diff de `docs/current/LIVRES-MOTEUR.md`), le moteur des
/// livres les charge a la demande, les garde sur l'appareil et les precharge
/// au bon moment.
const RessourceLivre policeCoranHafs = RessourceLivre(
  id: 'police/UthmanicHafs',
  nature: NatureRessource.police,
  source: SourceApplication('assets/fonts/UthmanicHafs-v-3.0.ttf'),
  empreinte: '5c47602425fb4190327ab9e1a2e8ed2f53dceaf595d8ccc29ac32b8b209ad398',
  taille: 301396,
  famille: AppFontFamily.arabeMushaf,
  garder: true,
);

/// La police des documents arabes, repli de la page du Mushaf.
const RessourceLivre policeCoranNaskh = RessourceLivre(
  id: 'police/UthmanTahaNaskh',
  nature: NatureRessource.police,
  source: SourceApplication('assets/fonts/UthmanTahaNaskh-Regular.otf'),
  empreinte: '33c36b85103d7ffc9191e13244971a0c6b790f559135cd460b464121a564a959',
  taille: 164684,
  famille: AppFontFamily.arabeDocument,
  garder: true,
);

/// Les polices qu'une page du Mushaf ou un livre attend avant de s'afficher.
const List<RessourceLivre> policesCoran = <RessourceLivre>[
  policeCoranHafs,
  policeCoranNaskh,
];

/// Famille vers asset, lu par `tool/verifier_jetons.dart` : une famille du
/// Coran peut quitter la section `fonts` seulement si son asset est declare
/// et chargee ici. Miroir de [policesCoran], verifie par le test du catalogue.
const Map<String, String> policesLivres = <String, String>{
  'UthmanicHafs': 'assets/fonts/UthmanicHafs-v-3.0.ttf',
  'UthmanTahaNaskh': 'assets/fonts/UthmanTahaNaskh-Regular.otf',
};
