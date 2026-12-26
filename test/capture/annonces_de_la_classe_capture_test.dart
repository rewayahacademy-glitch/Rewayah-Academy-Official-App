// La page d'une Classe, cote enseignant, avec le VRAI lecteur des annonces et
// un faux serveur qui tient trois annonces de toute l'academie : aucune ne s'y
// montre, et « Ressources recentes » ne parait pas sans contenu (directeur,
// 24/12/2026). Noms et textes inventes. L'image s'ecrit avec CAPTURE_DIR.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/service_groupes.dart'
    show TypePublicGroupe;
import 'package:rewayah_academy/core/communications/libelles_communication_slang.dart';
import 'package:rewayah_academy/core/enseignant/modeles_enseignant.dart';
import 'package:rewayah_academy/core/enseignant/port_remplacements.dart';
import 'package:rewayah_academy/core/enseignant/service_enseignant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/planning/service_planning.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/tc_groupe/port_groupes.dart';
import 'package:rewayah_academy/core/tc_horloge/port_horloge_seance.dart';
import 'package:rewayah_academy/features/com_annonces/annonces_de_classe.dart';
import 'package:rewayah_academy/features/com_annonces/annonces_supabase.dart';
import 'package:rewayah_academy/features/com_annonces/carte_annonce_classe.dart';
import 'package:rewayah_academy/features/com_annonces/port_annonces.dart';
import 'package:rewayah_academy/features/fiche_groupe/fiche_groupe_page.dart';

import '../support/harnais.dart';
import '../teaching_core/a/faux/faux_groupes.dart' show PortHorlogeMuet;
import 'outil_capture.dart';

const String _classe = '66666666-6666-4666-8666-666666666661';

Map<String, dynamic> _annonce(int n, String titre, {bool generale = true}) =>
    <String, dynamic>{
      'id': '77777777-7777-4777-8777-77777777777$n',
      'titre': titre,
      'texte':
          'Un texte d exemple assez long pour occuper plusieurs lignes au '
          'telephone, comme une vraie annonce envoyee a tout le monde.',
      'publiee_le': '2026-11-2${n}T08:00:00Z',
      if (generale) 'portee': 'toutes',
      'classe': <String, dynamic>{'id': _classe, 'libelle': 'An-Nour'},
      'auteur': <String, dynamic>{
        'id': 'administration',
        'nature': 'equipe',
        'fonction': 'administration',
      },
      'lue': false,
    };

List<Override> _surcharges({
  List<Object> deLaClasse = const <Object>[],
}) => <Override>[
  serviceEnseignantProvider.overrideWithValue(
    FauxServiceEnseignant()
      ..groupesRendus = <GroupeEnseignant>[
        GroupeEnseignant(
          id: _classe,
          libelle: 'An-Nour',
          type: TypePublicGroupe.enfant,
          seuilMax: 5,
          creneau: const Creneau(jour: 3, heure: 17, fuseau: 'Europe/Paris'),
          nbMembres: 0,
          creeLe: DateTime.utc(2026, 10),
        ),
      ]
      ..membresRendus = <String, List<MembreSeance>>{_classe: <MembreSeance>[]},
  ),
  serviceReseauProvider.overrideWithValue(FauxServiceReseau()),
  groupeProvider(_classe).overrideWith((_) async => null),
  portHorlogeSeanceProvider.overrideWithValue(const PortHorlogeMuet()),
  offresCommunesProvider.overrideWith(
    (_) => Stream<List<OffreCommune>>.value(const <OffreCommune>[]),
  ),
  portAnnoncesProvider.overrideWithValue(
    AnnoncesSupabase(
      (String f, Map<String, dynamic> _) async => switch (f) {
        'com_annonces_classe_page' => <String, dynamic>{
          'lignes': deLaClasse,
          'total': deLaClasse.length,
          'suivant': null,
          'taille': 3,
          'peut_publier': true,
        },
        'com_annonces_academie' => <String, dynamic>{
          'annonces': <Object>[
            for (int n = 1; n <= 3; n++) _annonce(n, 'Annonce generale $n'),
          ],
        },
        _ => null,
      },
      libelles: const LibellesCommunicationSlang(),
    ),
  ),
];

void main() {
  setUpAll(chargerPolicesDuDepot);
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  Future<void> monter(WidgetTester tester, List<Override> surcharges) async {
    fixerVueCapture(tester, const Size(390, 1500), 2);
    await tester.pumpWidget(
      hoteCapture(
        const FicheGroupePage(groupeId: _classe),
        surcharges: surcharges,
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('sans annonce de la Classe : « Publier une annonce » seul', (
    WidgetTester tester,
  ) async {
    await monter(tester, _surcharges());
    if (dossierCapture != null) {
      await capturer(tester, 'page-de-la-classe');
    }
    expect(find.byType(CarteAnnonceClasse), findsNothing);
    expect(find.text(t.com.annonces.section), findsNothing);
    expect(find.byKey(AnnoncesDeClasse.clePublier), findsOneWidget);
    expect(find.text(t.enseignant.ficheGroupe.ressourcesTitre), findsNothing);
  });

  testWidgets('une annonce de la Classe : elle seule, avec son titre', (
    WidgetTester tester,
  ) async {
    await monter(
      tester,
      _surcharges(
        deLaClasse: <Object>[
          _annonce(4, 'Annonce de la classe', generale: false),
        ],
      ),
    );
    expect(find.byType(CarteAnnonceClasse), findsOneWidget);
    expect(find.text('Annonce de la classe'), findsOneWidget);
    expect(find.text(t.com.annonces.section), findsOneWidget);
    if (dossierCapture != null) {
      await capturer(tester, 'page-de-la-classe-avec-une-annonce');
    }
  });
}
