import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/communications/modeles_communication.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/router/retour_bureau.dart';
import '../../core/router/routes.dart';
import '../../core/seance_famille/port_seances_famille.dart';
import '../../core/seance_famille/seance_famille.dart';
import '../../core/session/session_controleur.dart';
import '../../core/tc_groupe/cartes_classe.dart'
    show cartesClasseOuvertesProvider;
import '../../core/tc_groupe/libelles_tc_groupe.dart';
import '../../core/theme/app_gabarit.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/groupe_reglages.dart';
import '../acces_finance/bandeau_paiement_attendu.dart';
import '../accueil_eleve/accueil_eleve_page.dart' show seuilImminence;
import '../accueil_famille/ancre_horloge_serveur.dart';
import '../accueil_famille/bascule_serveur.dart';
import '../accueil_famille/salle_rejoignable.dart';
import '../accueil_famille/seances_reportees_famille.dart';
import '../com_annonces/annonces_de_classe.dart';
import '../com_messages/entree_messages_contexte.dart';
import '../suivi_foyer/carte_suivi_pedagogique.dart';
import '../tc_espace_groupe/bloc_cartes_classe.dart';
import 'carte_seance_classe.dart';
import 'contexte_classe.dart';

/// La Classe d'un eleve du foyer, vue par le tuteur
/// (`/tuteur/classes/:classeId?eleve=`, lot C, sous-paquet 2).
///
/// Maquette M1 (planche « Observation tuteur », telephone) ; tablette large
/// et bureau derives en deux colonnes de l'Accueil bureau (manifeste,
/// section 2) :
///
/// - en-tete : nom de la classe, « prenom · Sayyid prenom », disque retour
///   vers l'Accueil, cloche de la coquille ;
/// - la carte de classe : enseignant, parcours, prochaine seance,
///   observation ;
/// - UNE carte groupee de rubriques a filets : Planning, Travail a preparer,
///   Bibliotheque, Progression, Historique.
///
/// **Aucune entree « Rejoindre »** : la salle n'est pas ouverte au tuteur ;
/// il observe par l'entree du lot O, selon la politique serveur.
class ClasseTuteurPage extends ConsumerStatefulWidget {
  /// Cree la page.
  const ClasseTuteurPage({
    required this.classeId,
    super.key,
    this.eleveId,
    this.horloge = DateTime.now,
  });

  /// La classe (groupe) affichee.
  final String classeId;

  /// L'eleve concerne (`?eleve=`), s'il est donne.
  final String? eleveId;

  /// L'horloge de l'appareil, pour mesurer un ecoulement seulement.
  final DateTime Function() horloge;

  @override
  ConsumerState<ClasseTuteurPage> createState() => _ClasseTuteurPageEtat();
}

class _ClasseTuteurPageEtat extends ConsumerState<ClasseTuteurPage>
    with AncreHorlogeServeur<ClasseTuteurPage> {
  @override
  DateTime Function() get horlogeAppareil => widget.horloge;

  @override
  Widget build(BuildContext context) {
    final DateTime? maintenant = maintenantServeur();
    return CadreClasse(
      cle: (classeId: widget.classeId, eleveId: widget.eleveId),
      sousTitre: (ContexteClasse c) => t.classe.sousTitre(
        prenom: c.eleve.prenom,
        enseignant: LibellesGroupe.enseignantNomme(c.classe.classe.enseignant),
      ),
      onRetour: () => retourBureau(context, repli: Routes.tuteurAccueil),
      // « Essayer » devient « Rejoindre la salle » a T-5 pile, au meme instant
      // que l'Accueil et le cercle Compte (un seul minuteur, sur l'ancre
      // serveur).
      construire: (ContexteClasse c) => BasculeEntreeEleves(
        eleveIds: <String>[c.eleveId],
        maintenantServeurUtc: maintenant,
        constructeur: (DateTime? instant) =>
            _Contenu(contexte: c, maintenantServeurUtc: instant),
      ),
    );
  }
}

/// R-16 : vrai quand la carte de seance passe avant les annonces de la Classe.
/// Une seance ouverte (salle ouverte, en direct, prolongee) ou qui commence
/// bientot (dans moins de [seuilImminence], le seuil « C'est bientot » de
/// l'Accueil eleve) ne doit pas finir sous le pli ; sinon l'annonce reste en
/// haut.
///
/// Pure, a l'instant serveur : sans horloge serveur, aucun etat d'ouverture
/// n'est affirme et l'annonce garde la tete.
bool seanceAvantAnnonces(
  SeanceFamille? seance, {
  required DateTime? maintenantServeurUtc,
}) {
  if (seance == null) return false;
  return switch (etatSeanceFamille(
    seance,
    maintenantServeurUtc: maintenantServeurUtc,
  )) {
    EtatSeanceFamille.salleOuverte ||
    EtatSeanceFamille.enDirect ||
    EtatSeanceFamille.prolongee => true,
    EtatSeanceFamille.aVenir => switch (restantAvant(
      seance,
      maintenantServeurUtc: maintenantServeurUtc,
    )) {
      final Duration reste => reste <= seuilImminence,
      null => false,
    },
    _ => false,
  };
}

/// Le corps de la Classe, une fois la classe et l'eleve connus.
class _Contenu extends ConsumerWidget {
  const _Contenu({required this.contexte, required this.maintenantServeurUtc});

  final ContexteClasse contexte;
  final DateTime? maintenantServeurUtc;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String eleveId = contexte.eleveId;
    final String classeId = contexte.classeId;
    final GoRouter routeur = GoRouter.of(context);

    // La prochaine seance de l'eleve (K2). Un eleve n'a qu'une classe active a
    // la fois (`groupe_membres_actif_uidx`, `0017`) ; une seance qui se dit
    // d'une AUTRE classe est ecartee, une seance sans classe connue est gardee.
    final AsyncValue<SeanceFamille?> lue = ref.watch(
      prochaineSeanceProvider(eleveId),
    );
    final String? classeDeLaSeance = lue.value?.groupeId;
    final AsyncValue<SeanceFamille?> seance =
        classeDeLaSeance != null && classeDeLaSeance != classeId
        ? const AsyncValue<SeanceFamille?>.data(null)
        : lue;

    final Gabarit gabarit = AppGabarit.de(context);
    final bool large = classeEnColonnes(context);

    final Widget carteSeance = CarteSeanceClasse(
      contexte: contexte,
      seance: seance,
      maintenantServeurUtc: maintenantServeurUtc,
      compact: gabarit == Gabarit.mobile,
      onReessayerSeance: () => ref.invalidate(prochaineSeanceProvider(eleveId)),
    );
    // À l'heure du cours, « Rejoindre la salle » reste le seul bouton plein.
    final SalleDeLEleve salle = ref.watch(
      salleDeLEleveProvider((
        eleveId: eleveId,
        maintenantServeurUtc: maintenantServeurUtc,
      )),
    );
    final bool auCours =
        salle.rejoignable && salle.reellementOuverte(maintenantServeurUtc);
    // Une seance que personne n'a donnee se dit ici comme sur l'accueil.
    final Widget carte = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        BandeauPaiementAttendu(
          eleveId: eleveId,
          prenom: eleveId == ref.watch(sessionProvider).profileId
              ? null
              : contexte.eleve.prenom,
          enSecond: auCours,
          ecartApres: Ecart.vLg,
        ),
        PaiementDabord(
          du: paiementAttenduDe(ref, eleveId) != null,
          child: carteSeance,
        ),
        BlocSeancesReporteesFamille(eleveId: eleveId),
      ],
    );

    // Les rubriques en deux groupes, ce qu'on suit d'un regard (semaine,
    // travail, progression, historique), puis les documents. Memes lignes,
    // memes adresses (`segmentsClasse`) : seul le regroupement change.
    final Widget rubriques = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        GroupeReglages(
          titre: t.classe.groupeSuivre,
          lignes: <LigneRubrique>[
            // La semaine de tous les enfants, cette classe comprise.
            LigneRubrique(
              icone: AppIcons.journee,
              libelle: t.semaine.titre,
              onPress: () =>
                  unawaited(routeur.push<void>(Routes.tuteurSemaine)),
            ),
            for (final (String segment, AppIcon icone, String libelle)
                in <(String, AppIcon, String)>[
                  ('travail', AppIcons.lecon, t.classe.travail),
                  ('progression', AppIcons.suivi, t.classe.progression),
                ])
              LigneRubrique(
                icone: icone,
                libelle: libelle,
                onPress: () => unawaited(
                  routeur.push<void>(cheminClasse(classeId, eleveId, segment)),
                ),
              ),
            // L'Historique de l'eleve (mapping 7.1, ligne 26) : la destination
            // Historique de la coquille, pas une copie. Chaque cours y dit sa
            // classe.
            LigneRubrique(
              icone: AppIcons.historique,
              libelle: t.classe.historique,
              onPress: () => routeur.go(
                Uri(
                  path: Routes.tuteurSuivi,
                  queryParameters: <String, String>{'eleve': eleveId},
                ).toString(),
              ),
            ),
          ],
        ),
        Ecart.vLg,
        GroupeReglages(
          lignes: <LigneRubrique>[
            LigneRubrique(
              icone: AppIcons.bibliotheque,
              libelle: t.classe.ressources,
              onPress: () => unawaited(
                routeur.push<void>(
                  cheminClasse(classeId, eleveId, 'ressources'),
                ),
              ),
            ),
          ],
        ),
      ],
    );

    // L5 : « Ou en est {prenom} », la priorite n 1 de la vision du 05/11,
    // reprise du bloc de l'Historique (`suivi_pedagogique_eleve`, jamais un
    // calcul ici). Sans source, rien : le bloc se tait de lui-meme.
    final Widget ouEnEst = CarteSuiviPedagogique(
      eleveId: eleveId,
      prenom: contexte.eleve.prenom,
    );

    // Les cartes que l'enseignant de la Classe compose, en lecture pour le
    // tuteur (la capacite de modifier vient de leur lecture).
    final Widget cartes = BlocCartesClasse(groupeId: classeId);
    // Sans serveur, ni bloc de cartes ni son ecart.
    final bool cartesOuvertes = ref.watch(cartesClasseOuvertesProvider);

    // Les emplacements des Communications, vides tant que leurs voies ne les
    // remplissent pas (annonces de la Classe en tete, entree des Messages apres
    // les rubriques) ; la page dit de quel cote poser l'ecart, rendu seulement
    // quand l'emplacement rend quelque chose. R-16 : une seance ouverte ou
    // proche passe avant les annonces.
    final bool seanceEnTete = seanceAvantAnnonces(
      seance.value,
      maintenantServeurUtc: maintenantServeurUtc,
    );
    final Widget annonces = AnnoncesDeClasse(
      classeId: classeId,
      ecartAvant: seanceEnTete ? Ecart.vLg : null,
      ecartApres: seanceEnTete ? null : Ecart.vLg,
    );
    final Widget messages = EntreeMessagesContexte(
      type: TypeObjetLie.classe,
      objetId: classeId,
      ecartAvant: Ecart.vLg,
    );

    if (!large) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: seanceEnTete
            ? <Widget>[
                carte,
                annonces,
                Ecart.vLg,
                ouEnEst,
                rubriques,
                messages,
                if (cartesOuvertes) ...<Widget>[Ecart.vSection, cartes],
              ]
            : <Widget>[
                annonces,
                carte,
                Ecart.vLg,
                ouEnEst,
                rubriques,
                messages,
                if (cartesOuvertes) ...<Widget>[Ecart.vSection, cartes],
              ],
      );
    }
    // Tablette large et bureau : deux colonnes, 3/5 · 2/5, comme
    // l'Accueil bureau (V2 A) ; la carte a gauche, les rubriques a droite.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (!seanceEnTete) annonces,
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            // R-16 : seance en tete, les annonces suivent la carte, dans sa
            // colonne.
            Expanded(
              flex: 60,
              // Les cartes de la Classe sous sa carte.
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  carte,
                  Ecart.vLg,
                  ouEnEst,
                  if (seanceEnTete) annonces,
                  if (cartesOuvertes) ...<Widget>[Ecart.vSection, cartes],
                ],
              ),
            ),
            Ecart.hLg,
            Expanded(
              flex: 40,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[rubriques, messages],
              ),
            ),
          ],
        ),
      ],
    );
  }
}
