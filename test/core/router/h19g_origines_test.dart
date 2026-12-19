// H19-G (19/12/2026) : l'endroit d'ou l'on vient voyage avec la page, et le
// retour y ramene, meme apres un rechargement (fonctions pures).
//   - direction S3-1 : un dossier ouvert depuis « Enseignants » a pour parent
//     « Enseignants » (fleche et fil d'Ariane) ;
//   - enseignant S3-2 : « Mes revenus » ouverte depuis Aujourd'hui garde
//     Aujourd'hui allume ;
//   - famille S2-08 : apres un paiement, un abandon ou « Revenir », la
//     recharge ramene a la page d'ou elle est partie, et le bouton le dit.

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/app_router.dart';
import 'package:rewayah_academy/core/router/fil_ariane.dart';
import 'package:rewayah_academy/core/router/retour_bureau.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/features/foyer/recharge_selon_espace.dart';

const SessionState _direction = SessionState(
  resolue: true,
  role: AppRole.admin,
  profileId: 'p-admin',
  accountStatus: AccountStatus.active,
  lectureProfil: LectureProfil.presente,
);

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  group('direction S3-1 : le dossier ouvert depuis « Enseignants »', () {
    const String reference = 'ref-1';

    test('l adresse du dossier porte son origine', () {
      expect(
        Routes.adminPersonnesCandidaturePour(
          reference,
          depuisEnseignants: true,
        ),
        '${Routes.adminPersonnesCandidaturePour(reference)}'
        '?depuis=${Routes.origineEnseignants}',
      );
    });

    test('apres un rechargement, la fleche mene a « Enseignants », plus a '
        '« Candidatures »', () {
      final PlanFil plan = planFilPour(_direction)!;
      final Uri depuisEnseignants = Uri.parse(
        Routes.adminPersonnesCandidaturePour(
          reference,
          depuisEnseignants: true,
        ),
      );
      expect(
        retourLogiqueBureau(adresse: depuisEnseignants, plan: plan),
        Routes.adminPersonnesEnseignants,
      );
      // Sans origine, rien ne change : la liste des candidatures.
      expect(
        retourLogiqueBureau(
          adresse: Uri.parse(Routes.adminPersonnesCandidaturePour(reference)),
          plan: plan,
        ),
        isNot(Routes.adminPersonnesEnseignants),
      );
    });

    test('le fil d Ariane nomme « Enseignants » pour parent', () {
      final PlanFil plan = planFilPour(_direction)!;
      final List<SegmentFil> fil = ancetresFil(
        plan: plan,
        chemin: Routes.adminPersonnesCandidaturePour(
          reference,
          depuisEnseignants: true,
        ),
      );
      expect(fil, isNotEmpty);
      expect(fil.last.chemin, Routes.adminPersonnesEnseignants);
      final List<SegmentFil> sansOrigine = ancetresFil(
        plan: plan,
        chemin: Routes.adminPersonnesCandidaturePour(reference),
      );
      expect(sansOrigine.last.chemin, isNot(Routes.adminPersonnesEnseignants));
    });
  });

  group('enseignant S3-2 : l onglet allume est celui d ou l on vient', () {
    test('« Mes revenus » depuis Aujourd hui : Aujourd hui', () {
      expect(
        ongletDOrigine(Routes.enseignantRevenus, Routes.origineJournee),
        Routes.enseignantJournee,
      );
    });

    test('« Mes revenus » depuis le Profil, ou sans origine : la regle '
        'habituelle', () {
      expect(ongletDOrigine(Routes.enseignantRevenus, null), isNull);
      expect(ongletDOrigine(Routes.enseignantRevenus, 'compte'), isNull);
      expect(
        ongletDOrigine(Routes.enseignantJournee, Routes.origineJournee),
        isNull,
      );
    });
  });

  group('famille S2-08 : la recharge revient d ou elle est partie', () {
    test('l origine voyage avec le resultat du paiement', () {
      final String route = Routes.avecRetour(
        Routes.rechargePour(<String>['e1']),
        Routes.tuteurDemandes,
      );
      final Uri resultat = Uri.parse(resultatApresPaiement(route, 'M'));
      expect(resultat.queryParameters['retour'], Routes.tuteurDemandes);
      expect(
        origineRecharge(resultat.queryParameters),
        Routes.tuteurDemandes,
      );
    });

    test('une origine qui n est pas une adresse de l application est '
        'ignoree', () {
      expect(origineRecharge(<String, String>{'retour': '//ailleurs'}), isNull);
      expect(origineRecharge(<String, String>{}), isNull);
    });

    test('le bouton nomme la page ou il ramene', () {
      expect(
        libelleRetourVers(Routes.tuteurAccueil),
        t.commun.etats.actions.retourAccueil,
      );
      expect(libelleRetourVers(Routes.tuteurDemandes), t.suiviFamille.retour);
      // Le Foyer et les soldes : « Retour aux soldes », comme avant.
      expect(libelleRetourVers(Routes.tuteurFoyer), isNull);
    });
  });
}
