// - Une seule colonne, sans onglets (E13). Hors seance, la seule action est «
// Signaler un besoin » (E14) : ni Faire reciter, ni Appeler, ni Noter.
// - Aucune donnee privee des familles (E5) : la fiche ne lit que la projection
// pedagogique (`MembreSeance`, `ProjectionEleve`, R15). La photo de l'eleve est
// visible de son enseignant (K-44), initiales en repli.
// - Sous 840, une feuille (`AppBottomSheet`) ; a partir de 840, un panneau qui
// prend la place de la colonne des eleves de l'Espace Classe, jamais un
// troisieme panneau (contrat D). Echap ferme l'une et l'autre.
// - Envoi : quand la fiche connait la Classe, le signalement part par
// `portSignalementProvider` (`deposer_student_concern`, 0059, adaptateur pose
// dans main.dart) ; sans Classe ou sans serveur, il ne part nulle part et
// l'ecran le dit honnetement (K-28).

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/documents/service_papier.dart';
import '../../core/enseignant/modeles_enseignant.dart';
import '../../core/formulaires/motifs_proposes.dart';
import '../../core/i18n/elision.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/point_seance/port_point_seance.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/suivi/port_suivi_pedagogique.dart';
import '../../core/suivi/texte_programme.dart';
import '../../core/tc_groupe/libelles_tc_groupe.dart';
import '../../core/tc_horloge/mon_horloge.dart';
import '../../core/tc_outils/fonction_indisponible.dart';
import '../../core/tc_parcours/port_signalement.dart';
import '../../core/tc_parcours/student_concern.dart' show CategorieSignalement;
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/avatar_nom.dart';
import '../../core/widgets/groupe_reglages.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/selecteur_motif.dart';
import '../../core/widgets/zone_saisie.dart';
import '../exporter/exporter.dart';
import '../fiches_personnes/imprimer_fiches.dart' show pageFiche;
import '../fiches_personnes/lecture_fiches.dart';
import '../foyer/photo_eleve.dart';
import '../point_seance/cartes_cahier.dart' show phraseReponsePoint;
import '../point_seance/historique_seances.dart';
import '../protection_enfants/notice_securite_enfant.dart';
import 'etape_eleve.dart';
import 'observations_eleve.dart';
import 'preparation_seance.dart';

/// Ce que la fiche montre d'un eleve : sa projection pedagogique, et la Classe
/// d'ou elle est ouverte (preremplie dans le signalement, W-337).
@immutable
class EleveFiche {
  /// Cree la vue.
  const EleveFiche({
    required this.membre,
    required this.classe,
    this.projection,
    this.seanceId,
    this.groupeId,
  });

  /// La Classe (identifiant) : sans elle, le signalement ne peut pas partir.
  final String? groupeId;

  /// La seance d'ou part le signalement, si applicable : nulle hors seance.
  final String? seanceId;

  /// L'eleve, tel que la Classe le connait.
  final MembreSeance membre;

  /// Sa projection pedagogique, ou nul.
  final ProjectionEleve? projection;

  /// Le nom de la Classe.
  final String classe;

  /// Le prenom affiche (ou l'identifiant, quand la base l'a masque).
  String get prenom => membre.libelle;
}

/// Ouvre la fiche d'un eleve en feuille (`AppBottomSheet`). « Signaler un
/// besoin » ouvre ensuite sa propre feuille, au-dessus.
Future<void> ouvrirFicheEleve(BuildContext context, EleveFiche eleve) {
  return AppBottomSheet.ouvrir<void>(
    context,
    // Le nom humain comme titre, pas « Fiche de ».
    titre: eleve.prenom,
    constructeur: (BuildContext contexte) => FicheEleveEnseignant(
      eleve: eleve,
      onSignaler: () => ouvrirSignalement(contexte, eleve),
    ),
  );
}

/// Ouvre « Signaler un besoin » pour un eleve.
Future<void> ouvrirSignalement(BuildContext context, EleveFiche eleve) {
  return AppBottomSheet.ouvrir<void>(
    context,
    titre: t.enseignant.signalement.titre,
    constructeur: (BuildContext _) =>
        SignalerBesoin(eleve: eleve, envoi: envoiSignalement(context, eleve)),
  );
}

/// La capacite de signaler un besoin : la Classe est connue et le
/// signalement a un serveur. Seule source de la regle, pour la fiche de
/// l'eleve et pour la salle (un widget lit une capacite, jamais un role) ; le
/// serveur reste seul juge du droit (`deposer_student_concern`).
bool signalementDisponible(PortSignalement port, String? groupeId) =>
    groupeId != null && port is! PortIndisponible;

/// L'envoi reel d'un signalement, ou `null` quand il ne peut pas aboutir :
/// Classe inconnue, ou signalement indisponible (aucun serveur). Les
/// identifiants d'enseignant et d'eleve sont resolus par le serveur depuis la
/// session et l'identifiant immuable de l'eleve.
Future<void> Function(SignalementBesoin)? envoiSignalement(
  BuildContext context,
  EleveFiche eleve,
) {
  final String? groupeId = eleve.groupeId;
  final PortSignalement port = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(portSignalementProvider);
  if (groupeId == null || !signalementDisponible(port, groupeId)) {
    return null;
  }
  return (SignalementBesoin s) async {
    final String resume = s.resumePartageable.trim();
    await port.signaler(
      categorie: CategorieSignalement.values.byName(s.categorie.name),
      groupeId: groupeId,
      sessionId: s.seanceId,
      academyId: eleve.membre.identifiantImmuable,
      internalDetails: s.detailsInternes,
      familySummary: resume.isEmpty ? null : resume,
    );
  };
}

/// La fiche d'un eleve hors seance, une seule colonne.
class FicheEleveEnseignant extends StatelessWidget {
  /// Cree la fiche.
  const FicheEleveEnseignant({
    required this.eleve,
    required this.onSignaler,
    super.key,
  });

  /// L'eleve.
  final EleveFiche eleve;

  /// Ce que fait « Signaler un besoin ».
  final VoidCallback onSignaler;

  /// La cle de l'action « Signaler un besoin ».
  static const Key signalerKey = ValueKey<String>('fiche-eleve-signaler');

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final MembreSeance membre = eleve.membre;
    final ProjectionEleve? p = eleve.projection;
    // Une ligne n'existe que si quelqu'un a ecrit quelque chose (directeur,
    // 26/12/2026) : l'ancien cahier ne remplit plus le niveau, l'objectif ni la
    // presence, et l'historique dessous dit le reste. La lecture du serveur
    // (`groupe_roster_enseignant`) en echec se dit : « Non disponible ».
    final String? enPanne = p?.lectureEchouee ?? false
        ? t.compte.nonDisponible
        : null;
    String? texte(String? v) {
      final String propre = v?.trim() ?? '';
      return propre.isEmpty ? null : propre;
    }

    final String? page = texte(p?.pageReprise);
    final String? travail = page == null
        ? enPanne
        : t.enseignant.eleve.travailReprise(page: page.toLowerCase());
    final String? aPreparer = texte(p?.travailAPreparer) ?? enPanne;
    final String? niveau = texte(membre.niveau);
    final String? objectif = texte(p?.objectif);
    final String? presence = texte(p?.presenceRecente);
    final String? dernierPoint = p?.dernierPoint?.trim();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        // Couple avatar + texte du composant partage. Le prenom est deja le
        // titre : seul l'identifiant Academie accompagne la photo, centre
        // verticalement sur le cercle.
        AvatarNom.enLigne(
          prenom: eleve.prenom,
          nom: t.enseignant.eleve.identifiant(id: membre.identifiantImmuable),
          diametre: AppAvatar.grand,
          ecart: AppSpacing.lg,
          styleNom: palette.inkMuted.applyTo(
            textes.bodyMedium ?? const TextStyle(),
          ),
          avatar: Semantics(
            image: true,
            label: t.enseignant.eleve.photo(dePrenom: deDevant(eleve.prenom)),
            child: ExcludeSemantics(
              child: PhotoEleve(
                prenom: eleve.prenom,
                cleAvatar: p?.cleAvatar,
                personneId: eleve.membre.studentId,
                diametre: AppAvatar.grand,
              ),
            ),
          ),
        ),
        if (eleve.groupeId case final String groupeId
            when eleve.seanceId == null) ...<Widget>[
          Ecart.vMd,
          _PapierNouvelEleve(eleve: eleve, groupeId: groupeId),
        ],
        // La fiche se lit dans l'ordre des questions du suivi. Chaque donnee
        // garde sa ligne ; « Comment on le mesure » et « A quelle vitesse »
        // n'ont encore ni donnee ni ecran cote serveur : rien n'est invente a
        // leur place.
        Ecart.vXl,
        SectionHeader(titre: t.enseignant.eleve.ouIlEnEst),
        Ecart.vSm,
        _CarteQuestion(
          lignes: <LigneRubrique>[
            if (niveau != null)
              LigneRubrique(
                icone: AppIcons.suivi,
                libelle: t.enseignant.eleve.niveau,
                legende: niveau,
              ),
            if (travail != null)
              LigneRubrique(
                icone: AppIcons.livreOuvert,
                libelle: t.enseignant.eleve.travail,
                legende: travail,
              ),
            // Le travail donne encore a faire, sous le libelle existant «
            // Travail a preparer » (aucun mot nouveau).
            if (aPreparer != null)
              LigneRubrique(
                icone: AppIcons.cahier,
                libelle: t.admin.groupes.cahiers.rubriqueTravail,
                legende: aPreparer,
              ),
            // La projection n'a pas de date de derniere seance (EN-RC) : le
            // dernier point travaille garde son propre intitule.
            if (dernierPoint != null && dernierPoint.isNotEmpty)
              LigneRubrique(
                icone: AppIcons.historique,
                libelle: t.enseignant.ficheGroupe.dernierPoint(
                  texte: dernierPoint,
                ),
              ),
          ],
          // L'etape du programme, sa liste d'objectifs et la date a laquelle
          // elle doit etre finie, lues au serveur pour la Classe. Elle rejoint
          // la carte.
          suite: (List<LigneRubrique> avant) => eleve.groupeId == null
              ? GroupeReglages(lignes: avant)
              : BlocEtapeEleve(
                  groupeId: eleve.groupeId!,
                  studentId: membre.studentId,
                  lignesAvant: avant,
                ),
        ),
        Ecart.vXl,
        SectionHeader(titre: t.enseignant.eleve.ouIlVa),
        Ecart.vSm,
        // Ce que le dernier cahier a note pour cet eleve (points a renforcer,
        // pret pour le petit bilan), dans la meme carte que l'objectif.
        _CarteQuestion(
          lignes: <LigneRubrique>[
            if (objectif != null)
              LigneRubrique(
                icone: AppIcons.marqueur,
                libelle: t.enseignant.eleve.objectif,
                legende: objectif,
              ),
          ],
          suite: (List<LigneRubrique> avant) => eleve.groupeId == null
              ? GroupeReglages(lignes: avant)
              : BlocObservationsEleve(
                  groupeId: eleve.groupeId!,
                  studentId: membre.studentId,
                  lignesAvant: avant,
                ),
        ),
        // L'historique des seances, ecrit par le systeme a partir des points de
        // fin de seance. Son ecart n'existe que s'il rend quelque chose (pas de
        // vide quand il n'y a rien).
        if (eleve.groupeId != null)
          BlocHistoriqueSeances(
            eleveId: membre.studentId,
            ecartAvant: Ecart.vXl,
            ecartApres: const SizedBox.shrink(),
          ),
        if (presence != null) ...<Widget>[
          Ecart.vXl,
          GroupeReglages(
            lignes: <LigneRubrique>[
              LigneRubrique(
                icone: AppIcons.journee,
                libelle: t.enseignant.eleve.presence,
                legende: presence,
              ),
            ],
          ),
        ],
        Ecart.vXl,
        SectionHeader(titre: t.enseignant.eleve.agir),
        Ecart.vSm,
        Text(
          t.enseignant.eleve.signalerAide,
          style: palette.inkMuted.applyTo(
            textes.bodyMedium ?? const TextStyle(),
          ),
        ),
        Ecart.vSm,
        // Hors seance, la seule action (E14) ; secondaire : rien n'est urgent.
        ActionPrincipale(
          key: signalerKey,
          libelle: t.enseignant.eleve.signaler,
          niveau: NiveauAction.secondaire,
          onPress: onSignaler,
        ),
      ],
    );
  }
}

/// Une carte de la fiche : les lignes que la fiche connait, puis celles que
/// lit un bloc du serveur ([suite]), dans UNE seule carte a filets (K-55 :
/// des contenus lies ne font pas des cartes empilees).
class _CarteQuestion extends StatelessWidget {
  const _CarteQuestion({required this.lignes, required this.suite});

  final List<LigneRubrique> lignes;
  final Widget Function(List<LigneRubrique> avant) suite;

  @override
  Widget build(BuildContext context) => suite(lignes);
}

/// L'etape du programme d'un eleve, lue au serveur. Pendant la lecture, rien ne
/// s'affiche ; une lecture en echec ou sans etape publiee le dit en une ligne,
/// jamais une etape supposee.
class BlocEtapeEleve extends ConsumerWidget {
  /// Cree le bloc.
  const BlocEtapeEleve({
    required this.groupeId,
    required this.studentId,
    super.key,
    this.lignesAvant = const <LigneRubrique>[],
  });

  /// Les lignes de la fiche qui precedent l'etape dans la meme carte.
  final List<LigneRubrique> lignesAvant;

  /// La Classe d'ou la fiche est ouverte.
  final String groupeId;

  /// L'eleve.
  final String studentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<Map<String, EtapeEleve>> etapes = ref.watch(
      etapesElevesClasseProvider(groupeId),
    );
    if (etapes.isLoading && !etapes.hasValue) {
      return lignesAvant.isEmpty
          ? const SizedBox.shrink()
          : GroupeReglages(lignes: lignesAvant);
    }
    final EtapeEleve? etape = etapes.hasValue ? etapes.value![studentId] : null;
    if (etape == null) {
      // Un eleve qui a declare savoir lire n'a pas d'etape supposee ; la
      // lecture unique le dit (« en attente de l'entretien de lecture »), la
      // meme reponse que chez l'eleve. Une lecture en echec (fonction absente,
      // reseau) est un etat d'erreur honnete (« non renseigne »), jamais « pas
      // encore d'etape publiee ».
      final AsyncValue<SuiviPedagogique?> lecture =
          etapes.hasError || ref.watch(portSuiviPedagogiqueProvider) == null
          ? const AsyncValue<SuiviPedagogique?>.data(null)
          : ref.watch(suiviPedagogiqueProvider(studentId));
      if (lecture.isLoading && !lecture.hasValue && !lecture.hasError) {
        return lignesAvant.isEmpty
            ? const SizedBox.shrink()
            : GroupeReglages(lignes: lignesAvant);
      }
      final bool lectureEnEchec = lecture.hasError && !lecture.hasValue;
      final bool attente = lecture.value?.enAttenteEntretien ?? false;
      return GroupeReglages(
        lignes: <LigneRubrique>[
          ...lignesAvant,
          LigneRubrique(
            icone: AppIcons.coran,
            libelle: t.enseignant.eleve.etape,
            legende: etapes.hasError || lectureEnEchec
                ? t.enseignant.eleve.nonRenseigne
                : (attente
                      ? t.enseignant.eleve.etapeAttenteEntretien
                      : t.enseignant.eleve.etapeNonPubliee),
          ),
        ],
      );
    }
    final DateTime? date = etape.dateLimite;
    final int? limite = etape.dateLimiteSemaines;
    final String? aFinir = date != null
        ? LibellesGroupe.insecable(
            t.enseignant.eleve.aFinirAvantDate(
              numero: '${date.day}',
              mois: t.commun.dates.mois[date.month - 1],
              annee: '${date.year}',
              prevue: '${etape.dureePrevueSemaines ?? limite ?? ''}',
            ),
          )
        : (limite != null
              ? LibellesGroupe.insecable(
                  t.enseignant.eleve.aFinirEnSemaines(limite: '$limite'),
                )
              : null);
    return GroupeReglages(
      key: const ValueKey<String>('fiche-eleve-etape'),
      lignes: <LigneRubrique>[
        ...lignesAvant,
        LigneRubrique(
          icone: AppIcons.coran,
          libelle: t.enseignant.eleve.etape,
          legende: texteProgramme(etape.nom),
        ),
        if (etape.objectifs.isNotEmpty)
          LigneRubrique(
            icone: AppIcons.marqueur,
            libelle: t.enseignant.eleve.objectifsEtape,
            legende: etape.objectifs.map(texteProgramme).join('\n'),
          ),
        if (aFinir != null)
          LigneRubrique(
            icone: AppIcons.journee,
            libelle: t.enseignant.eleve.aFinirAvant,
            legende: aFinir,
          ),
      ],
    );
  }
}

/// Ce que le dernier point de fin de seance dit a renforcer, ou l'ancien cahier
/// s'il est plus recent (le meme « A renforcer » que l'historique, dessous) :
/// les objectifs de l'etape a
/// renforcer et « Pret pour le petit bilan », avec la date de la seance.
/// Pendant la lecture, rien ne s'affiche, comme l'etape ; une lecture en echec
/// le dit comme une panne (jamais « rien a renforcer »), et la ligne relit au
/// toucher.
class BlocObservationsEleve extends ConsumerWidget {
  /// Cree le bloc.
  const BlocObservationsEleve({
    required this.groupeId,
    required this.studentId,
    super.key,
    this.lignesAvant = const <LigneRubrique>[],
  });

  /// Les lignes de la fiche qui precedent les observations dans la meme carte.
  final List<LigneRubrique> lignesAvant;

  /// La Classe d'ou la fiche est ouverte.
  final String groupeId;

  /// L'eleve.
  final String studentId;

  /// La cle du bloc quand des observations sont lues.
  static const Key contenuKey = ValueKey<String>('fiche-eleve-observations');

  /// La cle de la ligne d'echec.
  static const Key echecKey = ValueKey<String>(
    'fiche-eleve-observations-echec',
  );

  /// La cle de la ligne vide.
  static const Key videKey = ValueKey<String>('fiche-eleve-observations-vide');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<Map<String, ObservationsEleve>> lues = ref.watch(
      observationsClasseProvider(groupeId),
    );
    final AsyncValue<HistoriqueSeances?> histo = ref.watch(
      historiqueSeancesProvider(studentId),
    );
    if ((lues.isLoading && !lues.hasValue && !lues.hasError) ||
        (histo.isLoading && !histo.hasValue && !histo.hasError)) {
      return lignesAvant.isEmpty
          ? const SizedBox.shrink()
          : GroupeReglages(lignes: lignesAvant);
    }
    if ((lues.hasError && !lues.hasValue) ||
        (histo.hasError && !histo.hasValue)) {
      return GroupeReglages(
        key: echecKey,
        lignes: <LigneRubrique>[
          ...lignesAvant,
          LigneRubrique(
            icone: AppIcons.marqueur,
            libelle: t.cahierC3.renforcerTitre,
            legende: t.enseignant.eleve.renforcerIllisible,
            onPress: () => ref
              ..invalidate(observationsClasseProvider(groupeId))
              ..invalidate(historiqueSeancesProvider(studentId)),
          ),
        ],
      );
    }
    final ObservationsEleve? o = lues.value?[studentId];
    // Le plus recent des deux dit ou en est l'eleve.
    final SeancePassee? point = switch (histo.value?.derniereReponse) {
      final SeancePassee p when o == null || !p.debut.isBefore(o.notees) => p,
      _ => null,
    };
    final bool pointARenforcer = point?.reponse == ReponsePoint.aRenforcer;
    if (point == null
        ? o == null
        : !pointARenforcer && !(o?.pretBilan ?? false)) {
      return GroupeReglages(
        key: videKey,
        lignes: <LigneRubrique>[
          ...lignesAvant,
          LigneRubrique(
            icone: AppIcons.marqueur,
            libelle: t.cahierC3.renforcerTitre,
            legende: t.enseignant.eleve.renforcerAucun,
          ),
        ],
      );
    }
    final DateTime d = point?.debut ?? o!.notees;
    final String notees = LibellesGroupe.insecable(
      t.enseignant.eleve.renforcerNotees(
        numero: '${d.day}',
        mois: t.commun.dates.mois[d.month - 1],
        annee: '${d.year}',
      ),
    );
    return GroupeReglages(
      key: contenuKey,
      lignes: <LigneRubrique>[
        ...lignesAvant,
        LigneRubrique(
          icone: AppIcons.marqueur,
          libelle: t.cahierC3.renforcerTitre,
          legende: <String>[
            if (point != null)
              pointARenforcer
                  ? phraseReponsePoint(ReponsePoint.aRenforcer, point.remarques)
                  : t.enseignant.eleve.renforcerAucun
            else if (o!.aRenforcer.isEmpty)
              t.enseignant.eleve.renforcerAucun
            else
              ...o.aRenforcer,
            notees,
          ].join('\n'),
        ),
        if (o?.pretBilan ?? false)
          LigneRubrique(
            icone: AppIcons.suivi,
            libelle: t.cahierC3.pretBilan,
            legende: t.cahierC3.pretBilanDetail,
          ),
      ],
    );
  }
}

/// Le panneau de la fiche sur bureau : il prend la place de la colonne des
/// eleves (contrat D), avec un retour « Eleves » au bord de debut. Echap le
/// ferme ; l'Espace Classe rend alors le focus a la ligne de l'eleve.
class PanneauFicheEleve extends StatelessWidget {
  /// Cree le panneau.
  const PanneauFicheEleve({
    required this.eleve,
    required this.onFermer,
    super.key,
  });

  /// L'eleve.
  final EleveFiche eleve;

  /// Rend la colonne des eleves.
  final VoidCallback onFermer;

  /// La cle du retour « Eleves ».
  static const Key retourKey = ValueKey<String>('fiche-eleve-retour');

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.escape): onFermer,
      },
      child: FocusScope(
        autofocus: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: IntrinsicWidth(
                child: ActionPrincipale(
                  key: retourKey,
                  libelle: t.enseignant.eleve.retour,
                  niveau: NiveauAction.tertiaire,
                  pleineLargeur: false,
                  autofocus: true,
                  onPress: onFermer,
                ),
              ),
            ),
            Ecart.vSm,
            Semantics(
              header: true,
              child: Text(
                eleve.prenom,
                style: palette.inkStrong.applyTo(
                  textes.headlineSmall ?? const TextStyle(),
                ),
              ),
            ),
            Ecart.vLg,
            FicheEleveEnseignant(
              eleve: eleve,
              onSignaler: () => ouvrirSignalement(context, eleve),
            ),
          ],
        ),
      ),
    );
  }
}

/// Les categories reellement supportees.
enum CategorieBesoin {
  /// Probleme pedagogique.
  pedagogique,

  /// Presence.
  presence,

  /// Technique.
  technique,

  /// Changement.
  changement,

  /// Securite d'un enfant : prioritaire, lu par la direction seulement, sans
  /// message pour la famille.
  securiteEnfant,

  /// Autre : un detail est alors demande.
  autre;

  /// L'icone de la ligne.
  AppIcon get icone => switch (this) {
    pedagogique => AppIcons.lecon,
    presence => AppIcons.journee,
    technique => AppIcons.reseau,
    changement => AppIcons.reaffectation,
    securiteEnfant => AppIcons.reserve,
    autre => AppIcons.autreChoix,
  };

  /// Le libelle lisible.
  String get libelle => switch (this) {
    pedagogique => t.enseignant.signalement.categories.pedagogique,
    presence => t.enseignant.signalement.categories.presence,
    technique => t.enseignant.signalement.categories.technique,
    changement => t.enseignant.signalement.categories.changement,
    securiteEnfant => t.protectionEnfants.categorie,
    autre => t.enseignant.signalement.categories.autre,
  };
}

/// Un signalement pret a partir.
@immutable
class SignalementBesoin {
  /// Cree le signalement.
  const SignalementBesoin({
    required this.studentId,
    required this.categorie,
    required this.detailsInternes,
    required this.resumePartageable,
    required this.classe,
    required this.horodatage,
    this.seanceId,
  });

  /// L'eleve, prerempli.
  final String studentId;

  /// La Classe, preremplie.
  final String classe;

  /// La seance, si applicable.
  final String? seanceId;

  /// L'horodatage de l'envoi.
  final DateTime horodatage;

  /// La categorie.
  final CategorieBesoin categorie;

  /// Les details internes : jamais envoyes a la famille.
  final String detailsInternes;

  /// Le resume partageable.
  final String resumePartageable;
}

/// Sans [envoi] (demonstration, aucun serveur branche : K-28), la confirmation
/// dit que **rien n'a ete envoye** ; avec [envoi], elle dit que le signalement
/// est transmis, et seulement une fois le serveur d'accord (sinon l'erreur et «
/// Reessayer »).
class SignalerBesoin extends StatefulWidget {
  /// Cree le formulaire.
  const SignalerBesoin({required this.eleve, super.key, this.envoi});

  /// L'eleve, prerempli.
  final EleveFiche eleve;

  /// L'envoi reel, absent tant que le serveur n'est pas branche.
  final Future<void> Function(SignalementBesoin signalement)? envoi;

  /// La cle du bouton d'envoi.
  static const Key envoyerKey = ValueKey<String>('signalement-envoyer');

  /// La cle du champ « Details internes ».
  static const Key detailsKey = ValueKey<String>('signalement-details');

  /// La cle du champ « Resume partageable ».
  static const Key resumeKey = ValueKey<String>('signalement-resume');

  /// La cle de la confirmation.
  static const Key confirmationKey = ValueKey<String>('signalement-confirme');

  /// La cle de la phrase d'echec (ou d'absence de reseau).
  static const Key echecKey = ValueKey<String>('signalement-echec');

  @override
  State<SignalerBesoin> createState() => _SignalerBesoinState();
}

class _SignalerBesoinState extends State<SignalerBesoin> {
  final TextEditingController _details = TextEditingController();
  final TextEditingController _resume = TextEditingController();
  final FocusNode _focusDetails = FocusNode();
  CategorieBesoin? _categorie;
  String? _erreurCategorie;
  String? _erreurDetails;
  bool _enCours = false;
  bool _termine = false;
  bool _echec = false;

  /// Vrai quand l'envoi n'est pas parti faute de reseau.
  bool _horsLigne = false;

  /// L'ecoute de l'etat du reseau, tenue tant que la feuille est ouverte :
  /// sans elle, l'etat ne serait pas encore lu au moment d'envoyer.
  ProviderSubscription<AsyncValue<bool>>? _reseau;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reseau ??= ProviderScope.containerOf(
      context,
      listen: false,
    ).listen<AsyncValue<bool>>(horsLigneProvider, (_, _) {});
  }

  @override
  void initState() {
    super.initState();
    // Validation a la sortie du champ, jamais pendant la frappe.
    _focusDetails.addListener(() {
      if (!_focusDetails.hasFocus) setState(_validerDetails);
    });
  }

  @override
  void dispose() {
    _reseau?.close();
    _details.dispose();
    _resume.dispose();
    _focusDetails.dispose();
    super.dispose();
  }

  /// Les phrases-types du resume pour une categorie (L7).
  static List<String> _phrasesTypes(CategorieBesoin? c) =>
      c == null ? const <String>[] : MotifsProposes.signalement(c.name);

  /// Change de categorie. Une phrase-type de l'ancienne categorie ne vaut
  /// plus : elle s'efface ; un texte ecrit a la main reste.
  void _changerCategorie(CategorieBesoin? c) {
    if (_phrasesTypes(_categorie).contains(_resume.text)) {
      _resume.clear();
    }
    _categorie = c;
  }

  void _validerDetails() {
    _erreurDetails =
        _categorie == CategorieBesoin.autre && _details.text.trim().isEmpty
        ? t.enseignant.signalement.detailsRequis
        : null;
  }

  Future<void> _envoyer() async {
    setState(() {
      _erreurCategorie = _categorie == null
          ? t.enseignant.signalement.choisirCategorie
          : null;
      _validerDetails();
    });
    final CategorieBesoin? categorie = _categorie;
    if (categorie == null || _erreurDetails != null) return;
    final Future<void> Function(SignalementBesoin)? envoi = widget.envoi;
    if (envoi != null) {
      // Sans reseau, rien ne part : la feuille le dit, les champs restent.
      final bool horsLigne = _reseau?.read().value ?? false;
      if (horsLigne) {
        setState(() {
          _echec = true;
          _horsLigne = true;
        });
        return;
      }
      setState(() {
        _enCours = true;
        _echec = false;
        _horsLigne = false;
      });
      try {
        await envoi(
          SignalementBesoin(
            studentId: widget.eleve.membre.studentId,
            categorie: categorie,
            detailsInternes: _details.text.trim(),
            // La securite d'un enfant n'a jamais de resume pour la famille.
            resumePartageable: categorie == CategorieBesoin.securiteEnfant
                ? ''
                : _resume.text.trim(),
            classe: widget.eleve.classe,
            seanceId: widget.eleve.seanceId,
            horodatage: DateTime.now(),
          ),
        );
      } on Object {
        // Jamais de faux succes : les champs restent saisis, la feuille reste
        // ouverte, « Reessayer » relance l'envoi.
        if (mounted) {
          setState(() {
            _enCours = false;
            _echec = true;
          });
        }
        return;
      }
    }
    if (mounted) {
      setState(() {
        _enCours = false;
        _termine = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final TextStyle doux = palette.inkMuted.applyTo(
      textes.bodyMedium ?? const TextStyle(),
    );
    final TextStyle erreur = palette.inkAlert.applyTo(
      textes.bodyMedium ?? const TextStyle(),
    );

    if (_termine) {
      // Succes honnete : en demonstration (aucun [envoi]), on ne pretend jamais
      // qu'un envoi reel a eu lieu ; apres un envoi reel accepte par le
      // serveur, on dit qu'il est transmis.
      final bool reel = widget.envoi != null;
      return Semantics(
        key: SignalerBesoin.confirmationKey,
        liveRegion: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              reel
                  ? t.tc.parcours.signalement.envoye
                  : t.enseignant.signalement.demoSucces,
              style: palette.inkStrong.applyTo(
                textes.titleMedium ?? const TextStyle(),
              ),
            ),
            if (!reel) ...<Widget>[
              Ecart.vSm,
              Text(t.enseignant.signalement.demoSuccesDetail, style: doux),
            ],
            Ecart.vXl,
            ActionPrincipale(
              libelle: t.enseignant.signalement.fermer,
              niveau: NiveauAction.secondaire,
              onPress: () => Navigator.of(context).maybePop(),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        // Eleve et Classe preremplis depuis la fiche (W-337) : rien a
        // recopier.
        Text(
          t.enseignant.signalement.contexte(
            prenom: widget.eleve.prenom,
            classe: widget.eleve.classe,
          ),
          style: doux,
        ),
        Ecart.vLg,
        Semantics(
          header: true,
          child: Text(
            t.enseignant.signalement.categorieTitre,
            style: palette.inkStrong.applyTo(
              textes.titleMedium ?? const TextStyle(),
            ),
          ),
        ),
        Ecart.vSm,
        // Un choix unique en liste, toutes les options visibles (UX_REVIEW_04
        // n° 13 b) : jamais un menu deroulant cache. Une liste groupee
        // compacte, une ligne a radio par categorie, comme le choix du theme du
        // Compte.
        RadioGroup<CategorieBesoin>(
          groupValue: _categorie,
          onChanged: (CategorieBesoin? c) => setState(() {
            _changerCategorie(c);
            _erreurCategorie = null;
            if (_erreurDetails != null) _validerDetails();
          }),
          child: GroupeReglages(
            lignes: <LigneRubrique>[
              for (final CategorieBesoin c in CategorieBesoin.values)
                // Toute la ligne choisit (contrat B, cibles larges) : la
                // radio est une marque, hors de l'ordre Tab, pour ne pas
                // faire un second arret.
                LigneRubrique(
                  libelle: c.libelle,
                  icone: c.icone,
                  marque: ExcludeFocus(child: Radio<CategorieBesoin>(value: c)),
                  onPress: () => setState(() {
                    _changerCategorie(c);
                    _erreurCategorie = null;
                    if (_erreurDetails != null) _validerDetails();
                  }),
                ),
            ],
          ),
        ),
        if (_erreurCategorie != null) ...<Widget>[
          Ecart.vSm,
          Semantics(
            liveRegion: true,
            child: Text(_erreurCategorie!, style: erreur),
          ),
        ],
        Ecart.vXl,
        ZoneSaisie(
          cleChamp: SignalerBesoin.detailsKey,
          controleur: _details,
          noeud: _focusDetails,
          libelle: t.enseignant.signalement.details,
          explication: t.enseignant.signalement.detailsAide,
          erreur: _erreurDetails,
          minLignes: 2,
          maxLignes: 5,
          onChanged: (String _) {
            // L'erreur se retire des la correction.
            if (_erreurDetails != null) setState(_validerDetails);
          },
        ),
        Ecart.vLg,
        if (_categorie == CategorieBesoin.securiteEnfant)
          const NoticeSecuriteEnfant()
        else ...<Widget>[
          // Une phrase-type par categorie, « Autre » pour l'ecrire.
          Text(
            t.enseignant.signalement.resume,
            style: palette.inkStrong.applyTo(
              textes.titleSmall ?? const TextStyle(),
            ),
          ),
          Ecart.vXs,
          Text(t.enseignant.signalement.resumeAide, style: doux),
          Ecart.vSm,
          SelecteurMotif(
            motifs: _phrasesTypes(_categorie),
            controleur: _resume,
            libelleChamp: t.choix.autreInvite,
            lignesMin: 2,
            lignesMax: 4,
            cleChampLibre: SignalerBesoin.resumeKey,
          ),
          Ecart.vLg,
          Text(t.enseignant.signalement.notice, style: doux),
        ],
        if (_echec) ...<Widget>[
          Ecart.vLg,
          // Meme phrase que le signalement du parcours (tc.parcours).
          Semantics(
            liveRegion: true,
            child: Text(
              _horsLigne
                  ? t.tc.parcours.signalement.horsLigne
                  : t.tc.parcours.signalement.echec,
              key: SignalerBesoin.echecKey,
              style: erreur,
            ),
          ),
        ],
        Ecart.vLg,
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: ActionPrincipale(
            key: SignalerBesoin.envoyerKey,
            libelle: _echec
                ? t.commun.reessayer
                : t.enseignant.signalement.envoyer,
            pleineLargeur: false,
            enCours: _enCours,
            onPress: _enCours ? null : _envoyer,
          ),
        ),
      ],
    );
  }
}

/// « Exporter » : la fiche « Votre nouvel eleve » de cet enseignant.
class _PapierNouvelEleve extends ConsumerWidget {
  const _PapierNouvelEleve({required this.eleve, required this.groupeId});

  final EleveFiche eleve;
  final String groupeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: BoutonExporter.papiers(
      papiers: <PapierPret>[
        PapierPret(
          cle: 'nouvel-eleve',
          nom: (Traductions l) => l.exporter.papier.nouvelEleve,
          service: ServicePapier.planification,
          preparer: () async {
            final DateTime m = DateTime.now();
            if (fuseauChezMoi(m) == null) {
              throw PapierImpossible(() => t.exporter.villeInconnue);
            }
            final FicheLue f = await lireVotreNouvelEleveEnseignant(
              ref,
              eleveId: eleve.membre.studentId,
              prenom: eleve.prenom,
              groupeId: groupeId,
              classe: eleve.classe,
              niveau: eleve.membre.niveau,
              reprise: eleve.projection?.pageReprise,
              aPreparer: eleve.projection?.travailAPreparer,
              maintenant: m,
            );
            return <Widget Function()>[
              () => pageFiche(f(), date: m, signataire: null),
            ];
          },
        ),
      ],
    ),
  );
}
