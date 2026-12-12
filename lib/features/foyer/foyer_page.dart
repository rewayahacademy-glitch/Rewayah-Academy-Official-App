import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;
import 'package:go_router/go_router.dart';

import '../../core/appairage/service_appairage.dart';
import '../../core/capacites/capacite_indisponible.dart';
import '../../core/capacites/port_accents_profils.dart';
import '../../core/capacites/port_classes_foyer.dart';
import '../../core/capacites/port_identite_titulaire.dart';
import '../../core/finance/finances_profil.dart';
import '../../core/foyer/selection_eleve.dart';
import '../../core/i18n/elision.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/offres/offre_horaire.dart';
import '../../core/offres/service_offres.dart';
import '../../core/reseau/etat_sans_donnees.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/router/retour_bureau.dart';
import '../../core/router/routes.dart';
import '../../core/session/session_controleur.dart' show sessionProvider;
import '../../core/theme/accent_profil.dart';
import '../../core/theme/app_gabarit.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/bloc_asynchrone.dart';
import '../../core/widgets/etat_systeme.dart';
import '../../core/widgets/groupe_reglages.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/pile_cartes.dart';
import '../../core/widgets/skeleton.dart';
import '../compte/compte_tuteur_page.dart' show CarteIdentiteCompte;
import '../compte/donnees_compte.dart'
    show identiteTitulaireProvider, profilEleveTitulaireExisteProvider;
import 'carte_dette_famille.dart';
import 'finances_foyer.dart';
import 'foyer_second_adulte.dart';
import 'ligne_membre.dart';
import 'photo_eleve.dart';
import 'place_adulte.dart';
import 'routes_n2_foyer_adulte.dart' show RoutesN2;
import 'transactions_foyer.dart';

/// L'horloge du Foyer, pour dire qu'une echeance d'acces est passee.
///
/// Un provider plutot qu'un appel direct a `DateTime.now` : les tests fixent
/// l'instant, l'application garde l'horloge de l'appareil.
final Provider<DateTime Function()> horlogeFoyerProvider =
    Provider<DateTime Function()>((Ref ref) => DateTime.now);

/// Les classes d'un membre du foyer (port K6 `PortClassesFoyer`).
///
/// En production, le port n'a pas encore de service (DB-TRV-07, adaptateur du
/// lot C) : la lecture rend `CapaciteIndisponible`, et la page le dit une fois
/// au lieu d'inventer une classe ou une absence de classe.
final FutureProviderFamily<List<ClasseFoyer>, String> classesMembreProvider =
    FutureProvider.family<List<ClasseFoyer>, String>(
      (Ref ref, String eleveId) =>
          ref.watch(portClassesFoyerProvider).classesDe(eleveId),
    );

/// Le Foyer (`/tuteur/foyer`, deuxieme destination du tuteur).
///
/// Aucune maquette haute fidelite : la composition derive du manifeste
/// visuel (section 2, ligne `/tuteur/foyer`) : contenu de l'ancienne capture
/// « Foyer Member », rendu des lignes de rubrique de « Mon compte ». Titre,
/// action « Ajouter un profil eleve » en tete, les membres en UN groupe a
/// filets (prenom, classe quand elle est connue, statut d'acces en texte,
/// chevron vers la fiche), les appareils partages en une ligne vers l'ecran
/// du lot D, et l'option discrete « Creer mon profil eleve ». Aucun compteur
/// decoratif. Des la tablette, les cartes en grille et, sous elles, la vue
/// financiere, les transactions et les annexes (FI-5b, R1-04).
///
/// **Ma famille du titulaire adulte** (EA-5, EA-5c) : quand
/// [foyerTitulaireProvider] rend une valeur, la meme page devient « Ma
/// famille » : la carte du titulaire EN TETE, y compris sur telephone
/// (planches 3.1 et 6, decision E6), le groupe « Forfait famille » (la ligne
/// de la place adulte, F21, et, apres un refus, « Faire une nouvelle
/// demande », E5), les profils eleves, « Ajouter un profil eleve » sous eux
/// sur telephone (planche 3.1), puis « Paiements du foyer », les appareils,
/// et au pied « A propos du forfait famille » (planche 2.1) et « Creer mon
/// profil eleve » (garde, planche 2.3 G, decision E6 ; il ouvre
/// `CreerMonProfilPage`, N2, FA5). Sans valeur (le cas du tuteur
/// aujourd'hui, EA-BR-14), rien ne change.
class FoyerPage extends ConsumerWidget {
  /// Cree la page.
  const FoyerPage({
    super.key,
    this.onAller,
    this.onPlaceAdulte,
    this.onPaiementsFoyer,
    this.onAProposForfait,
    this.onNouvelleDemande,
  });

  /// Ouvre un chemin du Foyer (ajout, fiche, appareils) ; par defaut, le
  /// routeur. La demonstration adulte y garde la personne dans sa coquille.
  final void Function(String chemin)? onAller;

  /// Ouvre la place adulte quand sa ligne est une action (EA-6, EA-8).
  final VoidCallback? onPlaceAdulte;

  /// Ouvre les paiements du foyer (EA-9).
  final VoidCallback? onPaiementsFoyer;

  /// Ouvre « A propos du forfait famille » ; par defaut, la page est poussee
  /// sur le navigateur.
  final VoidCallback? onAProposForfait;

  /// Relance l'invitation apres un refus de validation (E5, doc section
  /// 10.3). Sans lui, le bouton n'est pas pose.
  final VoidCallback? onNouvelleDemande;

  /// La carte du titulaire.
  static const Key titulaireKey = Key('foyer.titulaire');

  /// « Recharger » (nom lu « Recharger {prenom} ») sous la carte d'un
  /// enfant (FI-4).
  static Key rechargerPourKey(String eleveId) =>
      Key('foyer.finances.recharger.$eleveId');

  /// « Voir le détail » sous la carte d'un enfant finance : sa fiche
  /// Finances (FI-4, revue FI-VAGUE-R R1-08).
  static Key voirDetailKey(String eleveId) =>
      Key('foyer.finances.voirDetail.$eleveId');

  /// L'action « Ajouter un profil eleve » de l'en-tete.
  static const Key ajouterKey = Key('foyer.ajouter');

  /// Le groupe des profils eleves.
  static const Key membresKey = Key('foyer.membres');

  /// La section des appareils partages.
  static const Key appareilsKey = Key('foyer.appareils');

  /// Le lien « Creer mon profil eleve ».
  static const Key monProfilKey = Key('foyer.monProfil');

  /// Le Foyer vide de l'adulte qui suit lui-meme les cours (UX-023).
  static const Key videMoiKey = Key('foyer.vide.moi');

  /// Le lien « Relire les classes » apres un echec de lecture.
  static const Key relireClassesKey = Key('foyer.relireClasses');

  /// La phrase qui dit que l'inscription en cours ne se lit pas.
  static const Key inscriptionIllisibleKey = Key('foyer.inscriptionIllisible');

  void _aProposForfait(BuildContext context) {
    final VoidCallback? propre = onAProposForfait;
    if (propre != null) {
      propre();
      return;
    }
    // TRANSITIONS (11/11/2026) : une page du routeur, donc la descente du
    // catalogue, le geste de retour et les boutons du navigateur.
    unawaited(GoRouter.of(context).push(RoutesN2.foyerAProposForfait));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Gabarit gabarit = AppGabarit.de(context);
    final bool bureau = gabarit == Gabarit.desktop;
    final GoRouter? routeur = GoRouter.maybeOf(context);
    void aller(String chemin) {
      final void Function(String chemin)? propre = onAller;
      if (propre != null) {
        propre(chemin);
      } else {
        // NAV-FAMILLE-ENSEIGNANT : tout ce que la liste ouvre descend
        // (empile) ; le retour la rend avec sa position.
        if (routeur != null) unawaited(routeur.push<void>(chemin));
      }
    }

    final AsyncValue<FoyerTitulaireVM> lectureAdulte = ref.watch(
      foyerTitulaireProvider,
    );
    // Seul « pas titulaire » (`CapaciteIndisponible`) rend le Foyer du tuteur.
    // Le chargement et toute autre erreur se disent comme tels (squelette,
    // puis erreur avec « Reessayer ») : jamais le Foyer du tuteur montre en
    // silence a un titulaire adulte, ni un saut de mise en page.
    if (lectureAdulte.hasError
        ? lectureAdulte.error is! CapaciteIndisponible
        : !lectureAdulte.hasValue) {
      return PageShell(
        child: BlocAsynchrone<FoyerTitulaireVM>(
          valeur: lectureAdulte,
          squelette: const Skeleton.liste(),
          onReessayer: () => ref.invalidate(foyerTitulaireProvider),
          construire: (FoyerTitulaireVM _) => const SizedBox.shrink(),
        ),
      );
    }
    final FoyerTitulaireVM? adulte = lectureAdulte.hasError
        ? null
        : lectureAdulte.requireValue;

    // L'action d'ajout tient a droite du titre sur bureau. En dessous de
    // 1200, le titre, la bascule de theme, la cloche et le libelle complet
    // ne tiennent pas toujours sur une ligne (358 sur telephone) : pour le
    // tuteur, elle passe juste sous le titre, hors de la zone defilante ; pour
    // le titulaire adulte, sous les profils eleves, apres la carte du
    // titulaire qui reste en tete (planche 3.1, decision E6). Une seule
    // action, un seul endroit. CTA dominant « libelle + fleche » (03, section
    // 3 point 3).
    //
    // Avec les finances rendues, « Recharger plusieurs profils » est le seul
    // bouton plein et l'ajout passe en secondaire, a sa place (Q-FI-2,
    // E-17, revue FI-VAGUE-R R1-01). Sans source de paiement (production),
    // en chargement ou en erreur, « Ajouter un profil eleve » est le bouton
    // plein (FI-Q1 (a), decide par delegation le 05/10).
    final AsyncValue<FinancesFoyer> finances = ref.watch(financesFoyerProvider);
    final bool avecFinances = financesDisponibles(finances);
    final Widget ajouter = ActionPrincipale(
      key: ajouterKey,
      libelle: t.foyer.ajouterProfil,
      niveau: rechargePosee(finances)
          ? NiveauAction.secondaire
          : NiveauAction.principale,
      fleche: true,
      pleineLargeur: gabarit == Gabarit.mobile,
      onPress: () => aller(Routes.tuteurAjouterEnfant),
    );

    // FI-5b : des la tablette, la synthese et les cartes des enfants sur
    // toute la largeur utile, les cartes en grille (guide V4 §5.1
    // « Desktop », maquette 05 ; revue FI-VAGUE-R R1-04). Le titulaire
    // adulte a la meme composition (E-11, R1-06) : sa carte et sa place en
    // tete, puis la meme synthese et les memes cartes.
    final bool large = gabarit.estLarge;
    // L3 : sur bureau, la synthese des soldes et la dette de la famille
    // gardent TOUTE la largeur, en tete, au-dessus des deux colonnes
    // (« quatre blocs cote a cote », FI-5, R1-03 ; la dette en tete, F-36).
    // Elles ne sont posees la que quand les profils sont rendus, comme
    // avant ; le titulaire adulte garde sa carte en tete (E6) : pour lui, la
    // synthese reste dans la colonne des profils.
    final bool teteHaute =
        bureau && adulte == null && profilsRendus(lireProfilsFoyer(ref));
    final Widget profils = KeyedSubtree(
      key: membresKey,
      child: _Membres(aller, grille: large, avecTete: !teteHaute),
    );
    final VoidCallback? nouvelleDemande = onNouvelleDemande;
    final Widget membres = adulte == null
        ? profils
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              // PROFIL-TITULAIRE (garde-cap, 07/11/2026) : une seule carte
              // par personne. Quand son profil eleve est dans « Profils
              // eleves » (`profils_du_foyer_v`), le titulaire n'a plus que sa
              // carte « Vous ». Cette carte-ci ne portait aucun geste
              // (identite seule) : rien ne devient inaccessible, la place
              // adulte et les paiements restent dessous.
              if (!titulaireDansProfils(ref)) ...<Widget>[
                KeyedSubtree(key: titulaireKey, child: _CarteTitulaire(adulte)),
                Ecart.vSection,
              ],
              GroupeReglages(
                key: lignePlaceAdulteKey,
                titre: t.adulte.famille.forfaitFamille,
                lignes: <LigneRubrique>[
                  lignePlaceAdulte(adulte, onPress: onPlaceAdulte),
                ],
              ),
              // Validation refusee : une nouvelle demande, action secondaire
              // juste sous sa ligne d'etat. Le seul bouton plein reste celui
              // de la page : « Recharger plusieurs profils » quand les
              // finances sont rendues, sinon « Ajouter un profil eleve »
              // (R1-01).
              if (placePermetNouvelleDemande(adulte.place) &&
                  nouvelleDemande != null) ...<Widget>[
                Ecart.vLg,
                // Compact au bord de fin : l'action qui poursuit (contrat B,
                // revue EA-R m1). `IntrinsicWidth` : sans lui,
                // `ActionPrincipale` s'etire a toute la colonne meme avec
                // `pleineLargeur: false` (son `Container.alignment`, motif
                // deja contourne ainsi ailleurs) ; borne par la colonne, le
                // libelle passe a la ligne a 200 %.
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: IntrinsicWidth(
                    child: ActionPrincipale(
                      key: nouvelleDemandeKey,
                      libelle: t.adulte.famille.place.nouvelleDemande,
                      niveau: NiveauAction.secondaire,
                      pleineLargeur: false,
                      onPress: nouvelleDemande,
                    ),
                  ),
                ),
              ],
              Ecart.vSection,
              profils,
              // 16 entre les profils et leur action (contrat A, revue EA-R m2).
              if (!bureau) ...<Widget>[Ecart.vLg, ajouter],
            ],
          );
    // L3 (maquettes famille, 11/12/2026) : ce qui n'est pas un profil se
    // range en deux blocs, « Appareils partages » et « Actions utiles » (les
    // gestes de la famille : inviter, paiements du foyer), suivis des deux
    // liens du pied. Ordinateur : colonne de droite ; tablette : deux colonnes
    // sous les profils ; telephone : l'un sous l'autre. Aucune ligne retiree.
    final Widget appareilFamilial = KeyedSubtree(
      key: appareilsKey,
      child: GroupeReglages(
        titre: t.foyer.appareilsPartages,
        lignes: <LigneRubrique>[
          LigneRubrique(
            icone: AppIcons.appareil,
            libelle: t.foyer.appareilsFoyer,
            legende: t.foyer.appareilsFoyerLegende,
            onPress: () => aller(Routes.tuteurFoyerAppareils),
          ),
        ],
      ),
    );
    final Widget pied = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        // Garde pour le titulaire adulte aussi (planche 2.3 G, decision E6).
        // Il ouvre `CreerMonProfilPage` (N2, FA5), qui lit l'existence du
        // profil et le cree (`creer_profil_eleve_titulaire`, 0052).
        // « A propos du forfait famille » le precede, en lien d'information
        // au pied de la page (planche 2.1 P, decision E6).
        if (adulte != null) ...<Widget>[
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: LienFleche(
              key: aProposForfaitKey,
              libelle: t.adulte.famille.aProposForfait,
              onPress: () => _aProposForfait(context),
            ),
          ),
          // Deux liens, deux cibles : jamais colles, meme a 200 %.
          Ecart.vSm,
        ],
        // UX-023 : plus de « Créer mon profil élève » a qui l'a deja ; la
        // page qu'il ouvre le disait apres coup (« rien a créer »).
        if (!monProfilEleveConfirme(ref))
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: LienFleche(
              key: monProfilKey,
              libelle: t.foyer.creerMonProfil,
              onPress: () => aller(Routes.tuteurAjouterPourMoi),
            ),
          ),
      ],
    );
    Widget actionsUtiles({required bool espaceDessus}) => _ActionsUtiles(
      aller: aller,
      adulte: adulte != null,
      onPaiementsFoyer: onPaiementsFoyer,
      espaceDessus: espaceDessus,
    );
    final Widget droite = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        appareilFamilial,
        actionsUtiles(espaceDessus: true),
        Ecart.vXxl,
        pied,
      ],
    );
    // Sous le bureau : tablette, deux colonnes egales ; telephone, une pile.
    final Widget annexes = gabarit == Gabarit.tablette
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(child: appareilFamilial),
              Ecart.hXxl,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    actionsUtiles(espaceDessus: false),
                    Ecart.vXxl,
                    pied,
                  ],
                ),
              ),
            ],
          )
        : droite;

    return PageShell(
      // ONGLETS-FAMILLE : le Foyer est range sous Compte, son parent : la
      // fleche (comme le retour systeme) y ramene.
      onRetour: () => retourBureau(context, repli: Routes.tuteurCompte),
      // En-tete sobre (K-42 point 5) : « Ma famille » pour le titulaire
      // adulte, comme sa ligne de Mon espace.
      titre: adulte == null ? t.foyer.titre : t.adulte.famille.maFamille,
      // « Soldes et paiements » quand les finances sont lues, rendues ou en
      // echec (maquettes 03 et 05, R1-09 : le titre de la synthese, qui dit
      // alors son contenu ou son erreur) ; pendant le chargement et sans
      // source (production), le sous-titre d'avant : jamais un sous-titre
      // pose une image puis retire (contre-revue FI-VAGUE-CORR).
      sousTitre: avecFinances && (finances.hasValue || finances.hasError)
          ? t.foyer.finances.titre
          : adulte == null
          ? t.foyer.sousTitre
          : null,
      actionsEntete: <Widget>[if (bureau) ajouter],
      entete: bureau || adulte != null
          ? null
          : Align(alignment: AlignmentDirectional.centerStart, child: ajouter),
      child: large
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                // N2 : ce qui attend une reponse, en tete (alerte d'abord).
                AlertesSecondAdulte(aller: aller),
                if (teteHaute)
                  SyntheseSoldesFoyer(
                    onRechargerPlusieurs: () =>
                        aller(Routes.tuteurFoyerRecharge),
                  ),
                if (teteHaute) const CarteDetteFamille(),
                if (bureau)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Expanded(flex: 3, child: membres),
                      Ecart.hXxl,
                      Expanded(flex: 2, child: droite),
                    ],
                  )
                else ...<Widget>[membres, Ecart.vSection, annexes],
                _FinancesFoyer(
                  aller: aller,
                  bureau: bureau,
                  onVoirTout: adulte == null ? null : onPaiementsFoyer,
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                // N2 : ce qui attend une reponse, en tete (alerte d'abord).
                AlertesSecondAdulte(aller: aller),
                membres,
                Ecart.vSection,
                annexes,
              ],
            ),
    );
  }
}

/// Sous les profils, des la tablette : « Vue financiere du foyer » et
/// « Dernieres transactions » (FI-5b, R1-04). Sur bureau, cote a cote
/// (maquette 05) sur toute la largeur, sous les deux colonnes ; a la tablette,
/// l'un sous l'autre, jamais deux colonnes serrees. Sans source (production),
/// rien : aucun bloc d'argent.
class _FinancesFoyer extends ConsumerWidget {
  const _FinancesFoyer({
    required this.aller,
    required this.bureau,
    this.onVoirTout,
  });

  final void Function(String chemin) aller;

  final bool bureau;

  final VoidCallback? onVoirTout;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool avecTransactions = transactionsDisponibles(
      ref.watch(derniersMouvementsFoyerProvider),
    );
    final bool avecVue = financesDisponibles(ref.watch(financesFoyerProvider));
    if (!avecVue && !avecTransactions) return const SizedBox.shrink();
    final Widget vue = VueFinanciereFoyer(
      onNosPrix: () => aller(Routes.tuteurFoyerPrix),
    );
    final Widget transactions = DernieresTransactionsFoyer(
      aller: aller,
      onVoirTout: onVoirTout,
    );
    if (!bureau) {
      return Padding(
        padding: const EdgeInsets.only(top: AppSpacing.section),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (avecVue) ...<Widget>[vue, Ecart.vSection],
            if (avecTransactions) transactions,
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.section),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (avecVue) Expanded(flex: 2, child: vue),
          if (avecVue && avecTransactions) Ecart.hXxl,
          if (avecTransactions) Expanded(flex: 3, child: transactions),
          // Une seule des deux : sa largeur de colonne, jamais etiree.
          if (!avecVue || !avecTransactions) const Spacer(flex: 2),
        ],
      ),
    );
  }
}

/// « Actions utiles » (L3, maquette famille) : les gestes de la famille qui ne
/// concernent pas un profil, en UN groupe a filets. Inviter un second adulte
/// (ou demander la reprise), « Paiements du foyer » du titulaire adulte. Sans
/// geste : rien, jamais un titre sans ligne.
class _ActionsUtiles extends ConsumerWidget {
  const _ActionsUtiles({
    required this.aller,
    required this.adulte,
    required this.espaceDessus,
    this.onPaiementsFoyer,
  });

  final void Function(String chemin) aller;

  final bool adulte;

  final VoidCallback? onPaiementsFoyer;

  /// Vrai : l'ecart de section au-dessus (le bloc suit un autre).
  final bool espaceDessus;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final LigneRubrique? secondAdulte = LignesSecondAdulte.ligne(ref, aller);
    final List<LigneRubrique> lignes = <LigneRubrique>[
      ?secondAdulte,
      // Une ligne vers la page des paiements du foyer (EA-9), sur tous les
      // gabarits. Les soldes ne sont plus repetes ici : la synthese et les
      // cartes des enfants les portent (E-11, revue FI-VAGUE-R R1-06).
      if (adulte)
        LigneRubrique(
          cle: paiementsFoyerKey,
          icone: AppIcons.finance,
          libelle: t.adulte.famille.paiementsFoyer,
          onPress: onPaiementsFoyer,
        ),
    ];
    if (lignes.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.only(top: espaceDessus ? AppSpacing.section : 0),
      child: GroupeReglages(titre: t.foyer.actionsUtiles, lignes: lignes),
    );
  }
}

/// La largeur minimale d'une carte d'enfant en grille, a texte normal : le
/// prenom, la legende, les pastilles et les lignes solde / prochain debit
/// sans coupure. Multipliee par l'echelle du texte : a texte agrandi, moins
/// de colonnes, jamais une carte plus etroite que son contenu.
///
/// 300 : deux colonnes des 632 px utiles (la tablette de 768, R1-04), trois
/// a 1440.
const double _largeurMinCarte = 300;

/// Au plus trois cartes cote a cote (maquette 05).
const int _colonnesMax = 3;

/// Les cartes des enfants en grille (FI-5b) : autant de colonnes que la
/// largeur en tient, de une a trois. Une seule colonne : la pile d'avant.
class _GrilleCartes extends StatelessWidget {
  const _GrilleCartes(this.cartes);

  final List<Widget> cartes;

  @override
  Widget build(BuildContext context) {
    final double echelle = MediaQuery.textScalerOf(context).scale(1);
    return LayoutBuilder(
      builder: (BuildContext _, BoxConstraints contraintes) {
        final int colonnes =
            ((contraintes.maxWidth + AppSpacing.lg) /
                    (_largeurMinCarte * echelle + AppSpacing.lg))
                .floor()
                .clamp(1, _colonnesMax);
        if (colonnes == 1) return PileCartes(children: cartes);
        // Des rangees de cartes separees de 16 dans les deux sens (K-55) ;
        // la derniere rangee garde la largeur de colonne.
        return PileCartes(
          children: <Widget>[
            for (int debut = 0; debut < cartes.length; debut += colonnes)
              PileCartes(
                axe: Axis.horizontal,
                alignement: CrossAxisAlignment.start,
                children: <Widget>[
                  for (int i = debut; i < debut + colonnes; i++)
                    Expanded(
                      child: i < cartes.length
                          ? cartes[i]
                          : const SizedBox.shrink(),
                    ),
                ],
              ),
          ],
        );
      },
    );
  }
}

/// L'identifiant de la personne connectee, ou `null` quand la session ne se
/// lit pas (une demonstration sans session reelle) : rien n'est alors marque
/// « Vous », rien n'est masque.
String? personneConnectee(WidgetRef ref) {
  try {
    return ref.watch(sessionProvider).profileId;
  } on Object {
    return null;
  }
}

/// Vrai quand le profil eleve du titulaire connecte figure dans « Profils
/// eleves » (PROFIL-TITULAIRE, 07/11/2026) : sa carte d'adulte titulaire ne
/// se repete pas (une seule carte par personne, garde-cap).
bool titulaireDansProfils(WidgetRef ref) {
  final String? moi = personneConnectee(ref);
  if (moi == null) return false;
  final List<EleveDuFoyer>? eleves = ref.watch(elevesDuFoyerProvider).value;
  return eleves?.any((EleveDuFoyer e) => e.id == moi) ?? false;
}

/// Les membres : chargement, contenu, vide, erreur, hors ligne.
/// Vrai seulement quand le serveur confirme que la personne connectee a son
/// propre profil eleve (`profil_eleve_titulaire_existe`, 0056). Chargement ou
/// echec : faux, la page garde ses messages d'avant (UX-023).
bool monProfilEleveConfirme(WidgetRef ref) {
  final AsyncValue<bool> existe = ref.watch(profilEleveTitulaireExisteProvider);
  return existe.hasValue && !existe.hasError && existe.requireValue;
}

/// Les profils eleves du foyer, tels que la page les lit : la source
/// (`profils_du_foyer_v`) d'abord, pour que son echec se dise au lieu d'un
/// squelette sans fin (demande B-3).
AsyncValue<List<ProfilEleveFoyer>> lireProfilsFoyer(WidgetRef ref) {
  final AsyncValue<List<EleveDuFoyer>> source = ref.watch(
    elevesDuFoyerProvider,
  );
  return source.hasError
      ? AsyncValue<List<ProfilEleveFoyer>>.error(
          source.error!,
          source.stackTrace ?? StackTrace.empty,
        )
      : ref.watch(profilsElevesFoyerProvider);
}

/// Vrai quand la lecture rend au moins un profil : le contenu, ni chargement,
/// ni erreur, ni vide.
bool profilsRendus(AsyncValue<List<ProfilEleveFoyer>> profils) =>
    profils.hasValue && !profils.hasError && profils.requireValue.isNotEmpty;

class _Membres extends ConsumerWidget {
  const _Membres(this.aller, {this.grille = false, this.avecTete = true});

  /// Faux : la synthese des soldes et la dette sont posees au-dessus par la
  /// page (bureau, L3).
  final bool avecTete;

  final void Function(String chemin) aller;

  /// Vrai des la tablette : les cartes en grille.
  final bool grille;

  void _relire(WidgetRef ref) => ref.invalidate(elevesDuFoyerProvider);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // La source (`profils_du_foyer_v`) d'abord : pendant les nouvelles
    // tentatives automatiques de Riverpod, `profilsElevesFoyerProvider`
    // (K1, qui attend `elevesDuFoyerProvider.future`) reste en chargement
    // sans exposer l'echec (mesure : test `foyer_page_test.dart`, etat
    // « erreur »). L'echec de la source est donc lu ici, tel quel, pour que
    // la page dise l'erreur au lieu d'un squelette sans fin (demande B-3).
    final AsyncValue<List<ProfilEleveFoyer>> profils = lireProfilsFoyer(ref);
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    final bool monProfil = monProfilEleveConfirme(ref);

    // Sans reseau, un echec n'est pas « le serveur n'a pas repondu » : le
    // bandeau de `PageShell` dit le reseau, le bloc dit ce qui manque
    // (EA-HL-DOUBLE-1).
    if (sansDonneesHorsLigne(profils, horsLigne: horsLigne)) {
      return EtatSansDonnees(
        quoi: t.foyer.profilsSansDonnees,
        onAction: () => _relire(ref),
      );
    }

    return BlocAsynchrone<List<ProfilEleveFoyer>>(
      valeur: profils,
      squelette: const Skeleton.liste(),
      onReessayer: () => _relire(ref),
      // UX-023 (FOYER-UX, 06/11/2026) : l'adulte inscrit « pour moi » ne doit
      // jamais lire « Aucun profil élève ». Depuis PROFIL-TITULAIRE
      // (07/11/2026, migration 20261111100000), son profil eleve est DANS
      // cette liste (`profils_du_foyer_v`) ; ce message ne reste que pour une
      // base ou la migration n'est pas encore installee. Seul un « oui »
      // explicite du serveur change le message.
      vide: monProfil
          ? EtatSysteme(
              key: FoyerPage.videMoiKey,
              nature: NatureEtat.aucunResultat,
              titre: t.foyer.vide.moiTitre,
              phrase: t.foyer.vide.moiPhrase,
            )
          : EtatSysteme(
              nature: NatureEtat.aucunResultat,
              titre: t.foyer.vide.titre,
              phrase: t.foyer.vide.phrase,
            ),
      construire: (List<ProfilEleveFoyer> p) =>
          _ListeMembres(p, aller, grille: grille, avecTete: avecTete),
    );
  }
}

class _ListeMembres extends ConsumerWidget {
  const _ListeMembres(
    this.profils,
    this.aller, {
    required this.grille,
    required this.avecTete,
  });

  final bool avecTete;

  final List<ProfilEleveFoyer> profils;

  final void Function(String chemin) aller;

  final bool grille;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppPalette palette = AppPalette.of(context);
    final DateTime maintenant = ref.watch(horlogeFoyerProvider)();
    final String? moi = personneConnectee(ref);
    // L'inscription en cours de chaque membre sans classe connue
    // (`v_parcours_onboarding`, 0043). Non appliquee en production : la
    // lecture echoue, et la page le dit une fois au lieu d'inventer une
    // etape.
    final AsyncValue<List<ParcoursApprenant>> parcours = ref.watch(
      parcoursFoyerProvider,
    );

    bool classesIndisponibles = false;
    final List<String> classesEnEchec = <String>[];
    final List<Widget> cartes = <Widget>[];
    final AsyncValue<Map<String, AccentProfil>> accents = ref.watch(
      accentsProfilsProvider,
    );
    // FI-4 : la finance de chaque enfant, quand la source la rend.
    final Map<String, FinancesProfil> finances = financesParProfil(
      ref.watch(financesFoyerProvider),
    );
    for (final ProfilEleveFoyer profil in profils) {
      final ClasseMembre classe = classeMembreLue(
        ref.watch(classesMembreProvider(profil.eleveId)),
      );
      if (classeIndisponible(classe)) {
        classesIndisponibles = true;
      }
      if (classeEnEchec(classe)) {
        classesEnEchec.add(profil.eleveId);
      }
      final FinancesProfil? finance = finances[profil.eleveId];
      final String legende = legendeMembre(
        profil: profil,
        classe: classe,
        maintenant: maintenant,
        inscription: etapeInscriptionLue(parcours, profil.eleveId),
        // Une seule date pour une seule echeance (R1-11) : quand la
        // pastille de periode dit deja « Financé jusqu'au » ce jour-la,
        // la legende ne repete pas « Accès jusqu'au ».
        avecAcces: !memeEcheance(finance?.periode?.fin, profil.finAcces),
      );
      final Widget carte = CarteMembre(
        profil: profil,
        // PROFIL-TITULAIRE (garde-cap, 07/11/2026) : une seule carte par
        // personne. Le profil eleve du titulaire porte son prenom et
        // « Vous » ; il ouvre sa fiche eleve comme les autres.
        legende: profil.eleveId == moi
            ? '${t.foyer.membre.vous} · $legende'
            : legende,
        accent: accentLu(accents, profil.eleveId),
        finance: finance,
        onPress: () => aller(Routes.ficheElevePour(profil.eleveId)),
      );
      // Une action sous la carte, jamais dedans (aucun bouton dans un
      // bouton : toute la carte ouvre la fiche). « Recharger » quand le
      // profil en a besoin, le meme flux que la recharge de plusieurs
      // profils, l'enfant coche (guide V4 §4) ; sinon « Voir le détail »,
      // sa fiche Finances (02_DECOUPAGE FI-4, R1-08). Le prenom est dans le
      // nom lu, pas dans le libelle visible (R1-10).
      final LienFleche? action = finance == null
          ? null
          : aRecharger(finance)
          ? LienFleche(
              key: FoyerPage.rechargerPourKey(profil.eleveId),
              libelle: t.foyer.finances.recharger,
              libelleSemantique: t.foyer.finances.rechargerPour(
                prenom: profil.prenom,
              ),
              onPress: () =>
                  aller(Routes.rechargePour(<String>[profil.eleveId])),
            )
          : LienFleche(
              key: FoyerPage.voirDetailKey(profil.eleveId),
              libelle: t.foyer.finances.voirDetail,
              libelleSemantique: t.foyer.finances.voirDetailSemantique(
                dePrenom: deDevant(
                  profil.prenom,
                  cle: 'foyer.finances.voirDetailSemantique',
                ),
              ),
              onPress: () =>
                  aller(Routes.ficheEleveSousPage(profil.eleveId, 'finances')),
            );
      cartes.add(
        action == null
            ? carte
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  carte,
                  Ecart.vSm,
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: action,
                  ),
                ],
              ),
      );
    }

    final TextStyle note = palette.inkMuted.applyTo(
      Theme.of(context).textTheme.bodySmall ?? const TextStyle(),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        // FI-4 (guide V4 §5.1, maquette 03) : la synthese des soldes en tete,
        // puis les cartes des enfants.
        if (avecTete) ...<Widget>[
          SyntheseSoldesFoyer(
            onRechargerPlusieurs: () => aller(Routes.tuteurFoyerRecharge),
          ),
          // PAIEMENT-FAMILLE-ACCES (D7) : la dette de la famille, quand elle
          // existe ; rien sinon.
          const CarteDetteFamille(),
        ],
        // Une carte par enfant (maquette 11, K-62), separees par l'ecart des
        // jetons (K-55).
        Semantics(
          header: true,
          child: Text(
            // « Profils élèves » pour tous les titulaires (FI-Q3 (b), decide
            // par delegation le 05/10) : juste aussi quand le titulaire
            // adulte suit lui-meme des cours.
            t.foyer.membres,
            style: palette.inkStrong.applyTo(
              Theme.of(context).textTheme.titleMedium ?? const TextStyle(),
            ),
          ),
        ),
        Ecart.vSm,
        if (grille) _GrilleCartes(cartes) else PileCartes(children: cartes),
        if (classesIndisponibles) ...<Widget>[
          Ecart.vSm,
          Text(t.foyer.classesIndisponibles, style: note),
        ],
        if (parcours.hasError) ...<Widget>[
          Ecart.vSm,
          Text(
            key: FoyerPage.inscriptionIllisibleKey,
            t.foyer.inscriptionIllisible,
            style: note,
          ),
        ],
        if (classesEnEchec.isNotEmpty) ...<Widget>[
          Ecart.vSm,
          Text(t.foyer.classesEchec, style: note),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: LienFleche(
              key: FoyerPage.relireClassesKey,
              libelle: t.foyer.relireClasses,
              onPress: () {
                for (final String id in classesEnEchec) {
                  ref.invalidate(classesMembreProvider(id));
                }
              },
            ),
          ),
        ],
      ],
    );
  }
}

/// La carte du titulaire adulte : la carte d'identite du Compte, reprise
/// telle quelle (K-51), son role dit en une phrase entiere (« Vous etes
/// titulaire du foyer », K-41 ; libelle provisoire, lexique D4) et sa photo
/// (`PhotoEleve`, K-44). Aucune pastille pour l'etat normal (E12). Sa
/// lecture a ses propres etats : squelette, erreur avec « Reessayer », et,
/// sans reseau, « hors ligne » dit comme tel, comme les profils eleves.
class _CarteTitulaire extends ConsumerWidget {
  const _CarteTitulaire(this.vue);

  final FoyerTitulaireVM vue;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    // Hors ligne, une identite deja lue reste affichee ; sans elle, le bloc
    // dit ce qui manque, le bandeau dit le reseau (EA-HL-DOUBLE-1).
    final AsyncValue<IdentiteTitulaire> identite = lectureHorsLigne(
      ref.watch(identiteTitulaireProvider),
      horsLigne: horsLigne,
    );
    void relire() => ref.invalidate(identiteTitulaireProvider);
    if (sansDonneesHorsLigne(identite, horsLigne: horsLigne)) {
      return EtatSansDonnees(
        quoi: t.foyer.titulaireSansDonnees,
        onAction: relire,
      );
    }
    return BlocAsynchrone<IdentiteTitulaire>(
      valeur: identite,
      squelette: const Skeleton(hauteur: AppSpacing.respiration * 2),
      onReessayer: relire,
      construire: (IdentiteTitulaire lue) => CarteIdentiteCompte(
        identite: lue,
        large: AppGabarit.de(context).estLarge,
        role: t.adulte.famille.titulaire,
        pastilleEtatNormal: false,
        photo: (double diametre) => PhotoEleve(
          prenom: lue.prenom,
          cleAvatar: vue.cleAvatar,
          diametre: diametre,
        ),
      ),
    );
  }
}
