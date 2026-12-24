import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:flutter_riverpod/misc.dart' show ProviderFamily;

import '../../core/i18n/isolat_bidi.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/i18n/taille_fichier.dart';
import '../../core/icons/app_icons.dart';
import '../../core/tc_bibliotheque/donnees_catalogue.dart';
import '../../core/tc_bibliotheque/library_resource.dart';
import '../../core/tc_bibliotheque/port_catalogue.dart';
import '../../core/tc_groupe/group_home_vm.dart';
import '../../core/tc_groupe/libelles_tc_groupe.dart';
import '../../core/theme/app_gabarit.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/groupe_reglages.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/skeleton.dart';

/// Ce qu'affiche un emplacement dont le port n'est pas encore branche.
///
/// **Un etat explicite, jamais un faux contenu.** Un emplacement qui
/// inventerait trois ressources ou trois taches ferait croire que le port
/// existe, et le manque disparaitrait du radar exactement au moment ou il
/// faudrait le voir.
class EmplacementNonBranche extends StatelessWidget {
  /// Cree l'etat « non branche ».
  const EmplacementNonBranche({super.key});

  @override
  Widget build(BuildContext context) {
    // Un bloc vide ne montre plus « Bientot disponible » ; il n'est pas dessine
    // tant que son port n'est pas branche (le manque reste dit dans
    // l'inventaire des emplacements, pas devant la famille).
    return const SizedBox.shrink();
  }
}

/// L'emplacement « Avant le prochain cours ».
///
/// **Coquille d'Agent A.** Le vrai bloc, celui qui lit `PortTravailAVenir`,
/// est `BlocAvantProchainCours` d'Agent H
/// (`lib/features/tc_flux_academique/bloc_avant_prochain_cours.dart`) --
/// deux lots ont choisi le meme nom independamment. Renomme au cablage des
/// slots (plan d'integration Teaching Core section 5.5) pour lever la
/// collision : c'est toujours la coquille qui change de nom, jamais
/// l'implementation reelle.
///
/// **Trois actions au maximum**, tous roles confondus. Le contenu vient
/// d'Agent H par `PortTravailAVenir` ; ce bloc ne fabrique aucune tache.
class EmplacementAvantProchainCours extends StatelessWidget {
  /// Cree le bloc.
  const EmplacementAvantProchainCours({
    required this.actions,
    super.key,
    this.portBranche = false,
  });

  /// Les actions rendues par Agent H.
  final List<SlotAction> actions;

  /// Vrai quand `PortTravailAVenir` est reellement branche.
  final bool portBranche;

  @override
  Widget build(BuildContext context) {
    if (!portBranche) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SectionHeader(titre: LibellesGroupe.avantProchainCours),
        Ecart.vMd,
        if (!portBranche)
          const EmplacementNonBranche()
        else if (actions.isEmpty)
          EmptyState(
            message: LibellesGroupe.aucuneAction,
            icone: AppIcons.succes,
            registre: RegistreVide.bonneNouvelle,
          )
        else
          // Trois actions au plus, jamais une longue liste.
          GroupeReglages(
            lignes: <LigneRubrique>[
              for (final SlotAction action in actions.take(3))
                LigneRubrique(libelle: action.libelle, icone: AppIcons.cours),
            ],
          ),
      ],
    );
  }
}

/// L'emplacement de la Bibliotheque du groupe.
///
/// **Une seule Bibliotheque** (decision `D-20`) : ce bloc n'en implemente
/// aucune. Il lit `PortCatalogue`, produit par Agent B, et se contente de poser
/// les couvertures a l'endroit prevu. Le port est toujours branche
/// (`donneesCatalogueProvider` rend `CatalogueLocal`, jamais `null`) ;
/// `_Couvertures` dit deja l'etat vide quand le groupe n'a aucune ressource.
///
/// Sans « Voir tout », le bloc n'a que ses ressources a montrer : tant qu'il
/// n'y en a pas, il ne rend rien, ni titre ni ecart.
class BlocBibliotheque extends ConsumerStatefulWidget {
  /// Cree l'emplacement.
  const BlocBibliotheque({
    required this.emplacement,
    super.key,
    this.onVoirTout,
    this.titre,
    this.limite,
    this.ecartAvant,
  });

  /// L'enveloppe de contexte.
  final SlotBibliotheque emplacement;

  /// L'ecart a poser avant le bloc, rendu seulement avec lui.
  final Widget? ecartAvant;

  /// Le titre de section ; par defaut celui de la Bibliotheque. L'enseignant
  /// lit « Ressources recentes ».
  final String? titre;

  /// Le nombre de ressources montrees au plus, ou nul pour toutes. L'Espace
  /// Classe enseignant en montre trois.
  final int? limite;

  /// L'acces au catalogue complet.
  final VoidCallback? onVoirTout;

  @override
  ConsumerState<BlocBibliotheque> createState() => _BlocBibliothequeState();
}

class _BlocBibliothequeState extends ConsumerState<BlocBibliotheque> {
  PortCatalogue? _catalogue;
  String? _groupeId;
  late Future<List<LibraryResource>> _lecture;

  @override
  Widget build(BuildContext context) {
    final PortCatalogue catalogue = ref.watch(portCatalogueProvider);
    final String groupeId = widget.emplacement.groupeId;
    if (!identical(catalogue, _catalogue) || groupeId != _groupeId) {
      _catalogue = catalogue;
      _groupeId = groupeId;
      _lecture = catalogue.pourGroupe(groupeId);
    }
    return FutureBuilder<List<LibraryResource>>(
      future: _lecture,
      builder: (BuildContext contexte, AsyncSnapshot<List<LibraryResource>> l) {
        final bool lu = l.connectionState == ConnectionState.done;
        if (widget.onVoirTout == null &&
            (!lu || (l.data ?? const <LibraryResource>[]).isEmpty)) {
          return const SizedBox.shrink();
        }
        return _bloc(contexte, lu ? l.data ?? const <LibraryResource>[] : null);
      },
    );
  }

  /// Le bloc ; [ressources] nul : la lecture est en cours.
  Widget _bloc(BuildContext context, List<LibraryResource>? ressources) {
    final VoidCallback? onVoirTout = widget.onVoirTout;
    final Widget entete = SectionHeader(
      titre: widget.titre ?? LibellesGroupe.bibliotheque,
    );
    // A grande taille de texte, le titre prend toute la largeur et le lien
    // passe dessous, au bord de debut : un titre borne aux deux tiers se
    // couperait au milieu d'un mot.
    final bool empile =
        MediaQuery.textScalerOf(context).scale(1) >=
        AppGabarit.seuilTexteColonne;
    // Des 600 points, le lien finit au bord des couvertures.
    final bool auBord = !empile && AppGabarit.de(context) != Gabarit.mobile;
    final Widget? voirTout = onVoirTout == null
        ? null
        : IntrinsicWidth(
            child: ActionPrincipale(
              libelle: LibellesGroupe.bibliothequeVoirTout,
              niveau: NiveauAction.tertiaire,
              pleineLargeur: false,
              margeHorizontaleReduite: auBord,
              affleurantEnFin: auBord,
              onPress: onVoirTout,
            ),
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        ?widget.ecartAvant,
        // Texte agrandi (`empile`) : titre sur toute la largeur, « Voir tout »
        // dessous, au bord de debut, comme dans `EnteteVoirTout`. Des 600
        // points : le titre prend ce que le lien lui laisse (`TitreEtLien`),
        // et tient sur une ligne. Au telephone : une rangee, titre au debut et
        // « Voir tout » au bord de fin. `IntrinsicWidth` donne au lien sa
        // largeur naturelle, bornee par la place restante.
        if (empile) ...<Widget>[
          // Le titre garde la taille des autres titres de section et passe a
          // la ligne entre les mots : `SectionHeader` le rend en
          // `TexteSansCoupure` des que le texte est agrandi, et seul un mot
          // plus large que la place se resserre (aucun mot coupe, MA-4).
          // Jamais la phrase entiere reduite en bloc (BLOC-BIB-1, revue
          // BENTO-3b-R C5) : meme rendu que `EnteteVoirTout`.
          entete,
          if (voirTout != null) ...<Widget>[
            Ecart.vSm,
            Align(alignment: AlignmentDirectional.centerStart, child: voirTout),
          ],
        ] else if (auBord && voirTout != null)
          TitreEtLien(titre: entete, lien: voirTout)
        else
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Flexible(flex: 2, child: entete),
              if (voirTout != null) ...<Widget>[
                Ecart.hLg,
                Flexible(child: voirTout),
              ],
            ],
          ),
        Ecart.vMd,
        _Couvertures(toutes: ressources, limite: widget.limite),
      ],
    );
  }
}

/// Les couvertures du groupe, rendues par Agent B.
class _Couvertures extends StatelessWidget {
  const _Couvertures({required this.toutes, this.limite});

  /// Les ressources ; nul : la lecture est en cours.
  final List<LibraryResource>? toutes;
  final int? limite;

  @override
  Widget build(BuildContext context) {
    final List<LibraryResource>? lues = toutes;
    if (lues == null) return const Skeleton.liste(lignes: 1);
    final int? max = limite;
    final List<LibraryResource> ressources = max == null || lues.length <= max
        ? lues
        : lues.sublist(0, max);
    if (ressources.isEmpty) return const EmplacementNonBranche();
    // Une liste et non un defilement : a 320, rien ne deborde (revue
    // UX n° 14). Une ligne par support, lue d'un bloc.
    return GroupeReglages(
      lignes: <LigneRubrique>[
        for (final LibraryResource ressource in ressources)
          LigneRubrique(
            // Une taille de fichier venue des donnees (« 8,1 Mo ») ne
            // se coupe jamais entre le nombre et l'unite.
            libelle: lierTaillesFichier(ressource.shortTitle),
            icone: AppIcons.bibliotheque,
          ),
      ],
    );
  }
}

/// L'emplacement de la progression, secondaire par construction.
class BlocProgression extends ConsumerWidget {
  /// Cree l'emplacement.
  const BlocProgression({required this.emplacement, super.key});

  /// L'enveloppe de contexte.
  final SlotProgression emplacement;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ProgressionCompacte? valeur = ref.watch(
      progressionGroupeProvider(emplacement.groupeId),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SectionHeader(titre: LibellesGroupe.progression),
        Ecart.vMd,
        if (valeur == null)
          const EmplacementNonBranche()
        else
          AppCard(child: _BarreProgression(valeur: valeur)),
      ],
    );
  }
}

/// La progression compacte d'un eleve dans sa Classe (rectification 14) :
/// le chapitre et une fraction, rien d'autre. Les statistiques detaillees
/// appartiennent a la destination Progression.
@immutable
class ProgressionCompacte {
  /// Cree la progression.
  const ProgressionCompacte({required this.chapitre, required this.fraction})
    : assert(fraction >= 0 && fraction <= 1, 'une fraction entre 0 et 1');

  /// Le chapitre en cours, deja rendu : « Chapitre 1 ».
  final String chapitre;

  /// La part faite, entre 0 et 1.
  final double fraction;
}

/// La progression compacte d'un groupe. **`null` = non branche** : aucune
/// source serveur a ce jour. La demonstration la surcharge.
final ProviderFamily<ProgressionCompacte?, String> progressionGroupeProvider =
    Provider.family<ProgressionCompacte?, String>((Ref ref, String _) => null);

/// L'annulation de la prochaine seance d'un groupe, selon le serveur. `false`
/// tant que la source n'est pas branchee ; la demonstration la surcharge.
final ProviderFamily<bool, String> seanceAnnuleeProvider =
    Provider.family<bool, String>((Ref ref, String _) => false);

/// Une barre, jamais un anneau, avec sa valeur ecrite a cote, en un seul
/// noeud (revue UX, ajustement n° 6).
class _BarreProgression extends StatelessWidget {
  const _BarreProgression({required this.valeur});

  final ProgressionCompacte valeur;

  @override
  Widget build(BuildContext context) {
    final String texte = t.classe.entree.progressionValeur(
      chapitre: valeur.chapitre,
      pourcentage: (valeur.fraction * 100).round(),
    );
    return Semantics(
      label: texte,
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            // COUPE-MOTS-3b : « Chapitre 1 · 60 % », jamais « % 60 » en arabe.
            Text(
              isolerSiAutreSens(texte, Directionality.of(context)),
              style: Theme.of(context).textTheme.titleSmall,
            ),
            Ecart.vSm,
            LinearProgressIndicator(value: valeur.fraction),
          ],
        ),
      ),
    );
  }
}

/// L'emplacement du roster pedagogique, cote enseignant et administration.
///
/// **Il ne porte aucune donnee privee famille**, et cette garantie ne tient pas
/// a ce widget : elle tient a ce que la vue serveur ne delivre pas ces
/// colonnes. `teacher_roster_v` a retire `last_name` des la migration `0005`,
/// et la desambiguisation se fait par prenom et identifiant immuable, jamais
/// par une initiale de nom (decision `D-08`).
///
/// Le contenu vient d'Agent E par `PortRosterEnseignant`. Agent A pose
/// l'emplacement, il ne compose pas la projection.
class BlocRoster extends StatelessWidget {
  /// Cree l'emplacement.
  const BlocRoster({required this.emplacement, super.key, this.contenu});

  /// L'enveloppe de contexte.
  final SlotRoster emplacement;

  /// La surface d'Agent E, quand l'hote l'a branchee.
  final Widget? contenu;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SectionHeader(titre: LibellesGroupe.roster),
        Ecart.vMd,
        contenu ?? const EmplacementNonBranche(),
      ],
    );
  }
}
