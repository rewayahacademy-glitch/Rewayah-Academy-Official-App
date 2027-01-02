// V1-E-EQUIPE : la page d'un collaborateur. Ici : le catalogue complet des
// capacites, par rubrique, une case par capacite, la valeur par defaut et qui a
// decide autrement visibles sur chaque ligne ; ce que le super administrateur
// garde ; les dossiers attribues ; les alertes que la personne recoit d'apres
// ses capacites ; les dernieres decisions.
//
// Les changements s'accumulent a l'ecran, puis partent en UN geste
// (`regler_capacites`), avec un motif : sensible, donc attendu, avec la double
// verification. L'ecran ne calcule aucun droit : il montre ce que le serveur
// rend, et le serveur refuse ce qui n'est pas permis (`soi_meme`,
// `capacite_non_delegable`...). Sans la capacite `equipe.capacites`, la liste
// se lit sans case.
//
// Pour une personne deja dans l'equipe, sa mission sur les candidatures des
// enseignants se donne, se change ou se retire ici (le super administrateur
// seul, comme le serveur l'exige) ; « Accorder une mission » et sa liste de
// tous les comptes n'existent plus.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/admin/reglages/reglage.dart';
import '../../core/domain/enums.dart';
import '../../core/equipe/modeles_equipe.dart' show Attribution;
import '../../core/equipe/port_equipe.dart'
    show attributionsDeProvider, missionsProvider, portEquipeProvider;
import '../../core/gestion_eleves/capacites_direction.dart';
import '../../core/gestion_eleves/modeles_equipe_direction.dart';
import '../../core/gestion_eleves/port_equipe_direction.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/router/retour_bureau.dart';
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
import '../admin_equipe/feuilles_equipe.dart'
    show FeuilleAMotif, FeuilleMissionPersonne, GesteAMotif;
import '../admin_equipe/libelles_equipe.dart'
    show libelleCoteEquipe, phraseDuree, phrasePerimetre;
import '../admin_personnes/feuille_regles_eleve.dart' show ouvrirReglesPersonne;
import '../admin_reglages/section_reglages.dart';
import '../carte_membre/ligne_carte_membre.dart';
import 'equipe_direction_page.dart' show EquipeDirectionPage;
import 'feuilles_equipe_direction.dart';
import 'libelles_equipe_direction.dart';
import 'liste_capacites.dart';

/// La page d'un collaborateur et de ses capacites.
class CollaborateurPage extends ConsumerStatefulWidget {
  /// Cree la page du profil [profilId].
  const CollaborateurPage({required this.profilId, super.key});

  /// Le profil du collaborateur.
  final String profilId;

  /// La cle de la page.
  static const Key clePage = ValueKey<String>('collaborateur-page');

  /// La cle de « Enregistrer les changements ».
  static const Key cleEnregistrer = ValueKey<String>(
    'collaborateur-enregistrer',
  );

  /// La cle de « Annuler les changements ».
  static const Key cleAnnuler = ValueKey<String>('collaborateur-annuler');

  /// La cle de la section des missions.
  static const Key cleMissions = ValueKey<String>('collaborateur-missions');

  /// La cle de « Donner une mission ».
  static const Key cleDonnerMission = ValueKey<String>(
    'collaborateur-donner-mission',
  );

  @override
  ConsumerState<CollaborateurPage> createState() => _EtatCollaborateur();
}

class _EtatCollaborateur extends ConsumerState<CollaborateurPage> {
  /// Ce que la personne a coche ; nul tant que rien n'a change.
  Map<String, bool>? _voulues;
  String? _message;

  Map<String, bool> _initiales(Collaborateur c) => <String, bool>{
    for (final CapaciteEffective v in c.capacites) v.code: v.effective,
  };

  /// Les valeurs voulues, completees par celles du serveur.
  Map<String, bool> _courantes(Collaborateur c) => <String, bool>{
    ..._initiales(c),
    ...?_voulues,
  };

  ({List<String> accordees, List<String> retirees}) _changements(
    Collaborateur c,
  ) {
    final Map<String, bool> avant = _initiales(c);
    final Map<String, bool> apres = _courantes(c);
    return (
      accordees: <String>[
        for (final MapEntry<String, bool> e in apres.entries)
          if (e.value && !(avant[e.key] ?? false)) e.key,
      ],
      retirees: <String>[
        for (final MapEntry<String, bool> e in apres.entries)
          if (!e.value && (avant[e.key] ?? false)) e.key,
      ],
    );
  }

  void _cocher(Collaborateur c, String code, bool v) {
    setState(() {
      _voulues = <String, bool>{..._courantes(c), code: v};
      _message = null;
    });
  }

  void _annuler() => setState(() => _voulues = null);

  Future<void> _enregistrer(Collaborateur c) async {
    final ({List<String> accordees, List<String> retirees}) ch = _changements(
      c,
    );
    final String? m = await AppBottomSheet.ouvrir<String>(
      context,
      titre: t.ge.equipe.collaborateur.feuille.titre,
      constructeur: (BuildContext contexte) => FeuilleEnregistrerCapacites(
        profil: c.ligne.id,
        nom: nomAffiche(c.ligne),
        accordees: ch.accordees,
        retirees: ch.retirees,
        onFini: (String m) => Navigator.of(contexte).pop(m),
        onAnnuler: () => Navigator.of(contexte).pop(),
      ),
    );
    if (!mounted) return;
    // Dans tous les cas la lecture est relue : un geste dont la reponse s'est
    // perdue doit s'y voir (D5).
    ref
      ..invalidate(collaborateurProvider(widget.profilId))
      ..invalidate(equipeDirectionProvider);
    if (m == null) return;
    setState(() {
      _voulues = null;
      _message = m;
    });
  }

  Future<void> _liberer(DossierAttribue d) async {
    final String nom = d.nom.isEmpty
        ? t.ge.equipe.collaborateur.dossiers.sansNom
        : d.nom;
    final String? m = await AppBottomSheet.ouvrir<String>(
      context,
      titre: t.ge.equipe.collaborateur.liberer.titre,
      constructeur: (BuildContext contexte) => FeuilleLibererDossier(
        foyer: d.id,
        nom: nom,
        onFini: (String m) => Navigator.of(contexte).pop(m),
        onAnnuler: () => Navigator.of(contexte).pop(),
      ),
    );
    if (!mounted) return;
    ref
      ..invalidate(collaborateurProvider(widget.profilId))
      ..invalidate(equipeDirectionProvider);
    if (m != null) setState(() => _message = m);
  }

  /// Ouvre une feuille de mission, puis relit la page (un geste dont la reponse
  /// s'est perdue doit s'y voir : D5).
  Future<void> _gesteMission(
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
    if (!mounted) return;
    ref
      ..invalidate(attributionsDeProvider(widget.profilId))
      ..invalidate(collaborateurProvider(widget.profilId))
      ..invalidate(equipeDirectionProvider)
      ..invalidate(missionsProvider);
    if (m != null) setState(() => _message = m);
  }

  void _donnerMission(Collaborateur c) => _gesteMission(
    t.ge.equipe.uneEntree.feuille.titreDonner,
    (VoidCallback fermer, ValueChanged<String> fini) => FeuilleMissionPersonne(
      profil: c.ligne.id,
      nom: nomAffiche(c.ligne),
      onFini: fini,
      onAnnuler: fermer,
    ),
  );

  void _changerMission(Collaborateur c, Attribution a) => _gesteMission(
    t.ge.equipe.uneEntree.feuille.titreChanger,
    (VoidCallback fermer, ValueChanged<String> fini) => FeuilleMissionPersonne(
      profil: c.ligne.id,
      nom: nomAffiche(c.ligne),
      attribution: a,
      onFini: fini,
      onAnnuler: fermer,
    ),
  );

  void _retirerMission(Collaborateur c, Attribution a) => _gesteMission(
    t.admin.equipe.feuille.retirer.titre,
    (VoidCallback fermer, ValueChanged<String> fini) => FeuilleAMotif(
      geste: GesteAMotif.retirer,
      cible: a.id,
      nom: nomAffiche(c.ligne),
      onFini: fini,
      onAnnuler: fermer,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final AsyncValue<CapacitesDirection> capacites = ref.watch(
      capacitesDirectionProvider,
    );
    final AsyncValue<Collaborateur?> valeur = ref.watch(
      collaborateurProvider(widget.profilId),
    );
    final Collaborateur? c = valeur.value;
    final int n = c == null
        ? 0
        : _changements(c).accordees.length + _changements(c).retirees.length;
    final bool modifiable =
        (capacites.value?.a(CapaciteDirection.equipeCapacites) ?? false) &&
        !(ref.watch(horsLigneProvider).value ?? false);
    return PageShell(
      key: CollaborateurPage.clePage,
      titre: c == null ? t.ge.equipe.collaborateur.titre : nomAffiche(c.ligne),
      sousTitre: c == null
          ? null
          : t.ge.equipe.collaborateur.resume(
              role: libelleRoleCollaborateur(c.ligne.role),
              capacites: c.ligne.capacites,
              dossiers: c.ligne.dossiers,
            ),
      listeBureau: true,
      // H19-G (direction S2-13) : la page d'ou l'on vient ; l'equipe
      // seulement apres un lien direct.
      onRetour: () => retourBureau(context, repli: RoutesGestionEleves.equipe),
      actions: c != null && modifiable && n > 0
          ? ActionPrincipale(
              key: CollaborateurPage.cleEnregistrer,
              libelle: t.ge.equipe.collaborateur.enregistrer,
              pleineLargeur: false,
              onPress: () => _enregistrer(c),
            )
          : null,
      child: Align(
        alignment: AlignmentDirectional.topStart,
        child: BlocAsynchrone<CapacitesDirection>(
          valeur: capacites,
          squelette: const Skeleton.texte(lignes: 4),
          onReessayer: () => ref.invalidate(capacitesDirectionProvider),
          construire: (CapacitesDirection caps) =>
              caps.a(CapaciteDirection.equipeVoir)
              ? BlocAsynchrone<Collaborateur?>(
                  valeur: valeur,
                  squelette: const Skeleton.texte(lignes: 6),
                  onReessayer: () =>
                      ref.invalidate(collaborateurProvider(widget.profilId)),
                  estVide: (Collaborateur? v) => v == null,
                  vide: EtatSysteme(
                    key: const ValueKey<String>('collaborateur-introuvable'),
                    nature: NatureEtat.indisponible,
                    titre: t.ge.equipe.collaborateur.introuvableTitre,
                    phrase: t.ge.equipe.collaborateur.introuvablePhrase,
                    libelleAction: t.ge.equipe.collaborateur.retour,
                    onAction: () => context.go(RoutesGestionEleves.equipe),
                  ),
                  construire: (Collaborateur? v) =>
                      _contenu(v!, caps, modifiable, n),
                )
              : EtatSysteme(
                  key: const ValueKey<String>('equipe-direction-droits'),
                  nature: NatureEtat.indisponible,
                  titre: t.ge.equipe.droits.titre,
                  phrase: t.ge.equipe.droits.phrase,
                  libelleAction: t.ge.equipe.collaborateur.retour,
                  onAction: () => context.go(RoutesGestionEleves.equipe),
                ),
        ),
      ),
    );
  }

  Widget _contenu(
    Collaborateur c,
    CapacitesDirection caps,
    bool modifiable,
    int n,
  ) {
    final AsyncValue<List<RubriqueCapacites>> catalogue = ref.watch(
      catalogueCapacitesProvider,
    );
    return LayoutBuilder(
      builder: (BuildContext _, BoxConstraints contraintes) {
        final bool large =
            contraintes.maxWidth >= EquipeDirectionPage.largeurDeuxColonnes;
        final Widget liste = _colonneCapacites(c, catalogue, modifiable, n);
        final Widget cote = _colonneCote(c, caps, modifiable);
        if (!large) {
          return ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: AppPage.largeurLecture),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[liste, Ecart.vXl, cote],
            ),
          );
        }
        return ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(flex: 3, child: liste),
              Ecart.hXl,
              Expanded(flex: 2, child: cote),
            ],
          ),
        );
      },
    );
  }

  Widget _colonneCapacites(
    Collaborateur c,
    AsyncValue<List<RubriqueCapacites>> catalogue,
    bool modifiable,
    int n,
  ) {
    final r = t.ge.equipe.collaborateur;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (_message != null) ...<Widget>[
          BandeauAttention(
            key: const ValueKey<String>('collaborateur-message'),
            titre: _message!,
            message: '',
            ton: TonEtat.succes,
          ),
          Ecart.vLg,
        ],
        Text(r.capacites.titre, style: Theme.of(context).textTheme.titleLarge),
        Ecart.vSm,
        Text(modifiable ? r.capacites.phrase : r.capacites.nonModifiable),
        if (n > 0) ...<Widget>[
          Ecart.vLg,
          BandeauAttention(
            key: const ValueKey<String>('collaborateur-changements'),
            titre: r.changements(n: n),
            message: '',
            action: LienFleche(
              key: CollaborateurPage.cleAnnuler,
              libelle: r.annuler,
              alignerEnDebut: true,
              fleche: false,
              onPress: _annuler,
            ),
          ),
        ],
        Ecart.vLg,
        BlocAsynchrone<List<RubriqueCapacites>>(
          valeur: catalogue,
          squelette: const Skeleton.texte(lignes: 8),
          onReessayer: () => ref.invalidate(catalogueCapacitesProvider),
          construire: (List<RubriqueCapacites> rubriques) => ListeCapacites(
            catalogue: rubriques,
            valeurs: _courantes(c),
            collaborateur: c,
            modifiable: modifiable,
            onChange: (String code, bool v) => _cocher(c, code, v),
          ),
        ),
      ],
    );
  }

  Widget _colonneCote(
    Collaborateur c,
    CapacitesDirection caps,
    bool modifiable,
  ) {
    final AsyncValue<List<RubriqueCapacites>> catalogue = ref.watch(
      catalogueCapacitesProvider,
    );
    // Sans `equipe.notifications`, le serveur refuse la lecture : on ne la
    // demande pas.
    final AsyncValue<List<RoutageNotification>> routage =
        caps.a(CapaciteDirection.equipeNotifications)
        ? ref.watch(routageNotificationsProvider)
        : const AsyncData<List<RoutageNotification>>(<RoutageNotification>[]);
    final r = t.ge.equipe.collaborateur;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // La mission sur les candidatures, au super administrateur seul (le
        // serveur l'exige aussi).
        if (caps.superAdministrateur &&
            ref.watch(portEquipeProvider) != null) ...<Widget>[
          _missions(c, modifiable),
          Ecart.vXl,
        ],
        // Ce que le super administrateur garde.
        SectionHeader(titre: r.garde.titre),
        Ecart.vSm,
        Text(r.garde.phrase),
        Ecart.vMd,
        _garde(c, catalogue.value),
        Ecart.vXl,
        // Les dossiers attribues.
        SectionHeader(titre: r.dossiers.titre, compteur: c.dossiers.length),
        Ecart.vMd,
        if (c.dossiers.isEmpty)
          EmptyState(message: r.dossiers.aucun, icone: AppIcons.dossiers)
        else
          _dossiers(
            c.dossiers,
            caps.a(CapaciteDirection.equipeAttribuerDossiers) && modifiable,
          ),
        Ecart.vXl,
        // Les alertes recues : la lecture du reglage exige `equipe.notifications`.
        if (caps.a(CapaciteDirection.equipeNotifications)) ...<Widget>[
          SectionHeader(titre: r.alertes.titre),
          Ecart.vSm,
          Text(r.alertes.phrase),
          Ecart.vMd,
          _alertes(c, routage),
          Ecart.vXl,
        ],
        // Les dernieres decisions.
        SectionHeader(titre: r.historique.titre, compteur: c.historique.length),
        Ecart.vMd,
        if (c.historique.isEmpty)
          EmptyState(message: r.historique.aucune, icone: AppIcons.dossiers)
        else
          _historique(c.historique),
        if (c.ligne.role == AppRole.teacher.valeurSql) ...<Widget>[
          Ecart.vXl,
          SectionReglagesPersonne(
            profilId: widget.profilId,
            agit: PorteeReglage.enseignant,
            onExceptions: () => ouvrirReglesPersonne(
              context,
              profilId: widget.profilId,
              prenom: c.ligne.nom,
            ),
          ),
          Ecart.vMd,
        ],
        LienCarteMembre(
          personneId: widget.profilId,
          onPress: () => context.push(
            RoutesGestionEleves.carteMembrePour(widget.profilId),
          ),
        ),
      ],
    );
  }

  Widget _missions(Collaborateur c, bool modifiable) {
    final r = t.ge.equipe.uneEntree.section;
    final AsyncValue<List<Attribution>> attributions = ref.watch(
      attributionsDeProvider(c.ligne.id),
    );
    return Column(
      key: CollaborateurPage.cleMissions,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SectionHeader(titre: r.titre, compteur: attributions.value?.length),
        Ecart.vSm,
        Text(r.phraseCollaborateur),
        Ecart.vMd,
        BlocAsynchrone<List<Attribution>>(
          valeur: attributions,
          squelette: const Skeleton.texte(lignes: 2),
          onReessayer: () => ref.invalidate(attributionsDeProvider(c.ligne.id)),
          estVide: (List<Attribution> l) => l.isEmpty,
          vide: EmptyState(message: r.aucune, icone: AppIcons.dossiers),
          construire: (List<Attribution> l) => CarteLignes(
            lignes: <Widget>[
              for (final Attribution a in l)
                SettingRow(
                  key: ValueKey<String>('collaborateur-mission-${a.id}'),
                  title: a.mission,
                  description: <String>[
                    if (libelleCoteEquipe(a.perimetre.cote)
                        case final String cote)
                      t.admin.equipe.cote.ligne(cote: cote),
                    phrasePerimetre(a.perimetre),
                    phraseDuree(a.fin),
                  ].join(' · '),
                  controle: modifiable
                      ? MenuActions(
                          points: true,
                          libelle: r.menu(mission: a.mission),
                          actions: <EntreeAction>[
                            EntreeAction(
                              libelle: r.changer,
                              onChoix: () => _changerMission(c, a),
                            ),
                            EntreeAction(
                              libelle: t.admin.equipe.menu.retirer,
                              destructif: true,
                              separateurAvant: true,
                              onChoix: () => _retirerMission(c, a),
                            ),
                          ],
                        )
                      : null,
                ),
            ],
          ),
        ),
        if (modifiable) ...<Widget>[
          Ecart.vMd,
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: ActionPrincipale(
              key: CollaborateurPage.cleDonnerMission,
              libelle: r.donner,
              niveau: NiveauAction.tertiaire,
              pleineLargeur: false,
              compacte: true,
              onPress: () => _donnerMission(c),
            ),
          ),
        ],
      ],
    );
  }

  Widget _garde(Collaborateur c, List<RubriqueCapacites>? catalogue) {
    final r = t.ge.equipe.collaborateur.garde;
    if (catalogue == null) return const Skeleton.texte(lignes: 2);
    final Map<String, bool> valeurs = _initiales(c);
    final List<CapaciteCatalogue> gardees = <CapaciteCatalogue>[
      for (final RubriqueCapacites rub in catalogue)
        for (final CapaciteCatalogue cap in rub.capacites)
          if (!(valeurs[cap.code] ?? false)) cap,
    ];
    if (gardees.isEmpty) return Text(r.aucune);
    return CarteLignes(
      lignes: <Widget>[
        for (final CapaciteCatalogue cap in gardees)
          SettingRow(
            key: ValueKey<String>('garde-${cap.code}'),
            title: titreCapacite(cap.code),
            description: cap.delegable
                ? libelleRubrique(cap.code.split('.').first)
                : '${libelleRubrique(cap.code.split('.').first)} · '
                      '${t.ge.equipe.collaborateur.capacites.reservee}',
          ),
      ],
    );
  }

  Widget _dossiers(List<DossierAttribue> l, bool peutLiberer) {
    final r = t.ge.equipe.collaborateur.dossiers;
    return CarteLignes(
      lignes: <Widget>[
        for (final DossierAttribue d in l)
          SettingRow(
            key: ValueKey<String>('dossier-${d.id}'),
            title: d.nom.isEmpty ? r.sansNom : d.nom,
            description: d.attribueLe == null
                ? null
                : r.depuis(date: dateCourte(d.attribueLe!)),
            controle: peutLiberer
                ? MenuActions(
                    points: true,
                    libelle: r.menu(nom: d.nom.isEmpty ? r.sansNom : d.nom),
                    actions: <EntreeAction>[
                      EntreeAction(
                        libelle: r.liberer,
                        destructif: true,
                        onChoix: () => _liberer(d),
                      ),
                    ],
                  )
                : null,
          ),
      ],
    );
  }

  Widget _alertes(
    Collaborateur c,
    AsyncValue<List<RoutageNotification>> routage,
  ) {
    final r = t.ge.equipe.collaborateur.alertes;
    return BlocAsynchrone<List<RoutageNotification>>(
      valeur: routage,
      squelette: const Skeleton.texte(lignes: 2),
      onReessayer: () => ref.invalidate(routageNotificationsProvider),
      construire: (List<RoutageNotification> l) {
        final Map<String, bool> valeurs = _initiales(c);
        final List<RoutageNotification> recues = <RoutageNotification>[
          for (final RoutageNotification n in l)
            if (valeurs[n.capacite] ?? false) n,
        ];
        if (recues.isEmpty) return Text(r.aucune);
        return CarteLignes(
          lignes: <Widget>[
            for (final RoutageNotification n in recues)
              SettingRow(
                key: ValueKey<String>('alerte-recue-${n.evenement}'),
                title: libelleEvenement(n.evenement),
                description: n.mode == ModeRoutage.responsablePuisCapacite
                    ? r.responsable
                    : r.toutes,
              ),
          ],
        );
      },
    );
  }

  Widget _historique(List<DecisionCapacite> l) {
    final r = t.ge.equipe.collaborateur.historique;
    return CarteLignes(
      lignes: <Widget>[
        for (final DecisionCapacite d in l)
          SettingRow(
            title: titreCapacite(d.capacite),
            description: <String>[
              d.donnee ? r.donnee : r.retiree,
              if (d.par.isNotEmpty && d.le != null)
                r.par(par: d.par, date: dateCourte(d.le!)),
              if (d.motif.isNotEmpty) d.motif,
            ].join(' · '),
          ),
      ],
    );
  }
}
