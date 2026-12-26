import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

import '../../../core/admin/admin_domaine.dart';
import '../../../core/admin/service_programme.dart';
import '../../../core/auth/anti_robot.dart';
import '../../../core/communications/modeles_communication.dart';
import '../../../core/communications/port_pieces_jointes.dart';
import '../../../core/domain/enums.dart';
import '../../../core/finance/finances_profil.dart';
import '../../../core/finance/format_montant.dart';
import '../../../core/finance/montant.dart';
import '../../../core/finance/politique_commerciale.dart';
import '../../../core/gestion_eleves/page_curseur.dart';
import '../../../core/i18n/cle_audio.dart';
import '../../../core/i18n/elision.dart';
import '../../../core/i18n/strings.g.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/planning/journee.dart';
import '../../../core/planning/service_planning.dart';
import '../../../core/preferences/preferences_locales.dart';
import '../../../core/presence/service_presence.dart';
import '../../../core/presence/vue_presence.dart';
import '../../../core/priere/horaires_priere.dart';
import '../../../core/session/session_state.dart';
import '../../../core/tc_bibliotheque/couverture_ressource.dart';
import '../../../core/tc_bibliotheque/couvertures_livres.dart';
import '../../../core/tc_bibliotheque/library_resource.dart';
import '../../../core/tc_horloge/chrono_seance.dart';
import '../../../core/theme/accent_profil.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/forme_filet_ombre.dart';
import '../../../core/widgets/action_principale.dart';
import '../../../core/widgets/admin_shell.dart';
import '../../../core/widgets/app_bottom_sheet.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/audio_label.dart';
import '../../../core/widgets/avatar_compte.dart';
import '../../../core/widgets/avatar_nom.dart';
import '../../../core/widgets/avatar_tile.dart';
import '../../../core/widgets/badge_non_lu.dart';
import '../../../core/widgets/badge_nouveau.dart';
import '../../../core/widgets/badge_periode_financee.dart';
import '../../../core/widgets/bandeau_attention.dart';
import '../../../core/widgets/bandeau_fermable.dart';
import '../../../core/widgets/bandeau_observation.dart';
import '../../../core/widgets/barre_precedent_suivant.dart';
import '../../../core/widgets/barre_selection.dart';
import '../../../core/widgets/bento_tile.dart';
import '../../../core/widgets/bouton_couleur.dart';
import '../../../core/widgets/bouton_deplier.dart';
import '../../../core/widgets/bouton_icone.dart';
import '../../../core/widgets/bouton_outil.dart';
import '../../../core/widgets/brand_logo.dart';
import '../../../core/widgets/cadre_visage.dart';
import '../../../core/widgets/calendrier_mois.dart';
import '../../../core/widgets/carte_groupee.dart';
import '../../../core/widgets/carte_lignes.dart';
import '../../../core/widgets/carte_piece_jointe.dart';
import '../../../core/widgets/case_a_cocher.dart';
import '../../../core/widgets/cercle_selectionnable.dart';
import '../../../core/widgets/champ_date.dart';
import '../../../core/widgets/champ_etiquete.dart';
import '../../../core/widgets/champ_heure.dart';
import '../../../core/widgets/champ_recherche.dart';
import '../../../core/widgets/chargement_avec_delais.dart';
import '../../../core/widgets/choice_card_group.dart';
import '../../../core/widgets/choix_nombre.dart';
import '../../../core/widgets/chrono_vivant.dart';
import '../../../core/widgets/commande_salle.dart';
import '../../../core/widgets/confirm_destructive.dart';
import '../../../core/widgets/controle_anti_robot.dart';
import '../../../core/widgets/controle_segmente.dart';
import '../../../core/widgets/couverture_document.dart';
import '../../../core/widgets/couverture_support.dart';
import '../../../core/widgets/data_collection.dart';
import '../../../core/widgets/ecran_resultat.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/entete_compte.dart';
import '../../../core/widgets/espace_travail_adaptatif.dart';
import '../../../core/widgets/fil_ariane.dart';
import '../../../core/widgets/fil_discussion.dart';
import '../../../core/widgets/filter_pill.dart';
import '../../../core/widgets/fondu_contenu_profil.dart';
import '../../../core/widgets/grille_bento.dart';
import '../../../core/widgets/grille_visages.dart';
import '../../../core/widgets/groupe_preferences.dart';
import '../../../core/widgets/groupe_reglages.dart';
import '../../../core/widgets/halo_compte.dart';
import '../../../core/widgets/halo_lumiere.dart';
import '../../../core/widgets/identite_profil.dart';
import '../../../core/widgets/ile_liquide.dart';
import '../../../core/widgets/image_livre.dart';
import '../../../core/widgets/indicateur_liquide.dart';
import '../../../core/widgets/languette_bord.dart';
import '../../../core/widgets/lien_fleche.dart';
import '../../../core/widgets/ligne_allocation.dart';
import '../../../core/widgets/ligne_cle_valeur.dart';
import '../../../core/widgets/ligne_conversation.dart';
import '../../../core/widgets/ligne_finance.dart';
import '../../../core/widgets/ligne_moyen_paiement.dart';
import '../../../core/widgets/ligne_presence.dart';
import '../../../core/widgets/ligne_transaction.dart';
import '../../../core/widgets/lire_jusqu_en_bas.dart';
import '../../../core/widgets/liste_par_pages.dart';
import '../../../core/widgets/liste_sous_detail.dart';
import '../../../core/widgets/local_feedback.dart';
import '../../../core/widgets/lumiere_autour.dart';
import '../../../core/widgets/marque_page.dart';
import '../../../core/widgets/marque_staff.dart';
import '../../../core/widgets/menu_actions.dart';
import '../../../core/widgets/menu_commun.dart';
import '../../../core/widgets/menu_filtre.dart';
import '../../../core/widgets/montant_argent.dart';
import '../../../core/widgets/nav_shell.dart';
import '../../../core/widgets/note_etoiles.dart';
import '../../../core/widgets/offline_banner.dart';
import '../../../core/widgets/ornement_marque.dart';
import '../../../core/widgets/page_compte.dart';
import '../../../core/widgets/page_conversation_plein_ecran.dart';
import '../../../core/widgets/page_etape.dart';
import '../../../core/widgets/page_immersive.dart';
import '../../../core/widgets/page_parcours.dart';
import '../../../core/widgets/page_shell.dart';
import '../../../core/widgets/pastille_etat_seance.dart';
import '../../../core/widgets/pastille_financiere.dart';
import '../../../core/widgets/pays_enseignant.dart';
import '../../../core/widgets/permanent_notice.dart';
import '../../../core/widgets/pied_de_liste.dart';
import '../../../core/widgets/pile_cartes.dart';
import '../../../core/widgets/pin_pad.dart';
import '../../../core/widgets/point_rappel.dart';
import '../../../core/widgets/porte_lumiere.dart';
import '../../../core/widgets/pressable.dart';
import '../../../core/widgets/proposition_courriel.dart';
import '../../../core/widgets/puce_filtre_actif.dart';
import '../../../core/widgets/qr_lien.dart';
import '../../../core/widgets/raccourci_tactile.dart';
import '../../../core/widgets/rangee_commandes.dart';
import '../../../core/widgets/rangee_filtres.dart';
import '../../../core/widgets/resume_soldes.dart';
import '../../../core/widgets/rosace_verset.dart';
import '../../../core/widgets/scene_attente.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/selecteur_couleur_profil.dart';
import '../../../core/widgets/selecteur_mois.dart';
import '../../../core/widgets/selecteur_motif.dart';
import '../../../core/widgets/selecteur_niveau_programme.dart';
import '../../../core/widgets/selecteur_personne.dart';
import '../../../core/widgets/selecteur_profils.dart';
import '../../../core/widgets/selecteur_section.dart';
import '../../../core/widgets/selecteur_theme.dart';
import '../../../core/widgets/selection_racine.dart';
import '../../../core/widgets/selection_si_visible.dart';
import '../../../core/widgets/setting_row.dart';
import '../../../core/widgets/signal_row.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/sous_navigation_domaine.dart';
import '../../../core/widgets/stat_tile.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../core/widgets/surface_recherche.dart';
import '../../../core/widgets/tete_panneau.dart';
import '../../../core/widgets/texte_protege.dart';
import '../../../core/widgets/texte_tout_lire.dart';
import '../../../core/widgets/timeline_row.dart';
import '../../../core/widgets/vue_etat_communication.dart';
import '../../../core/widgets/zone_saisie.dart';
import '../../admin_tableau/bento_vivant.dart';
import '../../enseignant_classes/mes_classes_page.dart' show MarquesClasse;
import 'entrees_etats_comptable.dart';
import 'entrees_etats_tuteur.dart';

/// Les familles d'etats obligatoires.
///
/// Les deux dernieres n'ont pas de liste fixe, et c'est voulu :
///
/// - un **composant d'etat** porte les etats de son metier, qui ne se devinent
/// pas depuis une liste generale ; `StatusPill` en a cinq ;
/// - un composant de **structure** n'est ni un controle ni une zone de donnees
/// : un gabarit de page n'a pas d'etat presse.
///
/// Le test `test/widgets/catalogue_galerie_test.dart` verifie la couverture
/// complete pour les quatre premieres, et se contente d'exiger **au moins deux
/// etats** pour les deux dernieres : « un composant livre avec son seul etat
/// nominal n'est pas fini ».
enum FamilleComposant {
  /// Un controle qu'on presse.
  controleInteractif(<String>[
    'default',
    'hover',
    'pressed',
    'focus',
    'disabled',
    'loading',
  ]),

  /// Une carte qu'on peut retenir.
  carteCliquable(<String>[
    'default',
    'hover',
    'pressed',
    'focus',
    'selected',
    'disabled',
  ]),

  /// Une zone qui affiche des donnees.
  zoneDeDonnees(<String>['loading', 'content', 'empty', 'error', 'offline']),

  /// Un champ de saisie.
  champDeSaisie(<String>[
    'default',
    'focus',
    'filled',
    'error',
    'disabled',
    'readonly',
  ]),

  /// Un composant dont les etats sont ceux de son metier.
  composantEtat(<String>[]),

  /// Un gabarit : ni controle, ni donnees.
  structure(<String>[]);

  const FamilleComposant(this.etatsObligatoires);

  /// Les etats que tout composant de cette famille doit porter.
  final List<String> etatsObligatoires;
}

/// Le chrono de la salle, pour une seance d'une heure commencee depuis
/// [depuis], avec quinze minutes de depassement autorise.
Widget _chronoGalerie(Duration depuis, {bool sobre = false}) {
  final DateTime debut = DateTime.utc(2026, 11, 11, 18);
  return _SousMaterial(
    child: ChronoVivant(
      chrono: ChronoSeance.a(
        BornesChrono(
          debutUtc: debut,
          finPrevueUtc: debut.add(const Duration(hours: 1)),
          depassementMax: const Duration(minutes: 15),
        ),
        debut.add(depuis),
      ),
      annonce: 'Chrono de la seance',
      libelleFini: 'Temps prevu ecoule',
      sobre: sobre,
    ),
  );
}

/// L'ile liquide de la galerie, repliee ou depliee.
Widget _ileGalerie(BuildContext contexte, {required bool deplie}) {
  final AppPalette palette = AppPalette.of(contexte);
  return Align(
    alignment: AlignmentDirectional.topStart,
    child: IleLiquide(
      decoration: palette.surfaceRaised.decoration(
        borderRadius: AppRadius.arrondiLg,
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      child: FonduLiquide(
        cle: deplie,
        child: Text(
          deplie
              ? 'Image coupee le temps que la connexion revienne.'
              : 'En ligne',
          style: palette.surfaceRaised.applyTo(
            Theme.of(contexte).textTheme.labelMedium ?? const TextStyle(),
          ),
        ),
      ),
    ),
  );
}

/// Hauteurs de cadre du fil de discussion dans la galerie.
const double _hauteurFilVide = 480;
const double _hauteurFilMessages = 640;

/// Un etat d'un composant, tel que la galerie le montre.
@immutable
class EtatGalerie {
  /// Cree un etat.
  const EtatGalerie(this.nom, this.construire);

  /// Le nom de l'etat. Un identifiant technique, pas un libelle d'interface :
  /// c'est le vocabulaire du catalogue, et il ne se traduit pas.
  final String nom;

  /// Ce qu'il faut rendre.
  final Widget Function(BuildContext context) construire;
}

/// Un composant du catalogue, et tous ses etats.
@immutable
class EntreeGalerie {
  /// Cree une entree.
  const EntreeGalerie({
    required this.nom,
    required this.famille,
    required this.etats,
  });

  /// Le nom de la classe, tel qu'il est ecrit dans le catalogue.
  final String nom;

  /// La famille d'etats a laquelle le composant appartient.
  final FamilleComposant famille;

  /// Tous ses etats, dans l'ordre ou ils se lisent.
  final List<EtatGalerie> etats;
}

/// Un cours, pour la journee de la galerie.
final Seance _seanceExemple = Seance(
  id: 's1',
  debut: DateTime(2026, 9, 8, 9),
  fin: DateTime(2026, 9, 8, 9, 45),
  statut: StatutSeance.planifiee,
  eleveId: 'e1',
  elevePrenom: 'Aicha',
  eleveIdentifiant: 'STUD-AC-000001',
  enseignantId: 't1',
  enseignantPrenom: 'Omar',
  enseignantIdentifiant: 'TEACH-OS-000001',
);

/// Les trois entrees de journee de la galerie, une par sorte.
final List<EntreeJournee> _entreesJournee = <EntreeJournee>[
  EntreeJournee.cours(_seanceExemple),
  EntreeJournee.pause(
    debut: DateTime(2026, 9, 8, 9, 45),
    fin: DateTime(2026, 9, 8, 10, 15),
  ),
  EntreeJournee.priere(
    InterruptionPriere(
      priere: Priere.dhuhr,
      debut: DateTime(2026, 9, 8, 13, 30),
      duree: const Duration(minutes: 15),
      preavis: const Duration(minutes: 5),
    ),
  ),
];

/// Les quatre destinations du tuteur, pour les trois formes du chrome de
/// navigation (Compte epingle en bas de la colonne laterale).
///
/// Prises telles quelles dans le produit : une galerie qui inventerait ses
/// propres libelles ne montrerait pas la vraie longueur des mots, et c'est
/// justement ce qui casse un rail.
List<Destination> _destinationsExemple() =>
    destinationsPour(role: AppRole.guardian, mode: InterfaceMode.standard);

/// Quatre cases de l'accueil de la direction, avec les vraies cases : nombre a
/// rouleaux, libelle, precision ; une case a zero est discrete (un filet).
List<TuileBento> _tuilesBentoPrincipales() => <TuileBento>[
  TuileBento(
    etendue: EtendueBento.grande,
    child: Builder(
      builder: (BuildContext context) => CaseNombre(
        nombre: 5,
        libelle: t.admin.tableau.dossiers,
        detail: 'Aicha · ${t.admin.tableau.attenteJours(jours: 4)}',
        icone: AppIcons.dossiers,
        paire: AppPalette.of(context).washWarning,
        onPress: _rien,
      ),
    ),
  ),
  TuileBento(
    etendue: EtendueBento.haute,
    child: Builder(
      builder: (BuildContext context) => CaseNombre(
        nombre: 3,
        libelle: t.admin.tableau.demandes,
        icone: AppIcons.attribution,
        paire: AppPalette.of(context).washWarning,
        onPress: _rien,
      ),
    ),
  ),
  TuileBento(
    etendue: EtendueBento.carree,
    child: Builder(
      builder: (BuildContext context) => CaseNombre(
        nombre: 17,
        libelle: t.admin.tableau.foyers,
        icone: AppIcons.classes,
        paire: AppPalette.of(context).washWarning,
        onPress: _rien,
      ),
    ),
  ),
  TuileBento(
    etendue: EtendueBento.carree,
    child: Builder(
      builder: (BuildContext context) => CaseNombre(
        nombre: 0,
        libelle: t.admin.tableau.rapports,
        icone: AppIcons.historique,
        paire: AppPalette.of(context).washWarning,
        filet: true,
        onPress: _rien,
      ),
    ),
  ),
];

/// Hauteur allouee a un composant qui prend toute une page.
const double _hauteurPage = AppSpacing.respiration * 6;

/// Une presence de demonstration, calculee par la vraie fonction.
///
/// **Elle passe par `VuePresence.depuis`, elle ne fabrique pas son resultat** :
/// une galerie qui construirait ses tons a la main montrerait des etats que le
/// produit ne sait pas produire, et ne verifierait plus rien.
VuePresence _presence(
  EtatPresence etat, {
  int? entreIlYA,
  int? retardDe,
  int? silenceDe,
  int? attenteDe,
  bool consolide = false,
}) {
  final DateTime maintenant = DateTime(2026, 9, 13, 10, 30);
  final DateTime debut = maintenant.subtract(Duration(minutes: attenteDe ?? 0));
  return VuePresence.depuis(
    maintenant: maintenant,
    ligne: PresenceParticipant(
      profilId: 'p-galerie',
      role: 'student',
      prenom: 'Galerie',
      identifiantImmuable: 'STUD-000000',
      etat: etat,
      consolide: consolide,
      debutSeance: debut,
      entreLe: switch ((entreIlYA, retardDe)) {
        (final int minutes, _) when minutes > 0 => maintenant.subtract(
          Duration(minutes: minutes),
        ),
        (_, final int minutes) when minutes > 0 => debut.add(
          Duration(minutes: minutes),
        ),
        _ => null,
      },
      derniereTraceLe: silenceDe == null
          ? null
          : maintenant.subtract(Duration(minutes: silenceDe)),
    ),
  );
}

/// **Le catalogue, et la preuve du catalogue.**
List<EntreeGalerie> catalogueGalerie() => <EntreeGalerie>[
  // --- Les douze composants P0, dans l'ordre du catalogue -----------------
  EntreeGalerie(
    nom: 'PageShell',
    famille: FamilleComposant.structure,
    etats: <EtatGalerie>[
      EtatGalerie(
        'titre + actions',
        (BuildContext _) => const SizedBox(
          height: _hauteurPage,
          child: PageShell(
            titre: 'Aujourd hui',
            actions: ActionPrincipale(
              libelle: 'Poser un creneau',
              onPress: _rien,
            ),
            child: Text('Le corps de la page defile ici.'),
          ),
        ),
      ),
      EtatGalerie(
        'sans titre, avec entete',
        (BuildContext _) => const SizedBox(
          height: _hauteurPage,
          child: PageShell(
            entete: SectionHeader(titre: 'Cette semaine', compteur: 0),
            child: Text('Une page sans titre d ecran.'),
          ),
        ),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'NavShell',
    famille: FamilleComposant.structure,
    etats: <EtatGalerie>[
      EtatGalerie(
        'quatre destinations',
        (BuildContext _) => SizedBox(
          height: _hauteurPage,
          child: NavShell(
            destinations: _destinationsExemple(),
            indexActif: 0,
            onAller: _allerNullePart,
            child: const _SurfaceDemonstration(),
          ),
        ),
      ),
      EtatGalerie(
        'une seule destination : aucun chrome',
        (BuildContext _) => SizedBox(
          height: _hauteurPage,
          child: NavShell(
            destinations: _destinationsExemple().take(1).toList(),
            indexActif: 0,
            onAller: _allerNullePart,
            child: const _SurfaceDemonstration(),
          ),
        ),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'AppCard',
    famille: FamilleComposant.carteCliquable,
    etats: <EtatGalerie>[
      EtatGalerie(
        'default',
        (BuildContext _) =>
            const AppCard(onPress: _rien, child: Text('Une carte')),
      ),
      EtatGalerie(
        'hover',
        (BuildContext _) => const PressionForcee(
          etat: EtatPression(survole: true),
          child: AppCard(onPress: _rien, child: Text('Une carte')),
        ),
      ),
      EtatGalerie(
        'pressed',
        (BuildContext _) => const PressionForcee(
          etat: EtatPression(presse: true),
          child: AppCard(onPress: _rien, child: Text('Une carte')),
        ),
      ),
      EtatGalerie(
        'focus',
        (BuildContext _) => const PressionForcee(
          etat: EtatPression(focus: true),
          child: AppCard(onPress: _rien, child: Text('Une carte')),
        ),
      ),
      EtatGalerie(
        'selected',
        (BuildContext _) => const AppCard(
          onPress: _rien,
          selectionnee: true,
          child: Text('Une carte retenue'),
        ),
      ),
      EtatGalerie(
        'disabled',
        (BuildContext _) => const AppCard(child: Text('Une carte inerte')),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'SectionHeader',
    famille: FamilleComposant.structure,
    etats: <EtatGalerie>[
      EtatGalerie(
        'titre seul',
        (BuildContext _) => const SectionHeader(titre: 'A traiter'),
      ),
      EtatGalerie(
        'compteur a zero',
        (BuildContext _) =>
            const SectionHeader(titre: 'A traiter', compteur: 0),
      ),
      EtatGalerie(
        'compteur + action',
        (BuildContext _) => SectionHeader(
          titre: 'A traiter',
          compteur: 17,
          libelleAction: t.commun.continuer,
          onAction: _rien,
        ),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'StatusPill',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'neutre',
        (BuildContext _) =>
            StatusPill(libelle: t.etat.enAttente, ton: TonEtat.neutre),
      ),
      EtatGalerie(
        'accent',
        (BuildContext _) =>
            StatusPill(libelle: t.etat.imminent, ton: TonEtat.accent),
      ),
      EtatGalerie(
        'succes',
        (BuildContext _) =>
            StatusPill(libelle: t.etat.enDirect, ton: TonEtat.succes),
      ),
      EtatGalerie(
        'avertissement',
        (BuildContext _) =>
            StatusPill(libelle: t.etat.enRetard, ton: TonEtat.avertissement),
      ),
      EtatGalerie(
        'alerte',
        (BuildContext _) =>
            StatusPill(libelle: t.etat.annule, ton: TonEtat.alerte),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'LignePresence',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'presente, avec sa duree',
        (BuildContext _) => LignePresence(
          nom: 'Maryam',
          role: t.salle.roleEleve,
          vue: _presence(EtatPresence.presente, entreIlYA: 12),
        ),
      ),
      EtatGalerie(
        'en retard : la duree change de sens',
        (BuildContext _) => LignePresence(
          nom: 'Ilyas',
          role: t.salle.roleEleve,
          vue: _presence(EtatPresence.enRetard, retardDe: 8),
        ),
      ),
      EtatGalerie(
        'lien coupe',
        (BuildContext _) => LignePresence(
          nom: 'Zineb',
          role: t.salle.roleEleve,
          vue: _presence(EtatPresence.deconnectee, silenceDe: 3),
        ),
      ),
      EtatGalerie(
        'pas encore la',
        (BuildContext _) => LignePresence(
          nom: 'Adam',
          role: t.salle.roleEleve,
          vue: _presence(EtatPresence.enAttente, attenteDe: 4),
        ),
      ),
      EtatGalerie(
        'consolide par une decision humaine',
        (BuildContext _) => LignePresence(
          nom: 'Nour',
          role: t.salle.roleEleve,
          vue: _presence(EtatPresence.excusee, consolide: true),
        ),
      ),
      // L'etat que l'invariant J3 impose : indisponible se dit « inconnu »,
      // jamais « absence ». Il est ici pour qu'on le VOIE, a cote des autres.
      EtatGalerie(
        'indisponible : inconnu, jamais absent',
        (BuildContext _) => LignePresence(
          nom: 'Kamal',
          role: t.salle.roleEleve,
          vue: VuePresence.depuis(ligne: null, maintenant: DateTime.now()),
        ),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'RosaceVerset',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'un chiffre',
        (BuildContext _) => const RosaceVerset(numero: 7),
      ),
      EtatGalerie(
        'deux chiffres',
        (BuildContext _) => const RosaceVerset(numero: 30),
      ),
      // Le plus long numero du Coran : Al-Baqara compte 286 versets. La
      // rosace doit s'elargir sans cesser d'etre un cercle.
      EtatGalerie(
        'trois chiffres, le maximum du corpus',
        (BuildContext _) => const RosaceVerset(numero: 286),
      ),
      EtatGalerie(
        'suit le grossissement du texte',
        (BuildContext _) => const RosaceVerset(numero: 255, echelle: 2),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'Skeleton',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'bloc',
        (BuildContext _) =>
            const Skeleton(hauteur: AppSpacing.section, differe: false),
      ),
      EtatGalerie(
        'texte',
        (BuildContext _) => const Skeleton.texte(differe: false),
      ),
      EtatGalerie(
        'liste',
        (BuildContext _) => const Skeleton.liste(lignes: 2, differe: false),
      ),
      EtatGalerie(
        'sous 200 ms : rien',
        (BuildContext _) => const Skeleton(hauteur: AppSpacing.section),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'ChargementAvecDelais',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'chargement normal : le squelette',
        (BuildContext _) => const ChargementAvecDelais(
          squelette: Skeleton.liste(lignes: 2, differe: false),
          onReessayer: _rien,
        ),
      ),
      EtatGalerie(
        'avec un titre d\'echec propre a l\'ecran',
        (BuildContext _) => const ChargementAvecDelais(
          squelette: Skeleton.texte(differe: false),
          onReessayer: _rien,
          titreEchec: 'Lecture impossible',
        ),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'LocalFeedback',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'message',
        (BuildContext _) => const LocalFeedback(
          message: 'Creneau ajoute',
          nature: NatureAvis.reussite,
          persistant: true,
        ),
      ),
      EtatGalerie(
        'message + annulation',
        (BuildContext _) => LocalFeedback(
          message: 'Creneau ajoute',
          nature: NatureAvis.reussite,
          persistant: true,
          libelleAnnuler: t.commun.annuler,
          onAnnuler: _rien,
        ),
      ),
      EtatGalerie(
        'sans message : rien',
        (BuildContext _) =>
            const LocalFeedback(message: null, nature: NatureAvis.reussite),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'StatTile',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'zero, comme les autres valeurs',
        (BuildContext _) => StatTile(
          valeur: 0,
          libelle: t.admin.tableau.dossiers,
          onPress: _rien,
        ),
      ),
      EtatGalerie(
        'valeur',
        (BuildContext _) => StatTile(
          valeur: 17,
          libelle: t.admin.tableau.foyers,
          onPress: _rien,
        ),
      ),
      EtatGalerie(
        'ton alerte',
        (BuildContext _) => StatTile(
          valeur: 3,
          libelle: t.admin.tableau.incidents,
          ton: TonEtat.alerte,
          onPress: _rien,
        ),
      ),
      EtatGalerie(
        'sans action',
        (BuildContext _) =>
            StatTile(valeur: 42, libelle: t.admin.tableau.comptes),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'SignalRow',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'neutre',
        (BuildContext _) => SignalRow(
          phrase: t.admin.tableau.ligneDossier(dePrenom: deDevant('Aicha')),
          icone: AppIcons.dossiers,
          anciennete: t.admin.tableau.attenteJours(jours: 3),
          onPress: _rien,
        ),
      ),
      EtatGalerie(
        'avertissement',
        (BuildContext _) => SignalRow(
          phrase: t.admin.tableau.lignePlafond(dePrenom: deDevant('Youssef')),
          icone: AppIcons.avertissement,
          anciennete: t.admin.tableau.attenteUnJour,
          ton: TonEtat.avertissement,
          onPress: _rien,
        ),
      ),
      EtatGalerie(
        'sans anciennete',
        (BuildContext _) => SignalRow(
          phrase: t.admin.tableau.ligneRegle(prenom: 'Amina'),
          icone: AppIcons.journal,
          onPress: _rien,
        ),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'AppBottomSheet',
    famille: FamilleComposant.structure,
    etats: <EtatGalerie>[
      EtatGalerie(
        'titre + corps',
        (BuildContext _) => const AppBottomSheet(
          titre: 'Changer d enseignant',
          child: Text('Le corps de la feuille.'),
        ),
      ),
      EtatGalerie(
        'titre + corps + actions',
        (BuildContext _) => AppBottomSheet(
          titre: 'Changer d enseignant',
          actions: ActionPrincipale(libelle: t.commun.valider, onPress: _rien),
          child: const Text('Le corps de la feuille.'),
        ),
      ),
      // La forme de bureau : memes titre, corps et actions, quatre coins
      // arrondis, sans poignee (contrat K5, phase 0c1 du chantier Tuteur V1).
      EtatGalerie(
        'dialogue (bureau)',
        (BuildContext _) => AppBottomSheet(
          titre: 'Changer d enseignant',
          forme: FormeModale.dialogue,
          actions: ActionPrincipale(libelle: t.commun.valider, onPress: _rien),
          child: const Text('Le corps de la feuille.'),
        ),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'ConfirmDestructive',
    famille: FamilleComposant.structure,
    etats: <EtatGalerie>[
      EtatGalerie(
        'reversible',
        (BuildContext _) => ConfirmDestructive(
          question: 'Retirer cet appareil ?',
          consequence: t.appareils.revoquerConfirmation,
          libelleConfirmer: t.appareils.revoquer,
          onConfirmer: _rien,
          onAnnuler: _rien,
        ),
      ),
      EtatGalerie(
        'irreversible',
        (BuildContext _) => ConfirmDestructive(
          question: 'Retirer cet appareil ?',
          consequence: t.appareils.revoquerConfirmation,
          libelleConfirmer: t.appareils.revoquer,
          irreversible: true,
          onConfirmer: _rien,
          onAnnuler: _rien,
        ),
      ),
    ],
  ),

  // --- Les onze composants repris, plus la grille -------------------------
  EntreeGalerie(
    nom: 'Pressable',
    famille: FamilleComposant.controleInteractif,
    etats: <EtatGalerie>[
      EtatGalerie('default', (BuildContext _) => const _CibleTactile()),
      EtatGalerie(
        'hover',
        (BuildContext _) => const PressionForcee(
          etat: EtatPression(survole: true),
          child: _CibleTactile(),
        ),
      ),
      EtatGalerie(
        'pressed',
        (BuildContext _) => const PressionForcee(
          etat: EtatPression(presse: true),
          child: _CibleTactile(),
        ),
      ),
      EtatGalerie(
        'focus',
        (BuildContext _) => const PressionForcee(
          etat: EtatPression(focus: true),
          child: _CibleTactile(),
        ),
      ),
      EtatGalerie(
        'disabled',
        (BuildContext _) => const _CibleTactile(actif: false),
      ),
      EtatGalerie(
        'loading',
        (BuildContext _) => const Pressable(
          onPress: null,
          child: SizedBox.square(
            dimension: AppSpacing.xxl,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'ActionPrincipale',
    famille: FamilleComposant.controleInteractif,
    etats: <EtatGalerie>[
      EtatGalerie(
        'default',
        (BuildContext _) => _quatreNiveaux(const EtatPression()),
      ),
      EtatGalerie(
        'hover',
        (BuildContext _) => _quatreNiveaux(const EtatPression(survole: true)),
      ),
      EtatGalerie(
        'pressed',
        (BuildContext _) => _quatreNiveaux(const EtatPression(presse: true)),
      ),
      EtatGalerie(
        'focus',
        (BuildContext _) => _quatreNiveaux(const EtatPression(focus: true)),
      ),
      EtatGalerie(
        'disabled',
        (BuildContext _) =>
            ActionPrincipale(libelle: t.commun.continuer, onPress: null),
      ),
      EtatGalerie(
        'loading',
        (BuildContext _) => ActionPrincipale(
          libelle: t.commun.continuer,
          enCours: true,
          onPress: _rien,
        ),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'BentoTile',
    famille: FamilleComposant.carteCliquable,
    etats: <EtatGalerie>[
      EtatGalerie(
        'default',
        (BuildContext _) =>
            const BentoTile(onPress: _rien, child: Text('Une tuile')),
      ),
      EtatGalerie(
        'hover',
        (BuildContext _) => const PressionForcee(
          etat: EtatPression(survole: true),
          child: BentoTile(onPress: _rien, child: Text('Une tuile')),
        ),
      ),
      EtatGalerie(
        'pressed',
        (BuildContext _) => const PressionForcee(
          etat: EtatPression(presse: true),
          child: BentoTile(onPress: _rien, child: Text('Une tuile')),
        ),
      ),
      EtatGalerie(
        'focus',
        (BuildContext _) => const PressionForcee(
          etat: EtatPression(focus: true),
          child: BentoTile(onPress: _rien, child: Text('Une tuile')),
        ),
      ),
      EtatGalerie(
        'selected',
        (BuildContext contexte) => BentoTile(
          surface: AppPalette.of(contexte).washAccent,
          onPress: _rien,
          child: const Text('Une tuile retenue'),
        ),
      ),
      EtatGalerie(
        'disabled',
        (BuildContext _) => const BentoTile(child: Text('Une tuile inerte')),
      ),
      EtatGalerie(
        'contour fort',
        (BuildContext _) => const BentoTile(
          contourFort: true,
          child: Text('Une tuile a contour impose'),
        ),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'AvatarTile',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'sans photo, deux mots',
        (BuildContext _) => const AvatarTile(prenom: 'Amina Bah'),
      ),
      EtatGalerie(
        'sans photo, un mot',
        (BuildContext _) => const AvatarTile(prenom: 'Ibrahim'),
      ),
      EtatGalerie(
        'photo introuvable : meme repli',
        (BuildContext _) => const AvatarTile(
          prenom: 'Ibrahim',
          urlSignee: 'https://exemple.invalid/introuvable.webp',
        ),
      ),
    ],
  ),
  // Le cercle de la personne dans le cercle Compte de la barre flottante ; hors
  // session, l'initiale du repli.
  EntreeGalerie(
    nom: 'AvatarCompte',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'hors session : initiale du repli',
        (BuildContext _) =>
            const AvatarCompte(repli: 'Compte', diametre: AppAvatar.moyen),
      ),
      EtatGalerie(
        'petit, dans la tuile du Mode Accessibilite',
        (BuildContext _) =>
            const AvatarCompte(repli: 'Compte', diametre: AppAvatar.petit),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'CercleSelectionnable',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'au repos : rond de 58, photo de 48',
        (BuildContext _) => CercleSelectionnable(
          choisi: false,
          photo: (double d) => AvatarTile(prenom: 'Amina', diametre: d),
        ),
      ),
      EtatGalerie(
        'choisi : rond de 64, photo de 52, bord d accent',
        (BuildContext _) => CercleSelectionnable(
          choisi: true,
          photo: (double d) => AvatarTile(prenom: 'Amina', diametre: d),
        ),
      ),
    ],
  ),
  // NAV-REFONTE 2a (09/11/2026) : le halo du cercle Compte (urgent, a
  // lire) ; la seule exception au branding.
  EntreeGalerie(
    nom: 'HaloCompte',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'a lire : un seul tour, puis une lueur fixe',
        (BuildContext _) => HaloCompte(
          etat: EtatHaloCompte.nouveau(nombre: 2, chemin: '/tuteur'),
          diametre: AppAvatar.moyen,
          child: const AvatarCompte(repli: 'Compte', diametre: AppAvatar.moyen),
        ),
      ),
      EtatGalerie(
        'urgent : quatre tours rapides, puis une lueur fixe',
        (BuildContext _) => HaloCompte(
          etat: EtatHaloCompte.urgent(
            titre: 'Alerte urgente',
            chemin: '/tuteur',
          ),
          diametre: AppAvatar.moyen,
          child: const AvatarCompte(repli: 'Compte', diametre: AppAvatar.moyen),
        ),
      ),
      // Etape 2b : la salle ouverte.
      EtatGalerie(
        'salle ouverte : deux respirations, puis une lueur fixe',
        (BuildContext _) => HaloCompte(
          etat: EtatHaloCompte.salle(
            action: 'Rejoindre la salle',
            chemin: '/tuteur',
            agir: (BuildContext _) {},
          ),
          diametre: AppAvatar.moyen,
          child: const AvatarCompte(repli: 'Compte', diametre: AppAvatar.moyen),
        ),
      ),
      EtatGalerie(
        'sans halo : le cercle seul',
        (BuildContext _) => const HaloCompte(
          etat: null,
          diametre: AppAvatar.moyen,
          child: AvatarCompte(repli: 'Compte', diametre: AppAvatar.moyen),
        ),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'LumiereAutour',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'carte a preparer : lumiere orange mesuree sur la carte',
        (BuildContext _) => LumiereAutour(
          nature: NatureHalo.aPreparer,
          child: SizedBox.fromSize(size: _carteDemoHalo),
        ),
      ),
      EtatGalerie(
        'sans signal : la carte seule',
        (BuildContext _) => LumiereAutour(
          nature: null,
          child: SizedBox.fromSize(size: _carteDemoHalo),
        ),
      ),
    ],
  ),
  // HALO 2a-bis : la lumiere du halo, cercle ou rectangle arrondi ; sous un
  // arbitre, une seule tourne.
  EntreeGalerie(
    nom: 'HaloLumiere',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'rectangle arrondi, a preparer : deux tours, puis une lueur fixe',
        (BuildContext _) => Stack(
          alignment: Alignment.center,
          children: <Widget>[
            const HaloLumiere(
              nature: NatureHalo.aPreparer,
              forme: FormeHalo.rectangle,
              taille: _carteDemoHalo,
            ),
            SizedBox.fromSize(size: _carteDemoHalo),
          ],
        ),
      ),
      EtatGalerie(
        'arbitre : l urgence tourne, la nouveaute reste en lueur fixe',
        (BuildContext _) => const ArbitreLumieres(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: AppSpacing.xl,
            children: <Widget>[
              HaloLumiere(
                nature: NatureHalo.nouveau,
                taille: Size.square(AppAvatar.moyen),
              ),
              HaloLumiere(
                nature: NatureHalo.urgent,
                taille: Size.square(AppAvatar.moyen),
              ),
            ],
          ),
        ),
      ),
    ],
  ),
  // Le contenu d'un profil change par un fondu court ; le rond choisi grandit
  // et son anneau prend l'accent.
  EntreeGalerie(
    nom: 'FonduContenuProfil',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'au repos, premier profil choisi',
        (BuildContext _) => const _DemoFonduProfil(choisi: 'a'),
      ),
      EtatGalerie(
        'au repos, second profil choisi',
        (BuildContext _) => const _DemoFonduProfil(choisi: 'b'),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'IndicateurLiquide',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'au repos, premiere destination ouverte',
        (BuildContext _) => const _DemoLiquide(actif: 0),
      ),
      EtatGalerie(
        'au repos, troisieme destination ouverte',
        (BuildContext _) => const _DemoLiquide(actif: 2),
      ),
    ],
  ),
  // L'ile liquide de la salle.
  EntreeGalerie(
    nom: 'IleLiquide',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'repliee : un seul mot',
        (BuildContext c) => _ileGalerie(c, deplie: false),
      ),
      EtatGalerie(
        'depliee : la phrase entiere',
        (BuildContext c) => _ileGalerie(c, deplie: true),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'AvatarNom',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'vertical : avatar centre, nom centre dessous',
        (BuildContext _) => const Center(
          child: AvatarNom.vertical(prenom: 'Amina', nom: 'Amina Bah'),
        ),
      ),
      EtatGalerie(
        'en ligne : nom centre sur le cercle',
        (BuildContext _) => const AvatarNom.enLigne(prenom: 'Ibrahim'),
      ),
      EtatGalerie(
        'en ligne : nom et une ligne de role',
        (BuildContext _) => const AvatarNom.enLigne(
          prenom: 'Youssef',
          nom: 'Sayyid Youssef',
          role: 'Coran, niveau 2',
        ),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'MontantArgent',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'grand : le solde',
        (BuildContext _) => const MontantArgent(
          Montant(14500, 'USD'),
          taille: TailleMontant.grand,
        ),
      ),
      EtatGalerie(
        'signe : une remise',
        (BuildContext _) =>
            const MontantArgent(Montant(-500, 'USD'), signe: true),
      ),
      EtatGalerie(
        'attenue, avec centimes',
        (BuildContext _) =>
            const MontantArgent(Montant(14320, 'USD'), attenue: true),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'LigneFinance',
    famille: FamilleComposant.structure,
    etats: <EtatGalerie>[
      EtatGalerie(
        'decomposition dans une seule carte',
        (BuildContext _) => const CarteLignes(
          lignes: <Widget>[
            LigneFinance(
              libelle: 'Tarif enfant',
              montant: Montant(5000, 'USD'),
            ),
            LigneFinance(
              libelle: 'Remise familiale',
              detail: '3e membre',
              montant: Montant(-500, 'USD'),
            ),
            LigneFinance(
              libelle: 'Total à financer',
              montant: Montant(4500, 'USD'),
              total: true,
            ),
          ],
        ),
      ),
      EtatGalerie(
        'une taxe ajoutee, signee',
        (BuildContext _) => const LigneFinance(
          libelle: 'Taxe applicable',
          montant: Montant(250, 'USD'),
          signe: true,
        ),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'LigneTransaction',
    famille: FamilleComposant.structure,
    etats: <EtatGalerie>[
      EtatGalerie(
        'credit et debit, toujours signes',
        (BuildContext _) => const CarteLignes(
          lignes: <Widget>[
            LigneTransaction(
              libelle: 'Recharge',
              date: '1er octobre',
              montant: Montant(14500, 'USD'),
            ),
            LigneTransaction(
              libelle: "Période d'octobre",
              date: '1er octobre',
              montant: Montant(-5000, 'USD'),
            ),
          ],
        ),
      ),
      EtatGalerie(
        'en confirmation : la pastille dit l etat',
        (BuildContext _) => const LigneTransaction(
          libelle: 'Recharge',
          date: '4 octobre',
          montant: Montant(9500, 'USD'),
          statut: StatusPill(
            libelle: 'En confirmation',
            ton: TonEtat.avertissement,
          ),
        ),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'LigneAllocation',
    famille: FamilleComposant.structure,
    etats: <EtatGalerie>[
      EtatGalerie(
        'a qui va chaque montant',
        (BuildContext _) => const CarteLignes(
          lignes: <Widget>[
            LigneAllocation(
              prenom: 'Mariam',
              detail: 'Octobre',
              montant: Montant(5000, 'USD'),
              avatar: BandeauProfil(
                avatar: AvatarTile(prenom: 'Mariam', diametre: AppAvatar.moyen),
                diametre: AppAvatar.moyen,
                accent: AccentProfil.rose,
              ),
            ),
          ],
        ),
      ),
      EtatGalerie(
        'sans couleur choisie : le cercle seul',
        (BuildContext _) => const LigneAllocation(
          prenom: 'Ibrahim',
          // Meme ecriture que le formateur : espace insecable avant la devise.
          detail: 'Nouveau solde : 50\u00A0\$',
          montant: Montant(5000, 'USD'),
          avatar: BandeauProfil(
            avatar: AvatarTile(prenom: 'Ibrahim', diametre: AppAvatar.moyen),
            diametre: AppAvatar.moyen,
            accent: null,
          ),
        ),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'PastilleFinanciere',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'finance',
        (BuildContext _) =>
            const PastilleFinanciere(etat: EtatFinancier.finance),
      ),
      EtatGalerie(
        'a regulariser',
        (BuildContext _) =>
            const PastilleFinanciere(etat: EtatFinancier.aRegulariser),
      ),
      EtatGalerie(
        'en confirmation',
        (BuildContext _) =>
            const PastilleFinanciere(etat: EtatFinancier.enConfirmation),
      ),
      EtatGalerie(
        'essai : le compteur rendu par la source',
        (BuildContext _) => const PastilleFinanciere(
          etat: EtatFinancier.essai,
          essaisUtilises: 1,
          essaisMax: 2,
        ),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'BadgeNouveau',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'nouveau : arrivee depuis moins de 7 jours, dossier jamais ouvert',
        (BuildContext _) => const BadgeNouveau(),
      ),
      EtatGalerie(
        'sur une ligne : a cote de l\'etat de la candidature',
        (BuildContext _) => const Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: <Widget>[
            BadgeNouveau(),
            StatusPill(libelle: 'En examen', ton: TonEtat.accent),
          ],
        ),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'BadgePeriodeFinancee',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'periode financee',
        (BuildContext _) => BadgePeriodeFinancee(
          periode: PeriodeFinancee(
            debut: DateTime(2026, 10),
            fin: DateTime(2026, 10, 31),
          ),
        ),
      ),
      EtatGalerie(
        'aucune periode (essai)',
        (BuildContext _) => const BadgePeriodeFinancee(periode: null),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'BandeauAttention',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'acces a regulariser',
        (BuildContext _) => BandeauAttention(
          titre: 'Accès à régulariser',
          message:
              'Il manque ${formaterMontant(const Montant(800, 'USD'))} '
              'pour financer janvier.',
        ),
      ),
      EtatGalerie(
        'paiement en confirmation',
        (BuildContext _) => const BandeauAttention(
          titre: 'Paiement en cours de confirmation',
          message: 'Ne payez pas une seconde fois.',
          ton: TonEtat.accent,
        ),
      ),
      EtatGalerie(
        'echec',
        (BuildContext _) => const BandeauAttention(
          titre: "Le paiement n'a pas abouti",
          message: 'Votre sélection est gardée. Réessayez ou changez de moyen.',
          ton: TonEtat.alerte,
        ),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'BandeauFermable',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      // La memoire de l'appareil est remplacee par une memoire de test : la
      // galerie n'ouvre aucune base locale.
      EtatGalerie(
        'ouvert',
        (BuildContext _) => ProviderScope(
          overrides: <Override>[
            stockagePreferencesProvider.overrideWithValue(
              StockagePreferencesMemoire(),
            ),
          ],
          child: const BandeauFermable(
            clef: 'galerie.bandeau-fermable',
            titre: 'Accès exceptionnel',
            message: 'Cette ouverture est tracée par la direction.',
            ton: TonEtat.alerte,
          ),
        ),
      ),
      EtatGalerie(
        'deja ferme',
        (BuildContext _) => ProviderScope(
          overrides: <Override>[
            stockagePreferencesProvider.overrideWithValue(
              StockagePreferencesMemoire(<String, String>{
                'galerie.bandeau-fermable': 'vu',
              }),
            ),
          ],
          child: const BandeauFermable(
            clef: 'galerie.bandeau-fermable',
            titre: 'Accès exceptionnel',
            message: 'Cette ouverture est tracée par la direction.',
            ton: TonEtat.alerte,
          ),
        ),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'LigneMoyenPaiement',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'retenu',
        (BuildContext _) => const LigneMoyenPaiement(
          rail: RailPaiement.webStripe,
          retenu: true,
          onPress: _rien,
        ),
      ),
      EtatGalerie(
        'a choisir',
        (BuildContext _) => const LigneMoyenPaiement(
          rail: RailPaiement.webStripe,
          onPress: _rien,
        ),
      ),
      EtatGalerie(
        'hors ligne : la carte ne se presse plus',
        (BuildContext _) =>
            const LigneMoyenPaiement(rail: RailPaiement.webStripe),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'ResumeSoldes',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'foyer de trois profils',
        (BuildContext _) => const ResumeSoldes(
          synthese: SyntheseFoyer(
            totalSoldes: Montant(14500, 'USD'),
            aPayerCeMois: Montant(800, 'USD'),
            profilsFinances: 2,
            profils: 3,
            paiementsDuMois: 2,
          ),
        ),
      ),
      EtatGalerie(
        'tout est finance',
        (BuildContext _) => const ResumeSoldes(
          synthese: SyntheseFoyer(
            totalSoldes: Montant(0, 'USD'),
            aPayerCeMois: Montant(0, 'USD'),
            profilsFinances: 3,
            profils: 3,
            paiementsDuMois: 1,
          ),
        ),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'IdentiteProfil',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'bandeau choisi par le tuteur, age et classe',
        (BuildContext _) => const IdentiteProfil(
          prenom: 'Mariam',
          accent: AccentProfil.rose,
          age: 10,
          classe: 'An-Nour',
        ),
      ),
      EtatGalerie(
        'sans couleur choisie : le cercle seul',
        (BuildContext _) =>
            const IdentiteProfil(prenom: 'Ibrahim', accent: null),
      ),
      EtatGalerie(
        'grand en-tete, profil adulte',
        (BuildContext _) => const IdentiteProfil(
          prenom: 'Fatimah',
          accent: AccentProfil.lavande,
          estAdulte: true,
          taille: TailleIdentite.entete,
        ),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'SelecteurCouleurProfil',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'Menthe retenue, Rose deja prise',
        (BuildContext _) => SelecteurCouleurProfil(
          valeur: AccentProfil.menthe,
          prenom: 'Mariam',
          prises: const <AccentProfil, String>{AccentProfil.rose: 'Yusuf'},
          onChoix: (AccentProfil? _) {},
        ),
      ),
      EtatGalerie(
        'sans couleur',
        (BuildContext _) => SelecteurCouleurProfil(
          valeur: null,
          prenom: 'Ibrahim',
          onChoix: (AccentProfil? _) {},
        ),
      ),
      EtatGalerie(
        'hors ligne : les ronds ne se pressent plus',
        (BuildContext _) => const SelecteurCouleurProfil(
          valeur: AccentProfil.ciel,
          prenom: 'Aicha',
        ),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'AudioLabel',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'sur le fond general',
        (BuildContext _) =>
            const AudioLabel(cle: ClesAudio.eleveAccueilRejoindre),
      ),
      EtatGalerie(
        'sur une surface coloree',
        (BuildContext contexte) => BentoTile(
          surface: AppPalette.of(contexte).surfacePrimary,
          child: AudioLabel(
            cle: ClesAudio.eleveAccueilRejoindre,
            surface: AppPalette.of(contexte).surfacePrimary,
          ),
        ),
      ),
      EtatGalerie(
        'sans texte',
        (BuildContext _) => const AudioLabel(
          cle: ClesAudio.eleveAccueilRejoindre,
          afficherTexte: false,
        ),
      ),
      EtatGalerie(
        'sans texte, aligne en fin',
        (BuildContext _) => const Align(
          alignment: AlignmentDirectional.topEnd,
          child: AudioLabel(
            cle: ClesAudio.eleveAccueilRejoindre,
            afficherTexte: false,
            alignerEnFin: true,
          ),
        ),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'PermanentNotice',
    famille: FamilleComposant.structure,
    etats: <EtatGalerie>[
      // Un seul rendu possible, et c'est tout l'ADR-011 : le bandeau ne prend
      // aucun parametre, donc il ne peut pas avoir de second etat.
      EtatGalerie(
        'unique, sans parametre',
        (BuildContext _) => const PermanentNotice(),
      ),
      EtatGalerie(
        'en arabe : le meme, en miroir',
        (BuildContext _) => const Directionality(
          textDirection: TextDirection.rtl,
          child: PermanentNotice(),
        ),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'PageImmersive',
    famille: FamilleComposant.structure,
    etats: <EtatGalerie>[
      EtatGalerie(
        'salle : entete, bandeau, commandes',
        (BuildContext _) => const SizedBox(
          height: _hauteurPage,
          child: PageImmersive(
            registre: RegistreImmersif.salle,
            entete: Text('En direct'),
            bandeau: PermanentNotice(),
            commandes: Text('Les commandes de la salle vivent ici.'),
            child: Center(child: Text('La scene occupe tout le reste.')),
          ),
        ),
      ),
      EtatGalerie(
        'lecture : le contenu seul',
        (BuildContext _) => const SizedBox(
          height: _hauteurPage,
          child: PageImmersive(
            registre: RegistreImmersif.lecture,
            child: Center(child: Text('CONTENT > CHROME : rien autour.')),
          ),
        ),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'PinPad',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'default',
        (BuildContext _) => const PinPad(onCodeComplet: _codeIgnore),
      ),
      EtatGalerie(
        'error',
        (BuildContext _) =>
            const PinPad(onCodeComplet: _codeIgnore, enErreur: true),
      ),
      EtatGalerie(
        'six chiffres',
        (BuildContext _) =>
            const PinPad(onCodeComplet: _codeIgnore, longueur: 6),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'EmptyState',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'actionnable',
        (BuildContext _) => EmptyState(
          message: t.vide.aucunCreneau,
          invitation: t.disponibilites.effet,
          libelleAction: t.tuteur.accueil.poserDesHeures,
          onAction: _rien,
        ),
      ),
      EtatGalerie(
        'subi',
        (BuildContext _) => EmptyState(
          message: t.vide.aucunCours,
          invitation: t.vide.aucunCoursDetail,
          registre: RegistreVide.subi,
        ),
      ),
      EtatGalerie(
        'bonne nouvelle',
        (BuildContext _) => EmptyState(
          message: t.dossiers.aucun,
          invitation: t.dossiers.aucunDetail,
          registre: RegistreVide.bonneNouvelle,
        ),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'OfflineBanner',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      // Le bandeau lit le reseau reel : dans la galerie, il est donc vide tant
      // que la machine est en ligne. Ce qui se montre ici est sa forme, rendue
      // par le meme code sur une surface de demonstration.
      EtatGalerie('en ligne : rien', (BuildContext _) => const OfflineBanner()),
      EtatGalerie(
        'hors ligne : la forme',
        (BuildContext _) => const _BandeauHorsLigneFige(),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'BandeauObservation',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      // Le masquage est la valeur par defaut, et c'est celle qu'il faut voir en
      // premier.
      EtatGalerie(
        'prenoms masques',
        (BuildContext _) => BandeauObservation(
          observation: Observation(
            identiteMasquee: true,
            jetonExpireLe: DateTime(2026, 9, 18, 19, 30),
          ),
        ),
      ),
      EtatGalerie(
        'nominatif',
        (BuildContext _) => BandeauObservation(
          observation: Observation(
            identiteMasquee: false,
            jetonExpireLe: DateTime(2026, 9, 18, 19, 30),
          ),
        ),
      ),
      // Un jeton dont on ignore le terme : le bandeau se tait plutot que
      // d'inventer une heure.
      EtatGalerie(
        'sans terme connu',
        (BuildContext _) => const BandeauObservation(
          observation: Observation(identiteMasquee: true),
        ),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'ChoiceCardGroup',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'choix simple',
        (BuildContext _) => const ChoiceCardGroup(
          options: <OptionChoix>[
            OptionChoix(
              valeur: 'debutant',
              libelle: 'Debutant',
              icone: AppIcons.suivi,
            ),
            OptionChoix(
              valeur: 'intermediaire',
              libelle: 'Intermediaire',
              icone: AppIcons.suivi,
            ),
          ],
          onChange: _choixIgnore,
        ),
      ),
      EtatGalerie(
        'selection posee',
        (BuildContext _) => const ChoiceCardGroup(
          options: <OptionChoix>[
            OptionChoix(
              valeur: 'debutant',
              libelle: 'Debutant',
              icone: AppIcons.suivi,
            ),
          ],
          valeurInitiale: ReponseChoix(valeurs: <String>{'debutant'}),
          onChange: _choixIgnore,
        ),
      ),
      EtatGalerie(
        'choix multiple',
        (BuildContext _) => const ChoiceCardGroup(
          options: <OptionChoix>[
            OptionChoix(valeur: 'lundi', libelle: 'Lundi'),
            OptionChoix(valeur: 'mardi', libelle: 'Mardi'),
          ],
          selectionMultiple: true,
          onChange: _choixIgnore,
        ),
      ),
      EtatGalerie(
        'description et option indisponible',
        (BuildContext _) => const ChoiceCardGroup(
          options: <OptionChoix>[
            OptionChoix(
              valeur: 'enfant',
              libelle: 'Mon enfant',
              icone: AppIcons.profil,
              description: 'Un profil suivi par vous',
            ),
            OptionChoix(
              valeur: 'moi',
              libelle: 'Moi-meme',
              icone: AppIcons.profil,
              description: 'Votre propre profil eleve',
              disponible: false,
              raisonIndisponible: 'Bientot disponible',
            ),
          ],
          valeurInitiale: ReponseChoix(valeurs: <String>{'enfant'}),
          autoriserSaisieLibre: false,
          onChange: _choixIgnore,
        ),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'PageParcours',
    famille: FamilleComposant.structure,
    etats: <EtatGalerie>[
      EtatGalerie(
        'premiere page',
        (BuildContext _) => SizedBox(
          height: _hauteurPage,
          child: PageParcours(
            numero: 1,
            total: 3,
            question: t.inscription.roleQuestion,
            libelleAction: t.commun.continuer,
            minutesRestantes: 2,
            onAction: _rien,
            enfant: const Text('Le corps de la page.'),
          ),
        ),
      ),
      EtatGalerie(
        'page intermediaire, envoi en cours',
        (BuildContext _) => SizedBox(
          height: _hauteurPage,
          child: PageParcours(
            numero: 2,
            total: 3,
            question: t.inscription.identiteQuestion,
            explication: t.inscription.identiteRaison,
            libelleAction: t.commun.continuer,
            enCours: true,
            onRetour: _rien,
            onAction: _rien,
            enfant: const Text('Le corps de la page.'),
          ),
        ),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'PageConversationPleinEcran',
    famille: FamilleComposant.structure,
    etats: <EtatGalerie>[
      EtatGalerie(
        'conversation ouverte',
        (BuildContext _) => const SizedBox(
          height: _hauteurPage,
          child: PageConversationPleinEcran(
            child: Text('La barre, le fil et la saisie.'),
          ),
        ),
      ),
      EtatGalerie(
        'clavier ouvert',
        (BuildContext c) => SizedBox(
          height: _hauteurPage,
          child: MediaQuery(
            data: MediaQuery.of(c).copyWith(
              viewInsets: const EdgeInsets.only(
                bottom: AppSpacing.respiration * 2,
              ),
            ),
            child: const PageConversationPleinEcran(
              child: Text('Le fil reste au-dessus du clavier.'),
            ),
          ),
        ),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'PageEtape',
    famille: FamilleComposant.structure,
    etats: <EtatGalerie>[
      EtatGalerie(
        'premiere etape',
        (BuildContext _) => SizedBox(
          height: _hauteurPage,
          child: PageEtape(
            numero: 1,
            total: 3,
            onRetour: _rien,
            action: ActionPrincipale(
              libelle: t.commun.continuer,
              onPress: _rien,
            ),
            child: const Text('Le corps de l etape.'),
          ),
        ),
      ),
      EtatGalerie(
        'derniere etape, action en pilule',
        (BuildContext _) => SizedBox(
          height: _hauteurPage,
          child: PageEtape(
            numero: 3,
            total: 3,
            onRetour: _rien,
            action: ActionPrincipale(
              libelle: t.commun.valider,
              onPress: _rien,
              pilule: true,
            ),
            child: const Text('Le corps de l etape.'),
          ),
        ),
      ),
    ],
  ),
  // Le fil d'Ariane que `PageShell` pose au-dessus du titre, sur tablette et
  // ordinateur ; le dernier segment est la page.
  EntreeGalerie(
    nom: 'FilAriane',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'Compte, puis la page courante',
        (BuildContext _) => FilAriane(
          segments: <SegmentFil>[
            SegmentFil(libelle: t.nav.tuteur.compte, chemin: '/tuteur/compte'),
            SegmentFil(libelle: t.tc.bibliotheque.titre),
          ],
        ),
      ),
      EtatGalerie(
        'trois niveaux : domaine, onglet, page',
        (BuildContext _) => FilAriane(
          segments: <SegmentFil>[
            SegmentFil(
              libelle: t.nav.admin.pedagogie,
              chemin: '/admin/pedagogie',
            ),
            SegmentFil(
              libelle: t.admin.bibliotheque.titre,
              chemin: '/admin/pedagogie/bibliotheque',
            ),
            SegmentFil(libelle: t.nav.admin.accueil),
          ],
        ),
      ),
    ],
  ),
  // Le fil de discussion generique. Envoi honnete : en cours, envoye sur
  // reponse, echec avec « Reessayer ».
  EntreeGalerie(
    nom: 'FilDiscussion',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'vide',
        (BuildContext _) => SizedBox(
          height: _hauteurFilVide,
          child: Material(
            type: MaterialType.transparency,
            child: FilDiscussion(
              messages: const <MessageFil>[],
              textes: _textesFil,
              onEnvoyer: (String _) async {},
            ),
          ),
        ),
      ),
      // R-07 : la lecture seule, celle des Messages et des canaux du Studio.
      EtatGalerie(
        'lecture seule : la phrase dit la limite, ni champ ni bouton',
        (BuildContext _) => SizedBox(
          height: _hauteurCollection * 2,
          child: Material(
            type: MaterialType.transparency,
            child: FilDiscussion(
              messages: const <MessageFil>[
                MessageFil(
                  id: 'g0',
                  auteur: 'Administration',
                  texte: 'Le planning de la semaine est en ligne.',
                  horodatage: 'Lundi 21 septembre, 08:15',
                  deSoi: false,
                ),
              ],
              textes: _textesFil,
              lectureSeule: 'Lecture seule',
            ),
          ),
        ),
      ),
      EtatGalerie(
        'messages',
        (BuildContext _) => SizedBox(
          height: _hauteurFilMessages,
          child: Material(
            type: MaterialType.transparency,
            child: FilDiscussion(
              messages: const <MessageFil>[
                MessageFil(
                  id: 'g1',
                  auteur: 'Vous',
                  texte: 'La séance a commencé avec huit minutes de retard.',
                  horodatage: 'Jeudi 24 septembre, 18:02',
                  deSoi: true,
                ),
                MessageFil(
                  id: 'g2',
                  auteur: 'Administration',
                  texte: "Merci, c'est noté.",
                  horodatage: 'Vendredi 25 septembre, 09:30',
                  deSoi: false,
                ),
              ],
              textes: _textesFil,
              onEnvoyer: (String _) async {},
            ),
          ),
        ),
      ),
      EtatGalerie(
        'vue basse : la ligne de contexte reste fixe',
        (BuildContext _) => SizedBox(
          height: _hauteurCollection * 2,
          child: Material(
            type: MaterialType.transparency,
            child: FilDiscussion(
              entete: const Text('M. Rachid, Controleur pedagogique'),
              enteteCompacte: const Text(
                'M. Rachid · Visite de controle',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              messages: const <MessageFil>[
                MessageFil(
                  id: 'g3',
                  auteur: 'M. Rachid',
                  texte: 'Le compte rendu est depose.',
                  horodatage: 'Jeudi 1 octobre, 12:00',
                  deSoi: false,
                ),
              ],
              textes: _textesFil,
              onEnvoyer: (String _) async {},
            ),
          ),
        ),
      ),
    ],
  ),
  // La zone de saisie multiligne partagee (etiquette au-dessus, hauteur qui
  // grandit avec le texte, envoi integre et centre).
  EntreeGalerie(
    nom: 'ZoneSaisie',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'formulaire vide',
        (BuildContext _) => Material(
          type: MaterialType.transparency,
          child: ZoneSaisie(
            controleur: TextEditingController(),
            libelle: 'Motif du refus',
            explication: 'Le motif est envoye au titulaire du dossier.',
            minLignes: 3,
          ),
        ),
      ),
      EtatGalerie(
        'erreur',
        (BuildContext _) => Material(
          type: MaterialType.transparency,
          child: ZoneSaisie(
            controleur: TextEditingController(),
            libelle: 'Motif du refus',
            erreur: 'Le motif est obligatoire.',
            minLignes: 3,
          ),
        ),
      ),
      EtatGalerie(
        'lecture seule',
        (BuildContext _) => Material(
          type: MaterialType.transparency,
          child: ZoneSaisie(
            controleur: TextEditingController(text: 'Photo illisible.'),
            libelle: 'Motif du refus',
            lectureSeule: true,
          ),
        ),
      ),
      EtatGalerie(
        'envoi integre, vide',
        (BuildContext _) => Material(
          type: MaterialType.transparency,
          child: ZoneSaisie(
            controleur: TextEditingController(),
            libelle: _textesFil.libelleChamp,
            aide: _textesFil.aideChamp,
            explication: _textesFil.champVide,
            envoi: EnvoiZoneSaisie(
              libelle: _textesFil.envoyer,
              onEnvoyer: _rien,
            ),
          ),
        ),
      ),
      EtatGalerie(
        'envoi integre, plusieurs lignes',
        (BuildContext _) => Material(
          type: MaterialType.transparency,
          child: ZoneSaisie(
            controleur: TextEditingController(
              text:
                  'La seance a commence avec huit minutes de retard.\n'
                  'La connexion est revenue a 18:10.',
            ),
            libelle: _textesFil.libelleChamp,
            envoi: EnvoiZoneSaisie(
              libelle: _textesFil.envoyer,
              onEnvoyer: _rien,
            ),
          ),
        ),
      ),
    ],
  ),
  // Le rappel des cahiers non valides (K-45). Il pulse trois fois puis reste
  // fixe ; fixe d'emblee quand les animations sont reduites.
  EntreeGalerie(
    nom: 'PointRappel',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'pulse trois fois puis reste fixe',
        (BuildContext _) =>
            const PointRappel(libelle: 'Un cahier reste a valider'),
      ),
      EtatGalerie(
        'fixe d emblee',
        (BuildContext _) => const PointRappel(
          libelle: 'Un cahier reste a valider',
          battements: 0,
        ),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'PastilleEtatSeance',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'en direct : le point bat trois fois puis reste fixe',
        (BuildContext _) =>
            const PastilleEtatSeance(etat: EtatPastilleSeance.enDirect),
      ),
      EtatGalerie(
        'annulee : icone d annulation, heure barree, raison',
        (BuildContext _) => const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            PastilleEtatSeance(etat: EtatPastilleSeance.annulee),
            Ecart.vSm,
            TexteHeureSeance(heure: '10:00 - 11:00', annulee: true),
            Ecart.vXs,
            LigneRaisonSeance(
              raison: 'Aucun remplacant trouve',
              suite: 'seance non facturee',
            ),
          ],
        ),
      ),
    ],
  ),
  // COM-F, COM-F-b (02_DEC-13) : les quatre composants du socle des
  // Communications, a la racine de `lib/core/widgets/` pour que le test de la
  // galerie les voie.
  EntreeGalerie(
    nom: 'NoteEtoiles',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'lecture : quatre sur cinq',
        (BuildContext _) => const NoteEtoiles(valeur: 4),
      ),
      EtatGalerie(
        'choix : aucune etoile encore',
        (BuildContext _) => NoteEtoiles(valeur: 0, onChange: (int _) {}),
      ),
    ],
  ),
  // La ligne d'une conversation.
  EntreeGalerie(
    nom: 'LigneConversation',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'non lue : nom en gras, apercu plus fonce, pastille du nombre',
        (BuildContext _) => LigneConversation(
          meneur: const AvatarTile(prenom: 'Amina Bah'),
          titre: 'Amina Bah',
          apercu: 'Merci pour le rappel, nous serons presents jeudi.',
          heure: '10:24',
          nonLus: 3,
          libelleNonLus: '3 non lus',
          onPress: () {},
        ),
      ),
      EtatGalerie(
        'lue et ouverte a cote de la liste : ligne teintee, aucune pastille',
        (BuildContext _) => LigneConversation(
          meneur: const AvatarTile(prenom: 'Ibrahim'),
          titre: 'Ibrahim',
          apercu: 'D\'accord.',
          heure: '12 novembre',
          selectionnee: true,
          onPress: () {},
        ),
      ),
      EtatGalerie(
        'apercu arabe : il suit le sens de sa langue',
        (BuildContext _) => LigneConversation(
          meneur: const AvatarTile(prenom: 'Nour'),
          titre: 'Nour',
          apercu: 'شكرا جزيلا على المتابعة',
          onPress: () {},
        ),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'BadgeNonLu',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'urgent, non lus et mention : un mot et une icone chacun',
        (BuildContext _) => const BadgeNonLu(
          indicateur: IndicateurAttention(
            nonLus: 3,
            niveau: NiveauAttention.urgent,
            mention: true,
          ),
        ),
      ),
      EtatGalerie(
        'compact : la pastille la plus pressante seule',
        (BuildContext _) => const BadgeNonLu(
          compact: true,
          indicateur: IndicateurAttention(
            nonLus: 1,
            niveau: NiveauAttention.actionRequise,
          ),
        ),
      ),
      EtatGalerie(
        'a lire, sans compte',
        (BuildContext _) => const BadgeNonLu(
          indicateur: IndicateurAttention(niveau: NiveauAttention.aLire),
        ),
      ),
    ],
  ),
  // Le controle de securite des ecrans de connexion. Hors navigateur, la case
  // de Cloudflare n'est pas montee : la galerie montre les phrases que l'ecran
  // dit selon l'etat.
  EntreeGalerie(
    nom: 'ControleAntiRobot',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'pendant un envoi : la verification tourne',
        (BuildContext _) => ControleAntiRobot(
          cle: cleTurnstileApercu,
          controleur: ControleurAntiRobot(),
          envoiEnCours: true,
        ),
      ),
      EtatGalerie(
        "la verification n'a pas abouti : Reessayer",
        (BuildContext _) => ControleAntiRobot(
          cle: cleTurnstileApercu,
          controleur: ControleurAntiRobot()..signalerErreur(),
        ),
      ),
      EtatGalerie(
        'le reseau ne repond pas',
        (BuildContext _) => ControleAntiRobot(
          cle: cleTurnstileApercu,
          controleur: ControleurAntiRobot()..signalerErreur(horsLigne: true),
        ),
      ),
    ],
  ),
  // La ligne discrete en tete des accords et des contrats ; un seul etat, elle
  // n'a ni geste ni variante.
  EntreeGalerie(
    nom: 'LireJusquEnBas',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'en tete d une page a confirmer apres lecture',
        (BuildContext _) => const Align(
          alignment: AlignmentDirectional.topStart,
          child: LireJusquEnBas(),
        ),
      ),
      EtatGalerie(
        'de droite a gauche',
        (BuildContext _) => const Directionality(
          textDirection: TextDirection.rtl,
          child: Align(
            alignment: AlignmentDirectional.topStart,
            child: LireJusquEnBas(),
          ),
        ),
      ),
    ],
  ),
  // PE-A8 : « Vouliez-vous dire ali@gmail.com ? » sous un champ d'adresse ;
  // rien quand le domaine est juste ou inconnu.
  EntreeGalerie(
    nom: 'PropositionCourriel',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'faute sur un domaine tres courant : proposee',
        (BuildContext _) => Align(
          alignment: AlignmentDirectional.topStart,
          child: PropositionCourriel(
            controleur: TextEditingController(text: 'ali@gmial.com'),
          ),
        ),
      ),
      EtatGalerie(
        'de droite a gauche',
        (BuildContext _) => Directionality(
          textDirection: TextDirection.rtl,
          child: Align(
            alignment: AlignmentDirectional.topStart,
            child: PropositionCourriel(
              controleur: TextEditingController(text: 'fatou@gmail.con'),
            ),
          ),
        ),
      ),
      EtatGalerie(
        'domaine juste ou reel : rien',
        (BuildContext _) => Align(
          alignment: AlignmentDirectional.topStart,
          child: PropositionCourriel(
            controleur: TextEditingController(text: 'ali@email.com'),
          ),
        ),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'CartePieceJointe',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'envoyee : Ouvrir, sans reference ni adresse',
        (BuildContext _) => CartePieceJointe(
          piece: _pieceJointe(EtatPieceJointe.envoyee),
          onOuvrir: _rien,
        ),
      ),
      EtatGalerie(
        'non confirmee : Retirer et Reessayer',
        (BuildContext _) => CartePieceJointe(
          piece: _pieceJointe(EtatPieceJointe.echec),
          onRetirer: _rien,
          onReessayer: _rien,
        ),
      ),
      EtatGalerie(
        'trop lourde : la phrase dit quoi faire',
        (BuildContext _) => CartePieceJointe(
          piece: _pieceJointe(EtatPieceJointe.tropVolumineuse),
          onRetirer: _rien,
        ),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'EspaceTravailAdaptatif',
    famille: FamilleComposant.structure,
    etats: <EtatGalerie>[
      EtatGalerie(
        'liste, contenu et contexte : 1, 2 ou 3 colonnes selon la largeur',
        (BuildContext _) => const SizedBox(
          height: _hauteurCollection,
          child: EspaceTravailAdaptatif(
            liste: _PanneauGalerie('Fils'),
            principal: _PanneauGalerie('Fil'),
            contexte: _PanneauGalerie('Contexte'),
            surfaceMobile: SurfaceMobile.liste,
          ),
        ),
      ),
      EtatGalerie(
        'contenu seul : aucune colonne vide',
        (BuildContext _) => const SizedBox(
          height: _hauteurCollection,
          child: EspaceTravailAdaptatif(principal: _PanneauGalerie('Fil')),
        ),
      ),
    ],
  ),
  // R-07 : la recherche d'une liste, une seule pour les Messages, Le Studio et
  // la Communaute.
  EntreeGalerie(
    nom: 'ChampRecherche',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'vide : l aide, sans Effacer',
        (BuildContext _) => Material(
          type: MaterialType.transparency,
          child: ChampRecherche(
            controleur: TextEditingController(),
            libelle: t.com.messages.recherche.champ,
            aide: t.com.messages.recherche.aide,
          ),
        ),
      ),
      EtatGalerie(
        'rempli : Effacer la recherche',
        (BuildContext _) => Material(
          type: MaterialType.transparency,
          child: ChampRecherche(
            controleur: TextEditingController(text: 'Classe An-Nour'),
            libelle: t.com.messages.recherche.champ,
            aide: t.com.messages.recherche.aide,
          ),
        ),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'SurfaceRecherche',
    famille: FamilleComposant.structure,
    etats: <EtatGalerie>[
      EtatGalerie(
        'telephone : retour, champ, resultats',
        (BuildContext _) => SizedBox(
          height: _hauteurCollection,
          child: Material(
            type: MaterialType.transparency,
            child: SurfaceRecherche(
              controleur: TextEditingController(text: 'planning'),
              libelle: 'Rechercher',
              aide: 'Un nom, un sujet',
              onFermer: _rien,
              resultats: const _PanneauGalerie('Resultats'),
            ),
          ),
        ),
      ),
      EtatGalerie(
        'champ vide : aucun resultat pose',
        (BuildContext _) => SizedBox(
          height: _hauteurCollection,
          child: Material(
            type: MaterialType.transparency,
            child: SurfaceRecherche(
              controleur: TextEditingController(),
              libelle: t.com.communaute.recherche.champ,
              aide: t.com.communaute.recherche.aide,
              onFermer: _rien,
              resultats: const SizedBox.shrink(),
            ),
          ),
        ),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'VueEtatCommunication',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      for (final EtatCommunication etat in EtatCommunication.values)
        EtatGalerie(
          etat.name,
          (BuildContext _) => VueEtatCommunication(
            etat: etat,
            onReessayer: _rien,
            dependance: 'COM-BR-00',
          ),
        ),
      // R-23 : la colonne d'un maitre-detail sans element ouvert, partagee.
      EtatGalerie(
        'choisir : la colonne sans element ouvert, qui defile',
        (BuildContext _) => SizedBox(
          height: _hauteurCollection,
          child: VueChoisirCommunication(
            titre: t.com.messages.choisirTitre,
            phrase: t.com.messages.choisir,
          ),
        ),
      ),
    ],
  ),

  // --- Ce que la refonte a produit en chemin ------------------------------
  EntreeGalerie(
    nom: 'MarquePage',
    famille: FamilleComposant.structure,
    etats: <EtatGalerie>[
      // Deux etats, pas trois : meme cas que `PermanentNotice`, le composant ne
      // prend aucun parametre, il ne peut donc pas porter d'etat de plus. Ce
      // qui se verifie ici est la seule chose qui puisse le casser : il tient
      // dans les deux sens de lecture.
      EtatGalerie(
        'unique, sans parametre',
        (BuildContext _) => const MarquePage(),
      ),
      EtatGalerie(
        'en arabe : le meme, en miroir',
        (BuildContext _) => const Directionality(
          textDirection: TextDirection.rtl,
          child: MarquePage(),
        ),
      ),
    ],
  ),

  // #Ra_staff : l'identite de l'equipe dans toute interaction, icone de
  // l'application et nom exact, en ligne ou en avatar.
  EntreeGalerie(
    nom: 'MarqueStaff',
    famille: FamilleComposant.structure,
    etats: <EtatGalerie>[
      EtatGalerie('en ligne', (BuildContext _) => const MarqueStaff()),
      EtatGalerie(
        'avatar seul, petit',
        (BuildContext _) => const MarqueStaff.avatar(diametre: AppAvatar.petit),
      ),
      EtatGalerie(
        'en arabe : le nom reste « #Ra_staff »',
        (BuildContext _) => const Directionality(
          textDirection: TextDirection.rtl,
          child: MarqueStaff(),
        ),
      ),
    ],
  ),

  // Le seul point d'entree du logo. Ses etats sont ses variantes ; le repli
  // vers le symbole et la couleur par fond sont verifies par
  // `test/core/widgets/brand_logo_test.dart`.
  EntreeGalerie(
    nom: 'BrandLogo',
    famille: FamilleComposant.structure,
    etats: <EtatGalerie>[
      EtatGalerie(
        'horizontal, lien vers l accueil (en-tete large)',
        (BuildContext _) => BrandLogo(
          variante: VarianteLogo.horizontal,
          hauteur: AppSpacing.xxxl,
          onAccueil: () {},
        ),
      ),
      EtatGalerie(
        'vertical, connexion',
        (BuildContext _) => const MarquePage(logo: true),
      ),
      EtatGalerie(
        'symbole, rail replie',
        (BuildContext _) => const BrandLogo(
          variante: VarianteLogo.symbole,
          hauteur: AppSpacing.xxxl,
        ),
      ),
      EtatGalerie(
        'en arabe : au debut de ligne, jamais retourne',
        (BuildContext _) => const Directionality(
          textDirection: TextDirection.rtl,
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: BrandLogo(
              variante: VarianteLogo.horizontal,
              hauteur: AppSpacing.xxxl,
            ),
          ),
        ),
      ),
    ],
  ),

  // Page introuvable : la porte du logo et sa lumiere, une scene d'attente ;
  // meme famille que la 404 du site public.
  EntreeGalerie(
    nom: 'PorteLumiere',
    famille: FamilleComposant.structure,
    etats: <EtatGalerie>[
      EtatGalerie(
        'porte et faisceau',
        (BuildContext _) => const PorteLumiere(),
      ),
      EtatGalerie(
        'en arabe : meme dessin, jamais retourne',
        (BuildContext _) => const Directionality(
          textDirection: TextDirection.rtl,
          child: PorteLumiere(),
        ),
      ),
    ],
  ),

  // La signature discrete de la marque.
  EntreeGalerie(
    nom: 'OrnementMarque',
    famille: FamilleComposant.structure,
    etats: <EtatGalerie>[
      EtatGalerie('plein, petit', (BuildContext _) => const OrnementMarque()),
      EtatGalerie(
        'contour, grand',
        (BuildContext _) => const OrnementMarque(
          taille: TailleOrnement.grand,
          variante: VarianteOrnement.contour,
        ),
      ),
      EtatGalerie(
        'signature : petite, a faible opacite',
        (BuildContext _) => const OrnementMarque.signature(),
      ),
      EtatGalerie(
        'en arabe : meme dessin, jamais retourne',
        (BuildContext _) => const Directionality(
          textDirection: TextDirection.rtl,
          child: OrnementMarque.signature(),
        ),
      ),
    ],
  ),

  // La couverture d'un support, la meme dans la Bibliotheque et sur l'etagere
  // de la salle.
  EntreeGalerie(
    nom: 'CouvertureSupport',
    famille: FamilleComposant.structure,
    etats: <EtatGalerie>[
      EtatGalerie(
        'le Coran : couverture standard, toujours en arabe',
        (BuildContext _) => SizedBox(
          width: AppSpacing.respiration * 2,
          child: CouvertureSupport(
            titre: t.salle.supports.coran,
            couverture: const CouvertureRessource.coran(),
          ),
        ),
      ),
      EtatGalerie(
        'un document a valider, avec son repere',
        (BuildContext _) => SizedBox(
          width: AppSpacing.respiration * 2,
          child: CouvertureSupport(
            titre: t.salle.etagere.demo.lettres,
            couverture: const CouvertureRessource(
              type: TypeRessource.texteStructure,
            ),
            mention: t.salle.etagere.aValider,
            repere: t.salle.etagere.etape(numero: 1),
          ),
        ),
      ),
    ],
  ),

  // Un document sans image : une couleur et un signe par sorte, le titre dans
  // le cadre ; petite, la couleur et le signe.
  EntreeGalerie(
    nom: 'CouvertureDocument',
    famille: FamilleComposant.structure,
    etats: <EtatGalerie>[
      for (final double largeur in const <double>[
        AppSpacing.respiration * 2,
        AppSpacing.respiration,
      ])
        for (final TypeRessource type in const <TypeRessource>[
          TypeRessource.pdf,
          TypeRessource.image,
          TypeRessource.audio,
          TypeRessource.video,
          TypeRessource.lienExterne,
        ])
          EtatGalerie(
            '${type.name}, ${largeur.toInt()}',
            (BuildContext _) => SizedBox(
              width: largeur,
              child: AspectRatio(
                aspectRatio: CouvertureSupport.rapport,
                child: CouvertureDocument(
                  titre: t.salle.etagere.demo.voyelles,
                  type: type,
                ),
              ),
            ),
          ),
    ],
  ),

  // La couverture dessinee d'un livre, et son nom dans la bande.
  EntreeGalerie(
    nom: 'ImageLivre',
    famille: FamilleComposant.structure,
    etats: <EtatGalerie>[
      for (final CouvertureLivre livre in CouvertureLivre.values)
        EtatGalerie(
          livre.name,
          (BuildContext _) => SizedBox(
            width: AppSpacing.respiration * 2,
            child: AspectRatio(
              aspectRatio: CouvertureSupport.rapport,
              child: ImageLivre(livre: livre),
            ),
          ),
        ),
    ],
  ),

  // La languette d'une vignette video rangee au bord de l'ecran, et la poignee
  // qui la range.
  EntreeGalerie(
    nom: 'LanguetteBord',
    famille: FamilleComposant.structure,
    etats: <EtatGalerie>[
      EtatGalerie(
        'video rangee, bord droit : la camera',
        (BuildContext _) => Align(
          alignment: AlignmentDirectional.centerEnd,
          child: LanguetteBord(
            bord: BordLanguette.droite,
            icone: AppIcons.camera,
            libelle: t.salle.vignette.montrer(deNom: 'Omar'),
            onPress: _rien,
          ),
        ),
      ),
      EtatGalerie(
        'poignee de la vignette, bord gauche : le chevron vers le bord',
        (BuildContext _) => Align(
          alignment: AlignmentDirectional.centerStart,
          child: LanguetteBord(
            bord: BordLanguette.gauche,
            icone: AppIcons.suivant,
            retourner: true,
            libelle: t.salle.vignette.ranger(deNom: 'Omar'),
            onPress: _rien,
          ),
        ),
      ),
    ],
  ),

  // --- K-55 : jamais de cartes collees -------
  EntreeGalerie(
    nom: 'PileCartes',
    famille: FamilleComposant.structure,
    etats: <EtatGalerie>[
      EtatGalerie(
        'trois cartes, 16 entre chacune',
        (BuildContext _) => const PileCartes(
          children: <Widget>[
            AppCard(child: Text('Premier contenu')),
            AppCard(child: Text('Deuxieme contenu')),
            AppCard(child: Text('Troisieme contenu')),
          ],
        ),
      ),
      EtatGalerie(
        'cote a cote, meme ecart',
        (BuildContext _) => const PileCartes(
          axe: Axis.horizontal,
          alignement: CrossAxisAlignment.start,
          children: <Widget>[
            Flexible(child: AppCard(child: Text('Gauche'))),
            Flexible(child: AppCard(child: Text('Droite'))),
          ],
        ),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'CarteGroupee',
    famille: FamilleComposant.structure,
    etats: <EtatGalerie>[
      EtatGalerie(
        'deux sections, un filet',
        (BuildContext _) => const CarteGroupee(
          sections: <Widget>[
            Text('Preparation de la seance'),
            Text('Derniere seance'),
          ],
        ),
      ),
      EtatGalerie(
        'trois sections, marge reduite',
        (BuildContext _) => const CarteGroupee(
          marge: AppSpacing.lg,
          sections: <Widget>[Text('Un'), Text('Deux'), Text('Trois')],
        ),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'CarteLignes',
    famille: FamilleComposant.structure,
    etats: <EtatGalerie>[
      EtatGalerie(
        'trois lignes a plat',
        (BuildContext _) => const CarteLignes(
          lignes: <Widget>[
            SettingRow(title: 'Profil', icon: AppIcons.profil, onPress: _rien),
            SettingRow(
              title: 'Reglages',
              icon: AppIcons.reglages,
              onPress: _rien,
            ),
            SettingRow(title: 'Appareils', icon: AppIcons.appareil),
          ],
        ),
      ),
      EtatGalerie(
        'une ligne a valeur',
        (BuildContext _) => const CarteLignes(
          lignes: <Widget>[
            SettingRow(
              title: 'Langue',
              description: 'La langue affichee',
              value: 'Francais',
              icon: AppIcons.reglages,
            ),
          ],
        ),
      ),
    ],
  ),

  EntreeGalerie(
    nom: 'GrilleBento',
    famille: FamilleComposant.structure,
    etats: <EtatGalerie>[
      EtatGalerie(
        'centre de commande, compteurs calmes regroupes',
        (BuildContext _) => GrilleBento(
          // Les cases vivantes prennent la hauteur de leur contenu (texte
          // agrandi, Interface guidee) : rien n'est coupe.
          hauteurContenu: true,
          tuiles: <TuileBento>[
            ..._tuilesBentoPrincipales(),
            TuileBento(
              etendue: EtendueBento.large,
              etendueLarge: const EtendueBento(4, 1),
              child: Builder(
                builder: (BuildContext context) => CaseNombre(
                  nombre: 0,
                  libelle: t.admin.tableau.incidents,
                  icone: AppIcons.oeil,
                  paire: AppPalette.of(context).washAlert,
                  filet: true,
                ),
              ),
            ),
          ],
        ),
      ),
      EtatGalerie(
        'centre de commande, compteurs separes',
        (BuildContext _) => GrilleBento(
          // Les cases vivantes prennent la hauteur de leur contenu (texte
          // agrandi, Interface guidee) : rien n'est coupe.
          hauteurContenu: true,
          tuiles: <TuileBento>[
            ..._tuilesBentoPrincipales(),
            TuileBento(
              etendue: EtendueBento.carree,
              etendueLarge: EtendueBento.large,
              child: Builder(
                builder: (BuildContext context) => CaseNombre(
                  nombre: 2,
                  libelle: t.admin.tableau.incidents,
                  icone: AppIcons.oeil,
                  paire: AppPalette.of(context).washAlert,
                ),
              ),
            ),
            TuileBento(
              etendue: EtendueBento.carree,
              etendueLarge: EtendueBento.large,
              child: Builder(
                builder: (BuildContext context) => CaseNombre(
                  nombre: 1,
                  libelle: t.admin.tableau.comptes,
                  icone: AppIcons.verrou,
                  paire: AppPalette.of(context).washWarning,
                ),
              ),
            ),
          ],
        ),
      ),
      EtatGalerie(
        'aucune tuile',
        (BuildContext _) => const GrilleBento(tuiles: <TuileBento>[]),
      ),
    ],
  ),

  // --- Les composants P1, dans l'ordre du catalogue -----------------------
  EntreeGalerie(
    nom: 'TimelineRow',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      for (final EntreeJournee entree in _entreesJournee)
        EtatGalerie(
          entree.sorte.name,
          (BuildContext _) => TimelineRow(entree: entree),
        ),
    ],
  ),
  EntreeGalerie(
    nom: 'FilterPill',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'libre',
        (BuildContext _) =>
            FilterPill(libelle: t.galerie.composants, onPress: _rien),
      ),
      EtatGalerie(
        'retenue',
        (BuildContext _) => FilterPill(
          libelle: t.galerie.composants,
          retenue: true,
          onPress: _rien,
        ),
      ),
      EtatGalerie(
        'avec compteur',
        (BuildContext _) => FilterPill(
          libelle: t.galerie.composants,
          compteur: 12,
          onPress: _rien,
        ),
      ),
      // Zero s'affiche comme les autres valeurs : une pilule qui perdrait son
      // compteur a zero laisserait croire qu'il n'a pas ete lu.
      EtatGalerie(
        'compteur a zero',
        (BuildContext _) => FilterPill(
          libelle: t.galerie.composants,
          compteur: 0,
          onPress: _rien,
        ),
      ),
    ],
  ),
  // Une seule rangee de puces, qui defile quand elle ne tient pas.
  EntreeGalerie(
    nom: 'RangeeFiltres',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'tout tient',
        (BuildContext _) => RangeeFiltres(
          filtres: <Widget>[
            FilterPill(
              libelle: t.galerie.composants,
              retenue: true,
              onPress: _rien,
            ),
            FilterPill(libelle: t.galerie.composants, onPress: _rien),
          ],
        ),
      ),
      EtatGalerie(
        'deborde et defile',
        (BuildContext _) => RangeeFiltres(
          filtres: <Widget>[
            for (int i = 0; i < 8; i++)
              FilterPill(
                libelle: t.galerie.composants,
                compteur: i,
                retenue: i == 5,
                onPress: _rien,
              ),
          ],
        ),
      ),
    ],
  ),
  // Les commandes d'une liste, sur une tablette et sur un ordinateur : chacune a
  // sa largeur, ce qui ne tient pas passe entier a la rangee suivante.
  EntreeGalerie(
    nom: 'RangeeCommandes',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'vues, recherche et action',
        (BuildContext contexte) => _SousMaterial(
          child: RangeeCommandes(
            vues: const _VuesGalerie(),
            recherche: _rechercheGalerie(),
            largeurMinRecherche: _minRechercheGalerie(contexte),
            actions: <Widget>[
              LienFleche(libelle: t.galerie.composants, onPress: _rien),
            ],
          ),
        ),
      ),
      EtatGalerie(
        'avec les filtres',
        (BuildContext contexte) => _SousMaterial(
          child: RangeeCommandes(
            vues: const _VuesGalerie(),
            recherche: _rechercheGalerie(),
            largeurMinRecherche: _minRechercheGalerie(contexte),
            filtres: RangeeFiltres(
              filtres: <Widget>[
                for (int i = 0; i < 4; i++)
                  FilterPill(
                    libelle: t.galerie.composants,
                    compteur: i,
                    retenue: i == 1,
                    onPress: _rien,
                  ),
              ],
            ),
            actions: <Widget>[
              LienFleche(libelle: t.galerie.composants, onPress: _rien),
            ],
          ),
        ),
      ),
      EtatGalerie(
        'sans recherche : l action au bord de fin',
        (BuildContext _) => _SousMaterial(
          child: RangeeCommandes(
            vues: const _VuesGalerie(),
            actions: <Widget>[
              LienFleche(libelle: t.galerie.composants, onPress: _rien),
            ],
          ),
        ),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'DataCollection',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      // La hauteur est posee par la galerie et non par le composant : il porte
      // sa propre zone defilante, donc il lui faut des contraintes verticales,
      // que la page qui l'emploie lui donne par `PageShell(defilante: false)`.
      EtatGalerie(
        'trois lignes',
        (BuildContext _) => const SizedBox(
          height: _hauteurCollection,
          child: DataCollection<List<String>>(
            colonnes: _colonnesDemonstration,
            lignes: _lignesDemonstration,
          ),
        ),
      ),
      EtatGalerie(
        'une seule ligne',
        (BuildContext _) => const SizedBox(
          height: _hauteurCollection,
          child: DataCollection<List<String>>(
            colonnes: _colonnesDemonstration,
            lignes: _uneSeuleLigne,
          ),
        ),
      ),
      // Aucune ligne : le composant ne dessine pas d'etat vide, c'est l'ecran
      // qui choisit son registre d'`EmptyState`. En rendu tableau, l'en-tete de
      // colonnes reste, et c'est voulu.
      EtatGalerie(
        'aucune ligne',
        (BuildContext _) => const SizedBox(
          height: _hauteurCollection,
          child: DataCollection<List<String>>(
            colonnes: _colonnesDemonstration,
            lignes: <List<String>>[],
          ),
        ),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'SettingRow',
    famille: FamilleComposant.carteCliquable,
    etats: <EtatGalerie>[
      // La ligne nue, sans icone, posee dans une carte qui porte deja fond et
      // marge ; annoncee comme lien.
      EtatGalerie(
        'nue, lien, dans une BentoTile',
        (BuildContext _) => const BentoTile(
          child: SettingRow(
            title: 'Le Coran',
            description: 'À lire quand tu veux',
            nue: true,
            lien: true,
            onPress: _rien,
          ),
        ),
      ),
      EtatGalerie(
        'default',
        (BuildContext _) => const SettingRow(
          title: 'Notifications',
          description: 'Rappels de cours et changements de planning',
          value: 'Activées',
          icon: AppIcons.reglages,
          onPress: _rien,
        ),
      ),
      EtatGalerie(
        'hover',
        (BuildContext _) => const PressionForcee(
          etat: EtatPression(survole: true),
          child: SettingRow(
            title: 'Notifications',
            icon: AppIcons.reglages,
            onPress: _rien,
          ),
        ),
      ),
      EtatGalerie(
        'pressed',
        (BuildContext _) => const PressionForcee(
          etat: EtatPression(presse: true),
          child: SettingRow(
            title: 'Notifications',
            icon: AppIcons.reglages,
            onPress: _rien,
          ),
        ),
      ),
      EtatGalerie(
        'focus',
        (BuildContext _) => const PressionForcee(
          etat: EtatPression(focus: true),
          child: SettingRow(
            title: 'Notifications',
            icon: AppIcons.reglages,
            onPress: _rien,
          ),
        ),
      ),
      EtatGalerie(
        'selected',
        (BuildContext _) => const SettingRow(
          title: 'Notifications',
          value: 'Activées',
          icon: AppIcons.reglages,
          onPress: _rien,
        ),
      ),
      EtatGalerie(
        'disabled',
        (BuildContext _) =>
            const SettingRow(title: 'Notifications', icon: AppIcons.reglages),
      ),
    ],
  ),
  // --- Les composants d'administration ------------------------------------
  // Les cinq surnumeraires que le test de comptage signalait. `AdminShell`
  // vient en tete parce que c'est le seul a etre une coquille complete : les
  // quatre autres tiennent dans une ligne, lui rend les trois chromes.
  EntreeGalerie(
    nom: 'AdminShell',
    // Structure, comme `PageShell` et `NavShell` : une coquille n'est ni un
    // controle qu'on presse ni une zone de donnees, et n'a donc pas d'etat
    // presse a montrer.
    famille: FamilleComposant.structure,
    etats: <EtatGalerie>[
      // La hauteur est bornee par la galerie, exactement comme pour `PageShell`
      // et `NavShell` : le composant rend un `Scaffold`, qui veut toute la
      // hauteur qu'on lui donne. Sans `_hauteurPage`, la colonne de la galerie
      // n'en a aucune a donner.
      //
      // Aucune enveloppe n'est necessaire malgre le harnais sans `Material` :
      // c'est le `Scaffold` du composant lui-meme qui en pose un, et c'est
      // pourquoi la barre superieure -- qui porte un `TextField` -- se rend
      // ici sans rien ajouter.
      //
      // Le chrome n'est PAS une dimension des etats : le composant le choisit
      // sur la largeur, et le test rejoue d'office chaque etat a 390, 768 et
      // 1440. Les decliner ici rendrait les trois formes trois fois chacune.
      EtatGalerie(
        'huit domaines, un actif',
        (BuildContext _) => SizedBox(
          height: _hauteurPage,
          child: AdminShell(
            domaines: domainesAdmin(voitDirection: true),
            domaineActif: AdminDomaine.accueil,
            onAller: _allerNullePart,
            onCompte: _rien,
            child: const PageShell(
              titre: 'Tableau de bord',
              child: _SurfaceDemonstration(),
            ),
          ),
        ),
      ),
      // Huit, jamais neuf : au-dela, le constructeur leve une `AssertionError`
      // (`AdminShell.maxDomaines`), et la galerie echouerait sur son propre
      // exemple. La liste complete EST le maximum, il n'y a rien a montrer de
      // plus grand.
      //
      // Aucun domaine actif : l'etat reel d'un ecran atteint par la recherche
      // de la barre superieure, qui mene ou aucun libelle de domaine ne nomme.
      // Aucun indicateur ne doit alors se poser sur une entree au hasard.
      EtatGalerie(
        'aucun domaine actif',
        (BuildContext _) => SizedBox(
          height: _hauteurPage,
          child: AdminShell(
            domaines: domainesAdmin(voitDirection: true),
            domaineActif: null,
            onAller: _allerNullePart,
            onCompte: _rien,
            child: const PageShell(child: _SurfaceDemonstration()),
          ),
        ),
      ),
      // Sept domaines : l'admin ordinaire, celui qui ne voit pas la Direction
      // -- « ni la route ni le libelle ne sont exposes ». C'est la liste que
      // le produit rend aujourd'hui, `voitDirection` valant `false` faute de
      // fondation de permission ; l'etat a huit ci-dessus est celui qui
      // n'existe pas encore.
      EtatGalerie(
        'sans la Direction',
        (BuildContext _) => SizedBox(
          height: _hauteurPage,
          child: AdminShell(
            domaines: domainesAdmin(voitDirection: false),
            domaineActif: AdminDomaine.securite,
            onAller: _allerNullePart,
            onCompte: _rien,
            child: const PageShell(child: _SurfaceDemonstration()),
          ),
        ),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'SousNavigationDomaine',
    // Structure : c'est un chrome de page, ni un controle qu'on presse ni une
    // zone de donnees. Il n'est plus une rangee d'onglets qui defile : il pose
    // `SelecteurSection` (segmente, en ligne ou menu selon la place).
    famille: FamilleComposant.structure,
    etats: <EtatGalerie>[
      // `_SousMaterial` : sur telephone, cinq onglets deviennent un menu, et
      // le `PopupMenuButton` leve « No Material widget found. » sans ancetre
      // `Material`. `GoRouter` n'est appele que dans `onChange`, jamais dans
      // `build` : une demo isolee ne le declenche pas, donc pas de routeur.
      //
      // Les onglets sont les vrais, pris dans `admin_domaine.dart` : une
      // galerie qui inventerait ses libelles ne montrerait pas la vraie
      // longueur des mots, et c'est justement ce qui decide de la bascule.
      EtatGalerie(
        'six onglets, le premier actif',
        (BuildContext _) => _SousMaterial(
          child: SousNavigationDomaine(
            onglets: ongletsPedagogie(),
            indexActif: 0,
          ),
        ),
      ),
      // Le dernier actif : le menu (telephone) ou la piste (grand ecran) dit
      // la section courante sans qu'il faille rien faire defiler.
      EtatGalerie(
        'six onglets, le dernier actif',
        (BuildContext _) => _SousMaterial(
          child: SousNavigationDomaine(
            onglets: ongletsPedagogie(),
            indexActif: 5,
          ),
        ),
      ),
      EtatGalerie(
        'trois onglets',
        (BuildContext _) => _SousMaterial(
          child: SousNavigationDomaine(
            onglets: ongletsConfiguration(),
            indexActif: 1,
          ),
        ),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'SelecteurSection',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      // Quatre sections courtes : controle segmente, tout visible.
      EtatGalerie(
        'quatre sections courtes',
        (BuildContext _) => const _SousMaterial(
          child: SelecteurSection<String>(
            libelle: 'Sections de la page',
            valeur: 'suivi',
            sections: _sectionsCourtes,
            onChange: _segmentIgnore,
          ),
        ),
      ),
      // Sept sections longues : la page est chargee, le menu prend le relais
      // (jamais une rangee qui defile).
      EtatGalerie(
        'sept sections, la quatrieme choisie',
        (BuildContext _) => const _SousMaterial(
          child: SelecteurSection<String>(
            libelle: 'Sections de la page',
            valeur: 'bulletins',
            sections: _sectionsLongues,
            onChange: _segmentIgnore,
          ),
        ),
      ),
    ],
  ),
  // La scene d'attente de la salle, le symbole de la marque au centre d'ondes
  // lentes.
  EntreeGalerie(
    nom: 'SceneAttente',
    famille: FamilleComposant.structure,
    etats: <EtatGalerie>[
      EtatGalerie('taille standard', (BuildContext _) => const SceneAttente()),
      EtatGalerie(
        'petite (telephone)',
        (BuildContext _) => const SceneAttente(cote: SceneAttente.coteMinimal),
      ),
    ],
  ),
  // LE cadre d'une personne dans la salle, et la grille des visages du mode
  // Classe.
  EntreeGalerie(
    nom: 'CadreVisage',
    famille: FamilleComposant.structure,
    etats: <EtatGalerie>[
      EtatGalerie(
        'camera allumee, micro ferme',
        (BuildContext contexte) => SizedBox(
          width: AppSpacing.respiration * 5,
          height: AppSpacing.respiration * 3.75,
          child: CadreVisage(
            nom: 'Khadija',
            prenom: 'Khadija',
            microCoupe: true,
            image: ColoredBox(
              color: AppPalette.of(contexte).surfaceInverse.background,
            ),
          ),
        ),
      ),
      EtatGalerie(
        'parle',
        (BuildContext contexte) => SizedBox(
          width: AppSpacing.respiration * 5,
          height: AppSpacing.respiration * 3.75,
          child: CadreVisage(
            nom: 'Omar',
            prenom: 'Omar',
            parle: true,
            image: ColoredBox(
              color: AppPalette.of(contexte).surfaceInverse.background,
            ),
          ),
        ),
      ),
      EtatGalerie(
        'camera eteinte, recite',
        (BuildContext _) => const SizedBox(
          width: AppSpacing.respiration * 3.75,
          height: AppSpacing.respiration * 3.75,
          child: CadreVisage(nom: 'Maryam', prenom: 'Maryam', recite: true),
        ),
      ),
      EtatGalerie(
        'petit (ruban, 64)',
        (BuildContext _) => const SizedBox.square(
          dimension: AppSpacing.respiration,
          child: CadreVisage(nom: 'Yusuf', prenom: 'Yusuf', microCoupe: true),
        ),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'GrilleVisages',
    famille: FamilleComposant.structure,
    etats: <EtatGalerie>[
      for (final int n in <int>[2, 5])
        EtatGalerie(
          '$n visages',
          (BuildContext _) => SizedBox(
            width: AppSpacing.respiration * 11.25,
            height: AppSpacing.respiration * 7,
            child: GrilleVisages(
              cadres: <EntreeGrille>[
                for (int i = 0; i < n; i++)
                  EntreeGrille(
                    cle: ValueKey<int>(i),
                    cadre: CadreVisage(
                      nom: 'Eleve ${i + 1}',
                      prenom: 'Eleve',
                      microCoupe: i.isEven,
                    ),
                  ),
              ],
            ),
          ),
        ),
    ],
  ),
  // La tete commune des panneaux de la salle.
  EntreeGalerie(
    nom: 'TetePanneau',
    famille: FamilleComposant.structure,
    etats: <EtatGalerie>[
      EtatGalerie(
        'panneau des Eleves (neutre, icone)',
        (BuildContext _) => SizedBox(
          width: AppSpacing.respiration * 4.5,
          child: TetePanneau(
            titre: 'Eleves 6/6',
            icone: AppIcons.eleves,
            onFermer: () {},
          ),
        ),
      ),
      EtatGalerie(
        'Bibliotheque (couleur de la marque, D-016)',
        (BuildContext _) => SizedBox(
          width: AppSpacing.respiration * 4.5,
          child: TetePanneau(
            titre: 'Bibliotheque',
            marque: true,
            onFermer: () {},
          ),
        ),
      ),
    ],
  ),
  // Les quatre etats, puis la capsule sobre de qui ne conduit pas la seance.
  EntreeGalerie(
    nom: 'ChronoVivant',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'calme : le temps restant',
        (BuildContext _) => _chronoGalerie(const Duration(minutes: 3)),
      ),
      EtatGalerie(
        'bientot : moins de cinq minutes',
        (BuildContext _) => _chronoGalerie(const Duration(minutes: 57)),
      ),
      EtatGalerie(
        'depassement : compte en croissant',
        (BuildContext _) => _chronoGalerie(const Duration(minutes: 63)),
      ),
      EtatGalerie(
        'fini : depassement epuise',
        (BuildContext _) => _chronoGalerie(const Duration(minutes: 80)),
      ),
      EtatGalerie(
        'sobre : depassement sans teinte',
        (BuildContext _) =>
            _chronoGalerie(const Duration(minutes: 63), sobre: true),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'MenuFiltre',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      // Le bouton ferme est tout ce que la galerie peut montrer, et c'est
      // suffisant ici : c'est LUI qui varie. Relache, il dit l'axe en
      // `surfaceRaised` + `borderHairline` + `inkStrong` ; retenu, il dit la
      // valeur en `washAccent` + `borderStrong` + `inkAccent`.
      EtatGalerie(
        'relache',
        (BuildContext _) => const _SousMaterial(
          child: MenuFiltre<String>(
            libelle: 'Acteur',
            valeur: null,
            entrees: _acteursExemple,
            onChoix: _acteurIgnore,
          ),
        ),
      ),
      EtatGalerie(
        'retenu',
        (BuildContext _) => const _SousMaterial(
          child: MenuFiltre<String>(
            libelle: 'Acteur',
            valeur: 'omar',
            entrees: _acteursExemple,
            onChoix: _acteurIgnore,
          ),
        ),
      ),
      // Une valeur plus longue que le bouton : le libelle doit s'abreger, pas
      // pousser le chevron hors de l'ecran.
      EtatGalerie(
        'retenu, valeur trop longue',
        (BuildContext _) => const _SousMaterial(
          child: MenuFiltre<String>(
            libelle: 'Acteur',
            valeur: 'amina',
            entrees: _acteursExemple,
            onChoix: _acteurIgnore,
          ),
        ),
      ),
    ],
  ),
  // Ce que `MenuActions` et `MenuFiltre` partagent. La galerie ne sait pas
  // ouvrir une route de menu : elle montre le declencheur (anneau de focus
  // force) et la liste telle que la route la peint (surface, filet, ombre du
  // theme, ligne au focus, trait de groupe).
  EntreeGalerie(
    nom: 'MenuCommun',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'declencheur',
        (BuildContext _) => _SousMaterial(
          child: MenuAncre<int>(
            libelle: t.commun.listes.actionsDe(objet: 'Classe 3'),
            arrondiFocus: AppRadius.arrondiFull,
            onSelected: (int _) {},
            itemBuilder: (BuildContext _) => <PopupMenuEntry<int>>[],
            declencheur: (BuildContext _, EtatPression etat) =>
                Icon(AppIcons.menu.repos),
          ),
        ),
      ),
      EtatGalerie(
        'liste',
        (BuildContext contexte) => _SousMaterial(
          child: Builder(
            builder: (BuildContext c) {
              final AppPalette palette = AppPalette.of(c);
              return Material(
                color: palette.surfaceOverlay.background,
                shape: FormeFiletEtOmbre.menu(palette),
                child: const Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    LigneEntreeMenu(child: Text('Exporter la fiche')),
                    LigneEntreeMenu(
                      child: Text('Réinitialiser le mot de passe'),
                    ),
                    SeparateurMenu<int>(),
                    LigneEntreeMenu(child: Text('Clôturer le compte')),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    ],
  ),
  // La case a cocher du produit, trois etats, cible du mode.
  EntreeGalerie(
    nom: 'CaseACocher',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'vide',
        (BuildContext _) => _SousMaterial(
          child: CaseACocher(
            valeur: false,
            libelle: 'Cocher Amina Diallo',
            onChange: (bool _) {},
          ),
        ),
      ),
      EtatGalerie(
        'cochee : une coche, pas seulement la couleur',
        (BuildContext _) => _SousMaterial(
          child: CaseACocher(
            valeur: true,
            libelle: 'Cocher Amina Diallo',
            onChange: (bool _) {},
          ),
        ),
      ),
      EtatGalerie(
        'partielle (cocher la page) : un trait',
        (BuildContext _) => _SousMaterial(
          child: CaseACocher(
            valeur: null,
            libelle: 'Cocher la page',
            onChange: (bool _) {},
          ),
        ),
      ),
      EtatGalerie(
        'au survol et au focus',
        (BuildContext _) => PressionForcee(
          etat: const EtatPression(survole: true, focus: true),
          child: _SousMaterial(
            child: CaseACocher(
              valeur: true,
              libelle: 'Cocher Amina Diallo',
              onChange: (bool _) {},
            ),
          ),
        ),
      ),
    ],
  ),
  // Le pied d'une liste paginee. La taille de page n'est offerte que si l'ecran
  // la fournit.
  EntreeGalerie(
    nom: 'PiedDeListe',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'premiere page : pas de fleche precedente',
        (BuildContext _) => const _SousMaterial(
          child: PiedDeListe(debut: 1, fin: 50, total: 614, onSuivant: _rien),
        ),
      ),
      EtatGalerie(
        'page du milieu, avec la taille de page de l\'ecran',
        (BuildContext _) => const _SousMaterial(
          child: PiedDeListe(
            debut: 51,
            fin: 100,
            total: 614,
            onPrecedent: _rien,
            onSuivant: _rien,
            taillePage: 50,
            taillesProposees: <int>[25, 50, 100],
            onTaillePage: _tailleIgnoree,
          ),
        ),
      ),
      EtatGalerie(
        'derniere page : pas de fleche suivante',
        (BuildContext _) => const _SousMaterial(
          child: PiedDeListe(
            debut: 601,
            fin: 614,
            total: 614,
            onPrecedent: _rien,
          ),
        ),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'QrLien',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'une adresse du site',
        (BuildContext _) => const QrLien(
          lien: 'https://rewayahacademy.com/l/exemple',
          libelle: 'QR de ce lien',
        ),
      ),
      EtatGalerie(
        'une adresse longue',
        (BuildContext _) => const QrLien(
          lien: 'https://rewayahacademy.com/l/un-nom-de-groupe-long/ar/tarifs',
          libelle: 'QR de ce lien',
        ),
      ),
    ],
  ),
  // Les filtres en cours, retirables un a un, et « Tout effacer ».
  EntreeGalerie(
    nom: 'PuceFiltreActif',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'une puce retirable',
        (BuildContext _) => const _SousMaterial(
          child: PuceFiltreActif(libelle: 'Pays : Guinée', onRetirer: _rien),
        ),
      ),
      EtatGalerie(
        'les filtres en cours et Tout effacer',
        (BuildContext _) => const _SousMaterial(
          child: FiltresActifs(
            filtres: <FiltreActif>[
              FiltreActif(libelle: 'État : En examen', onRetirer: _rien),
              FiltreActif(libelle: 'Pays : Guinée', onRetirer: _rien),
              FiltreActif(libelle: 'Versement : Confirmé', onRetirer: _rien),
            ],
            onToutEffacer: _rien,
          ),
        ),
      ),
      EtatGalerie(
        'aucun filtre : rien',
        (BuildContext _) => const _SousMaterial(
          child: FiltresActifs(filtres: <FiltreActif>[], onToutEffacer: _rien),
        ),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'MenuActions',
    famille: FamilleComposant.composantEtat,
    // ponytail: la galerie ne prouve QUE le bouton ferme. Tout ce qui varie
    // vraiment -- les libelles, le ton `inkAlert` du destructif -- vit dans
    // `itemBuilder`, donc dans l'overlay du menu OUVERT, et une `EtatGalerie`
    // ne rend qu'un Widget, sans geste : la galerie ne peut pas ouvrir le
    // menu. Plafond assume, pas suppose : sous `test/`, la seule occurrence de
    // `MenuActions` est son nom dans la liste d'inscriptions attendues de
    // `catalogue_galerie_test.dart`. Aucun test ne monte le composant ni
    // n'ouvre son menu, donc le contenu du menu ouvert n'est couvert NULLE
    // PART aujourd'hui. Le lever demande un test de widget dedie, qui tape le
    // bouton et lit l'overlay, hors du harnais de galerie.
    // Les deux etats ci-dessous sont donc les deux seules choses qui different
    // honnetement a l'ecran : le bouton seul, et le bouton a sa place reelle.
    etats: <EtatGalerie>[
      EtatGalerie(
        'seul',
        (BuildContext _) => const _SousMaterial(
          child: MenuActions(actions: _actionsExemple, objet: 'Amina Bah'),
        ),
      ),
      // Son contexte d'usage reel : colle en bout d'une ligne de liste, ou il
      // doit garder sa cible tactile entiere sans repousser le nom.
      EtatGalerie(
        'en bout de ligne',
        (BuildContext _) => const _SousMaterial(
          child: Row(
            children: <Widget>[
              Expanded(child: Text('Amina Bah')),
              MenuActions(actions: _actionsExemple, objet: 'Amina Bah'),
            ],
          ),
        ),
      ),
    ],
  ),
  // Un mois de cours : chaque jour porte une couleur, un signe et un mot.
  EntreeGalerie(
    nom: 'CalendrierMois',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'un mois de cours, un jour ouvert, et sa legende',
        (BuildContext _) => _SousMaterial(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              CalendrierMois(
                mois: DateTime(2026, 10),
                marques: <int, List<MarqueJour>>{
                  5: <MarqueJour>[_marquePresence],
                  7: <MarqueJour>[_marqueAbsence],
                  9: <MarqueJour>[_marquePresence, _marqueAbsence],
                },
                choisi: DateTime(2026, 10, 7),
                onJour: _moisIgnore,
                libellePrecedent: 'Mois précédent',
                libelleSuivant: 'Mois suivant',
                onPrecedent: _rien,
                onSuivant: _rien,
              ),
              LegendeMois(<(MarqueJour, int)>[
                (_marquePresence, 2),
                (_marqueAbsence, 2),
              ]),
            ],
          ),
        ),
      ),
      EtatGalerie(
        'un mois sans cours, le premier',
        (BuildContext _) => _SousMaterial(
          child: CalendrierMois(
            mois: DateTime(2026, 9),
            marques: const <int, List<MarqueJour>>{},
            onJour: _moisIgnore,
            libellePrecedent: 'Mois précédent',
            libelleSuivant: 'Mois suivant',
            onSuivant: _rien,
          ),
        ),
      ),
    ],
  ),
  // Une liste du serveur, page par page : ses lignes, son attente, son pied.
  EntreeGalerie(
    nom: 'ListeParPages',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'la premiere page',
        (BuildContext _) => _listeParPages(_troisLignes),
      ),
      EtatGalerie(
        'une page qui n a pas pu etre lue',
        (BuildContext _) => _listeParPages(_pageEnPanne),
      ),
      EtatGalerie(
        'aucune ligne',
        (BuildContext _) => _listeParPages(_aucuneLigne),
      ),
    ],
  ),
  // Une liste et ce qu'elle ouvre : la liste reste dessous, a sa place.
  EntreeGalerie(
    nom: 'ListeSousDetail',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'la liste seule',
        (BuildContext _) => ListeSousDetail(
          onRetour: () {},
          liste: _listeParPages(_troisLignes),
          detail: null,
        ),
      ),
      EtatGalerie(
        'une ligne ouverte par-dessus',
        (BuildContext _) => ListeSousDetail(
          onRetour: () {},
          liste: _listeParPages(_troisLignes),
          detail: const _SousMaterial(
            child: LigneCleValeur(cle: 'Classe', valeur: 'An-Nour'),
          ),
        ),
      ),
    ],
  ),
  // FI-Q18 (a) : le choix du mois d'une vue chiffree. Il ne propose que les
  // mois rendus par la source ; le bouton dit toujours le mois retenu.
  EntreeGalerie(
    nom: 'SelecteurMois',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      // La demonstration ne rend qu'un mois : le menu n'en offre qu'un.
      EtatGalerie(
        'un seul mois rendu',
        (BuildContext _) => _SousMaterial(
          child: SelecteurMois(
            mois: <DateTime>[DateTime(2026, 10)],
            choisi: null,
            onChoix: _moisIgnore,
          ),
        ),
      ),
      EtatGalerie(
        'plusieurs mois, le plus recent par defaut',
        (BuildContext _) => _SousMaterial(
          child: SelecteurMois(
            mois: <DateTime>[DateTime(2026, 10), DateTime(2026, 9)],
            choisi: null,
            onChoix: _moisIgnore,
          ),
        ),
      ),
      EtatGalerie(
        'un mois plus ancien choisi',
        (BuildContext _) => _SousMaterial(
          child: SelecteurMois(
            mois: <DateTime>[DateTime(2026, 10), DateTime(2026, 9)],
            choisi: DateTime(2026, 9),
            onChoix: _moisIgnore,
          ),
        ),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'SelecteurNiveauProgramme',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'aucun niveau retenu',
        (BuildContext _) => const SelecteurNiveauProgramme(
          niveaux: _niveauxExemple,
          selectionne: null,
          onSelectionner: _niveauIgnore,
        ),
      ),
      EtatGalerie(
        'un niveau retenu',
        (BuildContext _) => const SelecteurNiveauProgramme(
          niveaux: _niveauxExemple,
          selectionne: 'n-c1-taj-01',
          onSelectionner: _niveauIgnore,
        ),
      ),
      // Un seul cycle : le titre de cycle reste, et c'est voulu. Sans lui, un
      // programme qui n'aurait qu'un cycle rendrait une rangee de pilules
      // orphelines, impossible a rattacher.
      EtatGalerie(
        'un seul cycle',
        (BuildContext _) => SelecteurNiveauProgramme(
          niveaux: _niveauxExemple.take(2).toList(),
          selectionne: null,
          onSelectionner: _niveauIgnore,
        ),
      ),
    ],
  ),

  // Le choix d'une personne dans une liste cherchable, qui remplace
  // l'identifiant tape a la main. Donnees de demonstration, aucune lecture.
  EntreeGalerie(
    nom: 'SelecteurPersonne',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'liste, rien de choisi',
        (BuildContext _) => _surfaceMaterielle(
          const SelecteurPersonne(
            sorte: SortePersonne.eleve,
            personnes: AsyncData<List<PersonneProposee>>(_personnesExemple),
            choisie: null,
            onChoix: _personneIgnoree,
            onReessayer: _rien,
          ),
        ),
      ),
      EtatGalerie(
        'choix fait',
        (BuildContext _) => _surfaceMaterielle(
          const SelecteurPersonne(
            sorte: SortePersonne.enseignant,
            personnes: AsyncData<List<PersonneProposee>>(_personnesExemple),
            choisie: 'p2',
            onChoix: _personneIgnoree,
            onReessayer: _rien,
          ),
        ),
      ),
      // La mention « le plus adapte », une personne visible mais non
      // choisissable avec sa raison (D4), et la marque obligatoire.
      EtatGalerie(
        'mention, indisponible, obligatoire',
        (BuildContext _) => _surfaceMaterielle(
          const SelecteurPersonne(
            sorte: SortePersonne.enseignant,
            personnes: AsyncData<List<PersonneProposee>>(
              _enseignantsClasseExemple,
            ),
            choisie: null,
            onChoix: _personneIgnoree,
            onReessayer: _rien,
            obligatoire: true,
            aide: 'Le plus adapte en premier.',
          ),
        ),
      ),
      EtatGalerie(
        'liste vide',
        (BuildContext _) => _surfaceMaterielle(
          const SelecteurPersonne(
            sorte: SortePersonne.eleve,
            personnes: AsyncData<List<PersonneProposee>>(<PersonneProposee>[]),
            choisie: null,
            onChoix: _personneIgnoree,
            onReessayer: _rien,
          ),
        ),
      ),
      EtatGalerie(
        'erreur : Reessayer',
        (BuildContext _) => _surfaceMaterielle(
          const SelecteurPersonne(
            sorte: SortePersonne.eleve,
            personnes: AsyncError<List<PersonneProposee>>(
              FormatException('lecture'),
              StackTrace.empty,
            ),
            choisie: null,
            onChoix: _personneIgnoree,
            onReessayer: _rien,
          ),
        ),
      ),
    ],
  ),
  // Point 10 du 17/10 : un nombre choisi au pas a pas, jamais au clavier ;
  // aux bornes, le bouton qui en sortirait n'existe pas.
  EntreeGalerie(
    nom: 'ChoixNombre',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'au milieu',
        (BuildContext _) => _surfaceMaterielle(
          const ChoixNombre(
            libelle: 'Ordre',
            valeur: 3,
            min: 1,
            libelleMoins: 'Diminuer l ordre de 1',
            libellePlus: 'Augmenter l ordre de 1',
            onChange: _nombreIgnore,
          ),
        ),
      ),
      EtatGalerie(
        'au plafond',
        (BuildContext _) => _surfaceMaterielle(
          const ChoixNombre(
            libelle: 'Appareils par eleve',
            valeur: 2,
            max: 2,
            libelleMoins: 'Diminuer de 1',
            libellePlus: 'Augmenter de 1',
            onChange: _nombreIgnore,
          ),
        ),
      ),
    ],
  ),
  // Un champ date a choisir dans un calendrier, jamais a taper.
  EntreeGalerie(
    nom: 'ChampDate',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'vide',
        (BuildContext _) => _surfaceMaterielle(
          ChampDate(
            libelle: 'Date de debut',
            valeur: null,
            onChoix: _dateIgnoree,
            aujourdhui: DateTime(2026, 10, 4),
          ),
        ),
      ),
      EtatGalerie(
        'date choisie',
        (BuildContext _) => _surfaceMaterielle(
          ChampDate(
            libelle: 'Date de debut',
            valeur: DateTime(2026, 10, 12),
            onChoix: _dateIgnoree,
            aujourdhui: DateTime(2026, 10, 4),
          ),
        ),
      ),
    ],
  ),
  // Une heure en un seul champ deroulant, choisie d'un toucher ou ecrite ;
  // jamais une grille d'heures.
  EntreeGalerie(
    nom: 'ChampHeure',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'vide',
        (BuildContext _) => _surfaceMaterielle(
          const ChampHeure(
            libelle: 'Heure de debut',
            valeur: null,
            indice: 'Par exemple 17:00',
            libelleHeure: _heureGalerie,
            onChange: _heureIgnoree,
          ),
        ),
      ),
      EtatGalerie(
        'heure choisie',
        (BuildContext _) => _surfaceMaterielle(
          const ChampHeure(
            libelle: 'Heure de debut',
            valeur: 17,
            indice: 'Par exemple 17:00',
            libelleHeure: _heureGalerie,
            onChange: _heureIgnoree,
          ),
        ),
      ),
      // Le meme champ au quart d'heure.
      EtatGalerie(
        'a la minute, 21:30 choisie',
        (BuildContext _) => _surfaceMaterielle(
          const ChampHeure.minutes(
            libelle: 'Heure de debut',
            minutes: 21 * 60 + 30,
            indice: 'Par exemple 21:30',
            libelleMinutes: _minutesGalerie,
            onChangeMinutes: _heureIgnoree,
          ),
        ),
      ),
    ],
  ),
  // Un champ de texte a etiquette au-dessus, sur plusieurs lignes.
  EntreeGalerie(
    nom: 'ChampEtiquete',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'vide, etiquette longue',
        (BuildContext _) => _surfaceMaterielle(
          ChampEtiquete(
            libelle: 'Description du niveau (facultative, une phrase)',
            controller: TextEditingController(),
            maxLines: 2,
          ),
        ),
      ),
      EtatGalerie(
        'rempli, aide',
        (BuildContext _) => _surfaceMaterielle(
          ChampEtiquete(
            libelle: 'Nom du nouveau cycle',
            controller: TextEditingController(text: 'Avance'),
            aide: 'Une phrase sous le champ.',
          ),
        ),
      ),
    ],
  ),

  // Le motif en puces, « Autre » en dernier ouvre la saisie libre ; meme rangee
  // pour les valeurs entieres proposees (L13).
  EntreeGalerie(
    nom: 'SelecteurMotif',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'puces, rien de retenu',
        (BuildContext _) => _surfaceMaterielle(
          SelecteurMotif(
            motifs: const <String>[
              'Demande de la famille',
              'Transfert vers une autre classe',
              'Fin de l inscription',
            ],
            controleur: TextEditingController(),
          ),
        ),
      ),
      EtatGalerie(
        'puce retenue',
        (BuildContext _) => _surfaceMaterielle(
          SelecteurMotif(
            motifs: const <String>[
              'Demande de la famille',
              'Transfert vers une autre classe',
            ],
            controleur: TextEditingController(
              text: 'Transfert vers une autre classe',
            ),
          ),
        ),
      ),
      EtatGalerie(
        'motif manquant',
        (BuildContext _) => _surfaceMaterielle(
          SelecteurMotif(
            motifs: const <String>['Demande de la famille'],
            controleur: TextEditingController(),
            erreur: 'Il manque le motif.',
          ),
        ),
      ),
      EtatGalerie(
        '« Autre » ouvert, texte libre',
        (BuildContext _) => _surfaceMaterielle(
          SelecteurMotif(
            motifs: const <String>['Demande de la famille'],
            controleur: TextEditingController(text: 'Demenagement'),
            aide: 'Une phrase sous le champ.',
          ),
        ),
      ),
      EtatGalerie(
        'sans puce : champ libre seul',
        (BuildContext _) => _surfaceMaterielle(
          SelecteurMotif(
            motifs: const <String>[],
            controleur: TextEditingController(),
          ),
        ),
      ),
      EtatGalerie(
        'valeur entiere proposee (L13)',
        (BuildContext _) => _surfaceMaterielle(
          SelecteurEntier(
            proposees: const <int>[30, 45, 60, 90],
            affichage: (int n) => '$n min',
            valeurInitiale: 60,
            onChange: (int? _) {},
          ),
        ),
      ),
    ],
  ),

  // DRAPEAUX : le pays du fuseau et son drapeau, seulement dans le detail d'un
  // profil, nom toujours ecrit ; rien quand le fuseau est absent, generique ou
  // partage. Plus jamais sous un avatar ni dans une liste.
  EntreeGalerie(
    nom: 'PaysEnseignant',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'pays du fuseau (avec son drapeau)',
        (BuildContext _) => _surfaceMaterielle(
          const PaysEnseignant.duFuseau(fuseau: 'Africa/Conakry'),
        ),
      ),
      EtatGalerie(
        'pays ecrit dans Autre (nom seul)',
        (BuildContext _) =>
            _surfaceMaterielle(const PaysEnseignant(pays: 'Comores')),
      ),
      EtatGalerie(
        'fuseau generique : rien',
        (BuildContext _) =>
            _surfaceMaterielle(const PaysEnseignant.duFuseau(fuseau: 'UTC')),
      ),
    ],
  ),

  // --- Composants partages du chantier Tuteur V1 (phase 0c1) ---------------
  EntreeGalerie(
    nom: 'EcranResultat',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'succes, action et lien',
        (BuildContext _) => const EcranResultat(
          icone: AppIcons.succes,
          titre: 'Appareil connecté',
          phrase: 'Le profil peut maintenant se connecter sur cet appareil.',
          ton: TonEtat.succes,
          libelleAction: 'Revenir au foyer',
          onAction: _rien,
          libelleSecondaire: 'Connecter un autre appareil',
          onSecondaire: _rien,
        ),
      ),
      EtatGalerie(
        'encart, action en cours',
        (BuildContext _) => const EcranResultat(
          icone: AppIcons.attente,
          titre: 'Visite terminée',
          phrase: 'La visite a atteint sa durée.',
          encart: 'Une visite reste possible pour cette séance.',
          libelleAction: 'Retour à la classe',
          onAction: _rien,
          actionEnCours: true,
        ),
      ),
      EtatGalerie(
        'alerte, sans action',
        (BuildContext _) => const EcranResultat(
          icone: AppIcons.avertissement,
          titre: 'Impossible de charger ces informations',
          ton: TonEtat.alerte,
        ),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'TexteProtege',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'protege',
        (BuildContext _) => const Align(
          alignment: AlignmentDirectional.topStart,
          child: TexteProtege(child: Text('K 7 Q X 2 M')),
        ),
      ),
      EtatGalerie(
        'entoure de texte copiable',
        (BuildContext _) => const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('Ce texte se copie.'),
            TexteProtege(child: Text('Ce texte ne se copie pas.')),
          ],
        ),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'SelectionRacine',
    famille: FamilleComposant.structure,
    etats: <EtatGalerie>[
      EtatGalerie(
        'texte copiable',
        (BuildContext _) => const SizedBox(
          height: 64,
          child: SelectionRacine(
            child: Align(
              alignment: AlignmentDirectional.topStart,
              child: Text('Ce texte se selectionne et se copie.'),
            ),
          ),
        ),
      ),
      EtatGalerie(
        'texte protege dans la zone',
        (BuildContext _) => const SizedBox(
          height: 64,
          child: SelectionRacine(
            child: Align(
              alignment: AlignmentDirectional.topStart,
              child: TexteProtege(child: Text('Ce texte ne se copie pas.')),
            ),
          ),
        ),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'SelectionSiVisible',
    famille: FamilleComposant.structure,
    etats: <EtatGalerie>[
      EtatGalerie(
        'page visible',
        (BuildContext _) => const Align(
          alignment: AlignmentDirectional.topStart,
          child: SelectionSiVisible(child: Text('Page visible.')),
        ),
      ),
      EtatGalerie(
        'page hors ecran',
        (BuildContext _) => const Align(
          alignment: AlignmentDirectional.topStart,
          child: TickerMode(
            enabled: false,
            child: SelectionSiVisible(child: Text('Page hors ecran.')),
          ),
        ),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'LienFleche',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'avec fleche',
        (BuildContext _) => const Align(
          alignment: AlignmentDirectional.topStart,
          child: LienFleche(libelle: 'Voir tout', onPress: _rien),
        ),
      ),
      EtatGalerie(
        'survol',
        (BuildContext _) => const Align(
          alignment: AlignmentDirectional.topStart,
          child: PressionForcee(
            etat: EtatPression(survole: true),
            child: LienFleche(libelle: 'Voir l historique', onPress: _rien),
          ),
        ),
      ),
      EtatGalerie(
        'sans fleche',
        (BuildContext _) => const Align(
          alignment: AlignmentDirectional.topStart,
          child: LienFleche(
            libelle: 'Détails de la séance',
            onPress: _rien,
            fleche: false,
          ),
        ),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'TexteToutLire',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'apercu court, sans lien',
        (BuildContext _) => const TexteToutLire('Une note courte.'),
      ),
      EtatGalerie(
        'apercu long, replie',
        (BuildContext _) => const TexteToutLire(
          'Une note longue, ecrite par la direction apres un appel avec la '
          'famille. Elle raconte ce qui a ete dit, ce qui a ete promis de '
          'part et d autre, et ce qu il reste a verifier avant la prochaine '
          'seance. Elle raconte aussi la suite prevue, les documents a '
          'joindre, les personnes a prevenir et les dates a retenir. Elle '
          'depasse trois lignes : « Tout lire » la deplie.',
        ),
      ),
      EtatGalerie(
        'resume, suite repliee',
        (BuildContext _) => const TexteToutLire.resume(
          'Un resume de deux phrases. Il se lit seul.',
          suite: 'La suite, en paragraphes.\n\nElle se deplie sur place.',
        ),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'BoutonOutil',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'nu, avec libelle',
        (BuildContext _) => const Align(
          alignment: AlignmentDirectional.topStart,
          child: BoutonOutil(
            icone: AppIcons.crayon,
            libelle: 'Crayon',
            avecLibelle: true,
            onPress: _rien,
          ),
        ),
      ),
      EtatGalerie(
        'retenu',
        (BuildContext _) => const Align(
          alignment: AlignmentDirectional.topStart,
          child: BoutonOutil(
            icone: AppIcons.crayon,
            libelle: 'Crayon',
            avecLibelle: true,
            retenu: true,
            onPress: _rien,
          ),
        ),
      ),
      EtatGalerie(
        'tuile',
        (BuildContext _) => const SizedBox(
          width: AppSpacing.respiration + AppSpacing.xxxl,
          height: AppSpacing.respiration + AppSpacing.lg,
          child: BoutonOutil(
            icone: AppIcons.crayon,
            libelle: 'Crayon',
            avecLibelle: true,
            forme: FormeBoutonOutil.tuile,
            onPress: _rien,
          ),
        ),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'BoutonDeplier',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie('ferme', (BuildContext _) => _deplier()),
      EtatGalerie('ouvert', (BuildContext _) => _deplier(ouvert: true)),
      EtatGalerie(
        'le mot sous le signe, sur un telephone',
        (BuildContext _) => _deplier(empile: true),
      ),
      EtatGalerie(
        'le signe seul, en tres grand texte',
        (BuildContext _) => _deplier(nom: null),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'BoutonIcone',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'cercle',
        (BuildContext _) => const Align(
          alignment: AlignmentDirectional.topStart,
          child: BoutonIcone(
            icone: AppIcons.zoomPlus,
            libelle: 'Agrandir',
            onPress: _rien,
          ),
        ),
      ),
      EtatGalerie(
        'carre',
        (BuildContext _) => const Align(
          alignment: AlignmentDirectional.topStart,
          child: BoutonIcone(
            icone: AppIcons.crayon,
            libelle: 'Modifier',
            forme: FormeBoutonIcone.carre,
            onPress: _rien,
          ),
        ),
      ),
      EtatGalerie(
        'inerte',
        (BuildContext _) => const Align(
          alignment: AlignmentDirectional.topStart,
          child: BoutonIcone(
            icone: AppIcons.zoomPlus,
            libelle: 'Agrandir',
            onPress: null,
          ),
        ),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'RaccourciTactile',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'photo',
        (BuildContext _) => const Align(
          alignment: AlignmentDirectional.topStart,
          child: RaccourciTactile(
            onPress: _rien,
            child: AvatarTile(prenom: 'Yasmine', diametre: 72),
          ),
        ),
      ),
      EtatGalerie(
        'sans action',
        (BuildContext _) => const Align(
          alignment: AlignmentDirectional.topStart,
          child: RaccourciTactile(
            onPress: null,
            child: AvatarTile(prenom: 'Yasmine', diametre: 72),
          ),
        ),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'CommandeSalle',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'bascule active',
        (BuildContext _) => Align(
          alignment: AlignmentDirectional.topStart,
          child: CommandeSalle(
            icone: AppIcons.micro.repos,
            libelle: 'Micro ouvert',
            libelleSemantique: 'Fermer le micro',
            bascule: true,
            onPress: _rien,
          ),
        ),
      ),
      EtatGalerie(
        'bascule inactive',
        (BuildContext _) => Align(
          alignment: AlignmentDirectional.topStart,
          child: CommandeSalle(
            icone: AppIcons.microCoupe.repos,
            libelle: 'Micro coupé',
            libelleSemantique: 'Ouvrir le micro',
            bascule: false,
            onPress: _rien,
          ),
        ),
      ),
      EtatGalerie(
        'commande ordinaire',
        (BuildContext _) => Align(
          alignment: AlignmentDirectional.topStart,
          child: CommandeSalle(
            icone: AppIcons.supports.repos,
            libelle: 'Supports',
            onPress: _rien,
          ),
        ),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'BoutonCouleur',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'libre',
        (BuildContext _) => const Align(
          alignment: AlignmentDirectional.topStart,
          child: BoutonCouleur(
            encre: AppNuancierTrait.bleu,
            libelle: 'Bleu',
            retenue: false,
            onPress: _rien,
          ),
        ),
      ),
      EtatGalerie(
        'retenue',
        (BuildContext _) => const Align(
          alignment: AlignmentDirectional.topStart,
          child: BoutonCouleur(
            encre: AppNuancierTrait.orange,
            libelle: 'Orange',
            retenue: true,
            onPress: _rien,
          ),
        ),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'BarrePrecedentSuivant',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'au milieu',
        (BuildContext _) => const BarrePrecedentSuivant(
          position: '12 / 604',
          libellePrecedent: 'Page précédente',
          libelleSuivant: 'Page suivante',
          onPrecedent: _rien,
          onSuivant: _rien,
        ),
      ),
      EtatGalerie(
        'au debut',
        (BuildContext _) => const BarrePrecedentSuivant(
          position: '1 / 604',
          libellePrecedent: 'Page précédente',
          libelleSuivant: 'Page suivante',
          onSuivant: _rien,
        ),
      ),
      EtatGalerie(
        'a la fin',
        (BuildContext _) => const BarrePrecedentSuivant(
          position: '604 / 604',
          libellePrecedent: 'Page précédente',
          libelleSuivant: 'Page suivante',
          onPrecedent: _rien,
        ),
      ),
    ],
  ),
  // ADM-20 : la barre de selection d'une liste, promue du Comptable vers le
  // core (CATALOGUE_ECRANS_RECRUTEMENT.md, section 4 : « jamais recopiee »).
  EntreeGalerie(
    nom: 'BarreSelection',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'avec action',
        (BuildContext _) => const BarreSelection(
          titre: '3 candidatures retenues',
          phrase: 'Choisissez l\'action à lancer sur ces candidatures.',
          libelleRelacher: 'Tout relâcher',
          onRelacher: _rien,
          libelleAction: 'Agir sur la sélection',
          onAction: _rien,
        ),
      ),
      EtatGalerie(
        'sans action : la phrase dit pourquoi',
        (BuildContext _) => const BarreSelection(
          titre: '1 candidature retenue',
          phrase:
              'Les actions pourront être lancées quand la connexion revient.',
          libelleRelacher: 'Tout relâcher',
          onRelacher: _rien,
          libelleAction: 'Agir sur la sélection',
        ),
      ),
      EtatGalerie(
        'avec un complement avant les boutons',
        (BuildContext _) => const BarreSelection(
          titre: '2 paiements sélectionnés',
          phrase: 'Le total et les exclusions sont rendus par le contrôle.',
          libelleRelacher: 'Tout relâcher',
          onRelacher: _rien,
          avantActions: Text('Exporter la sélection'),
          libelleAction: 'Payer la sélection',
          onAction: _rien,
        ),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'LigneCleValeur',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'texte',
        (BuildContext _) =>
            const LigneCleValeur(cle: 'Classe', valeur: 'Classe An-Nour'),
      ),
      EtatGalerie(
        'chiffres',
        (BuildContext _) => const LigneCleValeur(
          cle: 'Horaire',
          valeur: '18:00, heure de Paris',
          chiffres: true,
        ),
      ),
      EtatGalerie(
        'avec complement',
        (BuildContext _) => const LigneCleValeur(
          cle: 'Présence',
          valeur: 'Confirmée',
          complement: StatusPill(libelle: 'Présente', ton: TonEtat.succes),
        ),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'GroupeReglages',
    famille: FamilleComposant.structure,
    etats: <EtatGalerie>[
      EtatGalerie(
        'avec titre',
        (BuildContext _) => const GroupeReglages(
          titre: 'Compte',
          lignes: <LigneRubrique>[
            LigneRubrique(
              icone: AppIcons.profil,
              libelle: 'Informations personnelles',
              legende: 'Nom, courriel, fuseau',
              onPress: _rien,
            ),
            LigneRubrique(
              icone: AppIcons.reglages,
              libelle: 'Préférences',
              valeur: 'Système',
              onPress: _rien,
            ),
            LigneRubrique(
              icone: AppIcons.foyer,
              libelle: 'Membres du foyer',
              valeur: '3',
            ),
          ],
        ),
      ),
      // Revue COUPE-MOTS-1-R (m7, CORR-SUITE-2) : la ligne de Mes Classes
      // avec sa marque la plus longue et la pastille « Remplacement », par le
      // composant reel ; la marque passe sous la legende et a la ligne entre
      // les mots, jamais dans un mot.
      EtatGalerie(
        'marque longue et pastille Remplacement',
        (BuildContext _) => const GroupeReglages(
          lignes: <LigneRubrique>[
            LigneRubrique(
              icone: AppIcons.classes,
              libelle: 'Al-Badr',
              legende: 'Niveau 2 · Français · 3 élèves\nMardi à 18:00',
              onPress: _rien,
              marque: MarquesClasse(cahierAValider: true, remplacement: true),
            ),
          ],
        ),
      ),
      EtatGalerie(
        'ligne survolee',
        (BuildContext _) => const PressionForcee(
          etat: EtatPression(survole: true),
          child: GroupeReglages(
            lignes: <LigneRubrique>[
              LigneRubrique(
                icone: AppIcons.verrou,
                libelle: 'Connexion et sécurité',
                onPress: _rien,
              ),
            ],
          ),
        ),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'ControleSegmente',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'premier choisi',
        (BuildContext _) => const Align(
          alignment: AlignmentDirectional.topStart,
          child: ControleSegmente<String>(
            segments: _segmentsExemple,
            valeur: 'seances',
            onChange: _segmentIgnore,
          ),
        ),
      ),
      EtatGalerie(
        'second choisi',
        (BuildContext _) => const Align(
          alignment: AlignmentDirectional.topStart,
          child: ControleSegmente<String>(
            segments: _segmentsExemple,
            valeur: 'observations',
            onChange: _segmentIgnore,
          ),
        ),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'SelecteurTheme',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'systeme choisi, theme clair',
        (BuildContext _) => const SelecteurTheme(),
      ),
      EtatGalerie(
        'systeme choisi, theme sombre',
        (BuildContext _) => Theme(
          data: AppTheme.pour(InterfaceMode.standard, Brightness.dark),
          child: const SelecteurTheme(),
        ),
      ),
    ],
  ),
  // PROFILS P1 : le gabarit commun du Compte, avec des lignes fictives. Aucune
  // page de role n'y est encore branchee.
  EntreeGalerie(
    nom: 'EnteteCompte',
    famille: FamilleComposant.composantEtat,
    etats: <EtatGalerie>[
      EtatGalerie(
        'complet, photo a changer',
        (BuildContext _) => const EnteteCompte(
          identite: _identiteExemple,
          onChangerPhoto: _rien,
        ),
      ),
      EtatGalerie(
        'sans matricule ni statut, photo fixe',
        (BuildContext _) => const EnteteCompte(
          identite: IdentiteCompte(nom: 'Amina Diallo', role: 'Tuteur'),
        ),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'GroupePreferences',
    famille: FamilleComposant.structure,
    etats: <EtatGalerie>[
      EtatGalerie('theme seul', (BuildContext _) => const GroupePreferences()),
      EtatGalerie(
        'toutes les lignes',
        (BuildContext _) => _preferencesExemple(),
      ),
    ],
  ),
  EntreeGalerie(
    nom: 'PageCompte',
    famille: FamilleComposant.zoneDeDonnees,
    etats: <EtatGalerie>[
      EtatGalerie(
        'loading',
        (BuildContext _) =>
            _pageCompteExemple(const AsyncValue<IdentiteCompte?>.loading()),
      ),
      EtatGalerie(
        'content',
        (BuildContext _) => _pageCompteExemple(
          const AsyncValue<IdentiteCompte?>.data(_identiteExemple),
        ),
      ),
      EtatGalerie(
        'empty',
        (BuildContext _) =>
            _pageCompteExemple(const AsyncValue<IdentiteCompte?>.data(null)),
      ),
      EtatGalerie(
        'error',
        (BuildContext _) => _pageCompteExemple(
          AsyncValue<IdentiteCompte?>.error(
            StateError('lecture refusee'),
            StackTrace.empty,
          ),
        ),
      ),
      EtatGalerie(
        'offline',
        (BuildContext _) => _pageCompteExemple(
          const AsyncValue<IdentiteCompte?>.data(_identiteExemple),
          horsLigne: true,
        ),
      ),
    ],
  ),
  ...entreesEtatsTuteur(),
  ...entreesEtatsComptable(),
];

/// Quatre sections courtes, pour le selecteur de section de la galerie.
const List<Segment<String>> _sectionsCourtes = <Segment<String>>[
  Segment<String>(valeur: 'suivi', libelle: 'Suivi'),
  Segment<String>(valeur: 'notes', libelle: 'Notes'),
  Segment<String>(valeur: 'bilan', libelle: 'Bilan'),
  Segment<String>(valeur: 'plan', libelle: 'Plan'),
];

/// Sept sections, la limite haute d'une page : le menu prend le relais.
const List<Segment<String>> _sectionsLongues = <Segment<String>>[
  Segment<String>(valeur: 'accueil', libelle: 'Accueil'),
  Segment<String>(valeur: 'presences', libelle: 'Présences'),
  Segment<String>(valeur: 'cahiers', libelle: 'Cahiers de séance'),
  Segment<String>(valeur: 'bulletins', libelle: 'Bulletins'),
  Segment<String>(valeur: 'paiements', libelle: 'Paiements'),
  Segment<String>(valeur: 'messages', libelle: 'Messages'),
  Segment<String>(valeur: 'reglages', libelle: 'Réglages'),
];

/// Les deux segments de l'Historique, pour la galerie.
const List<Segment<String>> _segmentsExemple = <Segment<String>>[
  Segment<String>(valeur: 'seances', libelle: 'Séances'),
  Segment<String>(valeur: 'observations', libelle: 'Observations'),
];

void _segmentIgnore(String segment) {}

/// Trois acteurs, pour le menu de filtre de la galerie.
///
/// Le troisieme porte un libelle volontairement long : c'est la seule facon de
/// voir, dans la galerie, que le bouton ferme abrege au lieu de deborder.
const List<EntreeFiltre<String>> _acteursExemple = <EntreeFiltre<String>>[
  EntreeFiltre<String>(valeur: null, libelle: 'Tous', compteur: 48),
  EntreeFiltre<String>(valeur: 'omar', libelle: 'Omar Sow', compteur: 12),
  EntreeFiltre<String>(
    valeur: 'amina',
    libelle: 'Amina Bah, coordination pédagogique du cycle Fondations',
    compteur: 3,
  ),
];

/// Trois actions rares, dont une destructive, pour le menu contextuel.
const List<EntreeAction> _actionsExemple = <EntreeAction>[
  EntreeAction(libelle: 'Exporter la fiche', onChoix: _rien),
  EntreeAction(libelle: 'Réinitialiser le mot de passe', onChoix: _rien),
  EntreeAction(libelle: 'Clôturer le compte', onChoix: _rien, destructif: true),
];

/// Cinq niveaux sur trois cycles, pour le selecteur de niveau.
///
/// Des noms PLAUSIBLES, de la forme des exemples de
/// `lib/core/admin/service_programme.dart` : ce ne sont pas les noms de cycles
/// officiels de l'academie, parce que le catalogue reel n'est pas encore
/// importe (`NiveauProgramme.cycle` le dit lui-meme, c'est du texte libre). Ce
/// qui compte pour la galerie est leur longueur, qui fait passer le `Wrap` a la
/// ligne : c'est exactement ce qu'il faut voir a 200 pour cent de texte.
const List<NiveauProgramme> _niveauxExemple = <NiveauProgramme>[
  NiveauProgramme(
    id: 'n-f1-pho-01',
    codeTechnique: 'F1-PHO-01',
    nomHumain: 'Fondations de lecture',
    cycle: 'Fondations',
    ordre: 1,
    description: null,
  ),
  NiveauProgramme(
    id: 'n-f1-pho-02',
    codeTechnique: 'F1-PHO-02',
    nomHumain: 'Lecture fluide',
    cycle: 'Fondations',
    ordre: 2,
    description: null,
  ),
  NiveauProgramme(
    id: 'n-c1-taj-01',
    codeTechnique: 'C1-TAJ-01',
    nomHumain: 'Tajwid appliqué',
    cycle: 'Consolidation',
    ordre: 3,
    description: null,
  ),
  NiveauProgramme(
    id: 'n-c1-mem-01',
    codeTechnique: 'C1-MEM-01',
    nomHumain: 'Mémorisation guidée',
    cycle: 'Consolidation',
    ordre: 4,
    description: null,
  ),
  NiveauProgramme(
    id: 'n-a1-rec-01',
    codeTechnique: 'A1-REC-01',
    nomHumain: 'Récitation continue',
    cycle: 'Approfondissement',
    ordre: 5,
    description: null,
  ),
];

/// La hauteur donnee a `DataCollection` dans la galerie.
const double _hauteurCollection = AppSpacing.respiration * 3;

/// Trois lignes de demonstration, chacune un triplet de textes.
const List<List<String>> _lignesDemonstration = <List<String>>[
  _premiereLigne,
  <String>['11/09/2026', 'Omar Sow', 'deux mots'],
  <String>['10/09/2026', 'Ibrahim Diop', 'un mot'],
];

const List<String> _premiereLigne = <String>[
  '12/09/2026',
  'Amina Bah',
  'trois mots de detail',
];

/// La meme, seule : `.first` ne s'evalue pas dans une expression constante.
const List<List<String>> _uneSeuleLigne = <List<String>>[_premiereLigne];

/// Les trois roles de colonne, pour que la galerie montre la transformation.
const List<ColonneDonnees<List<String>>> _colonnesDemonstration =
    <ColonneDonnees<List<String>>>[
      ColonneDonnees<List<String>>(
        titre: 'Quand',
        texte: _premiereColonne,
        tabulaire: true,
        flex: 2,
      ),
      ColonneDonnees<List<String>>(
        titre: 'Qui',
        texte: _deuxiemeColonne,
        role: RoleColonne.identifiante,
        flex: 3,
      ),
      ColonneDonnees<List<String>>(
        titre: 'Detail',
        texte: _troisiemeColonne,
        role: RoleColonne.aPart,
        flex: 4,
      ),
    ];

String _premiereColonne(List<String> ligne) => ligne[0];

String _deuxiemeColonne(List<String> ligne) => ligne[1];

String _troisiemeColonne(List<String> ligne) => ligne[2];

/// Les quatre niveaux d'action, dans un etat d'interaction donne.
Widget _quatreNiveaux(EtatPression etat) => PressionForcee(
  etat: etat,
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      for (final NiveauAction niveau in NiveauAction.values)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
          child: ActionPrincipale(
            libelle: niveau.name,
            niveau: niveau,
            onPress: _rien,
          ),
        ),
    ],
  ),
);

/// Une cible tactile nue, pour mesurer ce que `Pressable` garantit.
class _CibleTactile extends StatelessWidget {
  const _CibleTactile({this.actif = true});

  final bool actif;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    return Pressable(
      onPress: actif ? _rien : null,
      libelleSemantique: t.commun.continuer,
      arrondiFocus: AppRadius.arrondiSm,
      child: DecoratedBox(
        decoration: palette.surfaceSunken.decoration(
          borderRadius: AppRadius.arrondiSm,
          side: palette.borderResting.asBorderSide(),
        ),
        child: Center(child: Text(t.commun.continuer)),
      ),
    );
  }
}

/// Le bandeau hors ligne, fige dans sa forme visible.
///
/// Le vrai composant lit l'etat du reseau : sur une machine en ligne, il ne
/// rend rien du tout. Celui-ci rejoue **la meme composition**, pour que la
/// forme soit verifiable sans debrancher la machine. S'ils divergent un jour,
/// c'est ici qu'il faut corriger, jamais dans le composant.
class _BandeauHorsLigneFige extends StatelessWidget {
  const _BandeauHorsLigneFige();

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.washWarning.background,
        border: Border(bottom: palette.borderStrong.asBorderSide()),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        child: Row(
          children: <Widget>[
            IconTheme(
              data: IconThemeData(
                color: palette.washWarning.onBackground,
                size: AppSpacing.xl,
              ),
              child: Icon(AppIcons.horsLigne.repos),
            ),
            Ecart.hSm,
            Expanded(
              child: Text(
                t.reseau.horsLigne,
                style: palette.washWarning.applyTo(
                  Theme.of(context).textTheme.bodySmall ?? const TextStyle(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Une surface de demonstration, pour montrer ce que `NavShell` entoure.
class _SurfaceDemonstration extends StatelessWidget {
  const _SurfaceDemonstration();

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppPalette.of(context).surfaceCanvas.background,
      child: Center(child: Text(t.galerie.composants)),
    );
  }
}

/// Le choix de vue d'une `RangeeCommandes`, a la largeur de ses mots.
class _VuesGalerie extends StatelessWidget {
  const _VuesGalerie();

  @override
  Widget build(BuildContext context) => const SelecteurSection<String>(
    libelle: 'Sections de la page',
    valeur: 'bulletins',
    menuAuContenu: true,
    epouseSegments: true,
    sections: _sectionsLongues,
    onChange: _segmentIgnore,
  );
}

Widget _rechercheGalerie() => ChampRecherche(
  controleur: TextEditingController(),
  libelle: t.com.messages.recherche.champ,
  aide: t.com.messages.recherche.aide,
);

double _minRechercheGalerie(BuildContext context) =>
    ChampRecherche.largeurMinimale(
      context,
      t.com.messages.recherche.champ,
      aide: t.com.messages.recherche.aide,
    );

/// L'ancetre `Material` que le harnais de galerie ne fournit pas.
///
/// **Mesure, pas supposition** : `test/support/harnais.dart` monte l'enfant
/// dans `MaterialApp(home: enfant)`, sans `Scaffold` ni `Material`, alors
/// qu'en production ces composants vivent sous `PageShell`, qui rend un
/// `Scaffold`. Sondes du 21 septembre 2026 : le `TabBar` de
/// `SousNavigationDomaine` se rend tres bien sans ; le `PopupMenuButton` de
/// `MenuFiltre` et de `MenuActions` leve « No Material widget found. », parce
/// qu'il enveloppe son enfant dans un `InkWell`.
///
/// L'enveloppe reste **dans l'entree de galerie**, jamais dans le composant :
/// c'est la page qui porte sa coquille, et un composant qui poserait son
/// propre `Material` en poserait un second sous `PageShell`.
class _SousMaterial extends StatelessWidget {
  const _SousMaterial({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Material(type: MaterialType.transparency, child: child);
}

Widget _deplier({
  String? nom = '6 à 13 ans',
  bool ouvert = false,
  bool empile = false,
}) => Align(
  alignment: AlignmentDirectional.topStart,
  child: BoutonDeplier(
    signe: Icon(AppIcons.profil.repos),
    nom: nom,
    libelle: 'Taille des mots : 6 à 13 ans',
    ouvert: ouvert,
    empile: empile,
    onPress: _rien,
  ),
);

void _rien() {}

/// Une identite fictive pour le gabarit du Compte (PROFILS P1).
const IdentiteCompte _identiteExemple = IdentiteCompte(
  nom: 'Amina Diallo',
  role: 'Élève',
  matricule: 'RA-26-4817',
  statut: 'Compte actif',
);

/// Les trois lignes des preferences, fictives.
GroupePreferences _preferencesExemple() => const GroupePreferences(
  langue: LigneRubrique(
    icone: AppIcons.reglages,
    libelle: 'Langue',
    valeur: 'Français',
    onPress: _rien,
  ),
  notifications: LigneRubrique(
    icone: AppIcons.notifications,
    libelle: 'Notifications',
    onPress: _rien,
  ),
  accessibilite: LigneRubrique(
    icone: AppIcons.profil,
    libelle: 'Accessibilité',
    onPress: _rien,
  ),
);

Future<void> _deconnexionFictive() async {}

/// Le gabarit du Compte, avec des lignes fictives dans chaque section.
Widget _pageCompteExemple(
  AsyncValue<IdentiteCompte?> identite, {
  bool horsLigne = false,
}) => SizedBox(
  height: _hauteurPage,
  child: PageCompte(
    identite: identite,
    onDeconnecter: _deconnexionFictive,
    onReessayer: _rien,
    onChangerPhoto: _rien,
    bandeauHorsLigne: horsLigne
        ? OfflineBanner.message(message: t.reseau.horsLigne)
        : null,
    preferences: _preferencesExemple(),
    sections: const <SectionCompte, List<LigneRubrique>>{
      SectionCompte.monEspace: <LigneRubrique>[
        LigneRubrique(
          icone: AppIcons.classes,
          libelle: 'Ma classe',
          onPress: _rien,
        ),
      ],
      SectionCompte.paiements: <LigneRubrique>[
        LigneRubrique(
          icone: AppIcons.paiements,
          libelle: 'Mes paiements',
          onPress: _rien,
        ),
      ],
      SectionCompte.compteSecurite: <LigneRubrique>[
        LigneRubrique(
          icone: AppIcons.verrou,
          libelle: 'Connexion et sécurité',
          onPress: _rien,
        ),
      ],
      SectionCompte.aide: <LigneRubrique>[
        LigneRubrique(icone: AppIcons.info, libelle: 'Aide', onPress: _rien),
      ],
    },
  ),
);

void _allerNullePart(String chemin) {}

void _acteurIgnore(String? acteur) {}

void _niveauIgnore(String niveauId) {}

void _personneIgnoree(PersonneProposee personne) {}

void _nombreIgnore(int _) {}

void _dateIgnoree(DateTime jour) {}

void _heureIgnoree(int? heure) {}

String _heureGalerie(int heure) => '${heure.toString().padLeft(2, '0')}:00';

String _minutesGalerie(int m) =>
    '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';

/// Sept personnes factices : une de plus que `maximumAffiche`, pour que la
/// phrase « et N autres » se voie. Identifiants au format `[ROLE]-[INITIALES]-[SEQ]`.
const List<PersonneProposee> _enseignantsClasseExemple = <PersonneProposee>[
  PersonneProposee(
    id: 'e1',
    nom: 'Amina Exemple',
    identifiant: 'TEACHER-AE-000001',
    mention: 'Le plus adapte : libre ce creneau, 1 classe en cours.',
  ),
  PersonneProposee(
    id: 'e2',
    nom: 'Omar Fictif',
    identifiant: 'TEACHER-OF-000002',
    raisonIndisponible: 'Classe de femmes : confiee a une enseignante.',
  ),
];

const List<PersonneProposee> _personnesExemple = <PersonneProposee>[
  PersonneProposee(
    id: 'p1',
    nom: 'Aicha Benali',
    identifiant: 'STUD-AB-000001',
  ),
  PersonneProposee(id: 'p2', nom: 'Omar Said', identifiant: 'STUD-OS-000002'),
  PersonneProposee(
    id: 'p3',
    nom: 'Youssef Haddad',
    identifiant: 'STUD-YH-000003',
  ),
  PersonneProposee(
    id: 'p4',
    nom: 'Maryam Idrissi',
    identifiant: 'STUD-MI-000004',
  ),
  PersonneProposee(
    id: 'p5',
    nom: 'Ilyas Cherif',
    identifiant: 'STUD-IC-000005',
  ),
  PersonneProposee(
    id: 'p6',
    nom: 'Zineb Amrani',
    identifiant: 'STUD-ZA-000006',
  ),
  PersonneProposee(id: 'p7', nom: 'Adam Tazi', identifiant: 'STUD-AT-000007'),
];

void _moisIgnore(DateTime mois) {}

final MarqueJour _marquePresence = MarqueJour(
  ton: TonEtat.succes,
  signe: AppIcons.messageEnvoye.repos,
  mot: 'Présence',
);

final MarqueJour _marqueAbsence = MarqueJour(
  ton: TonEtat.alerte,
  signe: AppIcons.fermer.repos,
  mot: 'Absence',
);

final FutureProvider<PageCurseur<String>> _troisLignes =
    FutureProvider<PageCurseur<String>>(
      (Ref _) async => const PageCurseur<String>(
        lignes: <String>['Première ligne', 'Deuxième ligne', 'Troisième ligne'],
        total: 45,
        suivant: '3',
        taille: 3,
      ),
    );

final FutureProvider<PageCurseur<String>> _pageEnPanne =
    FutureProvider<PageCurseur<String>>(
      (Ref _) async => throw StateError('demonstration'),
    );

final FutureProvider<PageCurseur<String>> _aucuneLigne =
    FutureProvider<PageCurseur<String>>(
      (Ref _) async => const PageCurseur<String>.vide(),
    );

Widget _listeParPages(FutureProvider<PageCurseur<String>> source) =>
    _SousMaterial(
      child: ListeParPages<PageCurseur<String>>(
        lecture: (String? _) => source,
        titreEchec: "La liste n'a pas pu être lue",
        vide: const EmptyState(message: 'Aucune ligne'),
        construire: (PageCurseur<String> page) => CarteLignes(
          lignes: <Widget>[
            for (final String l in page.lignes) SettingRow(title: l),
          ],
        ),
      ),
    );

void _codeIgnore(String code) {}

void _choixIgnore(ReponseChoix reponse) {}

/// Les textes du fil de la galerie.
final TextesFilDiscussion _textesFil = TextesFilDiscussion(
  aideChamp: t.controleur.echanges.champ,
  libelleChamp: t.controleur.echanges.champLibelle,
  envoyer: t.controleur.echanges.envoyer,
  champVide: t.controleur.echanges.champVide,
  enCours: t.controleur.echanges.enCours,
  envoye: t.controleur.echanges.envoye,
  echec: t.controleur.echanges.echec,
  reessayer: t.controleur.echanges.reessayer,
  auteurSoi: t.controleur.echanges.auteurVous,
  annonce: (String auteur, String texte) => t.controleur.echanges
      .nouveauMessage(deAuteur: deDevant(auteur), texte: texte),
);

/// Une surface Material de demonstration : `TextField` et `InkWell` en exigent une, que la page hote fournit dans le produit.
Widget _surfaceMaterielle(Widget enfant) =>
    Material(type: MaterialType.transparency, child: enfant);

/// Une piece jointe de galerie : un nom long a tirets, pour voir le passage a
/// la ligne a 320 et texte double.
PieceJointe _pieceJointe(EtatPieceJointe etat) => PieceJointe(
  reference: ReferencePieceJointe('pj_galerie'),
  nom: 'devoir-sourate-al-mulk.pdf',
  nature: NaturePieceJointe.document,
  typeLisible: 'PDF',
  tailleOctets: 655360,
  etat: etat,
  peutOuvrir: true,
);

/// Un panneau de l'espace de travail, dans la galerie : un titre centre.
class _PanneauGalerie extends StatelessWidget {
  const _PanneauGalerie(this.titre);

  final String titre;

  @override
  Widget build(BuildContext context) =>
      Padding(padding: const EdgeInsets.all(AppSpacing.md), child: Text(titre));
}

void _tailleIgnoree(int taille) {}

/// La carte de demonstration de la lumiere rectangulaire (galerie).
const Size _carteDemoHalo = Size(240, 96);

/// La rangee de profils et son contenu, au repos (galerie).
class _DemoFonduProfil extends StatelessWidget {
  const _DemoFonduProfil({required this.choisi});

  final String choisi;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      SelecteurProfils(
        profils: const <ProfilSelectionnable>[
          ProfilSelectionnable(id: 'a', prenom: 'Amina', etat: 'Dans 3 h'),
          ProfilSelectionnable(id: 'b', prenom: 'Bilal', etat: 'Aucune séance'),
        ],
        selectionId: choisi,
        onSelection: (String _) {},
      ),
      FonduContenuProfil(
        profilId: choisi,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Text(choisi == 'a' ? 'Contenu d\'Amina' : 'Contenu de Bilal'),
        ),
      ),
    ],
  );
}

/// La demonstration de l'effet liquide pour la galerie : trois pastilles,
/// celle de [actif] porte le fond doux.
class _DemoLiquide extends StatefulWidget {
  const _DemoLiquide({required this.actif});

  final int actif;

  @override
  State<_DemoLiquide> createState() => _EtatDemoLiquide();
}

class _EtatDemoLiquide extends State<_DemoLiquide> {
  final List<GlobalKey> _cles = List<GlobalKey>.generate(
    3,
    (int i) => GlobalKey(debugLabel: 'demo-liquide-$i'),
  );
  final GlobalKey _zone = GlobalKey(debugLabel: 'demo-liquide-zone');

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    return IndicateurLiquide(
      cibles: _cles,
      zones: <GlobalKey>[_zone],
      indexActif: widget.actif,
      couleur: palette.washAccent.background,
      child: Row(
        key: _zone,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (int i = 0; i < 3; i++)
            DecoratedBox(
              key: _cles[i],
              decoration: BoxDecoration(
                color: i == widget.actif
                    ? palette.washAccent.background
                    : palette.washAccent.background.withValues(alpha: 0),
                borderRadius: AppRadius.arrondiFull,
              ),
              child: const SizedBox.square(dimension: AppTouchTarget.standard),
            ),
        ],
      ),
    );
  }
}
