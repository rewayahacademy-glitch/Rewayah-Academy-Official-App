// Ma classe, cote eleve adulte (EA-3, planche 1.2, UX_REVIEW_07 ligne 4).
//
// Aucun composant neuf (K-51) : la lecture du groupe et sa carte de seance
// CL-4 (`LecteurGroupe`, `LectureGroupe.identiteEtCarte`, donc
// `IdentiteGroupe`, `CarteSession` et `EmplacementEntree`), la disposition
// par rangees (`ColonnesParRangees`) et la Bibliotheque unique
// (`BlocBibliotheque`, trois au plus) sont ceux de l'Espace Classe
// (`tc_espace_groupe/`) et de l'accueil adulte (EA-2) ; les participants sont
// un `GroupeReglages`, une ligne par personne, sa photo en tete
// (`PhotoEleve`, initiales en repli ; E5, K-44), comme les eleves de la fiche
// du groupe (`fiche_groupe_page.dart`).
//
// Des sections, jamais d'onglets (R3, E13) : identite, carte de seance,
// « A propos » en une ligne, participants, ressources, progression en une
// ligne. L'effectif est celui que le groupe rend (pastille de
// `IdentiteGroupe`), jamais une constante (E6). La progression est une ligne
// rendue par le serveur, sans pourcentage ni appreciation (E8). Rien du
// foyer, du conjoint ni du forfait ici (F8).
//
// Le seul provider propre a l'ecran, [maClasseAdulteProvider], lit le port
// de l'eleve adulte (`accueil_adulte/port_espace_adulte.dart`), branche par
// `lib/main.dart` ; sans adaptateur il rend `CapaciteIndisponible` (EA-BR).
// La demonstration le surcharge (K-28). « A propos » et la progression n'ont
// toujours aucune source serveur : sections absentes.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/communications/modeles_communication.dart';
import '../../core/i18n/isolat_bidi.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/reseau/etat_sans_donnees.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/session/session_controleur.dart';
import '../../core/tc_groupe/cartes_classe.dart'
    show cartesClasseOuvertesProvider;
import '../../core/tc_groupe/group_home_vm.dart';
import '../../core/tc_groupe/group_summary_vm.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/avatar_tile.dart' show AppAvatar;
import '../../core/widgets/bloc_asynchrone.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/groupe_reglages.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/section_header.dart';
import '../acces_finance/acces_finance.dart';
import '../acces_finance/bandeau_paiement_attendu.dart';
import '../accueil_adulte/port_espace_adulte.dart';
import '../com_annonces/annonces_de_classe.dart';
import '../com_messages/entree_messages_contexte.dart';
import '../foyer/photo_eleve.dart' show PhotoEleve;
import '../suivi_foyer/carte_suivi_pedagogique.dart';
import '../tc_catalogue/routes_tc_b.dart' show RoutesTcB;
import '../tc_espace_groupe/bloc_cartes_classe.dart';
import '../tc_espace_groupe/emplacements_groupe.dart' show BlocBibliotheque;
import '../tc_espace_groupe/entree_groupe.dart';
import '../tc_espace_groupe/espace_groupe_page.dart'
    show ColonnesParRangees, LecteurGroupe, LectureGroupe, SqueletteGroupe;

/// Un participant de la Classe, tel que le serveur le rendrait : son prenom
/// et sa photo, rien d'autre sur un camarade (UX_REVIEW_07 ligne 4 b).
@immutable
class ParticipantClasseAdulte {
  /// Cree le participant.
  const ParticipantClasseAdulte({
    required this.id,
    required this.prenom,
    this.cleAvatar,
    this.estMoi = false,
  });

  /// L'identifiant du participant.
  final String id;

  /// Son prenom.
  final String prenom;

  /// La cle de sa photo, `null` sans photo : les initiales en repli.
  final String? cleAvatar;

  /// Vrai pour la personne qui regarde.
  final bool estMoi;
}

/// Ce que Ma classe lit, en une fois.
@immutable
class MaClasseAdulteVM {
  /// Cree la vue.
  const MaClasseAdulteVM({
    this.groupeId,
    this.aPropos,
    this.participants = const <ParticipantClasseAdulte>[],
  });

  /// La Classe, `null` tant que l'eleve n'en a aucune.
  final String? groupeId;

  /// « A propos de cette classe », une ligne deja rendue ; `null` : pas de
  /// section.
  final String? aPropos;

  /// Les participants, dans l'ordre rendu.
  final List<ParticipantClasseAdulte> participants;
}

/// Ma classe de l'eleve adulte, lue par [portEspaceAdulteProvider]
/// (`espace_eleve_adulte`, `participants_classe_eleve_adulte`, migration
/// 20261102700000). Sans adaptateur : `CapaciteIndisponible`, que
/// `BlocAsynchrone` dit comme tel, sans « Reessayer ». La demonstration le
/// surcharge.
///
/// La progression n'est plus lue ici (ancienne ligne de `progression_famille`)
/// : le bloc `CarteSuiviPedagogique`, le meme que celui du Suivi, la montre
/// (etape, etapes franchies, sourates).
final FutureProvider<MaClasseAdulteVM> maClasseAdulteProvider =
    FutureProvider<MaClasseAdulteVM>(
      (Ref ref) => ref.watch(portEspaceAdulteProvider).maClasse(),
      // Comme l'Accueil et l'historique : aucune relance automatique
      // (Riverpod 3) ; « Reessayer » relit a la demande.
      retry: (int _, Object _) => null,
    );

/// Ma classe : identite et carte de seance, a propos, participants,
/// ressources (3) et progression. Deux colonnes par rangees, comme l'Espace
/// Classe.
class MaClasseAdultePage extends ConsumerWidget {
  /// Cree la page.
  const MaClasseAdultePage({
    super.key,
    this.onRejoindre,
    this.onVoirRessources,
  });

  /// Ce que fait le bouton de l'emplacement d'entree.
  final void Function(GroupSummaryVM groupe)? onRejoindre;

  /// Ouvre la Bibliotheque de la Classe. Par defaut, comme l'Espace Classe :
  /// la Bibliotheque sur ce groupe (`RoutesTcB.avecGroupe`), qui montre
  /// toutes ses ressources.
  final void Function(String groupeId)? onVoirRessources;

  /// Le nombre de ressources montrees.
  static const int limite = 3;

  /// La cle du bloc « rien a afficher » hors ligne.
  static const Key sansDonneesKey = Key('adulte.maClasse.sansDonnees');

  /// Le diametre des photos des participants : la valeur des eleves de la
  /// fiche du groupe (`fiche_groupe_page.dart`, `diametre: 40`), que cet
  /// ecran ne modifie pas (K-51).
  static const double diametrePhoto = AppAvatar.petit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    // Hors ligne se dit une fois : le bandeau de `PageShell` le dit ; une
    // classe deja lue reste affichee, et sans elle le bloc dit ce qui manque.
    // Une capacite absente reste dite indisponible.
    final AsyncValue<MaClasseAdulteVM> classe = lectureHorsLigne(
      ref.watch(maClasseAdulteProvider),
      horsLigne: horsLigne,
    );
    void relire() => ref.invalidate(maClasseAdulteProvider);
    // Son acces, borne a sa session, la meme regle que son Accueil.
    final ({bool ferme, bool enLecture}) acces = rejoindreSelonAcces(
      ref.watch(accesAppelantProvider),
    );
    final bool echecHorsLigne = sansDonneesHorsLigne(
      classe,
      horsLigne: horsLigne,
    );
    return PageShell(
      titre: t.adulte.nav.maClasse,
      child: echecHorsLigne
          ? EtatSansDonnees(
              key: sansDonneesKey,
              quoi: t.adulte.maClasse.sansDonnees,
              onAction: relire,
            )
          : BlocAsynchrone<MaClasseAdulteVM>(
              valeur: classe,
              squelette: const SqueletteGroupe(),
              onReessayer: relire,
              construire: (MaClasseAdulteVM vue) {
                final String? groupeId = vue.groupeId;
                // Sans Classe : un etat subi, rien a faire ici.
                if (groupeId == null) {
                  return EmptyState(
                    message: t.adulte.accueil.aucuneClasse,
                    invitation: t.adulte.maClasse.aucuneClasseDetail,
                    icone: AppIcons.cours,
                    registre: RegistreVide.subi,
                  );
                }
                final Widget lecteur = LecteurGroupe(
                  groupeId: groupeId,
                  seanceParServeur: onRejoindre != null,
                  construire: (BuildContext _, LectureGroupe lecture) =>
                      _Sections(
                        vue: vue,
                        groupeId: groupeId,
                        lecture: lecture,
                        acces: acces,
                        onRejoindre: onRejoindre,
                        onVoirRessources: onVoirRessources,
                      ),
                );
                final String? soi = ref.watch(sessionProvider).profileId;
                final bool attendu = paiementAttenduDe(ref, soi) != null;
                if (!acces.ferme && !attendu) return lecteur;
                final EntreeCarte? entree = ref.watch(
                  entreeGroupeProvider((
                    groupeId: groupeId,
                    role: RoleEspaceGroupe.eleve,
                    tutoiement: false,
                    seanceParServeur: onRejoindre != null,
                  )),
                );
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    if (attendu)
                      BandeauPaiementAttendu(
                        eleveId: soi,
                        enSecond: entree?.auCours ?? false,
                      )
                    else
                      const BandeauAccesAdulte(),
                    Ecart.vLg,
                    PaiementDabord(du: attendu, child: lecteur),
                  ],
                );
              },
            ),
    );
  }
}

class _Sections extends StatelessWidget {
  const _Sections({
    required this.vue,
    required this.groupeId,
    required this.lecture,
    required this.acces,
    this.onRejoindre,
    this.onVoirRessources,
  });

  final MaClasseAdulteVM vue;
  final String groupeId;
  final LectureGroupe lecture;
  final ({bool ferme, bool enLecture}) acces;
  final void Function(GroupSummaryVM groupe)? onRejoindre;
  final void Function(String groupeId)? onVoirRessources;

  /// Une section d'une seule ligne rendue : son titre, puis la ligne.
  static List<Widget> _ligne(
    BuildContext context,
    String titre,
    String? texte,
    String cle,
  ) => texte == null
      ? const <Widget>[]
      : <Widget>[
          SectionHeader(titre: titre),
          Ecart.vMd,
          AppCard(
            // Une ligne rendue dans l'autre sens que l'interface (« ... règles
            // de tajwid. », « Chapitre 1 · Page 24 » en arabe) est isolee : son
            // point et son separateur restent a leur place.
            child: Text(
              isolerSiAutreSens(texte, Directionality.of(context)),
              key: ValueKey<String>(cle),
              style: Theme.of(context).textTheme.bodyLarge,
            ),
          ),
        ];

  @override
  Widget build(BuildContext context) {
    final GroupHomeVM espace = lecture.espace;

    final List<Widget> aPropos = _ligne(
      context,
      t.adulte.maClasse.aPropos,
      vue.aPropos,
      'ma-classe-a-propos',
    );
    // Le meme bloc que le Suivi : « Ou j'en suis » (etape, etapes, sourates).
    final List<Widget> progression = <Widget>[const CarteSuiviPedagogique()];

    // Une ligne par personne : sa photo, puis son prenom, qui porte la
    // lecture de la ligne. Aucune legende : rien d'autre sur un camarade.
    final List<Widget> participants = vue.participants.isEmpty
        ? const <Widget>[]
        : <Widget>[
            SectionHeader(titre: t.adulte.maClasse.participants),
            Ecart.vMd,
            GroupeReglages(
              key: const ValueKey<String>('ma-classe-participants'),
              lignes: <LigneRubrique>[
                for (final ParticipantClasseAdulte p in vue.participants)
                  LigneRubrique(
                    libelle: p.estMoi
                        ? t.adulte.maClasse.vous(prenom: p.prenom)
                        : p.prenom,
                    meneur: ExcludeSemantics(
                      child: PhotoEleve(
                        prenom: p.prenom,
                        personneId: p.id.isEmpty ? null : p.id,
                        cleAvatar: p.cleAvatar,
                        diametre: MaClasseAdultePage.diametrePhoto,
                      ),
                    ),
                  ),
              ],
            ),
          ];

    final void Function(String groupeId)? voir = onVoirRessources;
    final List<Widget> ressources = <Widget>[
      BlocBibliotheque(
        emplacement: espace.bibliotheque,
        titre: t.adulte.accueil.ressources,
        limite: MaClasseAdultePage.limite,
        // Trois ici, toutes dans la Bibliotheque de la Classe : l'identifiant
        // voyage dans l'adresse, comme depuis l'Espace Classe.
        onVoirTout: () => voir == null
            ? GoRouter.of(context).go(RoutesTcB.avecGroupe(groupeId))
            : voir(groupeId),
      ),
      // Les emplacements des Communications (annonces de la Classe, entree des
      // Messages), vides tant que leurs voies ne les remplissent pas ; en fin
      // de section, l'ecart entre sections se pose avant eux, rendu seulement
      // quand ils rendent quelque chose.
      AnnoncesDeClasse(classeId: groupeId, ecartAvant: Ecart.vSection),
      EntreeMessagesContexte(
        type: TypeObjetLie.classe,
        objetId: groupeId,
        ecartAvant: Ecart.vSection,
      ),
    ];

    // Les cartes que l'enseignant de la Classe compose, en lecture (la capacite
    // de modifier vient de leur lecture). Sans serveur, aucun bloc de cartes.
    final List<Widget> cartes = <Widget>[
      if (ProviderScope.containerOf(
        context,
        listen: false,
      ).read(cartesClasseOuvertesProvider))
        BlocCartesClasse(groupeId: groupeId),
    ];

    List<Widget> bloc(List<List<Widget>> sections) => <Widget>[
      for (final (int i, List<Widget> s)
          in sections
              .where((List<Widget> s) => s.isNotEmpty)
              .indexed) ...<Widget>[if (i > 0) Ecart.vSection, ...s],
    ];

    // Sur telephone, l'ordre de lecture de la revue : identite, seance, a
    // propos, participants, ressources, progression. Sur bureau, les memes
    // sections en deux rangees.
    return ColonnesParRangees(
      rangees: <(List<Widget>, List<Widget>)>[
        (
          lecture.identiteEtCarte(onRejoindre: onRejoindre),
          bloc(<List<Widget>>[aPropos, cartes]),
        ),
        if (participants.isEmpty)
          (bloc(<List<Widget>>[ressources, progression]), const <Widget>[])
        else
          (participants, bloc(<List<Widget>>[ressources, progression])),
      ],
    );
  }
}
