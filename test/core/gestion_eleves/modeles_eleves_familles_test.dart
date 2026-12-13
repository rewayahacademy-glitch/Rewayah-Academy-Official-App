import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/gestion_eleves/eleves_supabase.dart';
import 'package:rewayah_academy/core/gestion_eleves/modeles_eleves_familles.dart';
import 'package:rewayah_academy/core/gestion_eleves/modeles_personnes.dart';
import 'package:rewayah_academy/core/gestion_eleves/page_curseur.dart';

void main() {
  test('une ligne eleve du contrat se lit sans rien deviner', () {
    final PageCurseur<LigneEleve> page = lirePage<LigneEleve>(<String, Object?>{
      'lignes': <Object?>[
        <String, Object?>{
          'id': 'e1',
          'matricule': 'RA-26-0001',
          'prenom': 'A',
          'nom': 'B',
          'genre': 'female',
          'type': 'minor',
          'anneeNaissance': null,
          'photo': false,
          'phase': 'en_classe',
          'sousPhase': null,
          'signaux': <String>['paiement_retard', 'absences_repetees'],
          'classe': <String, Object?>{
            'id': 'c',
            'libelle': 'Classe 1',
            'numero': 2,
            'enseignant': 'X',
          },
          'famille': <String, Object?>{
            'id': 'f',
            'nom': 'B',
            'membres': 3,
            'couleur': 4,
          },
          'entreLe': '2026-11-02T00:00:00Z',
          'depart': null,
        },
      ],
      'total': 137,
      'suivant': 'abc',
      'taille': 50,
    }, LigneEleve.depuisJson);
    expect(page.total, 137);
    expect(page.suivant, 'abc');
    final LigneEleve e = page.lignes.single;
    expect(e.mineur, isTrue);
    expect(e.photo, isFalse);
    expect(e.anneeNaissance, isNull);
    expect(e.phase, PhaseEleve.enClasse);
    expect(e.signaux, <SignalEleve>[
      SignalEleve.paiementRetard,
      SignalEleve.inconnu,
    ]);
    expect(e.famille!.couleur, 4);
    expect(e.classe!.numero, 2);
  });

  test("l'arbre d'une famille garde l'adulte qui apprend dans le titulaire", () {
    final Famille f = Famille.depuisJson(<String, Object?>{
      'id': 'f',
      'nom': 'B',
      'etat': 'active_signal',
      'couleur': 4,
      'titulaire': <String, Object?>{
        'id': 't',
        'prenom': 'P',
        'nom': 'B',
        'courriel': null,
        'apprend': true,
        'eleve': <String, Object?>{
          'id': 'et',
          'phase': 'en_classe',
          'signaux': <String>[],
        },
      },
      'secondAdulte': <String, Object?>{
        'id': 's',
        'prenom': 'S',
        'nom': 'B',
        'invitation': <String, Object?>{'statut': 'envoyee'},
      },
      'enfants': <Object?>[
        <String, Object?>{
          'id': 'k',
          'prenom': 'K',
          'nom': 'B',
          'phase': 'accepte_sans_classe',
          'signaux': <String>['photo_manquante'],
        },
      ],
      'echangesEnseignant': <String, Object?>{'nombre': 0, 'dernierLe': null},
      'journal': <Object?>[],
    })!;
    expect(f.etat, EtatFamille.activeSignal);
    expect(f.titulaire.apprend, isTrue);
    expect(f.titulaire.eleve!.phase, PhaseEleve.enClasse);
    expect(f.titulaire.courriel, isNull);
    expect(f.secondAdulte!.invitationStatut, 'envoyee');
    expect(f.enfants.single.signaux, <SignalEleve>[SignalEleve.photoManquante]);
    expect(Famille.depuisJson(null), isNull);
  });

  test('LOT 1-B : le journal lit l\'issue ; seule l\'issue dit un refus', () {
    final LigneJournal fait = LigneJournal.depuisJson(<String, dynamic>{
      'geste': 'choisir_carte_vitrine',
      'issue': 'fait',
      'code': 'demande_envoyee',
    });
    final LigneJournal refuse = LigneJournal.depuisJson(<String, dynamic>{
      'geste': 'placer_eleve',
      'issue': 'refuse',
      'code': 'classe_pleine',
    });
    final LigneJournal ancien = LigneJournal.depuisJson(<String, dynamic>{
      'geste': 'placer_eleve',
      'code': 'fait',
    });
    expect(fait.refuse, isFalse);
    expect(refuse.refuse, isTrue);
    expect(ancien.issue, 'fait');
    expect(ancien.refuse, isFalse);
  });

  test('LOT 1-B : une famille lit elevesEnClasse (null sans la cle)', () {
    final LigneFamille avec = LigneFamille.depuisJson(<String, dynamic>{
      'id': 'f',
      'eleves': 3,
      'elevesActifs': 3,
      'elevesEnClasse': 1,
    });
    final LigneFamille sans = LigneFamille.depuisJson(<String, dynamic>{
      'id': 'g',
      'eleves': 2,
      'elevesActifs': 2,
    });
    expect(avec.elevesEnClasse, 1);
    expect(avec.elevesActifs, 3);
    expect(sans.elevesEnClasse, isNull);
  });
}
