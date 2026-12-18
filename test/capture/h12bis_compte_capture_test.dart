// Captures de H12-BIS « Le Compte tenu sur ordinateur, une seule facon de
// changer de ville » (directeur, 18/12/2026 : « S'il y a des fonctionnalites
// doubles […] tu les supprimes » ; regle du 21/11/2026 : « sur ordinateur,
// jamais une carte ou une colonne de telephone etiree sur toute la
// largeur ») : le Compte de la direction (colonne tenue comme ses
// sous-pages), le Compte du tuteur et celui de l'enseignant (deux colonnes,
// inchangees), les Informations du tuteur et de l'enseignant avec « Changer
// de ville », la page de la ville ouverte depuis les Informations, puis le
// retour aux Informations avec la nouvelle ville. 1280x800 @1 et 1440x900 @1
// en francais et en arabe, 390x844 @3 en francais, sur le vrai routeur.
//
// Saute sans CAPTURE_DIR : la CI ne l'execute jamais et n'ecrit rien.
// Mode d'emploi : `test/capture/LISEZ-MOI.md`. Donnees : fixtures isolees.

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/capacites/port_identite_titulaire.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/lieu/lieu.dart';
import 'package:rewayah_academy/core/offres/offre_horaire.dart';
import 'package:rewayah_academy/core/offres/service_offres.dart';
import 'package:rewayah_academy/core/photos/photo_personne.dart';
import 'package:rewayah_academy/core/profil/service_profil_enseignant.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/app_router.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/tc_horloge/fuseaux_interlocuteurs.dart';
import 'package:rewayah_academy/core/tc_horloge/mon_horloge.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/features/compte/informations_page.dart';
import 'package:rewayah_academy/features/ville/ville_page.dart';

import '../features/compte/support_compte.dart';
import '../fixtures/tuteur/foyers.dart';
import '../router/support_routeur.dart';
import '../support/harnais.dart';
import 'outil_capture.dart' hide stabiliser;

const Ville _lyon = Ville(
  id: 2996944,
  nom: 'Lyon',
  paysCode: 'FR',
  region: 'Auvergne-Rhone-Alpes',
  fuseau: 'Europe/Paris',
);

const Ville _conakry = Ville(
  id: 2422465,
  nom: 'Conakry',
  paysCode: 'GN',
  region: 'Conakry',
  fuseau: 'Africa/Conakry',
);

/// Le lieu de la personne connectee, en memoire : Conakry, puis Lyon.
class _Lieu extends LieuAbsent {
  String ville = _conakry.nom;

  @override
  Future<List<Ville>> proposees(int decalageMinutes) async => <Ville>[
    _conakry,
    _lyon,
  ];

  @override
  Future<ResultatVille> enregistrer(int villeId) async {
    ville = villeId == _lyon.id ? _lyon.nom : _conakry.nom;
    return const ResultatVille(disponibilitesARelire: false);
  }

  @override
  Future<EtatLieu> aFournir() async =>
      const EtatLieu(requis: false, reportsRestants: 0, reportsMax: 3);

  @override
  Future<LieuChoisi?> monLieu() async => LieuChoisi(
    ville: ville,
    paysCode: ville == _lyon.nom ? 'FR' : 'GN',
    fuseau: ville == _lyon.nom ? 'Europe/Paris' : 'Africa/Conakry',
    verifie: false,
  );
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

Future<GoRouter> _monter(
  WidgetTester tester, {
  required String depart,
  required AppRole role,
}) async {
  final FauxServiceAppairage appairage = FauxServiceAppairage()
    ..elevesRendus = FoyersFictifs.foyerA;
  final _Lieu lieu = _Lieu();
  late GoRouter routeur;
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        ...surchargesRouteur(
          FausseSourceSession(sessionActive(role)),
          appairage: appairage,
        ),
        ...surchargesCompte(identite: _Identite()),
        peutPoserMaPhotoProvider.overrideWith((Ref _) async => true),
        horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(false)),
        portLieuProvider.overrideWithValue(lieu),
        // Le fuseau suit la ville, comme sur le serveur : la page de la ville
        // relit l'horloge apres l'enregistrement.
        monHorlogeProvider.overrideWith(
          (Ref _) async => MonHorloge(
            maintenantServeur: DateTime.utc(2026, 12, 18, 9),
            moi: lieu.ville == _lyon.nom
                ? const FuseauVu(
                    fuseau: 'Europe/Paris',
                    decalage: Duration(hours: 1),
                  )
                : const FuseauVu(
                    fuseau: 'Africa/Conakry',
                    decalage: Duration.zero,
                  ),
          ),
        ),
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
      ],
      child: TranslationProvider(
        child: RepaintBoundary(
          key: cadreCapture,
          child: Consumer(
            builder: (BuildContext context, WidgetRef ref, Widget? _) {
              routeur = ref.read(routeurProvider);
              return MaterialApp.router(
                debugShowCheckedModeBanner: false,
                theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
                locale: TranslationProvider.of(context).flutterLocale,
                supportedLocales: AppLocaleUtils.supportedLocales,
                localizationsDelegates: GlobalMaterialLocalizations.delegates,
                routerConfig: routeur,
              );
            },
          ),
        ),
      ),
    ),
  );
  await stabiliser(tester);
  routeur.go(depart);
  await stabiliser(tester);
  return routeur;
}

Future<void> _toucher(WidgetTester tester, Finder cible) async {
  await tester.ensureVisible(cible);
  await stabiliser(tester);
  await tester.tap(cible);
  await stabiliser(tester);
}

/// Les Informations du role, puis « Changer de ville » touche.
Future<void> _ouvrirVille(WidgetTester tester, AppRole role) async {
  await _monter(
    tester,
    depart: role == AppRole.teacher
        ? Routes.enseignantProfilInformations
        : Routes.compteTuteurSousPage('informations'),
    role: role,
  );
  await _toucher(tester, find.byKey(InformationsComptePage.changerVilleKey));
  expect(find.byType(VillePage), findsOneWidget);
}

void main() {
  group('Capture : H12-BIS le Compte et la ville', skip: sautSansCapture, () {
    setUpAll(() async {
      await chargerPolicesDuDepot();
    });

    tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

    final List<String> ecrans = <String>[
      'compte_direction',
      'compte_tuteur',
      'compte_enseignant',
      'informations_tuteur',
      'informations_enseignant',
      'ville_tuteur',
      'retour_tuteur',
      'retour_enseignant',
    ];

    for (final (AppLocale langue, Size taille, double densite)
        in <(AppLocale, Size, double)>[
          (AppLocale.fr, const Size(390, 844), 3),
          (AppLocale.fr, const Size(1280, 800), 1),
          (AppLocale.fr, const Size(1440, 900), 1),
          (AppLocale.ar, const Size(1280, 800), 1),
          (AppLocale.ar, const Size(1440, 900), 1),
        ]) {
      for (final String nom in ecrans) {
        final String format =
            '${taille.width.toInt()}x${taille.height.toInt()}@${densite.toInt()}';
        testWidgets('$format, $nom, ${langue.languageCode}', (
          WidgetTester tester,
        ) async {
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          fixerVueCapture(
            tester,
            taille,
            densite,
            zoneSure: densite == 3
                ? const EdgeInsets.only(top: 47, bottom: 34)
                : EdgeInsets.zero,
          );
          switch (nom) {
            case 'compte_direction':
              await _monter(tester, depart: Routes.compte, role: AppRole.admin);
            case 'compte_tuteur':
              await _monter(
                tester,
                depart: Routes.tuteurCompte,
                role: AppRole.guardian,
              );
            case 'compte_enseignant':
              await _monter(
                tester,
                depart: Routes.enseignantProfil,
                role: AppRole.teacher,
              );
            case 'informations_tuteur' || 'informations_enseignant':
              await _monter(
                tester,
                depart: nom == 'informations_enseignant'
                    ? Routes.enseignantProfilInformations
                    : Routes.compteTuteurSousPage('informations'),
                role: nom == 'informations_enseignant'
                    ? AppRole.teacher
                    : AppRole.guardian,
              );
              final Finder lien = find.byKey(
                InformationsComptePage.changerVilleKey,
              );
              await tester.ensureVisible(lien);
              await stabiliser(tester);
              expect(lien, findsOneWidget);
            case 'ville_tuteur':
              await _ouvrirVille(tester, AppRole.guardian);
              await _toucher(tester, find.text(_lyon.nom));
            case 'retour_tuteur' || 'retour_enseignant':
              await _ouvrirVille(
                tester,
                nom == 'retour_enseignant' ? AppRole.teacher : AppRole.guardian,
              );
              await _toucher(tester, find.text(_lyon.nom));
              await _toucher(tester, find.text(t.lieu.enregistrer));
              expect(find.byType(VillePage), findsNothing);
              expect(find.byType(InformationsComptePage), findsOneWidget);
              final Finder ville = find.byKey(InformationsComptePage.villeKey);
              await tester.ensureVisible(ville);
              await stabiliser(tester);
          }
          expect(tester.takeException(), isNull);
          debugPrint(
            'PNG ${await capturer(tester, 'h12bis_${nom}_${format}_${langue.languageCode}')}',
          );
        });
      }
    }
  });
}
