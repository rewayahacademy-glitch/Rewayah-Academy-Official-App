import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/coran/service_coran.dart';
import '../../core/fraicheur/lectures_vivantes.dart' show lectureFixe;
import '../../core/livres/catalogue_livres.dart';
import '../../core/livres/moteur_livres.dart';
import '../../core/livres/polices_livres.dart';
import '../../core/tc_coran/layout_madina_15.dart';
import '../../core/tc_coran/page_mushaf_vm.dart';
import '../../core/tc_coran/port_layout_mushaf.dart';

/// Vrai quand les polices du Coran (UthmanicHafs, et UthmanTahaNaskh en
/// repli) sont pretes, faux quand elles n'ont pas pu se charger.
///
/// Lot LIVRES-1 (30/11/2026) : c'est le moteur des livres qui repond. Une
/// famille declaree par `FontManifest.json` (section `fonts` de
/// `pubspec.yaml`) est deja chargee : la reponse est immediate, comme avant.
/// Sinon le moteur la donne a la demande (gardee sur l'appareil, ou
/// telechargee puis gardee) et l'enregistre ; pendant ce temps l'ecran montre
/// son etat de chargement, jamais le texte dans une autre police.
/// « Reessayer » invalide ce provider et retente.
///
/// **Le texte et la police vont toujours ensemble** (MUSHAF-MODES) : le texte
/// KFGQPC v3.0 porte des signes propres a l'ecriture uthmanie (waqf, petite
/// alif suscrite, mim et sin hauts, tanwin decales) que seule UthmanicHafs
/// dessine ; rendu en police generique, il sort en glyphes detaches ou mal
/// places. Quand la police manque, on rend donc le texte Tanzil simple, en
/// police arabe de l'application, jamais le texte KFGQPC
/// ([FamilleMushaf15L]).
final FutureProvider<bool> policeMushafDisponibleProvider =
    FutureProvider<bool>((Ref ref) {
      // Une tentative expiree qui finit enfin : l'ecran en echec se relit seul
      // (revue du 04/12, point 1b).
      void relire() => ref.invalidateSelf();
      PolicesLivres.recuperations.addListener(relire);
      ref.onDispose(() => PolicesLivres.recuperations.removeListener(relire));
      return ref.watch(policesLivresProvider).preparer(policesCoran);
    }, name: lectureFixe);

/// Vrai tant que les polices se preparent : premiere lecture, ou relance
/// (« Reessayer »). Sous Riverpod 3, une invalidation GARDE l'ancienne valeur
/// (`AsyncData(false)`) avec `isRefreshing` a vrai : tester `hasValue` seul
/// laissait l'ancienne phrase d'echec a l'ecran jusqu'a la borne de 90 s
/// (revue finale, 04/12, point 1). Une police deja prete (`true`) ne repasse
/// pas par l'attente : la page ne clignote pas.
bool policeEnLecture(AsyncValue<bool> police) =>
    (!police.hasValue && !police.hasError) ||
    (police.isRefreshing && police.value != true);

/// Un verset a rendre en texte continu : sa reference et son texte.
class VersetTexte {
  /// Cree un verset.
  const VersetTexte({
    required this.sourate,
    required this.numero,
    required this.texte,
  });

  /// La sourate.
  final int sourate;

  /// Le rang du verset.
  final int numero;

  /// Le texte.
  final String texte;

  /// La reference courte, « 17:105 ».
  String get reference => '$sourate:$numero';
}

/// Les versets de la page, **texte KFGQPC** : ceux des lignes de l'edition,
/// recomposes verset par verset (un verset coupe sur deux lignes se recolle
/// par une espace). A rendre avec UthmanicHafs, et seulement avec elle.
List<VersetTexte> versetsKfgqpc(PageMushafVM vue) {
  final List<String> ordre = <String>[];
  final Map<String, StringBuffer> textes = <String, StringBuffer>{};
  final Map<String, (int, int)> refs = <String, (int, int)>{};
  for (final SectionLigne ligne in vue.lignes) {
    if (ligne.type != TypeLigneMushaf.texte) continue;
    for (final SegmentVersetLigne segment in ligne.segments) {
      final String cle = '${segment.sourate}:${segment.ayah}';
      if (!textes.containsKey(cle)) {
        ordre.add(cle);
        textes[cle] = StringBuffer();
        refs[cle] = (segment.sourate, segment.ayah);
      } else {
        textes[cle]!.write(' ');
      }
      textes[cle]!.write(segment.texte);
    }
  }
  return <VersetTexte>[
    for (final String cle in ordre)
      VersetTexte(
        sourate: refs[cle]!.$1,
        numero: refs[cle]!.$2,
        texte: textes[cle].toString(),
      ),
  ];
}

/// Les versets de la page, **texte Tanzil simple** (le corpus de la base). A
/// rendre en police arabe de l'application, jamais en UthmanicHafs.
List<VersetTexte> versetsTanzil(PageMushafVM vue) => <VersetTexte>[
  for (final VersetCoran v in vue.versets)
    VersetTexte(sourate: v.sourateNumero, numero: v.numero, texte: v.texte),
];
