// « Ses cours » : l'historique d'un eleve, un mois a la fois.
//
// La carte tient toujours sur un ecran : six semaines au plus, puis le jour
// touche. Aucune liste ne s'allonge cours apres cours ; le serveur ne lit que
// le mois montre. La famille, l'eleve et l'eleve adulte ont la meme.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderAbstractViewport;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/fraicheur/ecran_garde.dart' show valeurGardee;
import '../../core/i18n/dates_appareil.dart' show jourDuCours;
import '../../core/i18n/isolat_bidi.dart' show isolerSens;
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/mouvement/hauteur_tenue.dart';
import '../../core/planning/service_planning.dart';
import '../../core/point_seance/port_point_seance.dart';
import '../../core/reseau/etat_sans_donnees.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/seance_annulee/motif_annulation.dart';
import '../../core/suivi/service_suivi.dart';
import '../../core/tc_groupe/group_summary_vm.dart';
import '../../core/tc_horloge/mon_horloge.dart';
import '../../core/theme/app_mouvement.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/bloc_asynchrone.dart';
import '../../core/widgets/calendrier_mois.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/pastille_etat_seance.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/selecteur_mois.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/status_pill.dart';
import '../compte/carte_rubriques.dart' show SurfaceCarte;
import 'composants_historique.dart' show NoteHistorique, PastillePresenceFinie;
import 'donnees_historique.dart';
import 'filtres_historique.dart';
import 'vue_suivi_foyer.dart';

/// Un cours du mois et ce que l'historique en dit.
typedef _Cours = ({CoursFini cours, LigneSuivi ligne});

/// Les signes d'un jour de cours, du plus utile a voir au moins utile. Quand un
/// jour a deux cours, sa couleur est celle du premier de cette liste.
enum FamilleJour {
  /// L'enseignant a dit « À renforcer ».
  aRenforcer,

  /// Absence.
  absence,

  /// En retard, ou present en partie.
  retardOuPartielle,

  /// Present.
  presence,

  /// Absence excusee.
  excusee,

  /// Cours annule ou non tenu : pas le fait de l'eleve.
  sansCours,

  /// Presence pas encore connue.
  inconnue;

  /// La famille d'un cours : son point, puis le statut de sa ligne.
  static FamilleJour de(CoursFini cours, StatutHistorique statut) {
    if (cours.point?.reponse == ReponsePoint.aRenforcer) return aRenforcer;
    return switch (statut) {
      StatutHistorique.presence => presence,
      StatutHistorique.retard ||
      StatutHistorique.partielle => retardOuPartielle,
      StatutHistorique.absence => absence,
      StatutHistorique.excusee => excusee,
      StatutHistorique.annule || StatutHistorique.nonTenu => sansCours,
      StatutHistorique.verification || StatutHistorique.inconnue => inconnue,
    };
  }
}

/// La carte « Ses cours ».
class CoursDuMois extends ConsumerStatefulWidget {
  /// Cree la carte.
  const CoursDuMois({
    required this.eleveId,
    required this.maintenant,
    required this.avantLePremier,
    this.titre,
    this.onSeance,
    this.lecteur = LecteurMotif.famille,
    this.lecon,
    super.key,
  });

  /// L'eleve.
  final String eleveId;

  /// Ce que lit un eleve qui n'a encore eu aucun cours.
  final String avantLePremier;

  /// « Ses cours » (famille) ou « Mes cours » (eleve) ; nul quand la page le
  /// dit deja.
  final String? titre;

  /// L'instant de reference.
  final DateTime maintenant;

  /// Ouvre le detail d'un cours ; nul : pas de detail pour ce lecteur.
  final ValueChanged<Seance>? onSeance;

  /// A qui parle la raison d'une annulation.
  final LecteurMotif lecteur;

  /// La place de la lecon de ce cours (le cahier par eleve), sous l'etat du
  /// jour touche ; nul : rien.
  final Widget? Function(BuildContext context, CoursFini cours)? lecon;

  /// La largeur a partir de laquelle le jour touche se pose a cote du mois.
  static const double seuilCoteACote = 640;

  /// La cle du panneau du jour touche.
  static const Key jourKey = ValueKey<String>('cours-du-mois-jour');

  /// La cle de la place de la legende.
  static const Key legendeKey = ValueKey<String>('cours-du-mois-legende');

  @override
  ConsumerState<CoursDuMois> createState() => _CoursDuMoisEtat();
}

class _CoursDuMoisEtat extends ConsumerState<CoursDuMois> {
  late DateTime _mois = _moisDe(widget.maintenant);
  int? _jour;

  /// Les bornes du calendrier, gardees pendant la lecture d'un autre mois : les
  /// fleches ne clignotent pas.
  DateTime? _premier;
  DateTime? _dernier;

  final GlobalKey _panneau = GlobalKey();

  static DateTime _moisDe(DateTime instant) {
    final DateTime chez = chezMoi(instant);
    return DateTime(chez.year, chez.month);
  }

  void _aller(int ecart) => setState(() {
    _mois = DateTime(_mois.year, _mois.month + ecart);
    _jour = null;
  });

  void _ouvrir(int jour) {
    setState(() => _jour = jour);
    WidgetsBinding.instance.addPostFrameCallback((Duration _) => _montrer());
  }

  /// Au telephone, le jour touche s'ouvre sous le mois : s'il est hors de la
  /// vue, la page descend jusqu'a lui, au-dessus de la barre du bas.
  void _montrer() {
    final BuildContext? contexte = _panneau.currentContext;
    final RenderObject? boite = contexte?.findRenderObject();
    final ScrollPosition? page = contexte == null
        ? null
        : Scrollable.maybeOf(contexte)?.position;
    if (contexte == null || boite == null || page == null) return;
    final RenderAbstractViewport vue = RenderAbstractViewport.of(boite);
    final double cible = math.min(
      vue.getOffsetToReveal(boite, 1).offset +
          MediaQuery.paddingOf(contexte).bottom,
      vue.getOffsetToReveal(boite, 0).offset,
    );
    if (cible <= page.pixels) return;
    unawaited(
      page.animateTo(
        math.min(cible, page.maxScrollExtent),
        duration: AppMouvement.duree(contexte, AppMouvement.navigation),
        curve: AppMouvement.entree,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Les jours et les heures sont ceux de la personne : relus avec son fuseau.
    ref.watch(monHorlogeProvider);
    final CleMoisDeCours cle = (
      eleveId: widget.eleveId,
      annee: _mois.year,
      mois: _mois.month,
    );
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    final AsyncValue<MoisDeCours> lecture = lectureHorsLigne(
      ref.watch(moisDeCoursProvider(cle)),
      horsLigne: horsLigne,
    );
    // Une panne garde le mois lu ; un refus du serveur le retire, signes compris.
    final MoisDeCours? lu = valeurGardee(lecture);
    if (lu != null) {
      _premier = lu.premier;
      _dernier = lu.dernier;
    }
    final Map<int, List<_Cours>> parJour = <int, List<_Cours>>{};
    for (final CoursFini c in lu?.cours ?? const <CoursFini>[]) {
      parJour.putIfAbsent(chezMoi(c.seance.debut).day, () => <_Cours>[]).add((
        cours: c,
        ligne: LigneSuivi.depuis(c, maintenant: widget.maintenant),
      ));
    }
    // Le dernier cours du mois est ouvert d'avance : la carte dit toujours
    // quelque chose, sans un toucher de plus.
    final int? ouvert = parJour.isEmpty
        ? null
        : parJour.containsKey(_jour)
        ? _jour
        : parJour.keys.reduce(math.max);

    final Map<FamilleJour, List<_Cours>> parFamille =
        <FamilleJour, List<_Cours>>{};
    for (final _Cours c in parJour.values.expand((List<_Cours> l) => l)) {
      parFamille.putIfAbsent(_famille(c), () => <_Cours>[]).add(c);
    }
    final Map<FamilleJour, MarqueJour> marques = <FamilleJour, MarqueJour>{
      for (final MapEntry<FamilleJour, List<_Cours>> e in parFamille.entries)
        e.key: _marque(e.key, e.value),
    };

    // Sous le mois, la legende s'aligne sur le jour touche ; a cote, sur le mois.
    Widget mois(EdgeInsetsGeometry autourDeLaLegende) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        CalendrierMois(
          mois: _mois,
          marques: <int, List<MarqueJour>>{
            for (final MapEntry<int, List<_Cours>> e in parJour.entries)
              e.key: <MarqueJour>[
                for (final FamilleJour f in FamilleJour.values)
                  if (e.value.any((_Cours c) => _famille(c) == f)) marques[f]!,
              ],
          },
          choisi: ouvert == null
              ? null
              : DateTime(_mois.year, _mois.month, ouvert),
          onJour: (DateTime d) => _ouvrir(d.day),
          libellePrecedent: t.historique.mois.precedent,
          libelleSuivant: t.historique.mois.suivant,
          onPrecedent: switch (_premier) {
            final DateTime p when _moisDe(p).isBefore(_mois) => () => _aller(
              -1,
            ),
            _ => null,
          },
          onSuivant: _mois.isBefore(_moisDe(widget.maintenant))
              ? () => _aller(1)
              : null,
        ),
        // Pendant la lecture, la legende garde sa place, vide : les nombres
        // d'un mois ne se lisent pas sous le nom d'un autre.
        HauteurTenue(
          key: CoursDuMois.legendeKey,
          tenir: lu == null,
          child: lu != null && parFamille.isEmpty
              ? const SizedBox.shrink()
              : Padding(
                  padding: autourDeLaLegende,
                  child: lu == null
                      ? SizedBox(height: LegendeMois.hauteurDUneLigne(context))
                      : LegendeMois(<(MarqueJour, int)>[
                          for (final FamilleJour f in _ordreLegende)
                            if (parFamille[f] case final List<_Cours> l)
                              (marques[f]!, l.length),
                        ]),
                ),
        ),
      ],
    );

    final Widget jour = HauteurTenue(
      key: _panneau,
      tenir: lu == null,
      child: BlocAsynchrone<MoisDeCours>(
        // Un mois, une attente : la fleche ne reprend pas le delai du mois
        // d'avant.
        key: ValueKey<CleMoisDeCours>(cle),
        valeur: lecture,
        squelette: const Skeleton.liste(lignes: 2),
        titreEchec: t.historique.mois.echec,
        onReessayer: () => ref.invalidate(moisDeCoursProvider(cle)),
        erreurVersEtat: (Object _, VoidCallback? reessayer) =>
            sansDonneesHorsLigne(lecture, horsLigne: horsLigne)
            ? EtatSansDonnees(
                quoi: t.historique.mois.echec,
                onAction: reessayer,
              )
            : null,
        construire: (MoisDeCours _) => ouvert == null
            ? _sansCours(context)
            : _jourTouche(context, ouvert, parJour[ouvert]!),
      ),
    );

    // La page ne raccourcit pas d'un mois a l'autre : au bas de la page, les
    // fleches restent sous le doigt.
    return HauteurTenue(
      tenir: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (widget.titre case final String titre) ...<Widget>[
            SectionHeader(titre: titre),
            Ecart.vSm,
          ],
          SurfaceCarte(
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints c) =>
                  c.maxWidth >= CoursDuMois.seuilCoteACote &&
                      MediaQuery.textScalerOf(context).scale(1) < 1.3
                  ? _coteACote(context, mois, jour)
                  : _dessous(context, mois, jour),
            ),
          ),
          // Une phrase dit que l'heure est celle de l'appareil, quand c'est le
          // cas (en voyage, ou sans ville choisie).
          if (estHeureDeLAppareil(widget.maintenant)) ...<Widget>[
            Ecart.vMd,
            NoteHistorique(t.historique.fuseauListe),
          ],
        ],
      ),
    );
  }

  /// Au telephone : le jour touche sous le mois.
  Widget _dessous(
    BuildContext context,
    Widget Function(EdgeInsetsGeometry autourDeLaLegende) mois,
    Widget jour,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: mois(
          const EdgeInsetsDirectional.fromSTEB(
            AppSpacing.sm,
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.sm,
          ),
        ),
      ),
      _filet(context, vertical: false),
      Padding(padding: const EdgeInsets.all(AppSpacing.lg), child: jour),
    ],
  );

  /// Des qu'il y a la place : le jour touche a cote du mois.
  Widget _coteACote(
    BuildContext context,
    Widget Function(EdgeInsetsGeometry autourDeLaLegende) mois,
    Widget jour,
  ) => Stack(
    children: <Widget>[
      // Les deux moities sont egales : le filet est au milieu, sur toute la
      // hauteur de la plus haute.
      Positioned.fill(child: Center(child: _filet(context, vertical: true))),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: mois(const EdgeInsets.only(top: AppSpacing.md)),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: jour,
            ),
          ),
        ],
      ),
    ],
  );

  static Widget _filet(BuildContext context, {required bool vertical}) {
    final Color encre = AppPalette.of(context).contourCarte
        .asBorderSide()
        .color;
    return vertical
        ? VerticalDivider(width: 1, thickness: 1, color: encre)
        : Divider(height: 1, thickness: 1, color: encre);
  }

  /// Un mois sans cours : la phrase, et le chemin vers le dernier cours s'il
  /// est plus ancien.
  Widget _sansCours(BuildContext context) {
    final DateTime? dernier = switch (_dernier) {
      final DateTime d when _moisDe(d).isBefore(_mois) => d,
      _ => null,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          _premier == null
              ? widget.avantLePremier
              : t.historique.mois.vide(mois: SelecteurMois.enMots(_mois)),
          style: _doux(context),
        ),
        if (dernier != null)
          LienFleche(
            libelle: t.historique.mois.dernier(
              date: jourDuCours(chezMoi(dernier)),
            ),
            alignerEnDebut: true,
            onPress: () => setState(() {
              _mois = _moisDe(dernier);
              _jour = null;
            }),
          ),
      ],
    );
  }

  Widget _jourTouche(BuildContext context, int jour, List<_Cours> cours) {
    final Map<String, GroupSummaryVM> classes = ref.watch(
      classesCourantesProvider,
    );
    return Column(
      key: CoursDuMois.jourKey,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Semantics(
          header: true,
          // Le lecteur d'ecran dit le jour qui vient de s'ouvrir.
          liveRegion: true,
          child: Text(
            t.historique.mois.jour(
              date: jourDuCours(DateTime(_mois.year, _mois.month, jour)),
            ),
            style: AppPalette.of(context).inkStrong.applyTo(
              Theme.of(context).textTheme.titleMedium ?? const TextStyle(),
            ),
          ),
        ),
        Ecart.vXs,
        for (final (int i, _Cours c) in cours.reversed.indexed) ...<Widget>[
          if (i > 0) Ecart.vLg,
          _CoursDuJour(
            key: ValueKey<String>('cours-${c.cours.seance.id}'),
            cours: c,
            classe: classes[c.cours.seance.groupeId],
            lecteur: widget.lecteur,
            onSeance: widget.onSeance,
            lecon: widget.lecon,
          ),
        ],
      ],
    );
  }

  static FamilleJour _famille(_Cours c) =>
      FamilleJour.de(c.cours, statutDe(c.ligne));

  /// L'ordre de lecture de la legende : la presence d'abord.
  static const List<FamilleJour> _ordreLegende = <FamilleJour>[
    FamilleJour.presence,
    FamilleJour.aRenforcer,
    FamilleJour.retardOuPartielle,
    FamilleJour.absence,
    FamilleJour.excusee,
    FamilleJour.sansCours,
    FamilleJour.inconnue,
  ];

  static MarqueJour _marque(FamilleJour f, List<_Cours> cours) {
    // Le mot juste quand tous les cours de la famille ont le meme statut.
    String mot(StatutHistorique un, StatutHistorique autre, String lesDeux) =>
        cours.every((_Cours c) => statutDe(c.ligne) == un)
        ? un.libelle
        : cours.every((_Cours c) => statutDe(c.ligne) == autre)
        ? autre.libelle
        : lesDeux;
    return switch (f) {
      FamilleJour.presence => MarqueJour(
        ton: TonEtat.succes,
        signe: AppIcons.messageEnvoye.repos,
        mot: StatutHistorique.presence.libelle,
      ),
      FamilleJour.aRenforcer => MarqueJour(
        ton: TonEtat.avertissement,
        signe: AppIcons.revision.repos,
        mot: t.pointSeance.aRenforcer,
      ),
      FamilleJour.retardOuPartielle => MarqueJour(
        ton: TonEtat.avertissement,
        signe: AppIcons.horloge.repos,
        mot: mot(
          StatutHistorique.retard,
          StatutHistorique.partielle,
          t.historique.mois.retardOuPartielle,
        ),
      ),
      FamilleJour.absence => MarqueJour(
        ton: TonEtat.alerte,
        signe: AppIcons.fermer.repos,
        mot: StatutHistorique.absence.libelle,
      ),
      FamilleJour.excusee => MarqueJour(
        ton: TonEtat.neutre,
        signe: AppIcons.moins.repos,
        mot: StatutHistorique.excusee.libelle,
      ),
      FamilleJour.sansCours => MarqueJour(
        ton: TonEtat.neutre,
        signe: AppIcons.interdit.repos,
        barre: true,
        mot: mot(
          StatutHistorique.annule,
          StatutHistorique.nonTenu,
          t.historique.mois.annuleOuNonTenu,
        ),
      ),
      FamilleJour.inconnue => MarqueJour(
        ton: TonEtat.neutre,
        signe: AppIcons.attente.repos,
        mot: StatutHistorique.inconnue.libelle,
      ),
    };
  }
}

TextStyle _doux(BuildContext context) =>
    AppPalette.of(context).inkMuted
        .applyTo(Theme.of(context).textTheme.bodyMedium ?? const TextStyle());

/// Un cours du jour touche : quand, dans quelle classe, avec qui, ce qui s'est
/// passe, ce que l'enseignant a ecrit a la classe, et le detail.
class _CoursDuJour extends StatelessWidget {
  const _CoursDuJour({
    required this.cours,
    required this.classe,
    required this.lecteur,
    required this.onSeance,
    required this.lecon,
    super.key,
  });

  final _Cours cours;
  final GroupSummaryVM? classe;
  final LecteurMotif lecteur;
  final ValueChanged<Seance>? onSeance;
  final Widget? Function(BuildContext context, CoursFini cours)? lecon;

  @override
  Widget build(BuildContext context) {
    final TextStyle doux = _doux(context);
    final LigneSuivi l = cours.ligne;
    final Seance s = cours.cours.seance;
    final bool annulee = statutDe(l) == StatutHistorique.annule;
    final String? raison = annulee
        ? s.motifAnnulation?.phrase(pour: lecteur)
        : null;
    final SeancePassee? point = cours.cours.point;
    final bool aRenforcer = point?.reponse == ReponsePoint.aRenforcer;
    final String fait = <String>[
      if (point?.reponse != null && !aRenforcer) t.pointSeance.aSuivi,
      if (point?.pageArret case final int page)
        t.historiqueSeances.arret(page: '$page'),
    ].join(' · ');
    final List<String> phrases = point?.phrases ?? const <String>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          <String>[
            plageHoraire(chezMoi(s.debut), chezMoi(s.fin)),
            if (classe?.libelle ?? s.classeNom case final String nom)
              isolerSens(nom),
            isolerSens(enseignantAffiche(s, classe)),
          ].join(' · '),
          style: doux,
        ),
        Ecart.vSm,
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: <Widget>[
            if (annulee)
              PastilleEtatSeance(
                etat: EtatPastilleSeance.annulee,
                libelle: libelleStatut(l),
              )
            else
              PastillePresenceFinie(
                libelle: libelleStatut(l),
                ton: statutDe(l).ton,
                correction: correctionDe(l),
              ),
            if (aRenforcer)
              StatusPill(
                libelle: t.pointSeance.aRenforcer,
                ton: TonEtat.avertissement,
              ),
          ],
        ),
        if (raison != null) ...<Widget>[
          Ecart.vSm,
          LigneRaisonSeance(raison: raison, repliable: true, lignesMax: 3),
        ],
        if (fait.isNotEmpty) ...<Widget>[Ecart.vSm, Text(fait, style: doux)],
        if (lecon?.call(context, cours.cours) case final Widget w) ...<Widget>[
          Ecart.vMd,
          w,
        ],
        if (phrases.isNotEmpty || onSeance != null) Ecart.vXs,
        if (phrases.isNotEmpty)
          LienFleche(
            libelle: t.historiqueSeances.ecritClasse(n: phrases.length),
            alignerEnDebut: true,
            onPress: () => unawaited(_lirePhrases(context, phrases)),
          ),
        if (onSeance case final ValueChanged<Seance> ouvrir)
          LienFleche(
            libelle: t.historique.detailSeance,
            alignerEnDebut: true,
            onPress: () => ouvrir(s),
          ),
      ],
    );
  }

  static Future<void> _lirePhrases(
    BuildContext context,
    List<String> phrases,
  ) => AppBottomSheet.ouvrir<void>(
    context,
    titre: t.historiqueSeances.ecritTitre,
    constructeur: (BuildContext feuille) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (final (int i, String p) in phrases.indexed) ...<Widget>[
          if (i > 0) Ecart.vMd,
          Text(isolerSens(p), style: Theme.of(feuille).textTheme.bodyLarge),
        ],
      ],
    ),
  );
}
