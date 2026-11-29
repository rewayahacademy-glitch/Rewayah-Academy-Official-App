// V1-NOMS-DOUBLES (directeur, 29/11/2026) : la lecture des noms a verifier, le
// geste, et ce que la demande envoie pour chaque enfant (nom et lien donnes par
// la famille, jamais supposes).

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/gestion_eleves/page_curseur.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_noms.dart';
import 'package:rewayah_academy/core/gestion_eleves/reponse_geste.dart';
import 'package:rewayah_academy/core/identite/lien_titulaire.dart';
import 'package:rewayah_academy/core/identite/nom_a_verifier.dart';
import 'package:rewayah_academy/features/inscription/questionnaire/questionnaire_inscription.dart';

import '../../support/gestion_eleves/faux_noms.dart';

void main() {
  test('une ligne du serveur : motifs, nom suppose, lien, corrigeable', () {
    final LigneNomAVerifier l = LigneNomAVerifier.depuisJson(const <String, Object?>{
      'id': 'e1',
      'matricule': 'RA-26-0001',
      'prenom': 'Cheikh',
      'nom': 'Sow',
      'role': 'student',
      'motifs': <String>['nom_suppose', 'mot_repete_dans_prenom', 'inconnu'],
      'foyer': 'f1',
      'lien': <String, Object?>{
        'lien': 'autre',
        'precision': 'Fils d\'une voisine',
        'nomConfirme': false,
      },
      'corrigeable': true,
    });
    expect(l.nomSuppose, isTrue);
    expect(l.motifs, <MotifNom>[MotifNom.motRepeteDansPrenom]);
    expect(l.lienTitulaire, LienTitulaire.autre);
    expect(l.lienPrecision, 'Fils d\'une voisine');
    expect(l.corrigeable, isTrue);
  });

  test('un enseignant est signale mais pas corrigeable ; identite masquee', () {
    final LigneNomAVerifier l = LigneNomAVerifier.depuisJson(const <String, Object?>{
      'id': 'p1',
      'role': 'teacher',
      'motifs': <String>['nom_dans_prenom'],
      'corrigeable': false,
    });
    expect(l.corrigeable, isFalse);
    expect(l.constat, isNull);
  });

  test(
    'la proposition d\'une ligne vient du constat, jamais appliquee seule',
    () async {
      final FauxNomsAVerifier port = FauxNomsAVerifier(<LigneNomAVerifier>[
        const LigneNomAVerifier(
          id: 'a',
          role: 'guardian',
          prenom: 'Mariama',
          nom: 'Bah Bah',
          motifs: <MotifNom>[MotifNom.motRepeteDansNom],
          corrigeable: true,
        ),
        const LigneNomAVerifier(
          id: 'b',
          role: 'student',
          prenom: 'Mohamed Mohamed',
          nom: 'Salah',
          motifs: <MotifNom>[MotifNom.motRepeteDansPrenom],
          corrigeable: true,
        ),
      ]);
      final PageCurseur<LigneNomAVerifier> p1 = await port.lister(taille: 1);
      expect(p1.total, 2);
      expect(p1.aSuite, isTrue);
      expect(p1.lignes.single.constat!.nomPropose, 'Bah');
      final PageCurseur<LigneNomAVerifier> p2 = await port.lister(
        curseur: p1.suivant,
        taille: 1,
      );
      expect(p2.aSuite, isFalse);
      // La lecture n'a rien ecrit.
      expect(port.corrections, isEmpty);
    },
  );

  test(
    'le geste part avec un motif et une cle ; un refus est un refus',
    () async {
      final FauxNomsAVerifier port = FauxNomsAVerifier();
      final ReponseGeste r = await port.corriger(
        profil: 'a',
        prenom: 'Mariama',
        nom: 'Bah',
        motif: 'Le nom etait ecrit deux fois',
        cle: 'cle-1',
      );
      expect(r.ok, isTrue);
      expect(port.corrections.single['motif'], 'Le nom etait ecrit deux fois');
      port.refus = const GesteRefuse('motif_requis');
      expect(
        () => port.corriger(
          profil: 'a',
          prenom: 'Mariama',
          nom: 'Bah',
          motif: '',
          cle: 'cle-2',
        ),
        throwsA(isA<GesteRefuse>()),
      );
    },
  );

  group('la demande envoie le nom et le lien de chaque enfant', () {
    test('rien n\'est suppose : sans reponse, ni nom ni lien ne partent', () {
      final Map<String, Object?> a = const ApprenantQuestionnaire(
        prenom: 'Binta',
        age: 11,
      ).versServeur(langue: 'francais', langueSecours: null, langueAutre: '');
      expect(a.containsKey('nom'), isFalse);
      expect(a.containsKey('lien_titulaire'), isFalse);
    });

    test('nom et lien donnes par la famille', () {
      final Map<String, Object?> a = const ApprenantQuestionnaire(
        prenom: 'Binta',
        age: 11,
        nom: ' Diop ',
        lien: LienTitulaire.oncleTante,
      ).versServeur(langue: 'francais', langueSecours: null, langueAutre: '');
      expect(a['nom'], 'Diop');
      expect(a['lien_titulaire'], 'oncle_tante');
      expect(a.containsKey('lien_precision'), isFalse);
    });

    test('le lien « autre » part avec sa precision', () {
      final Map<String, Object?> a = const ApprenantQuestionnaire(
        prenom: 'Idrissa',
        age: 8,
        nom: 'Ba',
        lien: LienTitulaire.autre,
        lienPrecision: ' Fils d\'une voisine ',
      ).versServeur(langue: 'francais', langueSecours: null, langueAutre: '');
      expect(a['lien_titulaire'], 'autre');
      expect(a['lien_precision'], 'Fils d\'une voisine');
    });

    test('le titulaire n\'envoie jamais de nom ni de lien', () {
      final Map<String, Object?> a = const ApprenantQuestionnaire(
        titulaire: true,
        nom: 'Sow',
        lien: LienTitulaire.parent,
      ).versServeur(langue: 'francais', langueSecours: null, langueAutre: '');
      expect(a.containsKey('nom'), isFalse);
      expect(a.containsKey('lien_titulaire'), isFalse);
    });
  });
}
