/// L'ecran « Remplacements », commun a tous les enseignants.
///
///
/// - **l'alerte est une urgence** : chaque offre ouverte est une carte d'alerte
/// en tete d'ecran, avant tout autre bloc. Elle se distingue par trois signaux
/// cumules, jamais la couleur seule : surface douce d'alerte (`washAlert`) a
/// contour fort, icone d'avertissement, et le mot « urgent » dans le titre ;
/// - **titre explicite** : « Remplacement urgent : {jour} {heure} », puis la
/// ligne « Un enseignant est absent. Assurez cette seance a sa place : elle
/// vous sera payee apres validation en fin de mois. », puis la Classe, la date,
/// l'heure locale, la duree et les eleves avant le bouton
/// (`lignesRemplacement`, UX_REVIEW_04 ligne 15, a) ;
/// - **premier arrive, premier servi** : le serveur tranche
/// ([PortRemplacements.prendre]). Une acceptation arrivee trop tard le dit («
/// Un collegue a accepte cette seance juste avant vous ») et l'offre passe dans
/// « Deja pris par un collegue », sans bouton ;
/// - **visibilite par genre** : decidee et filtree cote serveur. L'ecran ne lit
/// aucun genre.
///
/// L'ecran lit des capacites, jamais un role : le bouton n'existe que sur une
/// offre que le serveur dit `ouverte` et quand le port est present.
///
/// C'est la destination de « Voir tout : les N remplacements confirmes » de la
/// Journee ([Routes.enseignantRemplacements]) : « Vos remplacements » y reprend
/// les cartes `CarteRemplacement` confirmees.
///
/// Etats : chargement (`Skeleton` dans `BlocAsynchrone`), contenu, vide
/// (`EmptyState`), erreur (`EtatSysteme`, « Reessayer »), hors ligne.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/enseignant/absence_remplacement.dart';
import '../../core/enseignant/port_remplacements.dart';
import '../../core/enseignant/service_enseignant.dart'
    show seancesEnseignantProvider;
import '../../core/i18n/dates_appareil.dart' show dateDansLaPhrase;
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/reseau/etat_sans_donnees.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/router/retour_bureau.dart';
import '../../core/router/routes.dart';
import '../../core/tc_horloge/mon_horloge.dart';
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
import '../../core/widgets/section_header.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/status_pill.dart';
import '../journee/absence_remplacement_vue.dart'
    show CarteRemplacement, PanneauOffreRemplacement, hhmmAbsence;
import '../journee/journee_page.dart'
    show
        dateLisible,
        entrerEnSalle,
        maintenantJourneeProvider,
        trierRemplacements;

/// « Remplacement urgent : mardi 29 septembre 18:00 ».
///
/// Le jour meme et le lendemain se disent « aujourd'hui a », « demain a » :
/// personne ne calcule une date pour un cours qui commence dans douze minutes.
/// [maintenant] : l'horloge de l'ecran (les tests la fixent).
String titreRemplacementUrgent(DateTime debut, {DateTime? maintenant}) =>
    _jourProche(debut, maintenant ?? DateTime.now()) ??
    t.enseignant.remplacements.urgentTitre(
      jour: _jourDansPhrase(debut),
      heure: hhmmAbsence(debut),
    );

/// Au milieu d'une phrase, le jour s'ecrit en minuscule en francais.
String _jourDansPhrase(DateTime debut) => dateDansLaPhrase(dateLisible(debut));

/// Le titre d'un remplacement d'aujourd'hui ou de demain, a l'heure du profil ;
/// `null` pour un autre jour.
String? _jourProche(DateTime debut, DateTime maintenant) {
  final DateTime d = chezMoi(debut);
  final DateTime m = chezMoi(maintenant);
  final int jours = DateTime.utc(
    d.year,
    d.month,
    d.day,
  ).difference(DateTime.utc(m.year, m.month, m.day)).inDays;
  final String heure = hhmmAbsence(debut);
  return switch (jours) {
    0 => t.enseignant.remplacements.urgentAujourdhui(heure: heure),
    1 => t.enseignant.remplacements.urgentDemain(heure: heure),
    _ => null,
  };
}

/// « Remplacement en préparation : mardi 29 septembre 18:00 » (A3).
String titreRemplacementPreparation(DateTime debut) => t
    .enseignant
    .remplacements
    .preparationTitre(jour: _jourDansPhrase(debut), heure: hhmmAbsence(debut));

/// L'ecran « Remplacements ».
class RemplacementsPage extends ConsumerStatefulWidget {
  /// La largeur maximale de la page sur ordinateur (deux colonnes de cartes).
  static const double largeurPage = 1120;

  /// Cree l'ecran.
  const RemplacementsPage({super.key});

  @override
  ConsumerState<RemplacementsPage> createState() => _RemplacementsPageEtat();
}

class _RemplacementsPageEtat extends ConsumerState<RemplacementsPage> {
  /// Les acceptations envoyees, sans reponse encore.
  final Set<String> _enCours = <String>{};

  /// Les acceptations restees sans reponse : rien n'est suppose (E7).
  final Set<String> _sansReponse = <String>{};

  /// Les offres qu'un collegue a prises avant l'enseignant, d'apres la
  /// reponse du serveur a SON acceptation.
  final Set<String> _priseAvantMoi = <String>{};

  /// Les refus du serveur, en mots, par seance : plus de bouton sur l'offre.
  final Map<String, String> _refus = <String, String>{};

  /// Les acceptations dont la fenetre de priorite court, par seance (fin et «
  /// en tete », dits par le serveur).
  final Map<String, AttenteRemplacement> _attente =
      <String, AttenteRemplacement>{};

  /// La derniere acceptation confirmee, pour le dire une fois.
  String? _derniereAcceptee;

  /// Les preparations ou un collegue s'est declare pret juste avant
  /// l'enseignant, d'apres la reponse du serveur a SON « Je suis pret ».
  final Set<String> _pretAvantMoi = <String>{};

  /// « Je suis pret » sur une preparation deja close.
  final Set<String> _preparationClose = <String>{};

  Future<void> _pret(PortPretRemplacement port, OffreRemplacement offre) async {
    final String id = offre.seanceId;
    setState(() {
      _enCours.add(id);
      _sansReponse.remove(id);
    });
    ResultatPret? reponse;
    try {
      reponse = await port.seDeclarerPret(
        id,
        enAttente: (AttenteRemplacement a) {
          if (mounted) setState(() => _attente[id] = a);
        },
      );
    } on Object {
      reponse = null;
    }
    if (!mounted) return;
    // Copie pour le compilateur web : tool/compilateur_web/garde.dart.
    final ResultatPret? recue = reponse;
    setState(() {
      _enCours.remove(id);
      _attente.remove(id);
      switch (recue) {
        case null:
          _sansReponse.add(id);
        case ResultatPret.dejaRetenu:
          _pretAvantMoi.add(id);
        case ResultatPret.fermee:
          _preparationClose.add(id);
        case ResultatPret.retenu:
          break;
      }
    });
    // Le serveur dit ce qui est retenu : le tableau se relit.
    if (recue != null) ref.invalidate(offresCommunesProvider);
  }

  Future<void> _prendre(PortRemplacements port, OffreRemplacement offre) async {
    final String id = offre.seanceId;
    setState(() {
      _enCours.add(id);
      _sansReponse.remove(id);
    });
    ResultatPriseRemplacement? reponse;
    try {
      reponse = await port.prendre(
        id,
        enAttente: (AttenteRemplacement a) {
          if (mounted) setState(() => _attente[id] = a);
        },
      );
    } on Object {
      reponse = null;
    }
    if (!mounted) return;
    // Copie pour le compilateur web : tool/compilateur_web/garde.dart.
    final ResultatPriseRemplacement? recue = reponse;
    setState(() {
      _enCours.remove(id);
      _attente.remove(id);
      switch (recue) {
        case null:
          _sansReponse.add(id);
        case ResultatPriseRemplacement.dejaPrise:
          _priseAvantMoi.add(id);
        case ResultatPriseRemplacement.acceptee:
          _derniereAcceptee = id;
        case ResultatPriseRemplacement.occupe:
          _refus[id] = t.enseignant.remplacements.refusOccupe;
        case ResultatPriseRemplacement.incompatible:
          _refus[id] = t.enseignant.remplacements.refusIncompatible;
        case ResultatPriseRemplacement.sansEleve:
          _refus[id] = t.enseignant.remplacements.refusSansEleve;
      }
    });
    // La carte « Remplacement » de la Journee n'apparait que sur la
    // confirmation du serveur (E7), comme depuis l'Alerte utile.
    if (recue == ResultatPriseRemplacement.acceptee) {
      // La seance est desormais la sienne : la Journee la montre, avec la porte
      // de la salle, sans attendre un rechargement.
      ref.invalidate(seancesEnseignantProvider);
      final List<OffreRemplacement> deja = ref.read(
        remplacementsConfirmesProvider,
      );
      if (!deja.any((OffreRemplacement o) => o.seanceId == id)) {
        ref.read(remplacementsConfirmesProvider.notifier).confirmer(offre);
      }
    }
  }

  /// Un remplacement a moi : la porte de la salle des qu'elle est ouverte.
  Widget _carteConfirmee(OffreRemplacement o, {bool principale = false}) {
    final String? groupe = o.groupeId;
    return CarteRemplacement(
      offre: o,
      date: dateLisible(o.debut),
      horloge: ref.watch(maintenantJourneeProvider),
      niveauPorte: principale
          ? NiveauAction.principale
          : NiveauAction.secondaire,
      onRejoindre: groupe == null
          ? null
          : () => entrerEnSalle(GoRouter.of(context), o.seanceId, groupe),
    );
  }

  void _retour() => retourBureau(context, repli: Routes.enseignantJournee);

  @override
  Widget build(BuildContext context) {
    ref.watch(monHorlogeProvider);
    final AsyncValue<List<OffreCommune>> offres = ref.watch(
      offresCommunesProvider,
    );
    final List<OffreRemplacement> confirmes = ref.watch(
      remplacementsConfirmesProvider,
    );
    final PortRemplacements? port = ref.watch(portRemplacementsProvider);
    final PortPretRemplacement? portPret = ref.watch(
      portPretRemplacementProvider,
    );
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    void relire() => ref.invalidate(offresCommunesProvider);

    final Widget? mesConfirmes = confirmes.isEmpty
        ? null
        : _Section(
            titre: t.enseignant.remplacements.vosRemplacements,
            cartes: <Widget>[
              for (final OffreRemplacement o in trierRemplacements(confirmes))
                _carteConfirmee(o),
            ],
          );

    return PageShell(
      titre: t.enseignant.remplacements.titre,
      sousTitre: t.enseignant.remplacements.contexte,
      onRetour: _retour,
      child: Align(
        alignment: AlignmentDirectional.topStart,
        child: ConstrainedBox(
          // L13 (maquette `enseignant/remplacement.html`) : sur ordinateur, les
          // cartes se posent sur deux colonnes ; la page n'est plus bornee a la
          // largeur d'un reglage.
          constraints: const BoxConstraints(
            maxWidth: RemplacementsPage.largeurPage,
          ),
          child: BlocAsynchrone<List<OffreCommune>>(
            key: const ValueKey<String>('remplacements-bloc'),
            valeur: offres,
            squelette: const Skeleton.liste(lignes: 3),
            onReessayer: relire,
            // Une source en echec n'emporte que ce qu'elle remplit (D11) :
            // les remplacements deja confirmes restent sous l'echec.
            piedEchec: mesConfirmes == null
                ? null
                : Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.xxl),
                    child: mesConfirmes,
                  ),
            erreurVersEtat: (Object _, VoidCallback? reessayer) => horsLigne
                ? EtatSansDonnees(
                    key: const ValueKey<String>('remplacements-sans-donnees'),
                    quoi: t.enseignant.remplacements.sansDonnees,
                    onAction: reessayer,
                  )
                : EtatSysteme(
                    key: const ValueKey<String>('remplacements-erreur'),
                    nature: NatureEtat.echecServeur,
                    phrase: t.enseignant.remplacements.erreur,
                    onAction: reessayer,
                  ),
            construire: (List<OffreCommune> lues) => _contenu(
              lues,
              confirmes: confirmes,
              port: port,
              portPret: portPret,
            ),
          ),
        ),
      ),
    );
  }

  Widget _contenu(
    List<OffreCommune> lues, {
    required List<OffreRemplacement> confirmes,
    required PortRemplacements? port,
    required PortPretRemplacement? portPret,
  }) {
    final Set<String> miennes = <String>{
      for (final OffreRemplacement o in confirmes) o.seanceId,
    };
    final List<OffreRemplacement> ouvertes = <OffreRemplacement>[];
    final List<OffreRemplacement> prisesParMoi = <OffreRemplacement>[];
    final List<OffreRemplacement> prises = <OffreRemplacement>[];
    // La preparation d'un remplacement (titulaire pas encore entre).
    final List<OffreRemplacement> preparations = <OffreRemplacement>[];
    final List<OffreRemplacement> pretsMiens = <OffreRemplacement>[];
    final List<OffreRemplacement> pretsCollegues = <OffreRemplacement>[];
    for (final OffreCommune c in lues) {
      final String id = c.offre.seanceId;
      if (c.etat == EtatOffreCommune.preparation) {
        if (_pretAvantMoi.contains(id)) {
          pretsCollegues.add(c.offre);
        } else {
          preparations.add(c.offre);
        }
        continue;
      }
      if (c.etat == EtatOffreCommune.pretParMoi) {
        pretsMiens.add(c.offre);
        continue;
      }
      if (c.etat == EtatOffreCommune.pretParUnCollegue) {
        pretsCollegues.add(c.offre);
        continue;
      }
      if (c.etat == EtatOffreCommune.priseParMoi) {
        if (!miennes.contains(id)) prisesParMoi.add(c.offre);
      } else if (miennes.contains(id)) {
        continue;
      } else if (c.etat == EtatOffreCommune.priseParUnCollegue ||
          _priseAvantMoi.contains(id)) {
        prises.add(c.offre);
      } else {
        ouvertes.add(c.offre);
      }
    }

    // Rien a assurer, rien d'assure, rien de pris : une phrase.
    if (ouvertes.isEmpty &&
        prisesParMoi.isEmpty &&
        prises.isEmpty &&
        confirmes.isEmpty &&
        preparations.isEmpty &&
        pretsMiens.isEmpty &&
        pretsCollegues.isEmpty) {
      return EmptyState(
        key: const ValueKey<String>('remplacements-vide'),
        message: t.enseignant.journee.remplacementsVide,
        icone: AppIcons.cours,
      );
    }

    final List<OffreRemplacement> vosRemplacements = trierRemplacements(
      <OffreRemplacement>[...confirmes, ...prisesParMoi],
    );
    final List<Widget> sections = <Widget>[
      // L'urgence en tete, avant tout autre bloc. Les plus proches d'abord ; un
      // seul bouton plein, sur la premiere (K-56).
      if (ouvertes.isNotEmpty)
        _CartesEnColonnes(
          key: const ValueKey<String>('remplacements-urgents'),
          cartes: <Widget>[
            for (final (int i, OffreRemplacement o) in trierRemplacements(
              ouvertes,
            ).indexed)
              _CarteUrgente(
                offre: o,
                maintenant: ref.watch(maintenantJourneeProvider)(),
                principale: i == 0,
                enCours: _enCours.contains(o.seanceId),
                sansReponse: _sansReponse.contains(o.seanceId),
                attente: _attente[o.seanceId],
                refus: _refus[o.seanceId],
                // Sans port, ou refusee par le serveur, l'acceptation ne
                // peut pas aboutir : pas de bouton (jamais grise).
                onPrendre: port == null || _refus.containsKey(o.seanceId)
                    ? null
                    : () => _prendre(port, o),
              ),
          ],
        ),
      // Apres l'urgence, la preparation. Le bouton plein reste a la premiere
      // offre ouverte ; sans offre ouverte, a la premiere preparation (K-56).
      if (preparations.isNotEmpty)
        _CartesEnColonnes(
          key: const ValueKey<String>('remplacements-preparation'),
          cartes: <Widget>[
            for (final (int i, OffreRemplacement o) in trierRemplacements(
              preparations,
            ).indexed)
              _CarteUrgente(
                offre: o,
                maintenant: ref.watch(maintenantJourneeProvider)(),
                preparation: true,
                principale: ouvertes.isEmpty && i == 0,
                enCours: _enCours.contains(o.seanceId),
                sansReponse: _sansReponse.contains(o.seanceId),
                close: _preparationClose.contains(o.seanceId),
                attente: _attente[o.seanceId],
                // Sans port, ou preparation close : pas de bouton (jamais
                // grise), la phrase dit pourquoi.
                onPrendre:
                    portPret == null || _preparationClose.contains(o.seanceId)
                    ? null
                    : () => _pret(portPret, o),
              ),
          ],
        ),
      if (pretsMiens.isNotEmpty)
        _Section(
          titre: t.enseignant.remplacements.pretTitre,
          cartes: <Widget>[
            for (final OffreRemplacement o in trierRemplacements(pretsMiens))
              _CartePrise(
                offre: o,
                avantMoi: false,
                pastille: t.enseignant.remplacements.pretPastille,
                phrase: t.enseignant.remplacements.pretPhrase,
              ),
          ],
        ),
      if (vosRemplacements.isNotEmpty)
        _Section(
          titre: t.enseignant.remplacements.vosRemplacements,
          annonce:
              _derniereAcceptee != null &&
                  vosRemplacements.any(
                    (OffreRemplacement o) => o.seanceId == _derniereAcceptee,
                  )
              ? t.enseignant.remplacements.acceptee
              : null,
          cartes: <Widget>[
            for (final OffreRemplacement o in vosRemplacements)
              _carteConfirmee(
                o,
                // Un seul bouton plein (K-56) : l'offre ouverte ou la
                // preparation d'abord, sinon la porte de la plus proche.
                principale:
                    ouvertes.isEmpty &&
                    preparations.isEmpty &&
                    identical(o, vosRemplacements.first),
              ),
          ],
        ),
      if (prises.isNotEmpty || pretsCollegues.isNotEmpty)
        _Section(
          titre: t.enseignant.remplacements.prisTitre,
          cartes: <Widget>[
            for (final OffreRemplacement o in trierRemplacements(prises))
              _CartePrise(
                offre: o,
                avantMoi: _priseAvantMoi.contains(o.seanceId),
              ),
            for (final OffreRemplacement o in trierRemplacements(
              pretsCollegues,
            ))
              _CartePrise(
                offre: o,
                avantMoi: false,
                pastille: t.enseignant.remplacements.pretCollegue,
                phrase: _pretAvantMoi.contains(o.seanceId)
                    ? t.enseignant.remplacements.pretAvantVous
                    : null,
              ),
          ],
        ),
    ];
    return Column(
      key: const ValueKey<String>('remplacements-contenu'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (int i = 0; i < sections.length; i++) ...<Widget>[
          // Section vers section suivante, mobile : 24 (contrat A).
          if (i > 0) Ecart.vXxl,
          sections[i],
        ],
      ],
    );
  }
}

/// Une section : son titre, une annonce eventuelle, ses cartes detachees.
class _Section extends StatelessWidget {
  const _Section({required this.titre, required this.cartes, this.annonce});

  final String titre;
  final String? annonce;
  final List<Widget> cartes;

  @override
  Widget build(BuildContext context) {
    final String? texte = annonce;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        SectionHeader(titre: titre),
        Ecart.vSm,
        if (texte != null) ...<Widget>[
          Semantics(
            liveRegion: true,
            child: Text(
              texte,
              key: const ValueKey<String>('remplacements-acceptee'),
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
          Ecart.vLg,
        ],
        _CartesEnColonnes(cartes: cartes),
      ],
    );
  }
}

/// Les cartes d'une section : deux colonnes quand chacune garde 400 de large
/// au moins (texte agrandi compris), une seule sinon. Chaque rangee prend la
/// hauteur de sa carte la plus haute ; aucune hauteur fixe.
class _CartesEnColonnes extends StatelessWidget {
  const _CartesEnColonnes({required this.cartes, super.key});

  final List<Widget> cartes;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext contexte, BoxConstraints contraintes) {
      final double facteur = math.max(
        1,
        MediaQuery.textScalerOf(contexte).scale(1),
      );
      if (contraintes.maxWidth / facteur < 2 * 400 + AppSpacing.lg ||
          cartes.length < 2) {
        return PileCartes(children: cartes);
      }
      return PileCartes(
        children: <Widget>[
          for (int i = 0; i < cartes.length; i += 2)
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Expanded(child: cartes[i]),
                  Ecart.hLg,
                  Expanded(
                    child: i + 1 < cartes.length
                        ? cartes[i + 1]
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
        ],
      );
    },
  );
}

/// La carte d'alerte d'une offre ouverte.
class _CarteUrgente extends StatelessWidget {
  const _CarteUrgente({
    required this.offre,
    required this.maintenant,
    this.preparation = false,
    this.close = false,
    required this.principale,
    required this.enCours,
    required this.sansReponse,
    required this.onPrendre,
    this.attente,
    this.refus,
  });

  final OffreRemplacement offre;

  /// L'heure de l'ecran : un cours du jour se dit « aujourd'hui ».
  final DateTime maintenant;

  /// Le refus du serveur, en mots ; nul sinon.
  final String? refus;

  /// La fenetre de priorite court ; nulle sinon.
  final AttenteRemplacement? attente;

  /// Vrai pour une preparation (« Je suis prêt ») au lieu d'une offre ouverte
  /// (« Assurer ce remplacement »).
  final bool preparation;

  /// La preparation est close (reponse du serveur) : une phrase le dit.
  final bool close;

  /// Vrai pour la plus proche : son bouton est le seul plein de l'ecran.
  final bool principale;
  final bool enCours;
  final bool sansReponse;
  final VoidCallback? onPrendre;

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final AppColorPair paire = palette.washAlert;
    final VoidCallback? prendre = onPrendre;
    return AppCard(
      key: ValueKey<String>('remplacement-urgent-${offre.seanceId}'),
      surface: paire,
      contourFort: true,
      entete: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          IconTheme(
            data: IconThemeData(
              color: paire.onBackground,
              size: AppSpacing.xxl,
            ),
            child: ExcludeSemantics(child: Icon(AppIcons.remplacement.repos)),
          ),
          Ecart.hMd,
          Expanded(
            child: Semantics(
              header: true,
              child: TexteSansCoupure(
                preparation
                    ? titreRemplacementPreparation(offre.debut)
                    : titreRemplacementUrgent(
                        offre.debut,
                        maintenant: maintenant,
                      ),
                style: paire.applyTo(textes.titleMedium ?? const TextStyle()),
              ),
            ),
          ),
        ],
      ),
      actions: prendre == null
          ? null
          : ActionPrincipale(
              key: ValueKey<String>(
                preparation
                    ? 'remplacement-pret-${offre.seanceId}'
                    : 'remplacement-prendre-${offre.seanceId}',
              ),
              libelle: preparation
                  ? t.enseignant.remplacements.jeSuisPret
                  : t.enseignant.journee.remplacement.assurer,
              niveau: principale
                  ? NiveauAction.principale
                  : NiveauAction.secondaire,
              enCours: enCours,
              onPress: prendre,
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            preparation
                ? t.enseignant.remplacements.preparationPhrase
                : t.enseignant.remplacements.urgentPhrase,
            style: paire.applyTo(textes.bodyMedium ?? const TextStyle()),
          ),
          Ecart.vLg,
          PanneauOffreRemplacement(
            offre: offre,
            date: dateLisible(offre.debut),
            heureLocale: true,
          ),
          if (attente case final AttenteRemplacement a) ...<Widget>[
            Ecart.vLg,
            AttentePriorite(
              key: ValueKey<String>('remplacement-attente-${offre.seanceId}'),
              attente: a,
              style: paire.applyTo(textes.bodyMedium ?? const TextStyle()),
            ),
          ],
          if (refus case final String r) ...<Widget>[
            Ecart.vLg,
            Semantics(
              liveRegion: true,
              child: Text(
                r,
                key: ValueKey<String>('remplacement-refus-${offre.seanceId}'),
                style: paire.applyTo(textes.bodyMedium ?? const TextStyle()),
              ),
            ),
          ],
          if (sansReponse || close) ...<Widget>[
            Ecart.vLg,
            Semantics(
              liveRegion: true,
              child: Text(
                close
                    ? t.enseignant.remplacements.preparationClose
                    : t.enseignant.journee.absence.echec,
                key: ValueKey<String>(
                  'remplacement-sans-reponse-${offre.seanceId}',
                ),
                style: paire.applyTo(textes.bodyMedium ?? const TextStyle()),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Une offre qu'un collegue a prise : la pastille le dit, sans bouton.
class _CartePrise extends StatelessWidget {
  const _CartePrise({
    required this.offre,
    required this.avantMoi,
    this.pastille,
    this.phrase,
  });

  /// La pastille a la place de « Pris par un collègue ».
  final String? pastille;

  /// Une phrase sous le titre (pret retenu, collegue pret avant).
  final String? phrase;

  final OffreRemplacement offre;

  /// Vrai quand l'enseignant venait de l'accepter : la carte dit que rien
  /// n'a change pour lui.
  final bool avantMoi;

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    return AppCard(
      key: ValueKey<String>('remplacement-pris-${offre.seanceId}'),
      entete: OverflowBar(
        alignment: MainAxisAlignment.spaceBetween,
        overflowAlignment: OverflowBarAlignment.start,
        spacing: AppSpacing.sm,
        overflowSpacing: AppSpacing.sm,
        children: <Widget>[
          Semantics(
            header: true,
            child: TexteSansCoupure(
              offre.classeDistincte,
              style: textes.titleMedium ?? const TextStyle(),
            ),
          ),
          StatusPill(
            libelle: pastille ?? t.enseignant.remplacements.prisPastille,
            ton: TonEtat.neutre,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (avantMoi || phrase != null) ...<Widget>[
            Semantics(
              liveRegion: true,
              child: Text(
                phrase ?? t.enseignant.remplacements.prisAvantVous,
                key: ValueKey<String>(
                  'remplacement-pris-avant-vous-${offre.seanceId}',
                ),
                style: palette.inkStrong.applyTo(
                  textes.bodyMedium ?? const TextStyle(),
                ),
              ),
            ),
            Ecart.vLg,
          ],
          // Le nom est deja le titre de la carte.
          PanneauOffreRemplacement(
            offre: offre,
            date: dateLisible(offre.debut),
            avecClasse: false,
          ),
        ],
      ),
    );
  }
}

/// Pendant la fenetre de priorite, « Vous etes en tete, confirmation dans
/// quelques secondes », avec un compte a rebours vivant jusqu'a la fin dite par
/// le serveur.
class AttentePriorite extends StatefulWidget {
  /// Cree l'attente.
  const AttentePriorite({required this.attente, this.style, super.key});

  /// La fenetre en cours.
  final AttenteRemplacement attente;

  /// Le style du texte.
  final TextStyle? style;

  @override
  State<AttentePriorite> createState() => _EtatAttentePriorite();
}

class _EtatAttentePriorite extends State<AttentePriorite> {
  Timer? _seconde;

  @override
  void initState() {
    super.initState();
    _seconde = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _seconde?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final r = t.enseignant.remplacements;
    final int reste = widget.attente.fin
        .difference(DateTime.now())
        .inSeconds
        .clamp(0, 10);
    return Semantics(
      liveRegion: true,
      child: Text(
        '${widget.attente.enTete ? r.enTete : r.attente} '
        '${r.secondes(n: '$reste')}',
        style: widget.style,
      ),
    );
  }
}
