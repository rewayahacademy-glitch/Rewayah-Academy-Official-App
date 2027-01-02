// V1-E-EQUIPE : la page « Equipe de la direction ». Les collaborateurs qui
// aident le super administrateur : une ligne par personne (capacites,
// dossiers), les invitations en cours, et le reglage de qui recoit quelle
// alerte (C8). Cliquer une personne ouvre sa page, ou se decident ses capacites
// une par une, par rubrique.
//
// « Inviter une personne » est la seule porte pour donner des droits a
// quelqu'un (capacites et, pour le super administrateur, une mission sur les
// candidatures) ; les porteurs de mission sont dans la liste des collaborateurs
// ; la section du bas ne garde que les missions elles-memes, repliee.
//
// L'ecran lit une capacite, jamais un role : `equipe.voir` ouvre la page,
// `equipe.inviter` montre « Inviter un collaborateur », `equipe.notifications`
// rend les alertes reglables. Une commande que la personne ne peut pas utiliser
// n'est pas rendue. Sur ordinateur : deux colonnes bornees (les collaborateurs
// a gauche, les alertes a droite), jamais une carte de telephone etiree. Etats
// : chargement (`Skeleton`), contenu, vide, erreur (« Reessayer »), hors ligne
// (bandeau de `PageShell`).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/admin/admin_domaine.dart';
import '../../core/admin/sous_navigation_du_domaine.dart';
import '../../core/documents/liste_imprimee.dart'
    show portListeImprimeeProvider;
import '../../core/equipe/port_equipe.dart' show portEquipeProvider;
import '../../core/fraicheur/avis_ephemere.dart';
import '../../core/gestion_eleves/capacites_direction.dart';
import '../../core/gestion_eleves/modeles_equipe_direction.dart';
import '../../core/gestion_eleves/modeles_personnes.dart';
import '../../core/gestion_eleves/page_curseur.dart';
import '../../core/gestion_eleves/port_equipe_direction.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/router/routes.dart';
import '../../core/router/routes_gestion_eleves.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/bandeau_attention.dart';
import '../../core/widgets/bloc_asynchrone.dart';
import '../../core/widgets/carte_lignes.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/etat_systeme.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/menu_actions.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/setting_row.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/status_pill.dart' show TonEtat;
import '../admin_equipe/feuilles_equipe.dart' show FeuilleAMotif, GesteAMotif;
import '../exporter/exporter.dart';
import '../listes_imprimees/sources_liste.dart';
import '../selection_personnes/barre_choix.dart';
import '../selection_personnes/lien_exporter.dart';
import '../selection_personnes/ligne_cochable.dart';
import 'feuilles_equipe_direction.dart';
import 'libelles_equipe_direction.dart';
import 'section_missions.dart';

/// La page « Equipe de la direction ».
class EquipeDirectionPage extends ConsumerStatefulWidget {
  /// Cree la page. [inviterAuDepart] : la feuille « Inviter une personne »
  /// s'ouvre des que les droits sont lus (tableau de bord, liste des
  /// enseignants) ; [rechercheInitiale] : le nom deja cherche.
  const EquipeDirectionPage({
    super.key,
    this.inviterAuDepart = false,
    this.rechercheInitiale,
  });

  /// Ouvre la feuille d'invitation en arrivant.
  final bool inviterAuDepart;

  /// Le nom deja cherche dans la feuille, ou `null`.
  final String? rechercheInitiale;

  /// La cle de la page.
  static const Key clePage = ValueKey<String>('equipe-direction-page');

  /// La cle de « Inviter un collaborateur ».
  static const Key cleInviter = ValueKey<String>('equipe-direction-inviter');

  /// La barre des collaborateurs coches.
  static const Key cleBarreSelection = ValueKey<String>(
    'equipe-direction-barre-selection',
  );

  /// La cle de la section des collaborateurs.
  static const Key cleCollaborateurs = ValueKey<String>(
    'equipe-direction-collaborateurs',
  );

  /// La cle de la section « Mes dossiers ».
  static const Key cleMesDossiers = ValueKey<String>('equipe-mes-dossiers');

  /// La cle de la section des alertes.
  static const Key cleAlertes = ValueKey<String>('equipe-direction-alertes');

  /// La largeur a partir de laquelle la page prend deux colonnes.
  static const double largeurDeuxColonnes = 900;

  @override
  ConsumerState<EquipeDirectionPage> createState() => _EtatEquipeDirection();
}

class _EtatEquipeDirection extends ConsumerState<EquipeDirectionPage> {
  String? _message;

  /// Les collaborateurs coches, par identifiant de profil.
  final Set<String> _choisis = <String>{};

  /// La barre des collaborateurs coches : leurs fiches, leur liste. Un compte de
  /// la direction ne se supprime pas et n'a pas d'envoi groupe : rien d'autre
  /// n'est propose.
  Widget? _barre() {
    final List<LigneCollaborateur> tous =
        ref.watch(equipeDirectionProvider).value?.collaborateurs ??
        const <LigneCollaborateur>[];
    // Une personne sortie de l'equipe sort de la selection.
    final List<String> ids = <String>[
      for (final LigneCollaborateur p in tous)
        if (_choisis.contains(p.id)) p.id,
    ];
    if (ids.isEmpty || ref.watch(portListeImprimeeProvider) == null) {
      return null;
    }
    return BarreChoix(
      cleBarre: EquipeDirectionPage.cleBarreSelection,
      compte: t.choisir.personnes(n: ids.length),
      nombre: ids.length,
      nombreTout: tous.length,
      onToutCocher: ids.length == tous.length
          ? null
          : () => setState(
              () => _choisis.addAll(tous.map((LigneCollaborateur p) => p.id)),
            ),
      onRelacher: () => setState(_choisis.clear),
      actions: <ActionChoix>[
        ...actionExporter(
          context,
          ref,
          sujet: SujetExport.equipe,
          liste: () => sourceEquipe(tous, cochees: ids.toSet()),
        ),
      ],
    );
  }

  /// Vrai quand la feuille ouverte a l'arrivee l'a ete (une seule fois).
  bool _departFait = false;

  /// Les dossiers des pages suivantes de « Mes dossiers » et le curseur de la
  /// prochaine (vide : plus de suite).
  List<MarqueFamille> _suiteDossiers = <MarqueFamille>[];
  String? _curseurSuite;

  Future<void> _ouvrir(
    String titre,
    Widget Function(VoidCallback fermer, ValueChanged<String> fini) corps,
  ) async {
    final String? m = await AppBottomSheet.ouvrir<String>(
      context,
      titre: titre,
      constructeur: (BuildContext contexte) => corps(
        () => Navigator.of(contexte).pop(),
        (String m) => Navigator.of(contexte).pop(m),
      ),
    );
    if (m == null || !mounted) return;
    // Dans tous les cas la lecture est relue : un geste dont la reponse s'est
    // perdue doit s'y voir (D5 : « non confirme », pas « non envoye »).
    ref
      ..invalidate(equipeDirectionProvider)
      ..invalidate(mesDossiersProvider)
      ..invalidate(routageNotificationsProvider);
    setState(() => _message = m);
  }

  void _inviter({String? recherche}) => _ouvrir(
    t.ge.equipe.invitation.titre,
    (VoidCallback fermer, ValueChanged<String> fini) =>
        FeuilleInviterCollaborateur(
          onFini: fini,
          onAnnuler: fermer,
          rechercheInitiale: recherche,
        ),
  );

  void _revoquer(InvitationCollaborateur i) => _ouvrir(
    t.admin.equipe.feuille.revoquer.titre,
    (VoidCallback fermer, ValueChanged<String> fini) => i.compteExistant
        ? FeuilleRevoquerInvitationCompte(
            invitation: i,
            onFini: fini,
            onAnnuler: fermer,
          )
        : FeuilleAMotif(
            geste: GesteAMotif.revoquer,
            cible: i.id,
            nom: i.courriel,
            onFini: fini,
            onAnnuler: fermer,
          ),
  );

  void _regler(RoutageNotification r) => _ouvrir(
    t.ge.equipe.alertes.feuille.titre,
    (VoidCallback fermer, ValueChanged<String> fini) =>
        FeuilleRoutage(routage: r, onFini: fini, onAnnuler: fermer),
  );

  @override
  Widget build(BuildContext context) {
    final AsyncValue<CapacitesDirection> capacites = ref.watch(
      capacitesDirectionProvider,
    );
    return PageShell(
      key: EquipeDirectionPage.clePage,
      titre: t.ge.equipe.titre,
      sousTitre: t.ge.equipe.sousTitre,
      entete: const SousNavigationDuDomaine(
        domaine: AdminDomaine.equipe,
        chemin: RoutesGestionEleves.equipe,
      ),
      listeBureau: true,
      actionsCollees: true,
      actions: _barre(),
      child: Align(
        alignment: AlignmentDirectional.topStart,
        child: BlocAsynchrone<CapacitesDirection>(
          valeur: capacites,
          squelette: const Skeleton.texte(lignes: 4),
          onReessayer: () => ref.invalidate(capacitesDirectionProvider),
          construire: (CapacitesDirection c) =>
              c.a(CapaciteDirection.equipeVoir)
              ? _contenu(c)
              : EtatSysteme(
                  key: const ValueKey<String>('equipe-direction-droits'),
                  nature: NatureEtat.indisponible,
                  titre: t.ge.equipe.droits.titre,
                  phrase: t.ge.equipe.droits.phrase,
                  libelleAction: t.commun.retour,
                  onAction: () => context.go(Routes.admin),
                ),
        ),
      ),
    );
  }

  Widget _contenu(CapacitesDirection c) {
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    // Arrive depuis le tableau de bord ou la liste des enseignants : la feuille
    // s'ouvre une fois, si la personne peut inviter et si le reseau est la.
    if (widget.inviterAuDepart &&
        !_departFait &&
        c.a(CapaciteDirection.equipeInviter) &&
        !horsLigne) {
      _departFait = true;
      WidgetsBinding.instance.addPostFrameCallback((Duration _) {
        if (mounted) _inviter(recherche: widget.rechercheInitiale);
      });
    }
    return LayoutBuilder(
      builder: (BuildContext _, BoxConstraints contraintes) {
        final bool large =
            contraintes.maxWidth >= EquipeDirectionPage.largeurDeuxColonnes;
        final Widget gauche = _colonneEquipe(c, horsLigne);
        final Widget droite = _colonneAlertes(c, horsLigne);
        if (!large) {
          return ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: AppPage.largeurLecture),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[gauche, Ecart.vXl, droite],
            ),
          );
        }
        return ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(flex: 3, child: gauche),
              Ecart.hXl,
              Expanded(flex: 2, child: droite),
            ],
          ),
        );
      },
    );
  }

  Widget _colonneEquipe(CapacitesDirection c, bool horsLigne) {
    final AsyncValue<EquipeDirection> equipe = ref.watch(
      equipeDirectionProvider,
    );
    return Column(
      key: EquipeDirectionPage.cleCollaborateurs,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Hors ligne, aucune commande : un geste qui ne peut pas aboutir n'est
        // pas rendu (K-56).
        if (c.a(CapaciteDirection.equipeInviter) && !horsLigne)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: ActionPrincipale(
              key: EquipeDirectionPage.cleInviter,
              libelle: t.ge.equipe.inviter,
              pleineLargeur: false,
              compacte: true,
              onPress: _inviter,
            ),
          ),
        if (_message != null) ...<Widget>[
          Ecart.vLg,
          BandeauAttention(
            key: const ValueKey<String>('equipe-direction-message'),
            titre: _message!,
            message: '',
            ton: TonEtat.succes,
          ),
        ],
        Ecart.vLg,
        SectionHeader(
          titre: t.ge.equipe.collaborateurs.titre,
          compteur: equipe.value?.collaborateurs.length,
        ),
        Ecart.vMd,
        BlocAsynchrone<EquipeDirection>(
          valeur: equipe,
          squelette: const Skeleton.texte(lignes: 3),
          onReessayer: () => ref.invalidate(equipeDirectionProvider),
          construire: (EquipeDirection e) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (e.collaborateurs.isEmpty)
                EmptyState(
                  message: t.ge.equipe.collaborateurs.videTitre,
                  invitation: t.ge.equipe.collaborateurs.videPhrase,
                  icone: AppIcons.profil,
                )
              else ...<Widget>[
                _listeCollaborateurs(e.collaborateurs),
                Ecart.vMd,
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: LienExporter(
                    sujet: SujetExport.equipe,
                    liste: () =>
                        sourceEquipe(e.collaborateurs, cochees: _choisis),
                  ),
                ),
              ],
              Ecart.vXl,
              SectionHeader(
                titre: t.ge.equipe.invitations.titre,
                compteur: e.invitations.length,
              ),
              Ecart.vMd,
              if (e.invitations.isEmpty)
                EmptyState(
                  message: t.ge.equipe.invitations.aucune,
                  icone: AppIcons.profil,
                )
              else
                _listeInvitations(e.invitations, c, horsLigne),
            ],
          ),
        ),
        if (c.a(CapaciteDirection.elevesVoir)) ...<Widget>[
          Ecart.vXl,
          _mesDossiers(),
        ],
      ],
    );
  }

  /// Les familles dont la personne connectee est responsable.
  Widget _mesDossiers() {
    final AsyncValue<PageCurseur<MarqueFamille>> premiere = ref.watch(
      mesDossiersProvider,
    );
    final r = t.ge.equipe.mesDossiers;
    return Column(
      key: EquipeDirectionPage.cleMesDossiers,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SectionHeader(titre: r.titre, compteur: premiere.value?.total),
        Ecart.vSm,
        Text(r.phrase),
        Ecart.vMd,
        BlocAsynchrone<PageCurseur<MarqueFamille>>(
          valeur: premiere,
          squelette: const Skeleton.texte(lignes: 2),
          onReessayer: () => ref.invalidate(mesDossiersProvider),
          estVide: (PageCurseur<MarqueFamille> p) =>
              p.lignes.isEmpty && _suiteDossiers.isEmpty,
          vide: EmptyState(message: r.aucun, icone: AppIcons.dossiers),
          construire: (PageCurseur<MarqueFamille> p) {
            final List<MarqueFamille> toutes = <MarqueFamille>[
              ...p.lignes,
              ..._suiteDossiers,
            ];
            final String? suivant = _curseurSuite ?? p.suivant;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                CarteLignes(
                  lignes: <Widget>[
                    for (final MarqueFamille f in toutes)
                      SettingRow(
                        key: ValueKey<String>('equipe-mon-dossier-${f.id}'),
                        title: f.nom.isEmpty ? r.sansNom : f.nom,
                        description: r.eleves(n: f.membres),
                      ),
                  ],
                ),
                if (suivant != null && _curseurSuite != '') ...<Widget>[
                  Ecart.vMd,
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: LienFleche(
                      key: const ValueKey<String>('equipe-mes-dossiers-suite'),
                      libelle: r.suite,
                      fleche: false,
                      onPress: () => _chargerSuite(suivant),
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ],
    );
  }

  Future<void> _chargerSuite(String curseur) async {
    final PortEquipeDirection? port = ref.read(portEquipeDirectionProvider);
    if (port == null) return;
    try {
      final PageCurseur<MarqueFamille> p = await port.mesDossiers(
        curseur: curseur,
      );
      if (!mounted) return;
      setState(() {
        _suiteDossiers = <MarqueFamille>[..._suiteDossiers, ...p.lignes];
        // Vide : plus de suite.
        _curseurSuite = p.suivant ?? '';
      });
    } on Object {
      // La lecture reste affichee ; « Afficher la suite » reste disponible.
      if (!mounted) return;
      ref.read(avisEphemereProvider.notifier).echec(t.commun.suiteEchec);
    }
  }

  Widget _listeCollaborateurs(List<LigneCollaborateur> l) {
    final r = t.ge.equipe.collaborateurs;
    // Une case seulement si l'export existe : c'est lui qui en fait quelque
    // chose.
    final bool cases = ref.watch(portListeImprimeeProvider) != null;
    Widget ligne(LigneCollaborateur p, Widget enfant) => cases
        ? LigneCochable(
            cochee: _choisis.contains(p.id),
            nom: nomAffiche(p),
            onBasculer: () => setState(() {
              if (!_choisis.remove(p.id)) _choisis.add(p.id);
            }),
            child: enfant,
          )
        : enfant;
    return CarteLignes(
      lignes: <Widget>[
        for (final LigneCollaborateur p in l)
          ligne(
            p,
            SettingRow(
              key: ValueKey<String>('equipe-collaborateur-${p.id}'),
              title: nomAffiche(p),
              description: <String>[
                libelleRoleCollaborateur(p.role),
                r.capacites(n: p.capacites),
                r.dossiers(n: p.dossiers),
                // Les porteurs de mission sont dans cette liste, avec le nom de
                // leurs missions.
                if (p.missionsNoms.isNotEmpty)
                  t.ge.equipe.uneEntree.mission.ligne(
                    noms: p.missionsNoms.join(', '),
                  )
                else if (p.missions > 0)
                  r.missions(n: p.missions),
                if (p.missionNonDonnee case final MissionNonDonnee m)
                  phraseMissionNonDonnee(m),
                if (p.compte.isNotEmpty && p.compte != 'active')
                  r.compteInactif,
                if (p.depuisLe != null) r.depuis(date: dateCourte(p.depuisLe!)),
              ].join(' · '),
              lien: true,
              // H19-G (direction S2-13) : la fiche s'empile ; le retour rend
              // la liste de l'equipe, filtres gardes.
              onPress: () => unawaited(
                context.push<void>(RoutesGestionEleves.collaborateurPour(p.id)),
              ),
            ),
          ),
      ],
    );
  }

  Widget _listeInvitations(
    List<InvitationCollaborateur> l,
    CapacitesDirection c,
    bool horsLigne,
  ) {
    final r = t.ge.equipe.invitations;
    return CarteLignes(
      lignes: <Widget>[
        for (final InvitationCollaborateur i in l)
          SettingRow(
            key: ValueKey<String>('equipe-invitation-${i.id}'),
            title: i.compteExistant
                ? i.nom
                : (i.nom.isEmpty ? i.courriel : '${i.nom} · ${i.courriel}'),
            description: <String>[
              if (i.compteExistant) libelleRoleCollaborateur(i.role),
              if (i.compteExistant)
                i.refusee
                    ? r.aRefuse(
                        date: i.resolueLe == null
                            ? ''
                            : dateCourte(i.resolueLe!),
                      )
                    : r.attendSaReponse,
              if (i.expireLe != null && !i.refusee)
                r.expire(date: dateCourte(i.expireLe!)),
              if (i.capacitesPrevues.isNotEmpty || i.mission == null)
                r.capacitesPrevues(n: i.capacitesPrevues.length),
              if (i.mission case final MissionProposee m)
                t.ge.equipe.uneEntree.mission.proposee(nom: m.nom),
            ].join(' · '),
            controle:
                horsLigne || i.refusee || !c.a(CapaciteDirection.equipeInviter)
                ? null
                : MenuActions(
                    points: true,
                    libelle: r.menu(nom: i.nom.isEmpty ? i.courriel : i.nom),
                    actions: <EntreeAction>[
                      EntreeAction(
                        libelle: r.revoquer,
                        destructif: true,
                        onChoix: () => _revoquer(i),
                      ),
                    ],
                  ),
          ),
      ],
    );
  }

  String _phraseAlerte(RoutageNotification n) => <String>[
    libelleModeRoutage(n.mode),
    n.copieSuperAdmin
        ? t.ge.equipe.alertes.copie
        : t.ge.equipe.alertes.sansCopie,
    if (!n.actif) t.ge.equipe.alertes.inactif,
  ].join(' · ');

  Widget _colonneAlertes(CapacitesDirection c, bool horsLigne) {
    final AsyncValue<List<RoutageNotification>> routage = ref.watch(
      routageNotificationsProvider,
    );
    final r = t.ge.equipe.alertes;
    final bool reglable =
        c.a(CapaciteDirection.equipeNotifications) && !horsLigne;
    return Column(
      key: EquipeDirectionPage.cleAlertes,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SectionHeader(titre: r.titre),
        Ecart.vSm,
        Text(r.phrase),
        Ecart.vSm,
        Text(r.note, style: Theme.of(context).textTheme.bodySmall),
        Ecart.vMd,
        if (c.a(CapaciteDirection.equipeNotifications))
          BlocAsynchrone<List<RoutageNotification>>(
            valeur: routage,
            squelette: const Skeleton.texte(lignes: 3),
            onReessayer: () => ref.invalidate(routageNotificationsProvider),
            estVide: (List<RoutageNotification> l) => l.isEmpty,
            vide: EmptyState(message: r.aucune, icone: AppIcons.dossiers),
            construire: (List<RoutageNotification> l) => CarteLignes(
              lignes: <Widget>[
                for (final RoutageNotification n in l)
                  if (reglable)
                    SettingRow(
                      key: ValueKey<String>('equipe-alerte-${n.evenement}'),
                      title: libelleEvenement(n.evenement),
                      description: _phraseAlerte(n),
                      lien: true,
                      libelleSemantique: r.modifier,
                      onPress: () => _regler(n),
                    )
                  else
                    SettingRow(
                      key: ValueKey<String>('equipe-alerte-${n.evenement}'),
                      title: libelleEvenement(n.evenement),
                      description: _phraseAlerte(n),
                    ),
              ],
            ),
          )
        else
          // Sans `equipe.notifications`, la personne ne lit pas le reglage :
          // la phrase le dit, aucune ligne n'est devinee.
          Text(r.reserve),
        Ecart.vXl,
        if (c.a(CapaciteDirection.messagesSignalementsContact)) ...<Widget>[
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: LienFleche(
              key: const ValueKey<String>('equipe-direction-contacts-masques'),
              libelle: t.ge.antifuite.titre,
              onPress: () => context.go(RoutesGestionEleves.contactsMasques),
            ),
          ),
          Ecart.vMd,
        ],
        // Les missions de recrutement : l'ancienne page Equipe y est fondue
        // (G3 bis). Lecture et gestes du seul super administrateur.
        if (c.superAdministrateur &&
            ref.watch(portEquipeProvider) != null) ...<Widget>[
          Ecart.vXl,
          SectionMissionsRecrutement(horsLigne: horsLigne),
        ],
      ],
    );
  }
}
