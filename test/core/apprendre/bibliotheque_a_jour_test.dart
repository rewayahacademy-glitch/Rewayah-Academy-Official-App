// L'appareil d'un enfant reste ouvert des jours (directeur, 31/12/2026) : sa
// Bibliotheque se relit au retour, et n'est jamais celle de l'enfant d'avant.
// La liste etait lue une seule fois par ouverture de l'application.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/apprendre/document_planche.dart';
import 'package:rewayah_academy/core/apprendre/documents_apprendre.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/fraicheur/relecture_page.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/catalogue_local.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/donnees_catalogue.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/library_resource.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/port_catalogue.dart';

import '../../router/support_routeur.dart';
import '../../teaching_core/b/faux/faux_ports_b.dart' show FauxCacheMedia;

LibraryResource _livre(int n) => LibraryResource(
  id: 'livre-$n',
  title: 'Livre $n',
  shortTitle: 'Livre $n',
  resourceType: TypeRessource.lecon,
  language: 'fr',
  category: 'lecture',
  accessPolicy: PolitiqueAcces.inscrits,
  offlinePolicy: PolitiqueOffline.jamais,
  currentVersionId: 'v$n',
);

/// Le serveur : ce qu'il laisse voir en ce moment.
class _Serveur extends CatalogueLocal {
  List<LibraryResource> ouverts = <LibraryResource>[_livre(1)];

  @override
  Future<List<LibraryResource>> tous({FiltreCatalogue? filtre}) async =>
      ouverts;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Serveur serveur;
  late SourcePilotee source;
  late ProviderContainer c;

  setUp(() async {
    serveur = _Serveur();
    source = SourcePilotee(sessionActive(AppRole.student));
    c = ProviderContainer(
      overrides: <Override>[
        ...surchargesRouteur(source),
        portCatalogueProvider.overrideWithValue(serveur),
        depotOctetsProvider.overrideWithValue(FauxCacheMedia()),
      ],
    );
    addTearDown(c.dispose);
    addTearDown(source.fermer);
    c.listen(sessionProvider, (SessionState? _, SessionState _) {});
    await pumpEventQueue();
  });

  void ouvrirLesDeuxListes() {
    c
      ..listen(
        documentsApprendreProvider,
        (AsyncValue<List<DocumentPlanche>>? _, AsyncValue<Object?> _) {},
      )
      ..listen(
        donneesCatalogueProvider(null),
        (AsyncValue<DonneesCatalogue>? _, AsyncValue<Object?> _) {},
      );
  }

  Future<List<String>> chezLEleve() async => <String>[
    for (final DocumentPlanche d in await c.read(
      documentsApprendreProvider.future,
    ))
      if (d.id != idDocumentCoran) d.id,
  ];

  Future<List<String>> chezLaFamille() async => <String>[
    for (final LibraryResource r in (await c.read(
      donneesCatalogueProvider(null).future,
    )).tous)
      r.id,
  ];

  test('un livre ouvert depuis se voit au retour dans l application', () async {
    ouvrirLesDeuxListes();
    expect(await chezLEleve(), <String>['livre-1']);
    expect(await chezLaFamille(), <String>['livre-1']);
    serveur.ouverts = <LibraryResource>[_livre(1), _livre(2)];
    c.read(relectureGeneraleProvider)();
    expect(await chezLEleve(), <String>['livre-1', 'livre-2']);
    expect(await chezLaFamille(), <String>['livre-1', 'livre-2']);
  });

  test('la relecture garde la liste a l ecran', () async {
    ouvrirLesDeuxListes();
    await chezLEleve();
    c.read(relectureGeneraleProvider)();
    expect(c.read(documentsApprendreProvider).hasValue, isTrue);
  });

  test('un autre eleve sur la meme tablette lit sa propre liste', () async {
    ouvrirLesDeuxListes();
    expect(await chezLEleve(), <String>['livre-1']);
    expect(await chezLaFamille(), <String>['livre-1']);
    serveur.ouverts = <LibraryResource>[_livre(3)];
    source.emettre(
      sessionActive(AppRole.student).copyWith(profileId: 'p-autre'),
    );
    await pumpEventQueue();
    expect(await chezLEleve(), <String>['livre-3']);
    expect(await chezLaFamille(), <String>['livre-3']);
  });
}
