// GESTION-CLASSES OF-E0 (29/11/2026) : la vue « Entretiens à faire en premier »
// de l'écran des candidatures de la direction.
//
// Ce qui dit à la direction qui interroger d'abord, et qui ouvre la
// planification d'un geste. Tout vient de `entretiens_a_faire` (le serveur
// range, compte et décide de la porte) ; l'écran décode et dit. Aucun rang ni
// aucun total n'est recalculé ici.
//
// « Planifier l'entretien » ouvre **la planification qui existe**
// (`FeuillePlanifierEntretien`, celle du dossier), sur le dossier lu à
// l'instant : jamais un second circuit. « Voir les N » mène à la liste
// complète des candidats qui attendent l'entretien (le filtre existe déjà).
//
// États : chargement (squelette), contenu, vide (une phrase vraie par raison
// du serveur), erreur (ce qui manque, la cause probable, quoi faire), hors
// ligne. Au bureau, le tableau `DataCollection` ; en dessous, des cartes.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/candidature/attentes_recrutement.dart';
import '../../core/candidature/entretiens_a_faire.dart';
import '../../core/candidature/modeles_candidature.dart';
import '../../core/candidature/modeles_candidature_detail.dart';
import '../../core/candidature/modeles_candidatures_direction.dart';
import '../../core/candidature/port_candidatures_direction.dart';
import '../../core/capacites/capacite_indisponible.dart';
import '../../core/capacites/permission_insuffisante.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/reseau/etat_sans_donnees.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/tc_groupe/libelles_tc_groupe.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/bandeau_attention.dart';
import '../../core/widgets/bloc_asynchrone.dart';
import '../../core/widgets/data_collection.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/etat_systeme.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/local_feedback.dart';
import '../../core/widgets/pied_de_liste.dart';
import '../../core/widgets/pile_cartes.dart';
import '../../core/widgets/skeleton.dart';
import '../admin_candidature/bloc_entretien.dart'
    show FeuillePlanifierEntretien;
import '../admin_candidature/libelles_candidature.dart' show libelleEtatCourant;
import '../candidature/libelles_parcours.dart' show nomDeLangue;

/// Le nom d'une langue de cours, en minuscules en français (« en français »).
/// L'arabe est une langue de cours (GUIDE-PRIME, 11/12/2026 : le guide de
/// l'enseignant prime).
String nomLangueEntretien(String code) {
  final String nom = nomDeLangue(code) ?? code;
  if (LocaleSettings.currentLocale != AppLocale.fr || nom.isEmpty) return nom;
  return nom[0].toLowerCase() + nom.substring(1);
}

/// Un segment en mots : « Filles de 6 à 9 ans, en français ».
String phraseSegment(SegmentDebloque s) {
  final r = t.admin.candidatures.entretiensPremier;
  final String cote = switch (s.cote) {
    'garcons' => r.cotes.garcons,
    'filles' => r.cotes.filles,
    'hommes' => r.cotes.hommes,
    'femmes' => r.cotes.femmes,
    _ => s.cote,
  };
  final String tranche = switch (s.tranche) {
    'enfant_6_9' => r.tranches.enfant_6_9,
    'enfant_10_13' => r.tranches.enfant_10_13,
    'ado_14_17' => r.tranches.ado_14_17,
    'adulte_18_plus' => r.tranches.adulte_18_plus,
    _ => s.tranche,
  };
  return r.segment(
    cote: cote,
    tranche: tranche,
    langue: nomLangueEntretien(s.langue),
  );
}

/// Ce que le serveur sait des heures, en une phrase.
String phraseHeures(CouvertureHeures c) {
  final h = t.admin.candidatures.entretiensPremier.heures;
  return switch (c) {
    CouvertureHeures.toutes => h.toutes,
    CouvertureHeures.unePartie => h.unePartie,
    CouvertureHeures.nonDonnees => h.nonDonnees,
    CouvertureHeures.aucune => h.aucune,
  };
}

/// Ce qu'une ligne débloque : le public principal, puis les autres.
String phraseDebloque(LigneEntretienAFaire l) {
  final r = t.admin.candidatures.entretiensPremier;
  final SegmentDebloque? p = l.principal;
  if (p == null) return r.aucunSegment;
  return phraseSegment(p);
}

/// Les langues de cours d'un candidat, par leurs noms.
String languesDe(LigneEntretienAFaire l) =>
    <String>[for (final String c in l.langues) nomLangueEntretien(c)]
        .join(', ');

/// La vue « Entretiens à faire en premier ».
class SectionEntretiensPremier extends ConsumerStatefulWidget {
  /// Crée la vue.
  ///
  /// [voirTous] ouvre la liste complète des candidats qui attendent
  /// l'entretien ; [nombreListe] est le nombre de cette liste (`null` : pas
  /// encore connu). [lecteurSuperAdmin] dit que le serveur a ouvert au lecteur
  /// la lecture hors de son côté (jamais déduit du rôle).
  const SectionEntretiensPremier({
    required this.voirTous,
    required this.nombreListe,
    required this.lecteurSuperAdmin,
    super.key,
  });

  /// Ouvre la liste complète.
  final VoidCallback voirTous;

  /// Le nombre de la liste complète, ou `null`.
  final int? nombreListe;

  /// Le lecteur lit hors de son côté.
  final bool lecteurSuperAdmin;

  /// La clé de la vue.
  static const Key cle = ValueKey<String>('entretiens-premier');

  /// La clé de « Voir plus ».
  static const Key clePlus = ValueKey<String>('entretiens-premier-plus');

  /// La clé de « Voir les N ».
  static const Key cleTous = ValueKey<String>('entretiens-premier-tous');

  /// La clé du bouton « Planifier l'entretien » de la ligne [id].
  static Key clePlanifier(String id) =>
      ValueKey<String>('entretiens-premier-planifier-$id');

  /// La clé du retour local d'une planification.
  static const Key cleRetour = ValueKey<String>('entretiens-premier-retour');

  @override
  ConsumerState<SectionEntretiensPremier> createState() =>
      _SectionEntretiensPremierEtat();
}

class _SectionEntretiensPremierEtat
    extends ConsumerState<SectionEntretiensPremier> {
  /// Les lignes lues après la première page (« Voir plus »).
  final List<LigneEntretienAFaire> _suite = <LigneEntretienAFaire>[];

  /// Le curseur de la page suivante quand une suite a été lue.
  String? _curseurSuite;

  /// Vrai quand au moins une suite a été lue (son curseur remplace celui de
  /// la première page).
  bool _suiteLue = false;

  bool _charge = false;
  bool _echecSuite = false;
  bool _perime = false;
  String? _ouvertureId;
  String? _echecOuverture;
  String? _retour;

  void _reprendre() {
    _suite.clear();
    _curseurSuite = null;
    _suiteLue = false;
    _echecSuite = false;
  }

  void _relire() {
    setState(_reprendre);
    ref
      ..invalidate(premierePageEntretiensProvider)
      ..invalidate(attentesRecrutementProvider)
      ..invalidate(pageCandidaturesProvider);
  }

  Future<void> _plus(PageEntretiensAFaire premiere) async {
    final PortEntretiensAFaire? port = ref.read(portEntretiensAFaireProvider);
    final String? curseur = _suiteLue ? _curseurSuite : premiere.suivant;
    if (port == null || curseur == null || _charge) return;
    setState(() {
      _charge = true;
      _echecSuite = false;
    });
    try {
      final PageEntretiensAFaire page = await port.lire(curseur: curseur);
      if (!mounted) return;
      if (page.curseurPerime) {
        // La liste a changé : on reprend au début, et on le dit.
        setState(() {
          _reprendre();
          _perime = true;
          _charge = false;
        });
        ref.invalidate(premierePageEntretiensProvider);
        return;
      }
      setState(() {
        final Set<String> deja = <String>{
          for (final LigneEntretienAFaire l in premiere.lignes) l.id,
          for (final LigneEntretienAFaire l in _suite) l.id,
        };
        _suite.addAll(
          page.lignes.where((LigneEntretienAFaire l) => !deja.contains(l.id)),
        );
        _curseurSuite = page.suivant;
        _suiteLue = true;
        _perime = false;
        _charge = false;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _charge = false;
        _echecSuite = true;
      });
    }
  }

  /// « Planifier l'entretien » : lit le dossier à l'instant (la version lue est
  /// celle d'aujourd'hui), contrôle que le geste est encore permis, puis ouvre
  /// la feuille de planification du dossier.
  Future<void> _planifier(LigneEntretienAFaire ligne) async {
    if (_ouvertureId != null) return;
    final r = t.admin.candidatures;
    setState(() {
      _ouvertureId = ligne.id;
      _echecOuverture = null;
      _retour = null;
    });
    final DemandeDossier demande = DemandeDossier(
      ligne.reference,
      id: ligne.id,
    );
    ref.invalidate(detailCandidatureProvider(demande));
    final ProviderSubscription<AsyncValue<DetailCandidature>> garde = ref
        .listenManual(
          detailCandidatureProvider(demande),
          (
            AsyncValue<DetailCandidature>? _,
            AsyncValue<DetailCandidature> _,
          ) {},
        );
    DetailCandidature? detail;
    CapacitesCandidatures? caps;
    try {
      detail = await ref.read(detailCandidatureProvider(demande).future);
      caps = await ref.read(capacitesCandidaturesProvider.future);
    } on Object {
      detail = null;
    } finally {
      garde.close();
    }
    if (!mounted) return;
    setState(() => _ouvertureId = null);
    if (detail == null || caps == null) {
      setState(() => _echecOuverture = r.liste.dossierIllisible);
      return;
    }
    final LigneCandidature lu = detail.ligne;
    final bool permis =
        lu.issue == IssueCandidature.enCours &&
        !lu.enPause &&
        lu.etat == EtatCandidature.entretienAPlanifier &&
        caps.peutDecider &&
        caps.peutChoisirParticipants &&
        caps.geste('planifierEntretien');
    if (!permis) {
      setState(() {
        _echecOuverture = r.liste.gestePlusPossible(
          etat: libelleEtatCourant(
            issue: lu.issue,
            enPause: lu.enPause,
            etape: lu.etape,
            etat: lu.etat,
          ),
        );
      });
      _relire();
      return;
    }
    final DetailCandidature dossier = detail;
    final CapacitesCandidatures droits = caps;
    final String? message = await AppBottomSheet.ouvrir<String>(
      context,
      titre: r.entretien.planifier,
      constructeur: (BuildContext contexte) => FeuillePlanifierEntretien(
        detail: dossier,
        capacites: droits,
        onFini: (String m) => Navigator.of(contexte).pop(m),
        onAnnuler: () => Navigator.of(contexte).pop(),
      ),
    );
    if (message == null || !mounted) return;
    setState(() => _retour = message);
    _relire();
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<PageEntretiensAFaire> valeur = ref.watch(
      premierePageEntretiensProvider,
    );
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    return Column(
      key: SectionEntretiensPremier.cle,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (_retour != null) ...<Widget>[
          LocalFeedback(
            key: SectionEntretiensPremier.cleRetour,
            message: _retour,
            nature: NatureAvis.reussite,
          ),
          Ecart.vMd,
        ],
        if (_echecOuverture != null) ...<Widget>[
          BandeauAttention(
            titre: t.admin.candidatures.liste.titreGesteNonFait,
            message: _echecOuverture!,
          ),
          Ecart.vMd,
        ],
        BlocAsynchrone<PageEntretiensAFaire>(
          valeur: valeur,
          squelette: const Skeleton.liste(lignes: 6),
          onReessayer: _relire,
          erreurVersEtat: (Object erreur, VoidCallback? reessayer) =>
              _etatErreur(erreur, reessayer, horsLigne),
          construire: _contenu,
        ),
      ],
    );
  }

  Widget? _etatErreur(Object erreur, VoidCallback? reessayer, bool horsLigne) {
    final r = t.admin.candidatures;
    final e = r.entretiensPremier;
    if (erreur is CapaciteIndisponible) {
      return EtatSysteme(
        key: const ValueKey<String>('entretiens-premier-indisponible'),
        nature: NatureEtat.indisponible,
        titre: t.commun.etats.branchementServeur,
        phrase: '',
        dependance: erreur.dependance,
      );
    }
    if (erreur is GenreLecteurInconnu) {
      return EtatSysteme(
        key: const ValueKey<String>('entretiens-premier-genre-inconnu'),
        nature: NatureEtat.accesRefuse,
        titre: r.genreInconnuTitre,
        phrase: r.genreInconnu,
      );
    }
    if (erreur is PermissionInsuffisante) {
      return EtatSysteme(
        key: const ValueKey<String>('entretiens-premier-acces-refuse'),
        nature: NatureEtat.accesRefuse,
        titre: r.accesRefuse,
        phrase: '',
      );
    }
    if (horsLigne) {
      return EtatSansDonnees(
        key: const ValueKey<String>('entretiens-premier-sans-donnees'),
        quoi: e.sansDonnees,
        onAction: reessayer,
      );
    }
    return EtatSysteme(
      key: const ValueKey<String>('entretiens-premier-erreur'),
      nature: NatureEtat.echecServeur,
      titre: e.erreurTitre,
      // Les essais épuisés : la phrase le dit à la place du bouton.
      phrase: reessayer == null
          ? t.commun.etats.reessaisEpuises
          : e.erreurPhrase,
      onAction: reessayer,
    );
  }

  Widget _contenu(PageEntretiensAFaire page) {
    final e = t.admin.candidatures.entretiensPremier;
    final TotauxEntretiens tot = page.totaux;
    final List<LigneEntretienAFaire> lignes = <LigneEntretienAFaire>[
      ...page.lignes,
      ..._suite,
    ];
    final String? suivant = _suiteLue ? _curseurSuite : page.suivant;
    final Widget voirTous = LienFleche(
      key: SectionEntretiensPremier.cleTous,
      libelle: widget.nombreListe == null
          ? e.voirTousSansNombre
          : e.voirTous(n: widget.nombreListe!),
      onPress: widget.voirTous,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _Entete(totaux: tot, lecteurSuperAdmin: widget.lecteurSuperAdmin),
        Ecart.vLg,
        if (_perime) ...<Widget>[
          LocalFeedback(
            key: const ValueKey<String>('entretiens-premier-perime'),
            message: e.curseurPerime,
            nature: NatureAvis.information,
          ),
          Ecart.vMd,
        ],
        if (page.vide)
          _Vide(raison: page.raisonVide, voirTous: voirTous)
        else ...<Widget>[
          _Liste(
            lignes: lignes,
            total: tot.candidatsUtiles,
            ouvertureId: _ouvertureId,
            onPlanifier: (LigneEntretienAFaire l) => unawaited(_planifier(l)),
          ),
          Ecart.vMd,
          if (_echecSuite) ...<Widget>[
            BandeauAttention(
              key: const ValueKey<String>('entretiens-premier-plus-echec'),
              titre: e.erreurTitre,
              message: e.plusEchec,
            ),
            Ecart.vMd,
          ],
          if (tot.prets > tot.candidatsUtiles) ...<Widget>[
            TexteSansCoupure(
              e.horsListe(n: tot.prets - tot.candidatsUtiles),
              key: const ValueKey<String>('entretiens-premier-hors-liste'),
              style: AppPalette.of(context).inkMuted.applyTo(
                Theme.of(context).textTheme.bodySmall ?? const TextStyle(),
              ),
            ),
            Ecart.vMd,
          ],
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.sm,
            children: <Widget>[
              if (suivant != null)
                LienFleche(
                  key: SectionEntretiensPremier.clePlus,
                  libelle: e.voirPlus,
                  fleche: false,
                  onPress: () => unawaited(_plus(page)),
                )
              else
                const SizedBox.shrink(),
              voirTous,
            ],
          ),
        ],
      ],
    );
  }
}

/// L'en-tête : le fait qui bloque, les totaux en une phrase, puis comment la
/// liste est rangée. Tout vient des totaux du serveur.
class _Entete extends StatelessWidget {
  const _Entete({required this.totaux, required this.lecteurSuperAdmin});

  final TotauxEntretiens totaux;
  final bool lecteurSuperAdmin;

  @override
  Widget build(BuildContext context) {
    final e = t.admin.candidatures.entretiensPremier;
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final TextStyle attenue = palette.inkMuted.applyTo(
      textes.bodyMedium ?? const TextStyle(),
    );
    final bool bloque = totaux.prets > 0 && totaux.entretiensPlanifies == 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (bloque) ...<Widget>[
          BandeauAttention(
            key: const ValueKey<String>('entretiens-premier-bloque'),
            titre: e.bandeauTitre,
            message: totaux.creneauxLibres == 0
                ? '${e.regleFemmes} ${e.sansCreneau}'
                : e.regleFemmes,
          ),
          Ecart.vMd,
        ],
        Semantics(
          header: true,
          child: TexteSansCoupure(
            e.resume(
              candidats: e.candidats(n: totaux.prets),
              femmes: e.femmes(n: totaux.femmes),
              planifies: e.planifies(n: totaux.entretiensPlanifies),
              creneaux: e.creneaux(n: totaux.creneauxLibres),
            ),
            key: const ValueKey<String>('entretiens-premier-resume'),
            style: palette.inkStrong.applyTo(
              textes.titleSmall ?? const TextStyle(),
            ),
          ),
        ),
        if (totaux.prets > 0 && totaux.femmes == 0) ...<Widget>[
          Ecart.vSm,
          // Le serveur borne la lecture au côté du lecteur : zéro candidate
          // veut dire « aucune dans ce que vous lisez », jamais « aucune ».
          TexteSansCoupure(
            lecteurSuperAdmin ? e.aucuneCandidate : e.sansCandidate,
            key: const ValueKey<String>('entretiens-premier-sans-candidate'),
            style: attenue,
          ),
        ],
        Ecart.vSm,
        TexteSansCoupure(
          e.rangement,
          key: const ValueKey<String>('entretiens-premier-rangement'),
          style: attenue,
        ),
      ],
    );
  }
}

/// La liste vide : une phrase vraie par raison rendue par le serveur.
class _Vide extends StatelessWidget {
  const _Vide({required this.raison, required this.voirTous});

  final RaisonVideEntretiens? raison;
  final Widget voirTous;

  @override
  Widget build(BuildContext context) {
    final e = t.admin.candidatures.entretiensPremier;
    final String phrase = switch (raison) {
      RaisonVideEntretiens.aucuneDemande => e.videAucuneDemande,
      RaisonVideEntretiens.aucunCandidatPret => e.videAucunPret,
      RaisonVideEntretiens.aucunCandidatNeCouvreLaDemande => e.videNeCouvrePas,
      _ => e.videInconnue,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        EmptyState(
          key: const ValueKey<String>('entretiens-premier-vide'),
          message: phrase,
          // Rien à faire pour la direction : le constat et la raison.
          registre: RegistreVide.subi,
          icone: AppIcons.rienAAfficher,
        ),
        Ecart.vMd,
        Align(alignment: AlignmentDirectional.centerEnd, child: voirTous),
      ],
    );
  }
}

/// Le tableau au bureau (texte à l'échelle 1), des cartes détachées en
/// dessous (K-55 : 16 entre deux cartes). Le défilement est celui de la page.
class _Liste extends StatelessWidget {
  const _Liste({
    required this.lignes,
    required this.total,
    required this.ouvertureId,
    required this.onPlanifier,
  });

  final List<LigneEntretienAFaire> lignes;
  final int total;
  final String? ouvertureId;
  final void Function(LigneEntretienAFaire ligne) onPlanifier;

  @override
  Widget build(BuildContext context) {
    final bool bureau =
        DataCollection.enTableau(context) &&
        MediaQuery.textScalerOf(context).scale(1) <= 1;
    if (bureau) return _tableau(context);
    return PileCartes(
      children: <Widget>[
        for (final LigneEntretienAFaire l in lignes)
          _CarteEntretien(
            key: ValueKey<String>('entretiens-premier-ligne-${l.id}'),
            ligne: l,
            enCours: ouvertureId == l.id,
            onPlanifier: () => onPlanifier(l),
          ),
        PiedDeListe(debut: 1, fin: lignes.length, total: total),
      ],
    );
  }

  Widget _tableau(BuildContext context) {
    final e = t.admin.candidatures.entretiensPremier;
    final c = e.colonnes;
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final TextStyle attenue = palette.inkMuted.applyTo(
      textes.bodySmall ?? const TextStyle(),
    );
    return DataCollection<LigneEntretienAFaire>(
      defileAvecLaPage: true,
      lignes: lignes,
      cle: (LigneEntretienAFaire l) =>
          ValueKey<String>('entretiens-premier-ligne-${l.id}'),
      piedCollant: PiedDeListe(debut: 1, fin: lignes.length, total: total),
      colonnes: <ColonneDonnees<LigneEntretienAFaire>>[
        ColonneDonnees<LigneEntretienAFaire>(
          titre: c.rang,
          flex: 1,
          tabulaire: true,
          texte: (LigneEntretienAFaire l) => '${l.rang}',
        ),
        ColonneDonnees<LigneEntretienAFaire>(
          titre: c.personne,
          role: RoleColonne.identifiante,
          flex: 4,
          texte: (LigneEntretienAFaire l) => l.nom,
          rendu: (BuildContext _, LigneEntretienAFaire l) {
            final String langues = languesDe(l);
            final String depuis = l.ancienneteJours <= 0
                ? e.aujourdhui
                : LibellesGroupe.insecable(e.depuis(n: l.ancienneteJours));
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                TexteSansCoupure(
                  l.nom,
                  style: palette.inkStrong.applyTo(
                    textes.titleMedium ?? const TextStyle(),
                  ),
                ),
                Ecart.vXs,
                TexteSansCoupure(
                  langues.isEmpty ? depuis : '$langues · $depuis',
                  style: attenue,
                ),
              ],
            );
          },
        ),
        ColonneDonnees<LigneEntretienAFaire>(
          titre: c.debloque,
          role: RoleColonne.aPart,
          flex: 5,
          texte: phraseDebloque,
          rendu: (BuildContext _, LigneEntretienAFaire l) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TexteSansCoupure(
                phraseDebloque(l),
                style: palette.inkStrong.applyTo(
                  textes.bodyMedium ?? const TextStyle(),
                ),
              ),
              if (l.nbSegments > 1) ...<Widget>[
                Ecart.vXs,
                TexteSansCoupure(e.autres(n: l.nbSegments - 1), style: attenue),
              ],
            ],
          ),
        ),
        ColonneDonnees<LigneEntretienAFaire>(
          titre: c.personnes,
          flex: 2,
          tabulaire: true,
          texte: (LigneEntretienAFaire l) => '${l.personnesDebloquees}',
        ),
        ColonneDonnees<LigneEntretienAFaire>(
          titre: c.heures,
          role: RoleColonne.aPart,
          flex: 4,
          texte: (LigneEntretienAFaire l) =>
              l.principal == null ? '' : phraseHeures(l.principal!.couverture),
        ),
        ColonneDonnees<LigneEntretienAFaire>(
          titre: t.commun.listes.actions,
          flex: 4,
          // Un nœud à part du lecteur d'écran, au tableau comme en carte.
          action: true,
          texte: (LigneEntretienAFaire l) => l.planification.peutPlanifier
              ? e.planifierDe(nom: l.nom)
              : e.nonPlanifiable,
          rendu: (BuildContext _, LigneEntretienAFaire l) {
            if (!l.planification.peutPlanifier) {
              // Pas de bouton qui ne peut pas aboutir : la phrase dit pourquoi.
              return TexteSansCoupure(e.nonPlanifiable, style: attenue);
            }
            return ActionPrincipale(
              key: SectionEntretiensPremier.clePlanifier(l.id),
              libelle: t.admin.candidatures.entretien.planifier,
              prefixe: Icon(AppIcons.calendrier.repos, size: AppSpacing.xl),
              libelleSemantique: e.planifierDe(nom: l.nom),
              niveau: NiveauAction.secondaire,
              compacte: true,
              pleineLargeur: false,
              enCours: ouvertureId == l.id,
              onPress: () => onPlanifier(l),
            );
          },
        ),
      ],
    );
  }
}

/// Une ligne en carte : le rang et le nom, ce qu'elle débloque, les heures, le
/// nombre de personnes, puis le seul geste.
class _CarteEntretien extends StatelessWidget {
  const _CarteEntretien({
    required this.ligne,
    required this.enCours,
    required this.onPlanifier,
    super.key,
  });

  final LigneEntretienAFaire ligne;
  final bool enCours;
  final VoidCallback onPlanifier;

  @override
  Widget build(BuildContext context) {
    final e = t.admin.candidatures.entretiensPremier;
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final TextStyle attenue = palette.inkMuted.applyTo(
      textes.bodySmall ?? const TextStyle(),
    );
    final String langues = languesDe(ligne);
    final String depuis = ligne.ancienneteJours <= 0
        ? e.aujourdhui
        : LibellesGroupe.insecable(e.depuis(n: ligne.ancienneteJours));
    final SegmentDebloque? principal = ligne.principal;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              TexteSansCoupure(
                '${ligne.rang}',
                style: palette.inkMuted.applyTo(
                  textes.titleMedium ?? const TextStyle(),
                ),
              ),
              Ecart.hSm,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    TexteSansCoupure(
                      ligne.nom,
                      style: palette.inkStrong.applyTo(
                        textes.titleMedium ?? const TextStyle(),
                      ),
                    ),
                    Ecart.vXs,
                    TexteSansCoupure(
                      langues.isEmpty ? depuis : '$langues\u00a0·\u00a0$depuis',
                      style: attenue,
                    ),
                  ],
                ),
              ),
            ],
          ),
          Ecart.vSm,
          TexteSansCoupure(
            phraseDebloque(ligne),
            style: palette.inkStrong.applyTo(
              textes.bodyMedium ?? const TextStyle(),
            ),
          ),
          if (ligne.nbSegments > 1)
            TexteSansCoupure(e.autres(n: ligne.nbSegments - 1), style: attenue),
          Ecart.vXs,
          TexteSansCoupure(
            '${t.admin.candidatures.entretiensPremier.colonnes.personnes}'
            '\u00a0: ${ligne.personnesDebloquees}',
            style: attenue,
          ),
          if (principal != null)
            TexteSansCoupure(
              phraseHeures(principal.couverture),
              style: attenue,
            ),
          Ecart.vMd,
          if (ligne.planification.peutPlanifier)
            ActionPrincipale(
              key: SectionEntretiensPremier.clePlanifier(ligne.id),
              libelle: t.admin.candidatures.entretien.planifier,
              prefixe: Icon(AppIcons.calendrier.repos, size: AppSpacing.xl),
              libelleSemantique: e.planifierDe(nom: ligne.nom),
              niveau: NiveauAction.secondaire,
              enCours: enCours,
              onPress: onPlanifier,
            )
          else
            // Pas de bouton qui ne peut pas aboutir : la phrase dit pourquoi.
            TexteSansCoupure(e.nonPlanifiable, style: attenue),
        ],
      ),
    );
  }
}
