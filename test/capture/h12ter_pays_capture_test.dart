// Captures de H12-TER « La ligne Pays de l'enseignant montre le nom du pays,
// jamais un code » (directeur, 18/12/2026 : « S'il y a des fonctionnalites
// doubles […] tu les supprimes » ; decision du 03/12 : un seul pays, celui du
// fuseau, en toutes lettres) : Identite professionnelle de l'enseignant
// (1440 fr, 1440 ar, 390 fr) et la page de la ville (1280 et 1440 fr), cartes
// de meme largeur. Vrai routeur, vraies polices.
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
    const Ville(
      id: 2253354,
      nom: 'Dakar',
      paysCode: 'SN',
      region: 'Dakar',
      fuseau: 'Africa/Dakar',
    ),
    const Ville(
      id: 2538475,
      nom: 'Casablanca',
      paysCode: 'MA',
      region: 'Casablanca-Settat',
      fuseau: 'Africa/Casablanca',
    ),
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
            pays: 'GN',
            langues: <String>['francais'],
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

void main() {
  group('Capture : H12-TER le pays et la ville', skip: sautSansCapture, () {
    setUpAll(() async {
      await chargerPolicesDuDepot();
    });

    tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

    for (final (String nom, AppLocale langue, Size taille, double densite)
        in <(String, AppLocale, Size, double)>[
          ('identite', AppLocale.fr, const Size(1440, 900), 1),
          ('identite', AppLocale.ar, const Size(1440, 900), 1),
          ('identite', AppLocale.fr, const Size(390, 844), 3),
          ('ville', AppLocale.fr, const Size(1280, 800), 1),
          ('ville', AppLocale.fr, const Size(1440, 900), 1),
        ]) {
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
        await _monter(
          tester,
          depart: nom == 'ville'
              ? Routes.ville
              : Routes.enseignantProfilIdentite,
          role: AppRole.teacher,
        );
        expect(tester.takeException(), isNull);
        debugPrint(
          'PNG ${await capturer(tester, 'h12ter_${nom}_${format}_${langue.languageCode}')}',
        );
      });
    }
  });
}
