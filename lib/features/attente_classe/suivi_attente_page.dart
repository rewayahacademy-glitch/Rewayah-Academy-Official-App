/// L'ecran du suivi de l'attente de la classe, « comme une livraison ».
///
/// **Un seul ecran de suivi** (S6) : la carte compacte des accueils et les
/// notifications y menent, ils ne le dupliquent pas. Il sert le tuteur (un
/// suivi par enfant), l'eleve adulte et l'eleve de moins de 10 ans dans son
/// espace (version simple : tutoiement, aucun delai chiffre, rien sur
/// l'argent).
///
/// Il lit une seule source ([suivisAttenteProvider]) et ne decide rien : les
/// cinq etapes, leurs dates, le delai, le cas particulier et la carte de
/// l'enseignant viennent du serveur. Etats : chargement (`Skeleton`), contenu,
/// vide (« Vous n'avez pas encore choisi de classe » et le geste d'en choisir
/// une), erreur (« Reessayer »), hors ligne (bandeau de `PageShell` ; un bloc
/// `EtatSansDonnees` quand rien n'a pu etre lu).
///
/// La page defile, jamais un cadre. Un seul bouton plein : « Choisir un autre
/// creneau », quand une demande est close et que le serveur l'autorise
/// (capacite lue, jamais un role).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/attente_classe/modele_attente.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/reseau/etat_sans_donnees.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/router/retour_bureau.dart';
import '../../core/router/routes.dart';
import '../../core/theme/app_color_pair.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/bloc_asynchrone.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/etat_systeme.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/pile_cartes.dart';
import '../../core/widgets/skeleton.dart';
import '../nos_enseignants/ligne_nos_enseignants.dart';
import '../placer/enseignant_attendu.dart';
import '../placer/enseignant_trouve.dart';
import '../suivi_demandes/autre_creneau_propose.dart';
import '../suivi_demandes/libelles_suivi_demandes.dart'
    show deFuseau, joursEtHeuresDemande;
import '../suivi_famille/suivi_famille_page.dart'
    show CheminsSuivi, FriseDemandePage;
import 'carte_enseignant_attente.dart';
import 'frise_attente.dart';
import 'libelles_attente.dart';

/// Ou menent les liens du suivi : le meme ecran sert le tuteur, l'eleve adulte
/// et l'eleve de moins de 10 ans, sur leurs propres routes.
class CheminsAttente {
  /// Cree les chemins.
  const CheminsAttente({
    required this.detail,
    required this.accueil,
    this.choisir,
    this.choisirPour,
    this.classe,
    this.espaceEnfant = false,
  });

  /// Le detail d'une demande.
  final String Function(String demandeId) detail;

  /// Le repli du retour.
  final String accueil;

  /// Ou choisir une classe quand rien n'a ete demande ; nul quand ce profil
  /// n'a aucun parcours (l'enfant).
  final String? choisir;

  /// Ou choisir un autre creneau pour un eleve ; nul quand aucun parcours
  /// n'existe pour ce profil.
  final String Function(String eleveId)? choisirPour;

  /// La page de la classe, pour ce lecteur ; nul sans page.
  final String Function(String classeId)? classe;

  /// Vrai dans l'espace de l'enfant : l'ecran lui parle avec ses mots (6 a 9
  /// ans : sans date ni duree ; 10 a 17 ans : tutoiement). Faux pour le tuteur
  /// et pour l'eleve adulte, qui lisent avec les mots des adultes.
  final bool espaceEnfant;

  /// La famille (tuteur).
  static const CheminsAttente tuteur = CheminsAttente(
    detail: Routes.tuteurAttenteDemande,
    accueil: Routes.tuteurAccueil,
    choisir: Routes.tuteurAccueil,
    choisirPour: Routes.parcoursPour,
    classe: _classeTuteur,
  );

  /// L'eleve adulte autonome.
  static const CheminsAttente adulte = CheminsAttente(
    detail: Routes.eleveAdulteAttenteDemande,
    accueil: Routes.eleveAdulte,
    classe: _classeAdulte,
  );

  static String _classeTuteur(String id) => Routes.classePour(id);

  static String _classeAdulte(String _) => Routes.eleveAdulteClasse;

  /// L'eleve de moins de 10 ans, dans son espace.
  static const CheminsAttente enfant = CheminsAttente(
    detail: Routes.eleveAttenteDemande,
    accueil: Routes.eleve,
    espaceEnfant: true,
  );
}

/// L'ecran du suivi d'une demande.
class SuiviAttentePage extends ConsumerWidget {
  /// Cree l'ecran de la demande [demandeId].
  const SuiviAttentePage({
    required this.demandeId,
    required this.chemins,
    super.key,
  });

  /// La demande suivie.
  final String demandeId;

  /// Les destinations des liens.
  final CheminsAttente chemins;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    // Le tuteur et l'adulte lisent avec les mots des adultes ; l'enfant, dans
    // son espace, avec les siens.
    final bool simple = chemins.espaceEnfant;
    void relire() => ref.invalidate(suivisAttenteProvider);

    return PageShell(
      titre: simple ? t.suiviAttente.titreSimple : t.suiviAttente.titre,
      sousTitre: simple
          ? t.suiviAttente.contexteSimple
          : t.suiviAttente.contexte,
      onRetour: () => retourBureau(context, repli: chemins.accueil),
      child: Align(
        alignment: AlignmentDirectional.topStart,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppPage.largeurReglages),
          child: BlocAsynchrone<List<SuiviAttente>>(
            key: const ValueKey<String>('attente-bloc'),
            valeur: ref.watch(suivisAttenteProvider),
            squelette: const Skeleton.liste(lignes: 4),
            onReessayer: relire,
            vide: _Vide(chemins: chemins),
            erreurVersEtat: (Object _, VoidCallback? reessayer) => horsLigne
                ? EtatSansDonnees(
                    key: const ValueKey<String>('attente-sans-donnees'),
                    quoi: simple
                        ? t.suiviAttente.tu.sansDonnees
                        : t.suiviAttente.sansDonnees,
                    onAction: reessayer,
                  )
                : EtatSysteme(
                    key: const ValueKey<String>('attente-erreur'),
                    nature: NatureEtat.echecServeur,
                    phrase: simple
                        ? t.suiviAttente.tu.erreur
                        : t.suiviAttente.erreur,
                    onAction: reessayer,
                  ),
            construire: (List<SuiviAttente> lues) {
              final Iterable<SuiviAttente> trouvees = lues.where(
                (SuiviAttente s) => s.demandeId == demandeId,
              );
              return trouvees.isEmpty
                  ? _Introuvable(chemins: chemins)
                  : _Suivi(
                      suivi: trouvees.first.pourEspace(
                        espaceEnfant: chemins.espaceEnfant,
                      ),
                      chemins: chemins,
                    );
            },
          ),
        ),
      ),
    );
  }
}

/// Rien n'a ete demande : l'etat vide est juste (S9).
class _Vide extends StatelessWidget {
  const _Vide({required this.chemins});

  final CheminsAttente chemins;

  @override
  Widget build(BuildContext context) {
    final String? choisir = chemins.choisir;
    final bool enfant = choisir == null;
    return EmptyState(
      key: const ValueKey<String>('attente-vide'),
      message: enfant
          ? t.suiviAttente.vide.messageSimple
          : t.suiviAttente.vide.message,
      invitation: enfant
          ? t.suiviAttente.vide.invitationSimple
          : t.suiviAttente.vide.invitation,
      icone: AppIcons.creneaux,
      // Un vide « subi » ne propose rien : le geste de choisir une classe
      // n'existe que pour qui peut le faire (pas l'enfant).
      registre: enfant ? RegistreVide.subi : RegistreVide.actionnable,
      libelleAction: enfant ? null : t.suiviAttente.vide.action,
      onAction: enfant ? null : () => GoRouter.maybeOf(context)?.go(choisir),
    );
  }
}

class _Introuvable extends StatelessWidget {
  const _Introuvable({required this.chemins});

  final CheminsAttente chemins;

  @override
  Widget build(BuildContext context) => EmptyState(
    key: const ValueKey<String>('attente-introuvable'),
    message: chemins.espaceEnfant
        ? t.suiviAttente.tu.introuvable
        : t.suiviAttente.introuvable,
    icone: AppIcons.creneaux,
    registre: RegistreVide.actionnable,
    libelleAction: t.suiviAttente.retour,
    onAction: () => GoRouter.maybeOf(context)?.go(chemins.accueil),
  );
}

class _Suivi extends StatelessWidget {
  const _Suivi({required this.suivi, required this.chemins});

  final SuiviAttente suivi;
  final CheminsAttente chemins;

  Widget _frise(CarteEnseignantAttente? enseignant) => FriseAttente(
    suivi: suivi,
    apres: (int numero) => numero == 4 && enseignant != null
        ? CarteEnseignantAttenteVue(
            enseignant: enseignant,
            simple: estTu(suivi),
            peutSePresenter: !estTu(suivi),
          )
        : null,
  );

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final AppInkColor secondaire = palette.encreSecondaireSur(
      palette.surfaceCanvas,
    );
    final TextStyle detail = secondaire.applyTo(
      textes.bodySmall ?? const TextStyle(),
    );
    final CarteEnseignantAttente? enseignant = suivi.enseignant;
    final CreneauDemande? creneau = suivi.creneau;
    final String Function(String)? choisirPour = chemins.choisirPour;
    final bool cherche =
        !suivi.close &&
        !chemins.espaceEnfant &&
        enseignant == null &&
        (suivi.cas == CasAttente.chemin ||
            suivi.cas == CasAttente.enAttenteEnseignant);

    if (cherche && creneau != null) {
      return Column(
        key: ValueKey<String>('attente-contenu-${suivi.demandeId}'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          AutreCreneauPropose(demandeId: suivi.demandeId),
          AutreCreneauRepondu(demandeId: suivi.demandeId),
          EnseignantAttendu(suivi: suivi, creneau: creneau),
          Ecart.vLg,
          const LienNosEnseignants(),
        ],
      );
    }
    return Column(
      key: ValueKey<String>('attente-contenu-${suivi.demandeId}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Semantics(
          header: true,
          child: Text(
            t.suiviAttente.pour(prenom: suivi.prenom),
            key: const ValueKey<String>('attente-pour'),
            style: palette.inkStrong.applyTo(
              textes.titleLarge ?? const TextStyle(),
            ),
          ),
        ),
        if (!suivi.close) ...<Widget>[
          Ecart.vXs,
          Text(
            t.suiviAttente.etapeSurTotal(
              n: etapeResumee(suivi).numero,
              total: nombreEtapesAttente,
              etape: nomEtape(
                etapeResumee(suivi).numero,
                individuel: suivi.individuel,
              ),
            ),
            key: const ValueKey<String>('attente-resume'),
            style: detail,
          ),
        ],
        // La liste des enseignants, en haut du suivi, visible sans defiler
        // (famille et eleve adulte ; jamais la version simple de l'enfant).
        if (!estSimple(suivi)) const LienNosEnseignants(),
        Ecart.vLg,
        if (suivi.close) ...<Widget>[_Cloture(suivi: suivi), Ecart.vLg],
        // La direction attend une reponse, avec un delai : avant les etapes.
        // L'enfant ne repond pas a la place de son tuteur.
        if (!suivi.close && !chemins.espaceEnfant)
          AutreCreneauPropose(demandeId: suivi.demandeId),
        if (!suivi.close) AutreCreneauRepondu(demandeId: suivi.demandeId),
        if (enseignant != null && !suivi.close && !chemins.espaceEnfant)
          EnseignantTrouve(
            eleveId: suivi.eleveId,
            attente: _frise(enseignant),
            adresseClasse: chemins.classe,
          )
        else
          _frise(enseignant),
        if (creneau != null && !estSimple(suivi)) ...<Widget>[
          Ecart.vLg,
          Text(t.suiviDemandes.creneauxChoisis, style: detail),
          Text(
            joursEtHeuresDemande(creneau),
            key: const ValueKey<String>('attente-creneau'),
            style: palette.inkStrong.applyTo(
              textes.bodyMedium ?? const TextStyle(),
            ),
          ),
        ],
        if (!estSimple(suivi)) ...<Widget>[
          Ecart.vSm,
          Text(
            t.suiviDemandes.fuseauValeur(
              deVille: deFuseau(
                suivi.fuseauIana,
                cle: 'suiviDemandes.fuseauValeur',
              ),
            ),
            key: const ValueKey<String>('attente-fuseau'),
            style: detail,
          ),
        ],
        if (suivi.close &&
            suivi.peutChoisirAutreCreneau &&
            choisirPour != null &&
            !estTu(suivi)) ...<Widget>[
          Ecart.vLg,
          ActionPrincipale(
            key: const ValueKey<String>('attente-autre-creneau'),
            libelle: t.suiviAttente.cloture.autreCreneau,
            pleineLargeur: false,
            onPress: () =>
                GoRouter.maybeOf(context)?.go(choisirPour(suivi.eleveId)),
          ),
        ],
      ],
    );
  }
}

/// La cloture : son motif en clair, et ce qui reste possible (S3).
class _Cloture extends StatelessWidget {
  const _Cloture({required this.suivi});

  final SuiviAttente suivi;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final bool refus = suivi.cas == CasAttente.refusee;
    final bool suite = suivi.peutChoisirAutreCreneau && !estTu(suivi);
    return PileCartes(
      children: <Widget>[
        AppCard(
          key: const ValueKey<String>('attente-cloture'),
          surface: refus ? palette.washWarning : palette.washAccent,
          entete: Semantics(
            header: true,
            child: TexteSansCoupure(
              titreCloture(suivi),
              style: textes.titleMedium ?? const TextStyle(),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TexteSansCoupure(
                motifCloture(suivi),
                key: const ValueKey<String>('attente-cloture-motif'),
                style: palette.inkStrong.applyTo(
                  textes.bodyMedium ?? const TextStyle(),
                ),
              ),
              if (suite) ...<Widget>[
                Ecart.vSm,
                TexteSansCoupure(
                  t.suiviAttente.cloture.suite,
                  key: const ValueKey<String>('attente-cloture-suite'),
                  style: palette.inkStrong.applyTo(
                    textes.bodyMedium ?? const TextStyle(),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Le detail d'une demande : **un seul ecran de suivi** (S6). Quand le suivi
/// de l'attente est branche, l'adresse historique d'une demande
/// (`/tuteur/demandes/:id`, `/eleve/adulte/demandes/:id`, ouverte par la liste
/// des demandes et par les anciens avis) ouvre l'ecran a cinq etapes ; sans
/// port (production avant branchement), l'ancienne frise reste en place,
/// inchangee. L'ancienne liste devient ainsi une liste de raccourcis.
class DetailDemandeEntree extends ConsumerWidget {
  /// Cree l'entree du detail de [demandeId].
  const DetailDemandeEntree({
    required this.demandeId,
    required this.attente,
    this.ancien = CheminsSuivi.tuteur,
    super.key,
  });

  /// La demande ouverte.
  final String demandeId;

  /// Les destinations du suivi a cinq etapes.
  final CheminsAttente attente;

  /// Les destinations de l'ancienne frise (repli).
  final CheminsSuivi ancien;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      ref.watch(portSuiviAttenteProvider) == null
      ? FriseDemandePage(demandeId: demandeId, chemins: ancien)
      : SuiviAttentePage(demandeId: demandeId, chemins: attente);
}
