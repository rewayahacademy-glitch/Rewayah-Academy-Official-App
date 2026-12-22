// POINT-DE-SEANCE (lot 6 de la charte ; directeur, 13/11/2026 : « le cahier me
// fatigue » ; reprise du 11/12/2026). La page du point de fin de seance : ou la
// classe s'est arretee (la page notee par la salle, corrigible) ; les
// presents, tous « A suivi » ; un toucher pour « A renforcer » ; un seul
// toucher obligatoire, pour l'eleve tire. Le serveur decide de tout
// (presents, tirage, delai, page proposee) ; cette page affiche et envoie.
// Guide de l'enseignant, partie 5 : tant que ce point manque, la paie du mois
// attend ; la page le dit avant l'envoi.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/point_seance/brouillon_point.dart';
import '../../core/point_seance/port_point_seance.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/router/chemin_retour.dart';
import '../../core/router/retour_bureau.dart';
import '../../core/router/routes.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/bandeau_attention.dart';
import '../../core/widgets/champ_etiquete.dart';
import '../../core/widgets/controle_segmente.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/etat_systeme.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/local_feedback.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/pile_cartes.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/status_pill.dart' show TonEtat;
import '../../core/widgets/zone_saisie.dart';

/// Le libelle d'une reponse.
String libelleReponsePoint(ReponsePoint r) => switch (r) {
  ReponsePoint.aSuivi => t.pointSeance.aSuivi,
  ReponsePoint.aRenforcer => t.pointSeance.aRenforcer,
  ReponsePoint.acquis => t.pointSeance.acquis,
  ReponsePoint.pasEcoute => t.pointSeance.pasEcoute,
};

/// La page du point de fin de seance de [seanceId].
class PointSeancePage extends ConsumerWidget {
  /// Cree la page.
  const PointSeancePage({required this.seanceId, super.key});

  /// La seance.
  final String seanceId;

  void _retour(BuildContext context) {
    final GoRouter routeur = GoRouter.of(context);
    // SALF-03 : le point ouvert depuis la salle revient la ou la salle avait
    // ete ouverte (`?retour=`).
    final String? origine = cheminRetourValide(
      routeur.routeInformationProvider.value.uri.queryParameters['retour'],
    );
    // H19-G : a la place de l'entree du point (la page fermee ne se rouvre
    // pas) ; sinon le retour commun.
    if (origine != null) {
      sansEntreeNouvelle(context, () => routeur.go(origine));
    } else {
      retourBureau(context, repli: Routes.enseignantJournee);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<PointSeance?> lecture = ref.watch(
      pointSeanceProvider(seanceId),
    );
    void relire() => ref.invalidate(pointSeanceProvider(seanceId));

    final PointSeance? point = lecture.value;
    final Widget corps;
    if (!lecture.hasValue && !lecture.hasError) {
      corps = const Skeleton.liste(
        key: ValueKey<String>('point-seance-chargement'),
        lignes: 4,
      );
    } else if (point == null) {
      // Hors ligne, le bandeau de la page le dit ; le bloc dit ce qui manque.
      final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
      corps = horsLigne
          ? EtatSysteme.sansDonnees(
              key: const ValueKey<String>('point-seance-erreur'),
              quoi: t.pointSeance.sansDonnees,
              onAction: relire,
            )
          : EtatSysteme(
              key: const ValueKey<String>('point-seance-erreur'),
              nature: NatureEtat.echecServeur,
              phrase: t.pointSeance.erreur,
              libelleAction: t.commun.reessayer,
              onAction: relire,
            );
    } else if (!point.tenue) {
      corps = EmptyState(
        key: const ValueKey<String>('point-seance-non-tenue'),
        message: t.pointSeance.nonTenueTitre,
        invitation: t.pointSeance.nonTenue,
        icone: AppIcons.attente,
        registre: RegistreVide.subi,
      );
    } else if (point.eleves.isEmpty) {
      corps = EmptyState(
        key: const ValueKey<String>('point-seance-vide'),
        message: t.pointSeance.aucunPresent,
        icone: AppIcons.suivi,
        registre: RegistreVide.subi,
      );
    } else {
      corps = _Formulaire(
        // Une page relue garde ce qui est saisi ; seul un point qui passe
        // d'« a envoyer » a « envoye » repart de ce que le serveur a recu.
        key: ValueKey<String>('point-${point.seanceId}-${point.envoye}'),
        point: point,
        onRelire: relire,
      );
    }

    return PageShell(
      titre: t.pointSeance.titre,
      sousTitre: point == null
          ? null
          : t.pointSeance.sousTitre(
              classe: point.classe,
              jour: t.commun.dates.jours[point.debut.weekday - 1].toLowerCase(),
              numero: '${point.debut.day}',
              mois: t.commun.dates.mois[point.debut.month - 1],
            ),
      onRetour: () => _retour(context),
      child: Align(
        alignment: AlignmentDirectional.topStart,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppPage.largeurReglages),
          child: corps,
        ),
      ),
    );
  }
}

class _Formulaire extends ConsumerStatefulWidget {
  const _Formulaire({required this.point, required this.onRelire, super.key});

  final PointSeance point;
  final VoidCallback onRelire;

  @override
  ConsumerState<_Formulaire> createState() => _FormulaireState();
}

class _FormulaireState extends ConsumerState<_Formulaire> {
  /// Ce que la personne a touche ; le reste vient du serveur.
  final Map<String, ReponsePoint> _touchees = <String, ReponsePoint>{};
  bool _noteTouchee = false;
  bool _pageTouchee = false;

  /// Le serveur a recu la saisie : la prochaine lecture fait foi.
  bool _recu = false;
  late final TextEditingController _note;
  late final TextEditingController _page;

  /// Les reponses montrees et envoyees.
  Map<String, ReponsePoint> get _reponses => fusionnerReponses(
    widget.point,
    // Hors delai, l'ecran dit ce que le serveur a, pas une saisie perdue.
    widget.point.peutEnvoyer ? _touchees : const <String, ReponsePoint>{},
  );

  static String _noteDe(PointSeance p) => p.note ?? '';
  static String _pageDe(PointSeance p) =>
      p.pageArret == null ? '' : '${p.pageArret}';

  @override
  void initState() {
    super.initState();
    final BrouillonPoint? garde = ref.read(
      brouillonsPointProvider,
    )[widget.point.seanceId];
    final BrouillonPoint? repris =
        garde != null &&
            garde.correction == widget.point.envoye &&
            widget.point.peutEnvoyer
        ? garde
        : null;
    if (repris != null) _touchees.addAll(repris.reponses);
    _noteTouchee = repris?.note != null;
    _pageTouchee = repris?.page != null;
    _note = TextEditingController(text: repris?.note ?? _noteDe(widget.point))
      ..addListener(_noteChangee);
    _page = TextEditingController(text: repris?.page ?? _pageDe(widget.point))
      ..addListener(_pageChangee);
  }

  @override
  void didUpdateWidget(_Formulaire ancien) {
    super.didUpdateWidget(ancien);
    if (identical(ancien.point, widget.point)) return;
    if (_recu) {
      _recu = false;
      _touchees.clear();
      _noteTouchee = false;
      _pageTouchee = false;
    }
    // Un champ jamais touche suit le serveur ; un champ touche ne bouge pas.
    if (!_noteTouchee) _poser(_note, _noteDe(widget.point));
    if (!_pageTouchee) _poser(_page, _pageDe(widget.point));
  }

  void _poser(TextEditingController champ, String texte) {
    if (champ.text != texte) champ.text = texte;
  }

  void _noteChangee() {
    if (!_noteTouchee && _note.text == _noteDe(widget.point)) return;
    _noteTouchee = true;
    _garder();
  }

  void _pageChangee() {
    if (!_pageTouchee && _page.text == _pageDe(widget.point)) return;
    _pageTouchee = true;
    _garder();
  }

  void _toucher(String eleveId, ReponsePoint reponse) {
    setState(() => _touchees[eleveId] = reponse);
    _garder();
  }

  /// Garde la saisie : quitter la page, ou la voir se relire, ne perd rien.
  void _garder() {
    if (!widget.point.peutEnvoyer) return;
    ref
        .read(brouillonsPointProvider.notifier)
        .garder(
          widget.point.seanceId,
          BrouillonPoint(
            correction: widget.point.envoye,
            reponses: Map<String, ReponsePoint>.of(_touchees),
            note: _noteTouchee ? _note.text : null,
            page: _pageTouchee ? _page.text : null,
          ),
        );
  }

  bool _pageInvalide = false;
  bool _envoi = false;
  String? _echec;

  @override
  void dispose() {
    _note.dispose();
    _page.dispose();
    super.dispose();
  }

  /// La page saisie : nulle si le champ est vide ; -1 si elle n'est pas une
  /// page du Coran (1 a 604).
  int? get _pageSaisie {
    final String texte = _page.text.trim();
    if (texte.isEmpty) return null;
    final int? n = int.tryParse(texte);
    return n == null || n < 1 || n > 604 ? -1 : n;
  }

  ElevePoint? get _tire {
    for (final ElevePoint e in widget.point.eleves) {
      if (e.tire) return e;
    }
    return null;
  }

  String _phraseRefus(RefusPoint refus) => switch (refus) {
    RefusPoint.eleveTireSansReponse => t.pointSeance.manqueTire(
      prenom: _tire?.prenom ?? '',
    ),
    RefusPoint.delaiDepasse => t.pointSeance.refusDelai,
    RefusPoint.seanceNonTenue => t.pointSeance.nonTenue,
    RefusPoint.presentsChanges => t.pointSeance.refusPresents,
    RefusPoint.aucunPresent => t.pointSeance.aucunPresent,
    RefusPoint.pageHorsCoran => t.pointSeance.pageInvalide,
    RefusPoint.refuse => t.pointSeance.refusAcces,
    RefusPoint.reseau => t.pointSeance.refusReseau,
  };

  Future<void> _envoyer([Map<String, ReponsePoint>? reponses]) async {
    final PortPointSeance? port = ref.read(portPointSeanceProvider);
    // Lu avant l'attente : le point recu ne doit plus etre reclame, meme si la
    // personne a deja quitte la page.
    final ProviderContainer portee = ProviderScope.containerOf(
      context,
      listen: false,
    );
    final String seanceId = widget.point.seanceId;
    if (port == null || _envoi) return;
    final int? page = _pageSaisie;
    if (page == -1) {
      setState(() => _pageInvalide = true);
      return;
    }
    setState(() {
      _envoi = true;
      _echec = null;
      _pageInvalide = false;
    });
    try {
      final String note = _note.text.trim();
      await port.envoyer(
        seanceId,
        reponses ?? _reponses,
        note: note.isEmpty ? null : note,
        pageArret: page,
      );
      _recu = true;
      portee.read(brouillonsPointProvider.notifier).effacer(seanceId);
      portee.invalidate(pointSeanceProvider(seanceId));
      relireApresPoint(portee.invalidate);
    } on EchecPointSeance catch (e) {
      if (!mounted) return;
      setState(() => _echec = _phraseRefus(e.refus));
      // La liste a change, ou le delai est passe : la page se relit.
      if (e.refus == RefusPoint.presentsChanges ||
          e.refus == RefusPoint.delaiDepasse) {
        widget.onRelire();
      }
    } on Object {
      if (!mounted) return;
      setState(() => _echec = t.pointSeance.refusReseau);
    } finally {
      if (mounted) setState(() => _envoi = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final PointSeance point = widget.point;
    final ElevePoint? tire = _tire;
    final bool modifiable = point.peutEnvoyer;
    final Map<String, ReponsePoint> reponses = _reponses;
    final bool tireRepondu = tire == null || reponses[tire.eleveId] != null;
    final List<ElevePoint> autres = <ElevePoint>[
      for (final ElevePoint e in point.eleves)
        if (!e.tire) e,
    ];
    final DateTime? jusqua = point.modifiableJusqua;
    final TextStyle corps = Theme.of(context).textTheme.bodyLarge!;
    final TextStyle doux = AppPalette.of(context).inkMuted.applyTo(corps);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (point.envoye) ...<Widget>[
          BandeauAttention(
            key: const ValueKey<String>('point-seance-envoye'),
            ton: TonEtat.succes,
            titre: t.pointSeance.envoyeTitre,
            message: modifiable && jusqua != null
                ? t.pointSeance.envoyeCorrigible(
                    numero: '${jusqua.day}',
                    mois: t.commun.dates.mois[jusqua.month - 1],
                    heure:
                        '${jusqua.hour.toString().padLeft(2, '0')}:'
                        '${jusqua.minute.toString().padLeft(2, '0')}',
                  )
                : t.pointSeance.envoyeFige,
          ),
          Ecart.vXl,
        ] else if (modifiable) ...<Widget>[
          Text(t.pointSeance.intro, style: doux),
          Ecart.vSm,
          // Guide de l'enseignant, partie 5 (P7) : dit avant l'envoi.
          Text(
            t.pointSeance.paieAttend,
            key: const ValueKey<String>('point-seance-paie-attend'),
            style: doux,
          ),
          Ecart.vXl,
        ] else ...<Widget>[
          Text(
            t.pointSeance.pasEncoreEnvoye,
            key: const ValueKey<String>('point-seance-pas-envoye'),
            style: corps,
          ),
          Ecart.vXl,
        ],
        PileCartes(
          children: <Widget>[
            _CarteArret(
              point: point,
              controleur: _page,
              modifiable: modifiable,
              invalide: _pageInvalide,
            ),
            if (tire != null)
              AppCard(
                key: const ValueKey<String>('point-seance-tire'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    SectionHeader(titre: t.pointSeance.tireTitre),
                    Text(
                      t.pointSeance.tireAide(prenom: tire.prenom),
                      style: doux,
                    ),
                    Ecart.vLg,
                    _LigneEleve(
                      eleve: tire,
                      choix: const <ReponsePoint>[
                        ReponsePoint.acquis,
                        ReponsePoint.aRenforcer,
                      ],
                      // « Pas eu le temps » n'est pas un segment : aucun des
                      // deux n'est retenu.
                      valeur: reponses[tire.eleveId] == ReponsePoint.pasEcoute
                          ? null
                          : reponses[tire.eleveId],
                      modifiable: modifiable,
                      onChoix: (ReponsePoint r) => _toucher(tire.eleveId, r),
                    ),
                    if (reponses[tire.eleveId] == ReponsePoint.pasEcoute) ...[
                      Ecart.vMd,
                      Text(
                        t.pointSeance.pasEcoute,
                        key: const ValueKey<String>('point-seance-pas-ecoute'),
                        style: corps,
                      ),
                    ],
                    // La sortie honnete : un toucher qui envoie le point.
                    if (modifiable && !tireRepondu) ...<Widget>[
                      Ecart.vMd,
                      LienFleche(
                        key: const ValueKey<String>(
                          'point-seance-pas-eu-le-temps',
                        ),
                        libelle: t.pointSeance.pasEcoute,
                        alignerEnDebut: true,
                        onPress: () => _envoyer(<String, ReponsePoint>{
                          ...reponses,
                          tire.eleveId: ReponsePoint.pasEcoute,
                        }),
                      ),
                    ],
                  ],
                ),
              ),
            if (autres.isNotEmpty)
              AppCard(
                key: const ValueKey<String>('point-seance-presents'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    SectionHeader(titre: t.pointSeance.presentsTitre),
                    for (final (int i, ElevePoint e) in autres.indexed) ...[
                      if (i > 0) Ecart.vLg,
                      _LigneEleve(
                        eleve: e,
                        choix: const <ReponsePoint>[
                          ReponsePoint.aSuivi,
                          ReponsePoint.aRenforcer,
                        ],
                        valeur: reponses[e.eleveId] ?? ReponsePoint.aSuivi,
                        modifiable: modifiable,
                        onChoix: (ReponsePoint r) => _toucher(e.eleveId, r),
                      ),
                    ],
                  ],
                ),
              ),
          ],
        ),
        if (point.horsPoint.isNotEmpty) ...<Widget>[
          Ecart.vLg,
          Text(
            t.pointSeance.horsPoint(
              noms: <String>[
                for (final EleveHorsPoint h in point.horsPoint)
                  switch (h.presence) {
                    PresencePoint.absente => t.pointSeance.horsAbsent(
                      prenom: h.prenom,
                    ),
                    PresencePoint.partielle => t.pointSeance.horsPartiel(
                      prenom: h.prenom,
                    ),
                    _ => t.pointSeance.horsInconnu(prenom: h.prenom),
                  },
              ].join(', '),
            ),
            key: const ValueKey<String>('point-seance-hors-point'),
            style: doux,
          ),
        ],
        if (modifiable) ...<Widget>[
          Ecart.vXl,
          ZoneSaisie(
            controleur: _note,
            cleChamp: const ValueKey<String>('point-seance-note'),
            libelle: t.pointSeance.noteLibelle,
            aide: t.pointSeance.noteAide,
            minLignes: 2,
            maxLignes: 4,
          ),
        ] else if ((point.note ?? '').isNotEmpty) ...<Widget>[
          Ecart.vLg,
          Text(t.historiqueSeances.noteDe(note: point.note!), style: corps),
        ],
        LocalFeedback(
          message: _echec,
          nature: NatureAvis.echec,
          persistant: true,
        ),
        if (modifiable) ...<Widget>[
          Ecart.vLg,
          if (tireRepondu)
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: ActionPrincipale(
                key: const ValueKey<String>('point-seance-envoyer'),
                libelle: point.envoye
                    ? t.pointSeance.corriger
                    : t.pointSeance.envoyer,
                enCours: _envoi,
                onPress: _envoyer,
              ),
            )
          else
            // Un bouton qui ne peut pas aboutir n'est pas rendu : la phrase
            // dit ce qui manque.
            Text(
              t.pointSeance.manqueTire(prenom: tire.prenom),
              key: const ValueKey<String>('point-seance-manque-tire'),
              style: corps,
            ),
        ],
      ],
    );
  }
}

/// Une ligne : le prenom (et l'etape), et le choix a deux etats. Sans droit
/// d'ecrire, la reponse se lit en mots.
class _LigneEleve extends StatelessWidget {
  const _LigneEleve({
    required this.eleve,
    required this.choix,
    required this.valeur,
    required this.modifiable,
    required this.onChoix,
  });

  final ElevePoint eleve;
  final List<ReponsePoint> choix;
  final ReponsePoint? valeur;
  final bool modifiable;
  final ValueChanged<ReponsePoint> onChoix;

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final Widget nom = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        TexteSansCoupure(eleve.prenom, style: textes.titleMedium),
        if (eleve.etape != null)
          Text(
            eleve.etape!,
            style: palette.inkMuted.applyTo(textes.bodyMedium!),
          ),
      ],
    );
    final Widget reponse = modifiable
        ? Semantics(
            container: true,
            label: t.pointSeance.reponseDe(prenom: eleve.prenom),
            child: ControleSegmente<ReponsePoint?>(
              key: ValueKey<String>('point-seance-choix-${eleve.eleveId}'),
              segments: <Segment<ReponsePoint?>>[
                for (final ReponsePoint r in choix)
                  Segment<ReponsePoint?>(
                    valeur: r,
                    libelle: libelleReponsePoint(r),
                  ),
              ],
              valeur: valeur,
              onChange: (ReponsePoint? r) {
                if (r != null) onChoix(r);
              },
            ),
          )
        : Text(
            valeur == null ? '' : libelleReponsePoint(valeur!),
            style: textes.bodyLarge,
          );
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints c) {
        final bool cote =
            c.maxWidth >= 560 &&
            MediaQuery.textScalerOf(context).scale(16) / 16 <= 1.3;
        if (cote) {
          return Row(
            children: <Widget>[
              Expanded(flex: 2, child: nom),
              Ecart.hXl,
              Expanded(flex: 3, child: reponse),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[nom, Ecart.vMd, reponse],
        );
      },
    );
  }
}

/// Ou la classe s'est arretee : la page du Coran notee par la salle, que
/// l'enseignant corrige au besoin. Sans page (classe qui n'est pas encore
/// dans le mushaf), le champ reste vide et le point s'envoie quand meme.
class _CarteArret extends StatelessWidget {
  const _CarteArret({
    required this.point,
    required this.controleur,
    required this.modifiable,
    required this.invalide,
  });

  final PointSeance point;
  final TextEditingController controleur;
  final bool modifiable;
  final bool invalide;

  @override
  Widget build(BuildContext context) {
    final TextStyle corps = Theme.of(context).textTheme.bodyLarge!;
    final TextStyle doux = AppPalette.of(context).inkMuted.applyTo(corps);
    final int? depart = point.pageDepart;
    final int? arret = point.pageArret;
    final String origine = point.pageSalle
        ? t.pointSeance.arretSalle
        : arret == null
        ? t.pointSeance.arretSansPage
        : '';
    return AppCard(
      key: const ValueKey<String>('point-seance-arret'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          SectionHeader(titre: t.pointSeance.arretTitre),
          if (depart != null) ...<Widget>[
            Text(
              t.pointSeance.arretDepart(page: '$depart'),
              key: const ValueKey<String>('point-seance-depart'),
              style: doux,
            ),
            Ecart.vSm,
          ],
          if (modifiable)
            ChampEtiquete(
              cleChamp: const ValueKey<String>('point-seance-page'),
              libelle: t.pointSeance.arretPage,
              controller: controleur,
              keyboardType: TextInputType.number,
              inputFormatters: <TextInputFormatter>[
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(3),
              ],
              aide: origine.isEmpty ? null : origine,
              erreur: invalide ? t.pointSeance.pageInvalide : null,
            )
          else
            Text(
              arret == null
                  ? t.pointSeance.arretAucune
                  : t.pointSeance.arretLu(page: '$arret'),
              style: corps,
            ),
        ],
      ),
    );
  }
}
