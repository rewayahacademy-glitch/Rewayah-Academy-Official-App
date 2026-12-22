// Ce que l'application comprend des reponses du serveur, et ce qu'elle refuse de
// deviner.

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/contrats/contrats.dart';
import 'package:rewayah_academy/core/contrats/contrats_supabase.dart';
import 'package:rewayah_academy/core/documents/carte_membre.dart';

import '../support/contrats.dart';

void main() {
  test('un contrat a signer se lit entier', () {
    final EtatContrat e = EtatContrat.depuis(contratALireJson());
    final ContratALire c = e.aLire!;
    expect(e.sorte, SorteContratComplet.enseignant);
    expect(c.pieces.map((PieceLue p) => p.piece), PieceContrat.values);
    expect(c.points, hasLength(2));
    expect(c.signerAvant, DateTime(2027, 1, 5));
    expect(c.academie!.fonction, FonctionSignataire.fondateurDirecteur);
    expect(c.nom, 'Idris Modele');
    expect(c.demandeDebut, isFalse);
  });

  test('la famille repond a la question du debut tant que le delai est '
      'ouvert', () {
    final ContratALire c = EtatContrat.depuis(contratALireJson(famille: true))
        .aLire!;
    expect(c.demandeDebut, isTrue);
    expect(c.joursDebut, 14);
    expect(c.eleves, <String>['Nour', 'Bilal']);
    expect(
      EtatContrat.depuis(contratALireJson(famille: true, delaiOuvert: false))
          .aLire!
          .demandeDebut,
      isFalse,
    );
  });

  test('un contrat illisible n est pas pris pour « rien a signer »', () {
    final EtatContrat e = EtatContrat.depuis(<String, Object?>{
      ...contratALireJson(),
      'pieces': const <Object?>[],
    });
    expect(e.aLire, isNull);
    expect(EtatContrat.depuis(null).estVide, isTrue);
  });

  test('un contrat signe garde ses langues, ses textes et son etat', () {
    final ContratSigne c = ContratSigne.depuis(
      contratSigneJson(etat: 'remplace'),
    )!;
    expect(c.langues, <LangueCarte>[LangueCarte.fr, LangueCarte.ar]);
    expect(c.etat, EtatContratSigne.remplace);
    expect(c.pieces, hasLength(5));
    expect(ContratSigne.depuis(const <String, Object?>{'id': 'x'}), isNull);
  });

  test('sans nom en lettres latines, aucun papier', () {
    Map<String, Object?> json(String? nom) => <String, Object?>{
      'contrats': const <Object?>[],
      'papiers': <String, Object?>{
        'nom': nom,
        'attestation': true,
        'activite_depuis': '2026-10-01',
        'versements_depuis': null,
      },
    };
    expect(ContratsPersonne.depuis(json(null)).papiers, isEmpty);
    expect(
      ContratsPersonne.depuis(json('Idris Modele')).papiers,
      <PapierDemarche>{PapierDemarche.attestation, PapierDemarche.activite},
    );
  });

  test('la direction voit la version prete avant celle qui est en vigueur', () {
    final ContratsDirection d = ContratsDirection.depuis(
      const <String, Object?>{
        'versions': <Object?>[
          <String, Object?>{
            'sorte': 'teacher_service_contract',
            'version': '2027-02-01',
            'etat': 'prete',
          },
          <String, Object?>{
            'sorte': 'teacher_service_contract',
            'version': '2026-12-22',
            'etat': 'en_vigueur',
            'en_vigueur_le': '2026-12-22T10:00:00Z',
          },
          <String, Object?>{
            'sorte': 'family_service_contract',
            'version': '2026-12-22',
            'etat': 'remplacee',
            'en_vigueur_le': '2026-12-22T10:00:00Z',
          },
        ],
      },
    );
    expect(d.versionDe(SorteContratComplet.enseignant)!.version, '2027-02-01');
    expect(d.versionDe(SorteContratComplet.famille), isNull);
    final ContratsDirection lue = ContratsDirection.depuis(
      contratsDirectionJson(),
    );
    expect(lue.personnesDe(SorteContratComplet.enseignant), hasLength(2));
    expect(
      lue.personnesDe(SorteContratComplet.famille).last.attendreDelai,
      isTrue,
    );
  });

  test('la raison d un refus se lit dans le code du serveur', () {
    expect(raisonDuRefusContrat('42501', ''), RefusContrat.acces);
    expect(
      raisonDuRefusContrat('PT409', 'texte_change'),
      RefusContrat.texteChange,
    );
    expect(raisonDuRefusContrat('22023', 'accord'), RefusContrat.accord);
    expect(raisonDuRefusContrat('22023', 'nom'), RefusContrat.nom);
    expect(raisonDuRefusContrat('08006', ''), RefusContrat.panne);
  });

  test('un champ facultatif vide ne se propose pas sur un papier', () {
    const IdentitePapiers i = IdentitePapiers(
      nom: 'Idris Modele',
      pays: 'GN',
      pieceFin: '1234',
    );
    expect(i.remplis, <ChampPapier>{ChampPapier.pays, ChampPapier.pieceFin});
  });
}
