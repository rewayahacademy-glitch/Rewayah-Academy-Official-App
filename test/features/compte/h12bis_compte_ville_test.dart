// H12-BIS « Le Compte tenu sur ordinateur, une seule facon de changer de
// ville » (directeur, 18/12/2026 : « S'il y a des fonctionnalites doubles
// […] tu les supprimes » ; regle du 21/11/2026 : « sur ordinateur, jamais une
// carte ou une colonne de telephone etiree sur toute la largeur »).
//
// Ce que ce fichier prouve, sur le VRAI routeur, chaque fois avec sa
// contre-preuve :
// - le Compte commun (eleve, direction, comptable, controleur, associe) tient
//   sur ordinateur la largeur et l'alignement de ses sous-pages (760, cale au
//   debut, a droite en arabe) ; la zone disponible est plus large, donc la
//   borne agit ; au telephone, rien ne change (toute la largeur) ;
// - le Compte du tuteur et celui de l'enseignant gardent leurs deux colonnes
//   (maquette L8) : aucune colonne unique etiree ;
// - « Changer de ville » est sur les Informations de qui a une ville a donner
//   (tuteur, enseignant), jamais sur celles de la direction, jamais hors
//   ligne ; il ouvre `/ville`, et apres l'enregistrement on revient aux
//   Informations, qui disent la nouvelle ville (FAM-6) ; le retour de la page
//   aussi ;
// - l'etape exigee garde son comportement : l'accueil du role apres le choix ;
// - le candidat n'atteint pas le Compte.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/capacites/port_identite_titulaire.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/isolat_bidi.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/lieu/lieu.dart';
import 'package:rewayah_academy/core/offres/offre_horaire.dart';
import 'package:rewayah_academy/core/offres/service_offres.dart';
import 'package:rewayah_academy/core/photos/photo_personne.dart';
import 'package:rewayah_academy/core/profil/service_profil_enseignant.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/redirection.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/tc_horloge/fuseaux_interlocuteurs.dart';
import 'package:rewayah_academy/core/tc_horloge/mon_horloge.dart';
import 'package:rewayah_academy/core/theme/app_spacing.dart';
import 'package:rewayah_academy/core/widgets/entete_compte.dart';
import 'package:rewayah_academy/core/widgets/entete_page.dart';
import 'package:rewayah_academy/core/widgets/page_compte.dart';
import 'package:rewayah_academy/features/compte/compte_page.dart';
import 'package:rewayah_academy/features/compte/compte_tuteur_page.dart';
import 'package:rewayah_academy/features/compte/informations_page.dart';
import 'package:rewayah_academy/features/profil_enseignant/profil_enseignant_page.dart';
import 'package:rewayah_academy/features/ville/ville_page.dart';

import '../../router/support_routeur.dart';
import 'support_compte.dart';

const Ville _lyon = Ville(
  id: 2996944,
  nom: 'Lyon',
  paysCode: 'FR',
  region: 'Auvergne-Rhone-Alpes',
  fuseau: 'Europe/Paris',
);

/// Le lieu de la personne connectee, en memoire.
class _Lieu extends LieuAbsent {
  _Lieu({this.requis = false, this.ville = 'Conakry'});

  bool requis;
  String? ville;
  final List<int> enregistrees = <int>[];

  @override
  Future<List<Ville>> proposees(int decalageMinutes) async => <Ville>[_lyon];

  @override
  Future<ResultatVille> enregistrer(int villeId) async {
    enregistrees.add(villeId);
    requis = false;
    ville = _lyon.nom;
    return const ResultatVille(disponibilitesARelire: false);
  }

  @override
  Future<EtatLieu> aFournir() async =>
      EtatLieu(requis: requis, reportsRestants: 0, reportsMax: 3);

  @override
  Future<LieuChoisi?> monLieu() async => switch (ville) {
    final String nom => LieuChoisi(
      ville: nom,
      paysCode: 'GN',
      fuseau: 'Africa/Conakry',
      verifie: false,
    ),
    null => null,
  };
}

/// Une identite adulte, fictive.
class _Identite implements PortIdentiteTitulaire {
  @override
  Future<IdentiteTitulaire> lire() async => const IdentiteTitulaire(
    prenom: 'Titulaire',
    nom: 'Foyer A',
    courriel: 'titulaire.a@exemple.test',
    methodeConnexion: MethodeConnexion.lienCourriel,
    statut: AccountStatus.active,
  );

  @override
  Future<void> modifier({String? prenom, String? nom}) async {}
}

List<Override> _surcharges({_Lieu? lieu, bool horsLigne = false}) =>
    <Override>[
      peutPoserMaPhotoProvider.overrideWith((Ref _) async => true),
      horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(horsLigne)),
      portLieuProvider.overrideWithValue(lieu ?? _Lieu()),
      monHorlogeProvider.overrideWith(
        (Ref _) async => MonHorloge(
          maintenantServeur: DateTime.utc(2026, 12, 18, 9),
          moi: const FuseauVu(fuseau: 'Africa/Conakry', decalage: Duration.zero),
        ),
      ),
      // L'enseignant : son profil et le referentiel des langues, fictifs.
      profilEnseignantProvider.overrideWith(
        (Ref _) async => const ProfilEnseignant(
          prenom: 'Titulaire',
          identifiant: 'RA-26-0007',
          langues: <String>[],
          statutCompte: AccountStatus.active,
        ),
      ),
      referentielLanguesProvider.overrideWith(
        (Ref _) async => const <LangueCours>[],
      ),
    ];

Future<GoRouter> _monter(
  WidgetTester tester, {
  required String depart,
  AppRole role = AppRole.guardian,
  Size taille = const Size(390, 844),
  _Lieu? lieu,
  bool horsLigne = false,
  TextDirection? direction,
}) => monterCompte(
  tester,
  depart: depart,
  taille: taille,
  session: sessionActive(role),
  identite: _Identite(),
  direction: direction,
  surcharges: _surcharges(lieu: lieu, horsLigne: horsLigne),
);

/// La zone de la colonne du Compte (toute la largeur disponible) et son
/// contenu (la colonne bornee), dans [page].
({Rect zone, Rect contenu}) _colonne(WidgetTester tester, Finder page) {
  final Finder colonne = find
      .descendant(of: page, matching: find.byType(ColonneSousPage))
      .first;
  final Finder boite = find
      .descendant(of: colonne, matching: find.byType(ConstrainedBox))
      .first;
  return (zone: tester.getRect(colonne), contenu: tester.getRect(boite));
}

Future<void> _toucher(WidgetTester tester, Finder cible) async {
  await tester.ensureVisible(cible);
  await stabiliser(tester);
  await tester.tap(cible);
  await stabiliser(tester);
}

/// Choisit Lyon et l'enregistre, sur la vraie page de la ville.
Future<void> _choisirLyon(WidgetTester tester) async {
  expect(find.byType(VillePage), findsOneWidget);
  await _toucher(tester, find.text('Lyon'));
  await _toucher(tester, find.text(t.lieu.enregistrer));
}

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));
  tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  group('Le Compte commun, sur ordinateur, comme ses sous-pages', () {
    for (final AppRole role in <AppRole>[
      AppRole.student,
      AppRole.admin,
      AppRole.accountant,
      AppRole.controller,
      AppRole.associe,
    ]) {
      for (final Size taille in <Size>[
        const Size(1280, 800),
        const Size(1440, 900),
      ]) {
        testWidgets('${role.valeurSql}, ${taille.width.toInt()} : 760, cale '
            'au debut, la meme colonne que les Informations', (
          WidgetTester tester,
        ) async {
          final GoRouter routeur = await _monter(
            tester,
            depart: Routes.compte,
            role: role,
            taille: taille,
          );
          expect(find.byType(ComptePage), findsOneWidget);
          final ({Rect zone, Rect contenu}) compte = _colonne(
            tester,
            find.byType(PageCompte),
          );
          // Contre-preuve : la zone disponible depasse 760 (environ 930 a
          // 1280, 1090 a 1440) : sans la borne, la colonne s'y etirait.
          expect(compte.zone.width, greaterThan(AppPage.largeurReglages + 100));
          expect(compte.contenu.width, AppPage.largeurReglages);
          expect(compte.contenu.left, compte.zone.left);
          // L'en-tete et la deconnexion sont dans la colonne.
          final Rect deconnexion = tester.getRect(
            find.byKey(PageCompte.deconnecterKey),
          );
          expect(deconnexion.width, lessThanOrEqualTo(AppPage.largeurReglages));
          expect(deconnexion.left, compte.contenu.left);
          // Les Informations : la meme largeur, le meme bord.
          if (role != AppRole.student) {
            routeur.go(Routes.compteInformations);
            await stabiliser(tester);
            expect(find.byType(InformationsComptePage), findsOneWidget);
            final ({Rect zone, Rect contenu}) sousPage = _colonne(
              tester,
              find.byType(InformationsComptePage),
            );
            expect(sousPage.contenu.width, compte.contenu.width);
            expect(sousPage.contenu.left, compte.contenu.left);
          }
        });
      }
    }

    testWidgets('en arabe, la colonne se cale a droite (le debut)', (
      WidgetTester tester,
    ) async {
      await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.ar));
      await _monter(
        tester,
        depart: Routes.compte,
        role: AppRole.admin,
        taille: const Size(1440, 900),
        direction: TextDirection.rtl,
      );
      final ({Rect zone, Rect contenu}) compte = _colonne(
        tester,
        find.byType(PageCompte),
      );
      expect(compte.contenu.width, AppPage.largeurReglages);
      expect(compte.contenu.right, compte.zone.right);
      expect(compte.contenu.left, greaterThan(compte.zone.left));
    });

    testWidgets('telephone (390) : rien ne change, toute la largeur', (
      WidgetTester tester,
    ) async {
      await _monter(tester, depart: Routes.compte, role: AppRole.admin);
      final ({Rect zone, Rect contenu}) compte = _colonne(
        tester,
        find.byType(PageCompte),
      );
      expect(compte.contenu.width, compte.zone.width);
      expect(compte.contenu.width, lessThan(AppPage.largeurReglages));
    });
  });

  group('Tuteur et enseignant : deux colonnes (maquette L8), jamais une', () {
    for (final (AppRole role, String depart, Type ecran)
        in <(AppRole, String, Type)>[
          (AppRole.guardian, Routes.tuteurCompte, CompteTuteurPage),
          (AppRole.teacher, Routes.enseignantProfil, ProfilEnseignantPage),
        ]) {
      for (final Size taille in <Size>[
        const Size(1280, 800),
        const Size(1440, 900),
      ]) {
        testWidgets('${role.valeurSql}, ${taille.width.toInt()} : l en-tete '
            'et la deconnexion cote a cote', (WidgetTester tester) async {
          await _monter(tester, depart: depart, role: role, taille: taille);
          expect(find.byType(ecran), findsOneWidget);
          final Rect entete = tester.getRect(find.byType(EnteteCompte));
          final Rect deconnexion = tester.getRect(
            find.byKey(PageCompte.deconnecterKey),
          );
          expect(deconnexion.left, greaterThan(entete.right));
          // Aucune colonne unique : la borne de la colonne n'est pas posee.
          expect(
            find.descendant(
              of: find.byType(PageCompte),
              matching: find.byType(ColonneSousPage),
            ),
            findsNothing,
          );
        });
      }
    }
  });

  group('Changer de ville : une seule entree, et le retour d ou l on vient', () {
    for (final (AppRole role, String informations) in <(AppRole, String)>[
      (AppRole.guardian, Routes.compteTuteurSousPage('informations')),
      (AppRole.teacher, Routes.enseignantProfilInformations),
    ]) {
      testWidgets('${role.valeurSql} : Informations, « Changer de ville », '
          'enregistrer, retour aux Informations avec la nouvelle ville', (
        WidgetTester tester,
      ) async {
        final _Lieu lieu = _Lieu();
        final GoRouter routeur = await _monter(
          tester,
          depart: informations,
          role: role,
          lieu: lieu,
        );
        expect(find.byType(InformationsComptePage), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(InformationsComptePage.villeKey),
            matching: find.text(isolerSens('Conakry')),
          ),
          findsOneWidget,
        );
        await _toucher(
          tester,
          find.byKey(InformationsComptePage.changerVilleKey),
        );
        expect(routeur.state.matchedLocation, Routes.ville);
        await _choisirLyon(tester);
        expect(lieu.enregistrees, <int>[_lyon.id]);
        // Contre-preuve : avant H12-BIS, la page renvoyait toujours a
        // l'accueil du role (`go`).
        expect(routeur.state.matchedLocation, informations);
        expect(find.byType(InformationsComptePage), findsOneWidget);
        expect(find.byType(VillePage), findsNothing);
        expect(
          find.descendant(
            of: find.byKey(InformationsComptePage.villeKey),
            matching: find.text(isolerSens('Lyon')),
          ),
          findsOneWidget,
        );
      });

      testWidgets('${role.valeurSql} : le retour de la page de la ville '
          'ramene aux Informations, rien n est ecrit', (
        WidgetTester tester,
      ) async {
        final _Lieu lieu = _Lieu();
        final GoRouter routeur = await _monter(
          tester,
          depart: informations,
          role: role,
          lieu: lieu,
        );
        await _toucher(
          tester,
          find.byKey(InformationsComptePage.changerVilleKey),
        );
        expect(find.byType(VillePage), findsOneWidget);
        await _toucher(tester, find.byType(DisqueRetour));
        expect(routeur.state.matchedLocation, informations);
        expect(find.byType(InformationsComptePage), findsOneWidget);
        expect(lieu.enregistrees, isEmpty);
      });
    }

    testWidgets('direction : ni ville ni « Changer de ville »', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        depart: Routes.compteInformations,
        role: AppRole.admin,
      );
      expect(find.byType(InformationsComptePage), findsOneWidget);
      expect(find.byKey(InformationsComptePage.villeKey), findsNothing);
      expect(find.byKey(InformationsComptePage.changerVilleKey), findsNothing);
    });

    testWidgets('hors ligne : la ville se lit, le lien n est pas rendu', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        depart: Routes.compteTuteurSousPage('informations'),
        horsLigne: true,
      );
      expect(find.byKey(InformationsComptePage.villeKey), findsOneWidget);
      expect(find.byKey(InformationsComptePage.changerVilleKey), findsNothing);
    });

    testWidgets('sans ville choisie : « Ville non choisie », jamais une '
        'ville supposee', (WidgetTester tester) async {
      await _monter(
        tester,
        depart: Routes.compteTuteurSousPage('informations'),
        lieu: _Lieu(ville: null),
      );
      expect(
        find.descendant(
          of: find.byKey(InformationsComptePage.villeKey),
          matching: find.text(t.lieu.villeAbsente),
        ),
        findsOneWidget,
      );
    });
  });

  group('L etape exigee ne change pas', () {
    for (final (AppRole role, String accueil) in <(AppRole, String)>[
      (AppRole.guardian, Routes.racinePour(AppRole.guardian)),
      (AppRole.teacher, Routes.racinePour(AppRole.teacher)),
    ]) {
      testWidgets('${role.valeurSql} : menee a /ville, sans retour ; apres '
          'le choix, l accueil du role', (WidgetTester tester) async {
        final _Lieu lieu = _Lieu(requis: true, ville: null);
        final GoRouter routeur = await _monter(
          tester,
          depart: role == AppRole.teacher
              ? Routes.enseignantProfilInformations
              : Routes.compteTuteurSousPage('informations'),
          role: role,
          lieu: lieu,
        );
        expect(routeur.state.matchedLocation, Routes.ville);
        // L'etape exigee est la seule porte : aucun retour.
        expect(find.byType(DisqueRetour), findsNothing);
        expect(find.text(t.lieu.obligatoire), findsOneWidget);
        await _choisirLyon(tester);
        expect(lieu.enregistrees, <int>[_lyon.id]);
        expect(routeur.state.matchedLocation, accueil);
      });
    }
  });

  test('le candidat n atteint pas le Compte (portail d attente)', () {
    const SessionState candidat = SessionState(
      resolue: true,
      role: AppRole.teacher,
      profileId: 'cand-1',
      accountStatus: AccountStatus.pendingKyc,
      lectureProfil: LectureProfil.presente,
    );
    // H20-BIS (18/12/2026) : `/ville` s'ouvre au candidat, pour « Corriger ma
    // ville » de son accueil (`ville_page_test.dart`) ; le Compte et le
    // profil lui restent fermes.
    for (final String chemin in <String>[
      Routes.compte,
      Routes.enseignantProfil,
    ]) {
      expect(
        deciderRedirection(
          session: candidat,
          cheminDemande: chemin,
          maintenant: DateTime(2026, 12, 18),
        ),
        Routes.attente,
        reason: chemin,
      );
    }
  });
}

