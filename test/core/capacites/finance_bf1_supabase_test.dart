// Les adaptateurs finance (revenus, mes finances, paiements du foyer). Decodage
// strict, erreurs serveur, fonction absente, hors ligne.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/capacite_indisponible.dart';
import 'package:rewayah_academy/core/capacites/mes_finances_supabase.dart';
import 'package:rewayah_academy/core/capacites/paiements_foyer_supabase.dart';
import 'package:rewayah_academy/core/capacites/port_paiements_foyer.dart';
import 'package:rewayah_academy/core/capacites/port_revenus_enseignant.dart';
import 'package:rewayah_academy/core/capacites/revenus_enseignant_supabase.dart';
import 'package:rewayah_academy/core/capacites/rpc_finance_supabase.dart';
import 'package:rewayah_academy/core/finance/finances_profil.dart';
import 'package:rewayah_academy/core/finance/montant.dart';
import 'package:rewayah_academy/core/finance/mouvements_profil.dart';
import 'package:rewayah_academy/core/gestion_eleves/page_curseur.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/features/foyer/fiche/finances_page.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Map<String, Object?> _m(int mineur, [String devise = 'USD']) =>
    <String, Object?>{'mineur': mineur, 'devise': devise};

final Map<String, Object?> _revenus = <String, Object?>{
  'debut': '2026-10-01',
  'fin': '2026-10-31',
  'devise': 'USD',
  'regle': <String, Object?>{'parElevePresent': true},
  'classes': <Object?>[
    <String, Object?>{
      'classeId': 'c2',
      'classe': 'Al-Fajr',
      'type': 'adultes',
      'minutesAssurees': 90,
      'capacite': 6,
      'tauxHoraireEffectif': _m(400),
      'montantEstime': _m(600),
      'enRemplacement': true,
    },
  ],
  'total': <String, Object?>{
    'minutesAssurees': 90,
    'capacite': 6,
    'tauxHoraireMoyen': _m(400),
  },
  'seances': <Object?>[
    <String, Object?>{
      'seanceId': 's1',
      'debut': '2026-10-12T15:00:00+00:00',
      'classeId': 'c2',
      'classe': 'Al-Fajr',
      'type': 'adultes',
      'enRemplacement': true,
      'minutes': 90,
      'attente': 'cahier',
      'montant': _m(236),
      'eleves': <Object?>[
        <String, Object?>{
          'eleveId': 'e1',
          'prenom': 'Aicha',
          'present': true,
          'montant': _m(236),
        },
        <String, Object?>{
          'eleveId': 'e2',
          'prenom': 'Zeynab',
          'present': false,
          'montant': _m(0),
        },
      ],
    },
    <String, Object?>{
      'seanceId': 's2',
      'debut': '2026-10-05T15:00:00+00:00',
      'classeId': 'c2',
      'classe': 'Al-Fajr',
      'type': 'adultes',
      'enRemplacement': true,
      'minutes': 0,
      'attente': 'direction',
      'montant': null,
      'eleves': <Object?>[
        <String, Object?>{
          'eleveId': 'e1',
          'prenom': 'Aicha',
          'present': true,
          'montant': null,
        },
      ],
    },
  ],
  'versement': <String, Object?>{'du': '2026-11-01', 'au': '2026-11-10'},
  'totalEstime': _m(600),
  'allocationInternet': null,
};

Map<String, Object?> _finance({String etat = 'manque'}) => <String, Object?>{
  'profilId': 'p1',
  'prenom': 'Yasmine',
  'cleAccent': 'p1',
  'estAdulte': false,
  'cleAvatar': null,
  'classe': 'An-Nour',
  'age': null,
  'etat': etat,
  'solde': _m(-700),
  'periode': null,
  'prochainDebit': null,
  'mensualite': _m(0),
  'lignesMensualite': <Object?>[],
  'essaisUtilises': null,
  'manque': _m(700),
  'finConservation': null,
};

/// Une page de 45 ecritures, telle que la base la rend.
Map<String, Object?> _page(List<Object?> lignes, {String? suivant}) =>
    <String, Object?>{
      'lignes': lignes,
      'total': 45,
      'suivant': suivant,
      'taille': 20,
    };

Map<String, Object?> _mouvement(
  String nature,
  int montant, [
  String s = 'enregistre',
]) => <String, Object?>{
  'id': '91',
  'date': '2026-10-17T10:00:00+00:00',
  'nature': nature,
  'montant': _m(montant),
  'statut': s,
  'periode': null,
  'recu': null,
};

/// Un faux appel : rend [reponses] par nom de fonction, note les parametres.
class _Faux {
  _Faux(this.reponses);
  final Map<String, Object? Function(Map<String, dynamic>?)> reponses;
  final List<(String, Map<String, dynamic>?)> appels =
      <(String, Map<String, dynamic>?)>[];

  Future<Object?> call(String f, Map<String, dynamic>? p) async {
    appels.add((f, p));
    final Object? Function(Map<String, dynamic>?)? r = reponses[f];
    if (r == null) throw StateError('appel inattendu: $f');
    return r(p);
  }
}

Future<Object?> _refus(String _, Map<String, dynamic>? _) async =>
    throw const PostgrestException(message: 'refus', code: '42501');
Future<Object?> _absente(String _, Map<String, dynamic>? _) async =>
    throw const PostgrestException(message: 'absente', code: 'PGRST202');
Future<Object?> _horsLigne(String _, Map<String, dynamic>? _) async =>
    throw const SocketException('reseau coupe');

void main() {
  group('RevenusEnseignantSupabase', () {
    test('decode la vue sans rien recalculer', () async {
      final _Faux faux = _Faux(
        <String, Object? Function(Map<String, dynamic>?)>{
          'mes_revenus_enseignant': (_) => _revenus,
        },
      );
      final RevenusEnseignant r = await RevenusEnseignantSupabase.avecAppel(
        faux.call,
      ).moisEnCours();
      expect(r.debut, DateTime(2026, 10));
      expect(r.fin, DateTime(2026, 10, 31));
      expect(r.classes.single.type, TypeClasseRevenus.adultes);
      expect(r.classes.single.enRemplacement, isTrue);
      expect(r.classes.single.montantEstime, const Montant(600, 'USD'));
      expect(r.total.tauxHoraireMoyen, const Montant(400, 'USD'));
      expect(r.allocationInternet, isNull);
      // Seance par seance, chaque eleve et sa part, lus tels quels ; le jour de
      // paie.
      expect(r.seances, hasLength(2));
      final RevenusSeance s1 = r.seances.first;
      expect(s1.attente, AttenteVersement.cahier);
      expect(s1.montant, const Montant(236, 'USD'));
      expect(s1.debut, DateTime.utc(2026, 10, 12, 15).toLocal());
      expect(s1.eleves.first.present, isTrue);
      expect(s1.eleves.first.montant, const Montant(236, 'USD'));
      expect(s1.eleves.last.present, isFalse);
      expect(s1.eleves.last.montant, const Montant(0, 'USD'));
      expect(r.seances.last.attente, AttenteVersement.direction);
      expect(r.seances.last.montant, isNull);
      expect(r.seances.last.eleves.single.montant, isNull);
      expect(r.versement!.du, DateTime(2026, 11));
      expect(r.versement!.au, DateTime(2026, 11, 10));
      // Une seconde lecture, celle des durees payees ; sans reponse pour elle,
      // les durees restent nulles (rien d'invente).
      expect(faux.appels.first.$1, 'mes_revenus_enseignant');
      expect(faux.appels.first.$2, <String, dynamic>{'p_mois': null});
      expect(faux.appels[1].$1, 'mes_durees_payees_enseignant');
      // Une troisieme lecture, celle des motifs de la paie ; sans reponse pour
      // elle, ni motif ni regle (rien d'invente).
      expect(faux.appels.last.$1, 'mes_motifs_paie_enseignant');
      expect(faux.appels, hasLength(3));
      expect(s1.minutesPayees, isNull);
      expect(s1.minutesConnectees, isNull);
      expect(s1.motifPaie, isNull);
      expect(r.regleAbsence, isNull);
    });

    test('REVENUS-DUREE-PAYEE : la duree payee et les minutes connectees '
        'sont lues du serveur, par seance', () async {
      final _Faux faux = _Faux(
        <String, Object? Function(Map<String, dynamic>?)>{
          'mes_revenus_enseignant': (_) => _revenus,
          'mes_durees_payees_enseignant': (_) => <Object?>[
            <String, Object?>{
              'seanceId': 's1',
              'minutesPayees': 60,
              'minutesConnectees': 55,
              'fenetreMinutes': 60,
            },
            <String, Object?>{
              'seanceId': 's2',
              'minutesPayees': null,
              'minutesConnectees': 12,
              'fenetreMinutes': 90,
            },
          ],
        },
      );
      final RevenusEnseignant r = await RevenusEnseignantSupabase.avecAppel(
        faux.call,
      ).duMois(DateTime(2026, 10, 17));
      expect(r.seances.first.minutesPayees, 60);
      expect(r.seances.first.minutesConnectees, 55);
      expect(r.seances.last.minutesPayees, isNull);
      expect(r.seances.last.minutesConnectees, 12);
      expect(faux.appels.last.$2, <String, dynamic>{'p_mois': '2026-10-01'});
    });

    test('REVENUS-DUREE-PAYEE : seancesSansDureePayee lu du serveur, nul '
        'avec un serveur plus ancien', () async {
      final _Faux faux = _Faux(
        <String, Object? Function(Map<String, dynamic>?)>{
          'mes_revenus_enseignant': (_) => <String, Object?>{
            ..._revenus,
            'seancesSansDureePayee': 2,
          },
        },
      );
      final RevenusEnseignant r = await RevenusEnseignantSupabase.avecAppel(
        faux.call,
      ).moisEnCours();
      expect(r.seancesSansDureePayee, 2);
      final RevenusEnseignant ancien = RevenusEnseignantSupabase.decoderRevenus(
        _revenus,
      );
      expect(ancien.seancesSansDureePayee, isNull);
    });

    test('REVENUS-DUREE-PAYEE : la lecture des durees absente ou en echec '
        'ne casse pas les revenus', () async {
      final RevenusEnseignant r = await RevenusEnseignantSupabase.avecAppel((
        String f,
        Map<String, dynamic>? p,
      ) async {
        if (f == 'mes_revenus_enseignant') return _revenus;
        throw const PostgrestException(message: 'absente', code: 'PGRST202');
      }).moisEnCours();
      expect(r.seances, hasLength(2));
      expect(
        r.seances.every((RevenusSeance s) => s.minutesPayees == null),
        isTrue,
      );
    });

    test('duMois envoie le premier jour du mois', () async {
      final _Faux faux = _Faux(
        <String, Object? Function(Map<String, dynamic>?)>{
          'mes_revenus_enseignant': (_) => _revenus,
        },
      );
      await RevenusEnseignantSupabase.avecAppel(faux.call)
          .duMois(DateTime(2026, 8, 17));
      expect(faux.appels.first.$2, <String, dynamic>{'p_mois': '2026-08-01'});
      expect(faux.appels.last.$2, <String, dynamic>{'p_mois': '2026-08-01'});
    });

    test('sans regle de remuneration : capacite indisponible', () async {
      final _Faux faux = _Faux(
        <String, Object? Function(Map<String, dynamic>?)>{
          'mes_revenus_enseignant': (_) => <String, Object?>{
            ..._revenus,
            'regle': null,
          },
        },
      );
      await expectLater(
        RevenusEnseignantSupabase.avecAppel(faux.call).moisEnCours(),
        throwsA(isA<CapaciteIndisponible>()),
      );
    });

    test('mois disponibles, dans l ordre rendu', () async {
      final _Faux faux = _Faux(
        <String, Object? Function(Map<String, dynamic>?)>{
          'mes_revenus_mois_disponibles': (_) => <Object?>[
            '2026-10-01',
            '2026-08-01',
          ],
        },
      );
      expect(
        await RevenusEnseignantSupabase.avecAppel(faux.call).moisDisponibles(),
        <DateTime>[DateTime(2026, 10), DateTime(2026, 8)],
      );
    });

    test('le releve reste indisponible, sans appel serveur', () async {
      final _Faux faux = _Faux(
        <String, Object? Function(Map<String, dynamic>?)>{},
      );
      await expectLater(
        RevenusEnseignantSupabase.avecAppel(faux.call).releve(),
        throwsA(isA<CapaciteIndisponible>()),
      );
      expect(faux.appels, isEmpty);
    });

    test('forme invalide : FormatException, jamais une valeur completee', () {
      expect(
        () => RevenusEnseignantSupabase.decoderRevenus(<String, Object?>{
          ..._revenus,
          'totalEstime': <String, Object?>{'mineur': 1.5, 'devise': 'USD'},
        }),
        throwsFormatException,
      );
      expect(
        () => RevenusEnseignantSupabase.decoderRevenus(<String, Object?>{
          ..._revenus,
          'classes': <Object?>[
            <String, Object?>{
              ...(_revenus['classes']! as List<Object?>).single!
                  as Map<String, Object?>,
              'type': 'inconnu',
            },
          ],
        }),
        throwsFormatException,
      );
    });

    test('refus, fonction absente et hors ligne', () async {
      await expectLater(
        RevenusEnseignantSupabase.avecAppel(_refus).moisEnCours(),
        throwsA(isA<PostgrestException>()),
      );
      await expectLater(
        RevenusEnseignantSupabase.avecAppel(_absente).moisEnCours(),
        throwsA(isA<CapaciteIndisponible>()),
      );
      await expectLater(
        RevenusEnseignantSupabase.avecAppel(_horsLigne).moisDisponibles(),
        throwsA(isA<SocketException>()),
      );
    });
  });

  group('lignes de la mensualite (FAC-E-01)', () {
    test('bourse et part de paiement d avance se lisent, chacune nommee', () {
      final FinancesProfil f = financesProfilJson(<String, Object?>{
        ..._finance(),
        'lignesMensualite': <Object?>[
          <String, Object?>{
            'nature': 'tarif',
            'montant': _m(6500),
            'rang': null,
          },
          <String, Object?>{
            'nature': 'remise_prepaiement',
            'montant': _m(-334),
            'rang': null,
          },
          <String, Object?>{
            'nature': 'bourse',
            'montant': _m(-1650),
            'rang': null,
          },
        ],
      });
      expect(
        f.lignesMensualite.map((LigneMensualite l) => l.nature),
        <NatureLigneMensualite>[
          NatureLigneMensualite.tarif,
          NatureLigneMensualite.remisePrepaiement,
          NatureLigneMensualite.bourse,
        ],
      );
      expect(
        libelleLigneMensualite(f.lignesMensualite[1], adulte: true),
        t.ficheEleve.finances.remisePrepaiement,
      );
      expect(
        libelleLigneMensualite(f.lignesMensualite[2], adulte: false),
        t.ficheEleve.finances.bourse,
      );
    });
  });

  group('MesFinancesSupabase', () {
    test('decode la finance du profil et ses mouvements', () async {
      final _Faux faux = _Faux(
        <String, Object? Function(Map<String, dynamic>?)>{
          'mes_finances_eleve': (_) => _finance(),
          'mes_mouvements_eleve_page': (_) => _page(<Object?>[
            _mouvement('recharge', 2000, 'en_confirmation'),
            _mouvement('avoir', 100),
          ], suivant: 'c2'),
        },
      );
      final MesFinancesSupabase port = MesFinancesSupabase.avecAppel(faux.call);
      final FinancesProfil? f = await port.finances();
      expect(f!.etat, EtatFinancier.manque);
      expect(f.solde, const Montant(-700, 'USD'));
      expect(f.manque, const Montant(700, 'USD'));
      expect(f.periode, isNull);
      expect(f.prochainDebit, isNull);
      expect(f.lignesMensualite, isEmpty);
      final PageCurseur<MouvementProfil> m = await port.mouvements();
      expect(m.lignes.first.statut, StatutMouvement.enConfirmation);
      expect(m.lignes.last.nature, NatureMouvement.avoir);
      expect((m.total, m.suivant, m.taille), (45, 'c2', 20));
      expect(faux.appels.last.$2, <String, dynamic>{'p_curseur': null});
      await port.mouvements(curseur: 'c2');
      expect(faux.appels.last.$2, <String, dynamic>{'p_curseur': 'c2'});
    });

    test('aucune finance encore rendue : null', () async {
      final _Faux faux = _Faux(
        <String, Object? Function(Map<String, dynamic>?)>{
          'mes_finances_eleve': (_) => null,
        },
      );
      expect(await MesFinancesSupabase.avecAppel(faux.call).finances(), isNull);
    });

    test('etat inconnu ou montant sans devise : FormatException', () {
      expect(
        () => financesProfilJson(_finance(etat: 'paye')),
        throwsFormatException,
      );
      expect(
        () => financesProfilJson(<String, Object?>{
          ..._finance(),
          'solde': <String, Object?>{'mineur': 1},
        }),
        throwsFormatException,
      );
    });

    test('chaque nature serveur a sa valeur, montant signe garde', () {
      final MouvementProfil r = mouvementProfilJson(
        _mouvement('remboursement', -1000),
      );
      expect(r.nature, NatureMouvement.remboursement);
      expect(r.montant, const Montant(-1000, 'USD'));
      expect(
        mouvementProfilJson(_mouvement('correction', -5)).nature,
        NatureMouvement.correction,
      );
      expect(
        mouvementProfilJson(_mouvement('debit', -1200)).nature,
        NatureMouvement.debitSeance,
      );
      expect(
        mouvementProfilJson(_mouvement('debit_periode', -1200)).nature,
        NatureMouvement.debitPeriode,
      );
      expect(
        () => mouvementProfilJson(_mouvement('payout', -1)),
        throwsFormatException,
      );
    });

    test('refus, fonction absente et hors ligne', () async {
      await expectLater(
        MesFinancesSupabase.avecAppel(_refus).finances(),
        throwsA(isA<PostgrestException>()),
      );
      await expectLater(
        MesFinancesSupabase.avecAppel(_absente).mouvements(),
        throwsA(isA<CapaciteIndisponible>()),
      );
      await expectLater(
        MesFinancesSupabase.avecAppel(_horsLigne).finances(),
        throwsA(isA<SocketException>()),
      );
    });
  });

  group('PaiementsFoyerSupabase', () {
    final Map<String, Object?> paiement = <String, Object?>{
      'id': '9100001',
      'montantMineur': 5000,
      'devise': 'USD',
      'statut': 'confirme',
      'date': '2026-10-17T10:00:00+00:00',
      'justificatifDisponible': false,
    };

    test('historique et detail', () async {
      final _Faux faux = _Faux(
        <String, Object? Function(Map<String, dynamic>?)>{
          'paiements_foyer': (Map<String, dynamic>? p) =>
              p!['p_id'] == 404 ? <Object?>[] : <Object?>[paiement],
          'paiements_foyer_page': (_) =>
              _page(<Object?>[paiement], suivant: 'c2'),
        },
      );
      final PaiementsFoyerSupabase port = PaiementsFoyerSupabase.avecAppel(
        faux.call,
      );
      final PageCurseur<PaiementFoyer> h = await port.historique();
      expect(h.lignes.single.montantMineur, 5000);
      expect(h.lignes.single.statutServeur, 'confirme');
      expect((h.total, h.suivant, h.taille), (45, 'c2', 20));
      expect(faux.appels.last.$2, <String, dynamic>{'p_curseur': null});
      await port.historique(curseur: 'c2');
      expect(faux.appels.last.$2, <String, dynamic>{'p_curseur': 'c2'});
      expect((await port.detail('9100001'))!.id, '9100001');
      expect(faux.appels.last.$2, <String, dynamic>{'p_id': 9100001});
      expect(await port.detail('404'), isNull);
      final int avant = faux.appels.length;
      expect(await port.detail('pas-un-id'), isNull);
      expect(faux.appels.length, avant);
    });

    for (final (String nom, Object? reponse) in <(String, Object?)>[
      (
        'statut inconnu',
        _page(<Object?>[
          <String, Object?>{...paiement, 'statut': 'paye'},
        ]),
      ),
      ('sans lignes', <String, Object?>{'total': 1, 'taille': 20}),
      ('sans total', <String, Object?>{'lignes': <Object?>[], 'taille': 20}),
      ('l ancienne liste', <Object?>[paiement]),
    ]) {
      test('$nom : FormatException, jamais une page vide', () async {
        await expectLater(
          PaiementsFoyerSupabase.avecAppel(
            (String _, Map<String, dynamic>? _) async => reponse,
          ).historique(),
          throwsFormatException,
        );
      });
    }

    test('finances du foyer : synthese et profils rendus', () async {
      final _Faux faux = _Faux(
        <String, Object? Function(Map<String, dynamic>?)>{
          'finances_foyer': (_) => <String, Object?>{
            'synthese': <String, Object?>{
              'totalSoldes': _m(2600),
              'aPayerCeMois': _m(700),
              'profilsFinances': 1,
              'profils': 3,
              'paiementsDuMois': 2,
            },
            'profils': <Object?>[_finance(), _finance(etat: 'finance')],
          },
        },
      );
      final FinancesFoyer f = await PaiementsFoyerSupabase.avecAppel(faux.call)
          .finances();
      expect(f.synthese.totalSoldes, const Montant(2600, 'USD'));
      expect(f.synthese.profils, 3);
      expect(f.profils.map((FinancesProfil p) => p.etat), <EtatFinancier>[
        EtatFinancier.manque,
        EtatFinancier.finance,
      ]);
    });

    test('foyer sans portefeuille et soldes rediges : indisponibles', () async {
      final _Faux faux = _Faux(
        <String, Object? Function(Map<String, dynamic>?)>{
          'finances_foyer': (_) => null,
        },
      );
      final PaiementsFoyerSupabase port = PaiementsFoyerSupabase.avecAppel(
        faux.call,
      );
      await expectLater(port.finances(), throwsA(isA<CapaciteIndisponible>()));
      await expectLater(port.soldes(), throwsA(isA<CapaciteIndisponible>()));
    });

    test('mouvements d un profil et derniers mouvements du foyer', () async {
      final _Faux faux = _Faux(
        <String, Object? Function(Map<String, dynamic>?)>{
          'mouvements_profil_foyer_page': (_) =>
              _page(<Object?>[_mouvement('debit', -1200)]),
          'derniers_mouvements_foyer': (_) => <Object?>[
            <String, Object?>{
              'profilId': 'p1',
              'prenom': 'Yasmine',
              'mouvement': _mouvement('recharge', 5000),
            },
          ],
        },
      );
      final PaiementsFoyerSupabase port = PaiementsFoyerSupabase.avecAppel(
        faux.call,
      );
      expect(
        (await port.mouvements('p1', curseur: 'c2')).lignes.single.montant,
        const Montant(-1200, 'USD'),
      );
      expect(faux.appels.last.$2, <String, dynamic>{
        'p_profil': 'p1',
        'p_curseur': 'c2',
      });
      final List<MouvementFoyer> d = await port.derniersMouvements();
      expect(d.single.prenom, 'Yasmine');
      expect(faux.appels.last.$2, <String, dynamic>{'p_limite': 3});
    });

    test('refus, fonction absente et hors ligne', () async {
      await expectLater(
        PaiementsFoyerSupabase.avecAppel(_refus).historique(),
        throwsA(isA<PostgrestException>()),
      );
      await expectLater(
        PaiementsFoyerSupabase.avecAppel(_absente).finances(),
        throwsA(isA<CapaciteIndisponible>()),
      );
      await expectLater(
        PaiementsFoyerSupabase.avecAppel(_horsLigne).derniersMouvements(),
        throwsA(isA<SocketException>()),
      );
    });
  });
}
