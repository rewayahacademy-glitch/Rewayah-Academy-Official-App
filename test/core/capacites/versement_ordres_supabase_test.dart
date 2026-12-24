// L'adaptateur des versements un par un, face aux vraies reponses du serveur.

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/capacite_indisponible.dart';
import 'package:rewayah_academy/core/capacites/port_versement_ordres.dart';
import 'package:rewayah_academy/core/capacites/versement_ordres_supabase.dart';
import 'package:rewayah_academy/core/finance/montant.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../support/versements/reponses_serveur.dart';

/// Un port qui rend la reponse [cle] et garde l'appel recu.
(VersementOrdresSupabase, List<(String, Map<String, dynamic>?)>) _port(
  String cle,
) {
  final List<(String, Map<String, dynamic>?)> appels =
      <(String, Map<String, dynamic>?)>[];
  return (
    VersementOrdresSupabase.avecAppel((
      String f,
      Map<String, dynamic>? p,
    ) async {
      appels.add((f, p));
      return reponsesVersements[cle];
    }),
    appels,
  );
}

VersementOrdresSupabase _refuse(String message, String? code) =>
    VersementOrdresSupabase.avecAppel(
      (String _, Map<String, dynamic>? _) async =>
          throw PostgrestException(message: message, code: code),
    );

Matcher _refus(String cle) => throwsA(
  isA<RefusVersement>().having((RefusVersement r) => r.cle, 'cle', cle),
);

void main() {
  test('rien d\'allume : aucune voie, et la raison', () async {
    final (VersementOrdresSupabase port, List<Object?> appels) = _port(
      'tableau eteint',
    );
    final TableauVersements vu = await port.tableau();
    expect(vu.voies, isEmpty);
    expect(vu.refus, 'versement_voie_eteinte');
    expect(vu.ordres, isEmpty);
    expect(vu.personnes, isEmpty);
    expect(appels, hasLength(1));
  });

  test('le tableau d\'un mois : ordres, personnes, et voie par voie', () async {
    final (
      VersementOrdresSupabase port,
      List<(String, Map<String, dynamic>?)> appels,
    ) = _port(
      'tableau du mois',
    );
    final TableauVersements vu = await port.tableau(mois: DateTime(2026, 10));
    expect(appels.single.$1, 'versement_tableau_direction');
    expect(appels.single.$2, <String, Object?>{'p_mois': '2026-10-01'});
    expect(vu.voies, <VoieVersement>[
      VoieVersement.wise,
      VoieVersement.stripe,
      VoieVersement.verto,
      VoieVersement.payoneer,
    ]);
    expect(vu.refus, isNull);
    expect(
      vu.ordres.map((OrdreVersement o) => o.etat).toSet(),
      <EtatOrdreVersement>{
        EtatOrdreVersement.annule,
        EtatOrdreVersement.refuse,
        EtatOrdreVersement.retourne,
        EtatOrdreVersement.aValider,
      },
    );
    PersonneAVerser personne(String nom) =>
        vu.personnes.singleWhere((PersonneAVerser p) => p.nom == nom);
    // Deja dans un fichier Wise : les autres voies demandent d'ecrire pourquoi.
    final PersonneAVerser mariam = personne('Mariam Essai');
    expect(mariam.reste, const Montant(9000, 'USD'));
    expect(mariam.fichierWiseLe, isNotNull);
    expect(mariam.demandeUnMotif(VoieVersement.stripe), isTrue);
    expect(mariam.demandeUnMotif(VoieVersement.wise), isFalse);
    expect(mariam.voiesPossibles, contains(VoieVersement.stripe));
    // Aucun compte bancaire : seul Stripe peut la payer.
    final PersonneAVerser rokia = personne('Rokia Essai');
    expect(rokia.voiesPossibles, <VoieVersement>[VoieVersement.stripe]);
    expect(rokia.refus[VoieVersement.verto], 'versement_beneficiaire_absent');
    // Un ordre deja en cours : aucune voie.
    expect(personne('Fatou Essai').voiesPossibles, isEmpty);
  });

  test(
    'la chaine : preparer, commencer, noter l\'envoi, noter le retour',
    () async {
      final (
        VersementOrdresSupabase preparer,
        List<(String, Map<String, dynamic>?)> a1,
      ) = _port(
        'prepare',
      );
      final OrdreVersement o = await preparer.preparer(
        enseignantId: 'e1',
        mois: DateTime(2026, 10),
        voie: VoieVersement.verto,
        cle: 'c1',
        motif: 'À sa demande',
      );
      expect(a1.single.$1, 'versement_ordre_preparer');
      expect(a1.single.$2, <String, Object?>{
        'p_enseignant': 'e1',
        'p_mois': '2026-10-01',
        'p_voie': 'verto',
        'p_cle': 'c1',
        'p_motif_autre_voie': 'À sa demande',
      });
      expect(o.etat, EtatOrdreVersement.aValider);
      expect(o.enCours, isTrue);
      expect(o.prepare.par, 'Karima Essai');
      expect(o.motifAutreVoie, 'À sa demande');
      expect(o.numeroMasque, '••••1234');
      expect(o.titulaire, 'Fatou Essai');
      expect(o.decide, isNull);
      expect(o.commenceParMoi, isFalse);

      final (
        VersementOrdresSupabase commencer,
        List<(String, Map<String, dynamic>?)> a2,
      ) = _port(
        'commence',
      );
      final (OrdreVersement pris, CompteAPayer compte) = await commencer
          .commencer('o1');
      expect(a2.single.$1, 'versement_ordre_commencer');
      expect(a2.single.$2, <String, Object?>{
        'p_ordre': 'o1',
        'p_reprendre': false,
      });
      expect(pris.etat, EtatOrdreVersement.aConfirmer);
      expect(pris.decide?.par, 'Aicha Essai');
      expect(pris.commence?.par, 'Karima Essai');
      expect(pris.commenceParMoi, isTrue);
      expect(compte.libelle, 'Rewayah paie 2026-10');
      expect(compte.numeroCompte, '0000911234');
      expect(compte.swift, 'ABCDSNDA');
      expect(compte.iban, isNull);
      await commencer.commencer('o1', reprendre: true);
      expect(a2.last.$2, <String, Object?>{
        'p_ordre': 'o1',
        'p_reprendre': true,
      });

      final (
        VersementOrdresSupabase noter,
        List<(String, Map<String, dynamic>?)> a3,
      ) = _port(
        'parti',
      );
      final OrdreVersement parti = await noter.noterEnvoi(
        ordreId: 'o1',
        verseLe: DateTime(2026, 12, 24),
        reference: 'VRT-2026-001',
        cle: 'c2',
      );
      expect(a3.single.$1, 'versement_ordre_noter_envoi');
      expect(a3.single.$2, <String, Object?>{
        'p_ordre': 'o1',
        'p_verse_le': '2026-12-24',
        'p_reference': 'VRT-2026-001',
        'p_cle': 'c2',
      });
      expect(parti.etat, EtatOrdreVersement.parti);
      expect(parti.enCours, isFalse);
      expect(parti.verseLe, DateTime(2026, 12, 24));
      expect(parti.reference, 'VRT-2026-001');
      expect(parti.note?.par, 'Karima Essai');

      final (
        VersementOrdresSupabase retour,
        List<(String, Map<String, dynamic>?)> a4,
      ) = _port(
        'retourne',
      );
      final OrdreVersement revenu = await retour.noterRetour(
        ordreId: 'o1',
        motif: 'Compte fermé',
      );
      expect(a4.single.$1, 'versement_ordre_noter_retour');
      expect(a4.single.$2, <String, Object?>{
        'p_ordre': 'o1',
        'p_motif': 'Compte fermé',
      });
      expect(revenu.etat, EtatOrdreVersement.retourne);
      expect(revenu.retour?.par, 'Khadija Essai');
      expect(revenu.retour?.motif, 'Compte fermé');
    },
  );

  test('un nouvel ordre rappelle le premier virement, revenu', () async {
    final (VersementOrdresSupabase port, _) = _port('second ordre');
    final OrdreVersement o = await port.preparer(
      enseignantId: 'e1',
      mois: DateTime(2026, 10),
      voie: VoieVersement.payoneer,
      cle: 'c3',
    );
    expect(o.precedent?.revenu, isTrue);
    expect(o.precedent?.voie, VoieVersement.verto);
    expect(o.precedent?.montant, const Montant(12000, 'USD'));
    expect(o.precedent?.etape.par, 'Khadija Essai');
    expect(o.precedent?.etape.motif, 'Compte fermé');
    // Commence puis annule : l'argent n'est pas forcement revenu.
    final Map<String, dynamic> j =
        reponsesVersements['second ordre'] as Map<String, dynamic>;
    final Map<String, dynamic> premier = j['precedent'] as Map<String, dynamic>;
    final OrdreVersement apresAnnulation = ordreVersementJson(<String, dynamic>{
      ...j,
      'precedent': <String, dynamic>{...premier, 'etat': 'annule'},
    });
    expect(apresAnnulation.precedent?.revenu, isFalse);
  });

  test('annule et refuse disent qui et pourquoi', () async {
    final (
      VersementOrdresSupabase port,
      List<(String, Map<String, dynamic>?)> appels,
    ) = _port(
      'annule',
    );
    final OrdreVersement annule = await port.annuler(
      ordreId: 'o2',
      motif: 'Doublon',
    );
    expect(appels.single.$1, 'versement_ordre_annuler');
    expect(appels.single.$2, <String, Object?>{
      'p_ordre': 'o2',
      'p_motif': 'Doublon',
    });
    expect(annule.annule?.par, 'Karima Essai');
    expect(annule.annule?.motif, 'Doublon');
    final OrdreVersement refuse = ordreVersementJson(
      reponsesVersements['refuse'],
    );
    expect(refuse.etat, EtatOrdreVersement.refuse);
    expect(refuse.decide?.par, 'Aicha Essai');
    expect(refuse.decide?.motif, 'Mauvais mois');
  });

  test('un etat ou une voie inconnus se lisent sans casser la liste', () {
    final Map<String, dynamic> neuf = <String, dynamic>{
      ...reponsesVersements['prepare'] as Map<String, dynamic>,
      'etat': 'en_verification',
      'voie': 'autre',
    };
    final OrdreVersement o = ordreVersementJson(neuf);
    expect(o.etat, EtatOrdreVersement.inconnu);
    expect(o.voie, isNull);
  });

  test('un refus du serveur garde sa cle ; rien n\'a change', () async {
    await expectLater(
      _refuse('versement_plafond_jour', '22023').commencer('o1'),
      _refus('versement_plafond_jour'),
    );
    await expectLater(
      _refuse(
        'reserve a la direction et a la comptabilite, en double verification',
        '42501',
      ).commencer('o1'),
      _refus(RefusVersement.doubleVerification),
    );
    await expectLater(
      _refuse('reserve a la direction et a la comptabilite', '42501').tableau(),
      _refus(RefusVersement.nonAutorise),
    );
    await expectLater(
      _refuse(
        'ordre de versement introuvable',
        'P0002',
      ).annuler(ordreId: 'o', motif: 'x'),
      _refus(RefusVersement.introuvable),
    );
    await expectLater(
      _refuse('deadlock detected', '40P01').commencer('o1'),
      _refus(RefusVersement.general),
    );
  });

  test(
    'une passerelle en panne n\'est pas un refus : on ne sait pas',
    () async {
      await expectLater(
        _refuse('Bad Gateway', '502').noterEnvoi(
          ordreId: 'o1',
          verseLe: DateTime(2026, 12, 24),
          reference: 'x',
          cle: 'c',
        ),
        throwsA(isA<PostgrestException>()),
      );
    },
  );

  test('fonction absente : capacite indisponible', () async {
    await expectLater(
      _refuse('absente', 'PGRST202').tableau(),
      throwsA(isA<CapaciteIndisponible>()),
    );
  });
}
