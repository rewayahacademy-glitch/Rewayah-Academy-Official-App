// Configuration commune a toute la suite `test/` (lue par `flutter test`
// pour chaque fichier de test sous ce dossier).
//
// DUREE-FOND-1 : la garde des ancres de sens a l'execution
// (`test/support/garde_ancres_execution.dart`) tourne a la fin de chaque
// `testWidgets` : aucun ecran exerce par la suite ne rend une ancre U+200E ou
// U+200F ailleurs qu'en tete d'une chaine, quelle que soit la forme du code.
//
// Lot ouverture rapide (29/10/2026) : les ecrans en import differe sont
// precharges une fois, avant les tests. Sans cela, un test qui pompe une
// image apres la navigation verrait la zone vide du chargement.

import 'dart:async';

import 'package:rewayah_academy/core/livres/catalogue_livres.dart';
import 'package:rewayah_academy/core/livres/chargeur_livres.dart';
import 'package:rewayah_academy/core/livres/polices_livres.dart';
import 'package:rewayah_academy/core/livres/ressource_livre.dart';
import 'package:rewayah_academy/core/preferences/preferences_locales.dart'
    show StockagePreferencesMemoire;
import 'package:rewayah_academy/core/router/app_router.dart';
import 'package:rewayah_academy/core/router/page_differee.dart';
import 'package:rewayah_academy/core/tc_coran/moteur_mushaf.dart'
    show delaisReprisePageParDefaut;
import 'package:rewayah_academy/core/vivant/entree/praxis_pancarte.dart';
import 'package:rewayah_academy/core/widgets/halo_lumiere.dart';
import 'package:rewayah_academy/core/widgets/scene_attente.dart';
import 'package:rewayah_academy/features/admin_demandes_creneaux/routes_demandes_creneaux.dart';
import 'package:rewayah_academy/features/tc_mushaf/preferences_mushaf.dart'
    show fabriqueStockageMushaf;
import 'package:rewayah_academy/features/tc_mushaf/routes_tc_c.dart';

import 'support/garde_ancres_execution.dart';
import 'support/livres_du_site.dart';

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  BindingGardeAncres.installer();
  // Scene d'attente de la salle (11/11/2026) : ses ondes tournent tant que
  // l'attente dure ; dans la suite, elles restent posees, sinon aucun
  // `pumpAndSettle` d'un ecran qui attend ne rendrait la main. Le test du
  // composant rallume la boucle pour la verifier.
  SceneAttente.boucle = false;
  // VISAGES (12/11/2026) : la lumiere de l'orateur ondule tant que la
  // personne parle ; dans la suite, ses vagues restent posees (meme raison).
  HaloLumiere.boucleVoix = false;
  // PRAXIS-PANCARTE (11/12/2026) : Praxis balance sa pancarte tant que
  // l'attente dure ; dans la suite, il la tient levee, immobile (meme
  // raison). Le test du composant rallume la boucle.
  PraxisPancarte.boucle = false;
  // CHARGEMENT-CODE-1 (revue finale du 04/12, point A) : une page du Coran
  // qui echoue n'est pas relue toute seule dans la suite ; l'echec se dit
  // tout de suite, et aucun minuteur de reprise ne survit a un test. Les tests
  // de la reprise donnent leurs delais (`delaisReprisePageProvider`).
  delaisReprisePageParDefaut = const <Duration>[];
  // MUSHAF-L18-L20 : les reglages du lecteur (affichage, marque-pages) dans
  // une memoire neuve par conteneur ; la base locale de l'appareil ne repond
  // jamais sous test (son minuteur survivrait au test).
  fabriqueStockageMushaf = StockagePreferencesMemoire.new;
  // Les polices du Coran passent par le moteur des livres (LIVRES-1), comme
  // dans l'application : declarees dans la section `fonts`, rien n'est
  // charge ici ; deplacees dans `assets`, elles sont chargees depuis leur
  // asset. La reponse est gardee pour tout le fichier : la page du Mushaf la
  // lit sans attendre. La police arabe d'interface, elle, n'est chargee que
  // lorsque l'arabe est applique : `BindingGardeAncres.pump`.
  await PolicesLivres(chargeur: ChargeurLivres(depot: DepotLivresMemoire()))
      .preparer(policesCoran);
  // LIVRES-2 : le texte du Coran et la mise en page de Medine sont des
  // fichiers du site (`web/livres/`), demandes par le moteur des livres. Sous
  // `flutter test`, ni navigateur ni serveur : ils sont lus sur le disque.
  // Par defaut, la mise en page est servie et le texte ne l'est pas, comme
  // avant LIVRES-2 (Supabase n'est jamais initialise dans les tests) :
  // `test/support/livres_du_site.dart`.
  servirLesLivresParDefaut();
  for (final (String cle, Future<void> Function() charger) in <MorceauDiffere>[
    ...morceauxDifferesRouteur,
    ...morceauxDifferesTcC,
    ...morceauxDifferesDemandesCreneaux,
  ]) {
    await PageDifferee.precharger(cle, charger);
  }
  await testMain();
}
