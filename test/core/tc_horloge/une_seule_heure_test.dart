// UNE SEULE HEURE POUR TOUS (26/12/2026) : appareil a Montreal, ville Paris. Le
// parent lisait « Dans 11 h 20 », l'enfant « demain », et l'enseignant « Chez
// vous 12:00 Paris » avec « Demain à 06:00 ». La regle des trois cas
// (`mon_horloge.dart`) vaut pour l'heure rendue par le serveur aussi : l'appareil
// ailleurs que la ville montre l'heure de l'appareil, partout, et le dit.
//
// Les attendus se calculent sur le fuseau de la machine : le resultat ne depend
// pas de l'endroit ou le test tourne.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/seance_famille/seance_famille.dart';
import 'package:rewayah_academy/core/tc_groupe/libelles_tc_groupe.dart';
import 'package:rewayah_academy/core/tc_horloge/fuseaux_interlocuteurs.dart';
import 'package:rewayah_academy/core/tc_horloge/heure_double.dart';
import 'package:rewayah_academy/core/tc_horloge/horloge_supabase.dart';
import 'package:rewayah_academy/core/tc_horloge/mon_horloge.dart';
import 'package:rewayah_academy/core/tc_horloge/port_interlocuteurs.dart';
import 'package:rewayah_academy/core/tc_horloge/session_clock_vm.dart';
import 'package:rewayah_academy/features/accueil_famille/bloc_seance.dart';

import '../../support/harnais.dart';

/// Demain a 06:00 sur l'appareil ; il est 18:40.
final DateTime _debut = DateTime(2026, 11, 18, 6);
final DateTime _maintenant = DateTime(2026, 11, 17, 18, 40);

/// La ville est six heures devant l'appareil : le cours y est a 12:00, et il y
/// est deja le jour du cours.
final Duration _ville = _debut.timeZoneOffset + const Duration(hours: 6);

Map<String, Object?> _fuseau(String nom, Duration decalage) =>
    <String, Object?>{
      'fuseau': nom,
      'decalage_secondes': decalage.inSeconds,
      'prochain_changement': null,
    };

void _poser({bool? lieuChoisi = true, Duration? ville}) =>
    poserMonHorlogePourTest(
      MonHorloge.lire(<String, Object?>{
        'maintenant': _maintenant.toUtc().toIso8601String(),
        'moi': _fuseau('Europe/Paris', ville ?? _ville),
        'academie': _fuseau('Asia/Riyadh', const Duration(hours: 3)),
        'lieu_choisi': ?lieuChoisi,
      }),
    );

/// Ce que `horloge_seance` rend : l'heure de la ville.
SessionClockVM _horloge() => horlogeDepuisLigne(<String, dynamic>{
  'session_id': 's1',
  'debut_utc': _debut.toUtc().toIso8601String(),
  'fin_prevue_utc': _debut
      .toUtc()
      .add(const Duration(minutes: 45))
      .toIso8601String(),
  'maintenant_utc': _maintenant.toUtc().toIso8601String(),
  'fenetre_minutes': 20,
  'grace_minutes': 30,
  'tz_utilisateur': 'Europe/Paris',
  'heure_utilisateur': '12:00',
  'jour_iso_utilisateur': 3,
  'date_utilisateur': '2026-11-18',
  'tz_groupe': 'Asia/Riyadh',
  'heure_groupe': '14:00',
  'jour_iso_groupe': 3,
  'date_groupe': '2026-11-18',
});

SeanceFamille _seance(SessionClockVM h) => SeanceFamille(
  seanceId: 's1',
  eleveId: 'e1',
  groupeId: 'g1',
  debutUtc: h.debutUtc,
  finPrevueUtc: h.finPrevueUtc,
  enseignant: const EnseignantSeance(prenom: 'Karim'),
  statutServeur: null,
  fenetre: FenetreSeance(
    debutUtc: h.debutUtc,
    finPrevueUtc: h.finPrevueUtc,
    fenetreAcces: h.fenetreAcces,
    graceApresFin: h.graceApresFin,
  ),
  heureFoyer: h.horlogeUtilisateur,
  heureGroupe: h.horlogeContrepartie,
);

Future<void> _heureDouble(WidgetTester tester, SessionClockVM h) async {
  await tester.pumpWidget(
    hote(
      Scaffold(
        body: HeureDouble(
          groupeId: 'g1',
          instantUtc: h.debutUtc,
          moi: h.horlogeUtilisateur,
          classe: h.horlogeContrepartie,
        ),
      ),
      surcharges: <Override>[
        interlocuteursClasseProvider.overrideWith(
          (Ref _, String _) async => InterlocuteursClasse(
            maintenantServeur: _maintenant.toUtc(),
            moi: FuseauVu.lire(_fuseau('Europe/Paris', _ville)),
            familles: <FamillesDuFuseau>[
              FamillesDuFuseau(
                familles: 2,
                fuseau: FuseauVu.lire(_fuseau('Europe/Paris', _ville)),
              ),
            ],
          ),
        ),
      ],
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => LocaleSettings.setLocale(AppLocale.fr));
  tearDown(() => poserMonHorlogePourTest(null));

  test('appareil ailleurs : la famille, la classe et la personne lisent la '
      'meme heure, et le meme jour', () {
    _poser();
    final SessionClockVM h = _horloge();
    expect(h.horlogeUtilisateur.heureLocaleRendue, '06:00');
    expect(h.horlogeUtilisateur.dateLocaleRendue, dateDeLAppareil(_debut));
    expect(heureChezMoi(h.debutUtc), '06:00');

    final AffichageSeance a = AffichageSeance.depuis(
      _seance(h),
      maintenantServeurUtc: _maintenant.toUtc(),
    );
    expect(a.heure, '06:00');
    expect(a.ville, isNull);
    expect(a.fuseau, t.tuteur.accueil.heureAppareil);
    // Le parent dit « Demain à 06:00 », comme l'enseignant et l'enfant.
    final String demain = LibellesGroupe.textesClasse.demain('06:00');
    expect(a.ligneEtat, contains(demain));
    expect(
      LibellesGroupe.compteARebours(
        h.restant!,
        debut: chezMoi(h.debutUtc),
        maintenant: chezMoi(_maintenant),
        heureRendue: h.horlogeUtilisateur.heureLocaleRendue,
      ),
      demain,
    );
  });

  test('appareil d accord avec la ville : l heure du serveur, dans sa ville, '
      'et une lecture ancienne la garde aussi', () {
    _poser(ville: _debut.timeZoneOffset);
    expect(_horloge().horlogeUtilisateur.libelleVille, 'Paris');
    expect(_horloge().horlogeUtilisateur.heureLocaleRendue, '12:00');
    _poser(lieuChoisi: null);
    expect(_horloge().horlogeUtilisateur.heureLocaleRendue, '12:00');
    poserMonHorlogePourTest(null);
    expect(_horloge().horlogeUtilisateur.heureLocaleRendue, '12:00');
  });

  test(
    'l horloge derivee plus tard garde l heure du serveur sous la regle',
    () {
      _poser();
      final SessionClockVM plusTard = _horloge().aLInstant(_debut.toUtc());
      expect(plusTard.horlogeUtilisateur.heureLocaleRendue, '06:00');
      // La personne corrige sa ville : la meme horloge suit, sans relire.
      _poser(ville: _debut.timeZoneOffset);
      expect(plusTard.horlogeUtilisateur.heureLocaleRendue, '12:00');
    },
  );

  testWidgets('l enseignant : « Heure de cet appareil 06:00 », jamais « 12:00 '
      'Paris » sous « Chez vous » ; les familles de Paris gardent la leur', (
    WidgetTester tester,
  ) async {
    _poser();
    await _heureDouble(tester, _horloge());
    expect(find.text(t.tc.groupe.horloges.chezVous), findsNothing);
    expect(find.textContaining('06:00'), findsOneWidget);
    expect(find.textContaining(t.tuteur.accueil.heureAppareil), findsOneWidget);
    expect(find.textContaining('12:00'), findsOneWidget);
    expect(
      find.textContaining(t.tc.groupe.horloges.familles(n: 2)),
      findsOneWidget,
    );
  });
}
