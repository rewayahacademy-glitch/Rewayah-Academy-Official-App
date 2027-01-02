// « Votre enseignant » (famille) et « Votre nouvel eleve » (enseignant), lus
// avec les seules lectures de leur espace. Donnees fictives.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/enseignant/modeles_enseignant.dart';
import 'package:rewayah_academy/core/enseignant/service_enseignant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/planning/service_planning.dart';
import 'package:rewayah_academy/core/tc_horloge/fuseaux_interlocuteurs.dart';
import 'package:rewayah_academy/core/tc_horloge/mon_horloge.dart';
import 'package:rewayah_academy/core/tc_horloge/port_interlocuteurs.dart';
import 'package:rewayah_academy/features/fiches_personnes/lecture_fiches.dart';
import 'package:rewayah_academy/features/fiches_personnes/modele_fiche.dart';

import '../semaine/jeu_semaine.dart';

class _Lieux implements PortInterlocuteurs {
  _Lieux(this.familles);

  final List<FamillesDuFuseau> familles;

  @override
  Future<InterlocuteursClasse?> lire(String groupeId) async =>
      InterlocuteursClasse(
        maintenantServeur: maintenantSemaine,
        familles: familles,
      );
}

final DateTime _debut = DateTime.utc(2027, 1, 8, 17);

Future<WidgetRef> _ref(WidgetTester tester, List<Override> s) async {
  late WidgetRef lu;
  await tester.pumpWidget(
    ProviderScope(
      overrides: s,
      child: Consumer(
        builder: (BuildContext _, WidgetRef ref, Widget? _) {
          lu = ref;
          return const SizedBox.shrink();
        },
      ),
    ),
  );
  return lu;
}

String _tout(FichePersonne f) => <String?>[
  f.nom,
  f.etiquette,
  f.titreCours,
  for (final BlocFaits b in <BlocFaits>[...f.blocs, ?f.suivi]) ...<String>[
    b.titre,
    for (final (String cle, String v) in b.lignes) '$cle $v',
  ],
  for (final CarteCours c in f.cours)
    '${c.jour} ${c.heure} ${c.lieu} ${c.autreHeure} ${c.autreLieu}',
].join('\n');

void main() {
  setUp(() => poserMonHorlogePourTest(horloge(paris)));
  tearDown(() => poserMonHorlogePourTest(null));

  testWidgets('votre enseignant : les creneaux chez la famille, avec les '
      'villes, sans contact ni argent', (WidgetTester tester) async {
    final WidgetRef ref = await _ref(tester, const <Override>[]);
    final FichePersonne f = (await lireVotreEnseignantFamille(
      ref,
      prenomEleve: 'Mariam',
      enseignantId: 'ens-Omar',
      prenomEnseignant: 'Omar',
      zoneEnseignant: mecque,
      // Deux semaines du meme creneau : une seule carte.
      seances: <Seance>[
        for (int s = 0; s < 2; s++)
          seance(
            's$s',
            'g',
            _debut.add(Duration(days: 7 * s)),
            eleveId: 'e',
            prenom: 'Mariam',
          ),
      ],
      maintenant: maintenantSemaine,
    ))();
    expect(f.cours, hasLength(1));
    expect(f.nom, 'Omar');
    final String tout = _tout(f);
    expect(f.cours.single.lieu, contains('Paris'));
    expect(f.cours.single.autreLieu, contains('Omar'));
    expect(f.cours.single.autreLieu, contains('Mecque'));
    expect(tout, isNot(contains('€')));
    expect(tout, isNot(contains(r'$')));
    expect(tout, isNot(contains('@')));
  });

  testWidgets('nouvel eleve : une seule ville de familles ecrit son heure, '
      'deux n en ecrivent aucune', (WidgetTester tester) async {
    for (final (List<FamillesDuFuseau> familles, bool attendue)
        in <(List<FamillesDuFuseau>, bool)>[
          (
            <FamillesDuFuseau>[
              const FamillesDuFuseau(fuseau: londres, familles: 1),
            ],
            true,
          ),
          (
            <FamillesDuFuseau>[
              const FamillesDuFuseau(fuseau: londres, familles: 1),
              const FamillesDuFuseau(fuseau: montreal, familles: 1),
            ],
            false,
          ),
        ]) {
      final WidgetRef ref = await _ref(tester, <Override>[
        seancesEnseignantProvider.overrideWith(
          (Ref r) async => <SeanceEnseignant>[
            cours('s', 'g', _debut),
            cours('autre', 'h', _debut),
          ],
        ),
        portInterlocuteursProvider.overrideWithValue(_Lieux(familles)),
      ]);
      final FichePersonne f = (await lireVotreNouvelEleveEnseignant(
        ref,
        eleveId: 'e',
        prenom: 'Adam',
        groupeId: 'g',
        classe: 'Al-Fajr',
        maintenant: maintenantSemaine,
        reprise: 'Page 3',
      ))();
      expect(f.cours, hasLength(1));
      expect(f.cours.single.lieu, contains('Paris'));
      expect(f.cours.single.autreHeure != null, attendue);
      expect(_tout(f), contains(t.papiers.fiche.nouvelEleve));
    }
  });

  testWidgets('nouvel eleve d une classe sans seance : refus nomme', (
    WidgetTester tester,
  ) async {
    final WidgetRef ref = await _ref(tester, <Override>[
      seancesEnseignantProvider.overrideWith(
        (Ref r) async => <SeanceEnseignant>[],
      ),
    ]);
    await expectLater(
      lireVotreNouvelEleveEnseignant(
        ref,
        eleveId: 'e',
        prenom: 'Adam',
        groupeId: 'g',
        classe: 'Al-Fajr',
        maintenant: maintenantSemaine,
      ),
      throwsA(isA<RefusImpression>().having((r) => r.nom, 'nom', 'Adam')),
    );
  });
}
