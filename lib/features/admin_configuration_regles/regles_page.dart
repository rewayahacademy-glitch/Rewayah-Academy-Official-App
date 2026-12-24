import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/admin/admin_domaine.dart';
import '../../core/admin/config_edition.dart';
import '../../core/admin/service_configuration.dart';
import '../../core/admin/whatsapp_direction.dart';
import '../../core/capacites/port_politique_revue_kyc.dart';
import '../../core/finance/format_montant.dart';
import '../../core/finance/montant.dart';
import '../../core/fraicheur/avis_ephemere.dart';
import '../../core/gestion_eleves/reponse_geste.dart';
import '../../core/i18n/dates_appareil.dart';
import '../../core/i18n/isolat_bidi.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/magasin/version_magasin.dart';
import '../../core/tc_groupe/libelles_tc_groupe.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/carte_lignes.dart';
import '../../core/widgets/champ_etiquete.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/sous_navigation_domaine.dart';
import '../admin_admissions/ligne_whatsapp_direction.dart'
    show nomModeleWhatsapp;
import '../admin_personnes/dossier/feuille_confirmation.dart'
    show messageDeRefus;
import '../priere_serveur/regles_priere.dart';
import 'regles_versements.dart';

/// **Le defaut de plateforme, jamais l'exception d'un profil.** Quatre de ces
/// dix cles (`session_duration_minutes`, `session_paid_minimum_minutes`,
/// `break_minutes_between_sessions`, `max_students_per_teacher`) ont deja une
/// surcharge par profil sous Operations > Regles individuelles. Cet ecran n'y
/// touche pas : il edite la valeur qui s'applique quand aucune surcharge
/// n'existe -- deux natures, deux routes canoniques, jamais le meme reglage aux
/// deux endroits.
class ReglesPage extends ConsumerWidget {
  /// Cree l'ecran des regles.
  const ReglesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AsyncValue<List<ValeurConfig>> valeurs = ref.watch(
      valeursReglesProvider,
    );

    return PageShell(
      titre: t.admin.regles.titre,
      entete: SousNavigationDomaine(
        onglets: ongletsConfiguration(
          politiqueRevueKyc: ref.watch(peutReglerPolitiqueKycProvider),
        ),
        indexActif: 0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(t.admin.regles.intro, style: textes.bodyMedium),
          Ecart.vXl,
          switch (valeurs) {
            AsyncValue<List<ValeurConfig>>(hasValue: true) => _Corps(
              valeurs: valeurs.requireValue,
              onEcrit: () => ref.invalidate(valeursReglesProvider),
            ),
            AsyncValue<List<ValeurConfig>>(hasError: true) => EmptyState(
              message: t.admin.regles.erreur,
              icone: AppIcons.avertissement,
              libelleAction: t.commun.reessayer,
              onAction: () => ref.invalidate(valeursReglesProvider),
            ),
            _ => const Skeleton.liste(lignes: 5),
          },
          // Les modeles WhatsApp, en fin de page (rien d'existant ne se
          // deplace).
          const SectionModelesWhatsapp(),
        ],
      ),
    );
  }
}

typedef _ChampRegle = ({
  String titre,
  String description,
  String cle,
  String Function(int n) affichage,
});

/// Une valeur de regle en minutes, affichee seule : « 45 min », insecable et
/// ancree en interface de droite a gauche.
String uniteMinutesRegle(int n) =>
    LibellesGroupe.valeurSeule(t.admin.regles.uniteMinutes(n: '$n'));

// Le « Seuil d'absence » (`absence_threshold_minutes`) n'est lu par aucune
// fonction du serveur : sa ligne est retiree (la valeur reste en base, rien
// n'est efface).
List<_ChampRegle> _champs() => <_ChampRegle>[
  (
    titre: t.admin.regles.dureeSeance,
    description: t.admin.regles.dureeSeanceDetail,
    cle: 'session_duration_minutes',
    affichage: uniteMinutesRegle,
  ),
  (
    titre: t.admin.regles.pauseEntreSeances,
    description: t.admin.regles.pauseEntreSeancesDetail,
    cle: 'break_minutes_between_sessions',
    affichage: uniteMinutesRegle,
  ),
  (
    titre: t.admin.regles.depassementSeance,
    description: t.admin.regles.depassementSeanceDetail,
    cle: cleDepassementSeance,
    affichage: uniteMinutesRegle,
  ),
  (
    titre: t.admin.regles.elevesParEnseignant,
    description: t.admin.regles.elevesParEnseignantDetail,
    cle: 'max_students_per_teacher',
    affichage: (int n) => t.admin.regles.uniteNombre(n: '$n'),
  ),
  (
    titre: t.admin.regles.horizonAffectation,
    description: t.admin.regles.horizonAffectationDetail,
    cle: 'matching_horizon_weeks',
    affichage: (int n) =>
        LibellesGroupe.valeurSeule(t.admin.regles.uniteSemaines(n: n)),
  ),
  (
    titre: t.admin.regles.ageCameraAuto,
    description: t.admin.regles.ageCameraAutoDetail,
    cle: 'camera_auto_allow_min_age',
    affichage: (int n) => t.admin.regles.uniteNombre(n: '$n'),
  ),
  (
    titre: t.admin.regles.ageInterfaceEnfant,
    description: t.admin.regles.ageInterfaceEnfantDetail,
    cle: 'child_ui_mode_max_age',
    affichage: (int n) => t.admin.regles.uniteNombre(n: '$n'),
  ),
  (
    titre: t.admin.regles.appareilsParEleve,
    description: t.admin.regles.appareilsParEleveDetail,
    cle: 'max_devices_per_student',
    affichage: (int n) => t.admin.regles.uniteNombre(n: '$n'),
  ),
  (
    titre: t.admin.regles.seancesSimultanees,
    description: t.admin.regles.seancesSimultaneesDetail,
    cle: 'max_concurrent_sessions_per_profile',
    affichage: (int n) => t.admin.regles.uniteNombre(n: '$n'),
  ),
  (
    titre: t.admin.regles.classesParEnseignant,
    description: t.admin.regles.classesParEnseignantDetail,
    cle: cleClassesParEnseignant,
    affichage: (int n) => t.admin.regles.uniteNombre(n: '$n'),
  ),
];

/// Les reglages que seul un serveur a jour porte : sans eux dans la reponse
/// (valeur nulle), la ligne n'est pas montree, plutot qu'un « 0 » que rien
/// n'ecrirait. Aujourd'hui, le nombre maximal de Classes par enseignant.
const Set<String> _reglagesDuServeurAJour = <String>{cleClassesParEnseignant};

/// Le plafond des delais A3 : `private.remplacement_reglage` ne lit qu'un
/// entier de 1 a 3 chiffres (`20261102500000_remplacement_auto.sql`).
const int _delaiRemplacementMax = 999;

class _Corps extends StatelessWidget {
  const _Corps({required this.valeurs, required this.onEcrit});

  final List<ValeurConfig> valeurs;
  final VoidCallback onEcrit;

  @override
  Widget build(BuildContext context) {
    final Map<String, int> v = <String, int>{
      for (final ValeurConfig c in valeurs) c.cle: c.versEntier,
    };
    String erreurEcriture(String message) =>
        t.admin.regles.erreurEcriture(message: message);

    // Les cles que le serveur ne rend pas (valeur nulle).
    final Set<String> absentes = <String>{
      for (final ValeurConfig c in valeurs)
        if (c.valeur == null) c.cle,
    };
    final Widget generales = CarteLignes(
      lignes: <Widget>[
        for (final _ChampRegle champ in _champs())
          if (!(_reglagesDuServeurAJour.contains(champ.cle) &&
              absentes.contains(champ.cle)))
            ConfigLigneEntiere(
              titre: champ.titre,
              description: champ.description,
              cle: champ.cle,
              valeur: v[champ.cle] ?? 0,
              affichage: champ.affichage,
              champValeur: t.admin.regles.champValeur,
              envoyer: t.admin.regles.envoyer,
              valeurInvalide: t.admin.regles.valeurInvalide,
              erreurEcriture: erreurEcriture,
              onEcrit: onEcrit,
            ),
      ],
    );
    final TextTheme textes = Theme.of(context).textTheme;
    // La regle des fondateurs d'un entretien (V1-a). Un serveur d'avant V1-a ne
    // rend pas ces cles ; la section n'est alors pas montree.
    final ValeurConfig? regleFondateurs = _valeur(
      valeurs,
      cleEntretiensRegleFondateurs,
    );
    final List<Widget> entretiens =
        absentes.contains(cleEntretiensRegleFondateurs) ||
            absentes.contains(cleEntretiensFondateursMinimum)
        ? const <Widget>[]
        : <Widget>[
            Ecart.vXl,
            Text(
              t.admin.regles.entretiensSection,
              key: const ValueKey<String>('regles-entretiens'),
              style: textes.titleMedium,
            ),
            Ecart.vSm,
            Text(t.admin.regles.entretiensIntro, style: textes.bodyMedium),
            Ecart.vMd,
            CarteLignes(
              lignes: <Widget>[
                ConfigLigneBooleenne(
                  titre: t.admin.regles.regleFondateurs,
                  description: t.admin.regles.regleFondateursDetail,
                  cle: cleEntretiensRegleFondateurs,
                  valeur: regleFondateurs?.versBooleen ?? false,
                  erreurEcriture: erreurEcriture,
                  onEcrit: onEcrit,
                ),
                ConfigLigneEntiere(
                  titre: t.admin.regles.fondateursMinimum,
                  description: t.admin.regles.fondateursMinimumDetail,
                  cle: cleEntretiensFondateursMinimum,
                  valeur: v[cleEntretiensFondateursMinimum]!,
                  min: 1,
                  max: 99,
                  aideBornes: t.admin.regles.fondateursBornes,
                  affichage: (int n) => t.admin.regles.uniteNombre(n: '$n'),
                  champValeur: t.admin.regles.champValeur,
                  envoyer: t.admin.regles.envoyer,
                  valeurInvalide: t.admin.regles.valeurInvalide,
                  erreurEcriture: erreurEcriture,
                  onEcrit: onEcrit,
                ),
              ],
            ),
          ];
    // Le jour de paie, reglage de la direction. Un serveur d'avant le lot ne
    // rend pas la cle : la section n'est pas montree.
    final ({int debut, int fin})? fenetre = fenetreVersementDe(
      _valeur(valeurs, clePaieFenetreVersement)?.valeur,
    );
    // Le plafond d'un montant fixe pour une seance, en unite mineure, dit dans
    // la devise de reference. Sans l'une ou l'autre (serveur d'avant le lot),
    // la ligne n'est pas montree.
    // La version des magasins ne montre aucun montant.
    final Montant? plafond = VersionMagasin.active
        ? null
        : _montantDe(valeurs, clePaieSeanceMontantMax);
    // Quand un enseignant est paye pour une seance. Un serveur d'avant H13 ne
    // rend pas les trois cles nouvelles, et n'y lit pas la duree des enfants :
    // aucune ligne, plutot qu'une phrase que la paie ne tiendrait pas.
    final List<({String cle, int min, int max, int valeur})> durees =
        reglagesPaieDurees.any(
          (({String cle, int min, int max}) r) => absentes.contains(r.cle),
        )
        ? const <({String cle, int min, int max, int valeur})>[]
        : <({String cle, int min, int max, int valeur})>[
            for (final ({String cle, int min, int max}) r in reglagesPaieDurees)
              (cle: r.cle, min: r.min, max: r.max, valeur: v[r.cle] ?? 0),
          ];
    // Le delai pour contester la paie d'une seance ; un serveur d'avant ne le
    // rend pas, la ligne n'est pas montree.
    final int? contestation = absentes.contains(clePaieContestationJours)
        ? null
        : v[clePaieContestationJours];
    final List<Widget> paie = fenetre == null
        ? const <Widget>[]
        : _sectionPaie(
            textes,
            fenetre,
            plafond,
            durees,
            contestation,
            erreurEcriture,
            onEcrit,
          );
    // La pause pendant la seance. Un serveur d'avant le lot ne rend pas toutes
    // les cles : la section n'est pas montree.
    final List<Widget> pause = clesPause.any(absentes.contains)
        ? const <Widget>[]
        : _sectionPause(textes, v, erreurEcriture, onEcrit);
    // Le delai et le journal des sorties de l'application. Un serveur d'avant
    // le lot ne rend pas ces cles : la section n'est pas montree.
    final List<Widget> sorties = clesSorties.any(absentes.contains)
        ? const <Widget>[]
        : _sectionSorties(
            textes,
            v[cleSortiesDelai] ?? 30,
            _valeur(valeurs, cleSortiesJournalActif)?.versBooleen ?? false,
            erreurEcriture,
            onEcrit,
          );
    // « Ecrire a la classe » : un serveur d'avant le lot ne rend pas ces cles.
    final List<Widget> phrases = clesPhraseClasse.any(absentes.contains)
        ? const <Widget>[]
        : _sectionPhraseClasse(textes, v, erreurEcriture, onEcrit);
    // Le minimum pour ouvrir une classe et ses trois maximums, en fin de page
    // (rien d'existant ne se deplace). Un serveur qui ne rend pas l'une des
    // quatre cles ne montre pas la section.
    final List<Widget> classes = clesClasses.any(absentes.contains)
        ? const <Widget>[]
        : _sectionClasses(textes, v, erreurEcriture, onEcrit);
    // H22 (directeur, 18/12/2026 : « Ca doit etre activable pour plusieurs
    // mois dans les reglages de l'admin ») : les mois qu'une famille peut
    // payer en une fois, en fin de page (rien d'existant ne se deplace). Un
    // serveur d'avant H22 ne rend pas la cle : la section n'est pas montree.
    final List<Widget> paiementFamilles =
        VersionMagasin.active || absentes.contains(clePaiementMoisMax)
        ? const <Widget>[]
        : _sectionPaiementFamilles(
            textes,
            v[clePaiementMoisMax] ?? 1,
            (
              enfant: _montantDe(valeurs, cleIndividuelPrix),
              adulte: _montantDe(valeurs, cleIndividuelPrixAdulte),
              seances: absentes.contains(cleIndividuelPrixAdulte)
                  ? null
                  : v[cleIndividuelSeances],
              duree: absentes.contains(cleIndividuelPrixAdulte)
                  ? null
                  : v[cleIndividuelDuree],
            ),
            erreurEcriture,
            onEcrit,
          );
    // Les reglages de la priere de l'ecole ; absents d'un serveur d'avant le
    // lot, la section n'est pas montree.
    final List<Widget> priere = sectionReglesPriere(
      valeurs: valeurs,
      textes: textes,
      onEcrit: onEcrit,
      erreurEcriture: erreurEcriture,
    );
    // Les versements aux enseignants, en fin de page (rien d'existant ne se
    // deplace). La version des magasins ne montre aucun montant.
    final List<Widget> versements = VersionMagasin.active
        ? const <Widget>[]
        : sectionReglesVersements(
            valeurs: valeurs,
            textes: textes,
            onEcrit: onEcrit,
            erreurEcriture: erreurEcriture,
          );
    // Un serveur d'avant la regle ne rend pas ces cles ; alors la section n'est
    // pas montree, plutot qu'un « 0 min » que rien n'ecrirait.
    if (clesRemplacement.any(absentes.contains)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          generales,
          ...pause,
          ...sorties,
          ...phrases,
          ...entretiens,
          ...paie,
          ...priere,
          ...classes,
          ...paiementFamilles,
          ...versements,
        ],
      );
    }
    final int avertissement = v[cleRemplacementAvertissement]!;
    final int perte = v[cleRemplacementPerteAcces]!;
    final int objectif = v[cleRemplacementObjectif]!;
    // SNT : absente d'un serveur d'avant le lot ; la ligne n'est pas montree.
    final int? nonTenue = absentes.contains(cleRemplacementSeanceNonTenue)
        ? null
        : v[cleRemplacementSeanceNonTenue];
    String m(int n) => sansAncre(uniteMinutesRegle(n));
    ConfigLigneEntiere ligne({
      required String titre,
      required String description,
      required String cle,
      required int valeur,
      required int min,
      required int max,
      required String aide,
    }) => ConfigLigneEntiere(
      titre: titre,
      description: description,
      cle: cle,
      valeur: valeur,
      min: min,
      max: max,
      aideBornes: aide,
      affichage: uniteMinutesRegle,
      champValeur: t.admin.regles.champValeur,
      envoyer: t.admin.regles.envoyer,
      valeurInvalide: t.admin.regles.valeurInvalide,
      // Le refus d'ordre du serveur (20261104200000) se dit en mots simples :
      // un autre reglage a change pendant que la feuille etait ouverte.
      erreurEcriture: (String message) =>
          message.contains('delais de remplacement')
          ? t.admin.regles.remplacementOrdreRefuse
          : erreurEcriture(message),
      onEcrit: onEcrit,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        generales,
        Ecart.vXl,
        Text(t.admin.regles.remplacementSection, style: textes.titleMedium),
        Ecart.vSm,
        Text(t.admin.regles.remplacementIntro, style: textes.bodyMedium),
        Ecart.vMd,
        CarteLignes(
          lignes: <Widget>[
            ligne(
              titre: t.admin.regles.remplacementAvertissement,
              // L'enseignant ne perd la seance que si un remplacant est pret ;
              // « risque de perdre ».
              description: t.a3bis.regles.avertissementDetail,
              cle: cleRemplacementAvertissement,
              valeur: avertissement,
              min: 0,
              max: perte - 1,
              aide: t.admin.regles.remplacementBornesAvertissement(
                min: m(0),
                max: m(perte - 1),
              ),
            ),
            ligne(
              titre: t.admin.regles.remplacementPerte,
              // L'enseignant n'est ecarte que si un remplacant est pret ;
              // l'ancien texte disait l'inverse.
              description: t.a3bis.regles.perteDetail,
              cle: cleRemplacementPerteAcces,
              valeur: perte,
              min: avertissement + 1,
              max: objectif - 1,
              aide: t.admin.regles.remplacementBornesPerte(
                min: m(avertissement + 1),
                max: m(objectif - 1),
              ),
            ),
            ligne(
              titre: t.admin.regles.remplacementObjectif,
              description: t.admin.regles.remplacementObjectifDetail,
              cle: cleRemplacementObjectif,
              valeur: objectif,
              min: perte + 1,
              max: nonTenue == null ? _delaiRemplacementMax : nonTenue - 1,
              aide: nonTenue == null
                  ? t.admin.regles.remplacementBornesObjectif(min: m(perte + 1))
                  : t.snt.regles.bornesObjectif(
                      min: m(perte + 1),
                      max: m(nonTenue - 1),
                    ),
            ),
            // SNT : la seance non tenue, apres l'objectif.
            if (nonTenue != null)
              ligne(
                titre: t.snt.regles.nonTenue,
                description: t.snt.regles.nonTenueDetail,
                cle: cleRemplacementSeanceNonTenue,
                valeur: nonTenue,
                min: objectif + 1,
                max: _delaiRemplacementMax,
                aide: t.snt.regles.bornesNonTenue(
                  min: m(objectif + 1),
                  max: m(_delaiRemplacementMax),
                ),
              ),
            // Un serveur d'avant ce lot ne rend pas ces deux cles ; les lignes
            // ne sont alors pas montrees.
            if (!absentes.contains(cleRemplacementAlerteDirection))
              ligne(
                titre: t.a3bis.regles.alerteDirection,
                description: t.a3bis.regles.alerteDirectionDetail,
                cle: cleRemplacementAlerteDirection,
                valeur: v[cleRemplacementAlerteDirection]!,
                min: 0,
                max: _delaiRemplacementMax,
                aide: t.a3bis.regles.bornesAlerte(
                  min: m(0),
                  max: m(_delaiRemplacementMax),
                ),
              ),
            if (!absentes.contains(cleRemplacementSeanceTardive))
              ligne(
                titre: t.a3bis.regles.seanceTardive,
                description: t.a3bis.regles.seanceTardiveDetail,
                cle: cleRemplacementSeanceTardive,
                valeur: v[cleRemplacementSeanceTardive]!,
                min: 0,
                max: _delaiRemplacementMax,
                aide: t.a3bis.regles.bornesTardive(
                  min: m(0),
                  max: m(_delaiRemplacementMax),
                ),
              ),
          ],
        ),
        ...pause,
        ...sorties,
        ...phrases,
        ...entretiens,
        ...paie,
        ...priere,
        ...classes,
        ...paiementFamilles,
        ...versements,
      ],
    );
  }
}

/// Le plafond de garde des maximums d'une classe : le declencheur
/// `app_config_classes_bornes` refuse au-dela de 1000
/// (`20261213400000_reglages_classes_bornes.sql`).
const int _classesPlafond = 1000;

/// « 4 eleves » : un nombre d'eleves, affiche seul.
String uniteEleves(int n) =>
    LibellesGroupe.valeurSeule(t.admin.regles.classes.unite(n: n));

/// La section « Classes ». Quatre reglages qui existaient deja dans
/// `app_config`, aucun nouveau. Les bornes se tiennent l'une l'autre : le
/// minimum ne depasse aucun maximum, comme le verifie le declencheur
/// `app_config_classes_bornes` (`20261213400000_reglages_classes_bornes.sql`),
/// dont le refus se dit en une phrase.
List<Widget> _sectionClasses(
  TextTheme textes,
  Map<String, int> v,
  String Function(String message) erreurEcriture,
  VoidCallback onEcrit,
) {
  final c = t.admin.regles.classes;
  final int minimum = v[cleClassesMinimum]!;
  final int plusPetitMaximum = <int>[
    for (final String cle in clesClassesMaximums) v[cle]!,
  ].reduce((int a, int b) => a < b ? a : b);
  String e(int n) => sansAncre(uniteEleves(n));
  // Les deux refus du declencheur, chacun en une phrase : l'ordre (23514)
  // et la valeur hors de 1 a 1000 (22023).
  String refus(String message) =>
      message.contains('bornes des classes : le minimum')
      ? c.refus
      : message.contains('bornes des classes : ')
      ? c.refusValeur(max: e(_classesPlafond))
      : erreurEcriture(message);
  ConfigLigneEntiere ligne({
    required String titre,
    required String description,
    required String cle,
    required int min,
    int? max,
    required String aide,
  }) => ConfigLigneEntiere(
    key: ValueKey<String>('regles-classes-$cle'),
    titre: titre,
    description: description,
    cle: cle,
    valeur: v[cle]!,
    min: min,
    max: max,
    aideBornes: aide,
    affichage: uniteEleves,
    champValeur: t.admin.regles.champValeur,
    envoyer: t.admin.regles.envoyer,
    valeurInvalide: t.admin.regles.valeurInvalide,
    erreurEcriture: refus,
    onEcrit: onEcrit,
  );
  final String aideMaximum = c.bornesMaximum(
    min: e(minimum),
    max: e(_classesPlafond),
  );
  return <Widget>[
    Ecart.vXl,
    Text(
      c.section,
      key: const ValueKey<String>('regles-classes'),
      style: textes.titleMedium,
    ),
    Ecart.vSm,
    Text(c.intro, style: textes.bodyMedium),
    Ecart.vMd,
    CarteLignes(
      lignes: <Widget>[
        ligne(
          titre: c.minimum,
          description: c.minimumDetail,
          cle: cleClassesMinimum,
          min: 1,
          max: plusPetitMaximum,
          aide: c.bornesMinimum(max: e(plusPetitMaximum)),
        ),
        ligne(
          titre: c.maxEnfants,
          description: c.maxEnfantsDetail,
          cle: cleClassesMaxEnfants,
          min: minimum,
          max: _classesPlafond,
          aide: aideMaximum,
        ),
        ligne(
          titre: c.maxAdultes,
          description: c.maxAdultesDetail,
          cle: cleClassesMaxAdultes,
          min: minimum,
          max: _classesPlafond,
          aide: aideMaximum,
        ),
        ligne(
          titre: c.maxDebutants,
          description: c.maxDebutantsDetail,
          cle: cleClassesMaxDebutants,
          min: minimum,
          max: _classesPlafond,
          aide: aideMaximum,
        ),
      ],
    ),
  ];
}

/// La section « Paiement des familles » (H22, directeur, 18/12/2026 : « Pour
/// chaque personne, par defaut, il ne peut payer qu'un seul mois. On ne peut
/// pas accumuler [...] Ca doit etre activable pour plusieurs mois dans les
/// reglages de l'admin »). Une ligne : les mois qu'un profil peut payer en
/// une fois, ce qui est du compris (`paiement.mois_max`, 1 par defaut). Le
/// serveur le lit au moment de proposer et d'accepter un paiement ; son
/// declencheur (`reglage_paie_hors_bornes`) refuse hors de 1 a 12, et ce
/// refus se dit en mots simples, avec ses bornes.
List<Widget> _sectionPaiementFamilles(
  TextTheme textes,
  int valeur,
  ({Montant? enfant, Montant? adulte, int? seances, int? duree}) individuel,
  String Function(String message) erreurEcriture,
  VoidCallback onEcrit,
) {
  final p = t.admin.regles.paiementFamilles;
  const ({int min, int max}) b = bornesPaiementMoisMax;
  return <Widget>[
    Ecart.vXl,
    Text(
      p.section,
      key: const ValueKey<String>('regles-paiement-familles'),
      style: textes.titleMedium,
    ),
    Ecart.vSm,
    Text(p.intro, style: textes.bodyMedium),
    Ecart.vMd,
    CarteLignes(
      lignes: <Widget>[
        ConfigLigneEntiere(
          key: const ValueKey<String>('regles-paiement-mois-max'),
          titre: p.moisMax,
          description: p.moisMaxDetail,
          cle: clePaiementMoisMax,
          valeur: valeur,
          min: b.min,
          max: b.max,
          aideBornes: LibellesGroupe.insecable(
            p.bornes(min: '${b.min}', max: '${b.max}'),
          ),
          affichage: (int n) => LibellesGroupe.insecable(p.unite(n: n)),
          champValeur: t.admin.regles.champValeur,
          envoyer: t.admin.regles.envoyer,
          valeurInvalide: t.admin.regles.valeurInvalide,
          erreurEcriture: (String message) =>
              message.contains('reglage_paie_hors_bornes')
              ? LibellesGroupe.insecable(
                  p.refus(min: '${b.min}', max: '${b.max}'),
                )
              : erreurEcriture(message),
          onEcrit: onEcrit,
        ),
        // L'offre de depart du cours individuel ; le prix de chaque cours se
        // change sur la page de sa classe. Un serveur d'avant le prix adulte ne
        // montre que le premier prix.
        for (final (
              String cle,
              String nom,
              String titre,
              String detail,
              Montant? montant,
            )
            in <(String, String, String, String, Montant?)>[
              (
                cleIndividuelPrix,
                'regles-prix-individuel',
                individuel.adulte == null ? p.individuel : p.individuelEnfant,
                p.individuelDetail,
                individuel.enfant,
              ),
              (
                cleIndividuelPrixAdulte,
                'regles-prix-individuel-adulte',
                p.individuelAdulte,
                p.individuelAdulteDetail,
                individuel.adulte,
              ),
            ])
          if (montant != null)
            _ligneMontant(
              key: ValueKey<String>(nom),
              titre: titre,
              description: detail,
              cle: cle,
              montant: montant,
              minMineur: 1000,
              maxMineur: 100000,
              bornes: (String min, String max) =>
                  p.bornesIndividuel(min: min, max: max),
              refus: (String min, String max, String message) =>
                  message.contains(cle)
                  ? p.refusIndividuel(min: min, max: max)
                  : erreurEcriture(message),
              onEcrit: onEcrit,
            ),
        if (individuel.seances case final int seances)
          _ligneIndividuel(
            titre: p.individuelSeances,
            description: p.individuelSeancesDetail,
            cle: cleIndividuelSeances,
            valeur: seances,
            bornes: bornesIndividuelSeances,
            affichage: (int n) => p.seancesUnite(n: n),
            erreurEcriture: erreurEcriture,
            onEcrit: onEcrit,
          ),
        if (individuel.duree case final int duree)
          _ligneIndividuel(
            titre: p.individuelDuree,
            description: p.individuelDureeDetail,
            cle: cleIndividuelDuree,
            valeur: duree,
            bornes: bornesIndividuelDuree,
            affichage: (int n) => p.minutesUnite(n: n),
            erreurEcriture: erreurEcriture,
            onEcrit: onEcrit,
          ),
      ],
    ),
  ];
}

/// Un entier du cours individuel, avec les bornes du declencheur serveur.
Widget _ligneIndividuel({
  required String titre,
  required String description,
  required String cle,
  required int valeur,
  required ({int min, int max}) bornes,
  required String Function(int n) affichage,
  required String Function(String message) erreurEcriture,
  required VoidCallback onEcrit,
}) => ConfigLigneEntiere(
  key: ValueKey<String>('regles-$cle'),
  titre: titre,
  description: description,
  cle: cle,
  valeur: valeur,
  min: bornes.min,
  max: bornes.max,
  affichage: (int n) => LibellesGroupe.insecable(affichage(n)),
  champValeur: t.admin.regles.champValeur,
  envoyer: t.admin.regles.envoyer,
  valeurInvalide: t.admin.regles.valeurInvalide,
  erreurEcriture: (String message) => message.contains(cle)
      ? LibellesGroupe.insecable(
          t.formulaire.entier.horsBornes(
            min: affichage(bornes.min),
            max: affichage(bornes.max),
          ),
        )
      : erreurEcriture(message),
  onEcrit: onEcrit,
);

/// La section « Sorties de l'application pendant une seance ». Le journal
/// s'allume seulement apres la validation des textes de l'accord ; le serveur
/// ne note rien sans accord.
List<Widget> _sectionSorties(
  TextTheme textes,
  int delai,
  bool journalActif,
  String Function(String message) erreurEcriture,
  VoidCallback onEcrit,
) {
  final r = t.journalSorties.reglages;
  return <Widget>[
    Ecart.vXl,
    Text(
      r.section,
      key: const ValueKey<String>('regles-sorties'),
      style: textes.titleMedium,
    ),
    Ecart.vSm,
    Text(r.intro, style: textes.bodyMedium),
    Ecart.vMd,
    CarteLignes(
      lignes: <Widget>[
        ConfigLigneEntiere(
          key: const ValueKey<String>('regles-sorties-delai'),
          titre: r.delai,
          description: r.delaiDetail,
          cle: cleSortiesDelai,
          valeur: delai,
          min: 5,
          max: 600,
          aideBornes: r.bornes,
          affichage: (int n) => LibellesGroupe.valeurSeule(r.unite(n: '$n')),
          champValeur: t.admin.regles.champValeur,
          envoyer: t.admin.regles.envoyer,
          valeurInvalide: t.admin.regles.valeurInvalide,
          erreurEcriture: erreurEcriture,
          onEcrit: onEcrit,
        ),
        ConfigLigneBooleenne(
          key: const ValueKey<String>('regles-sorties-journal'),
          titre: r.journal,
          description: r.journalDetail,
          cle: cleSortiesJournalActif,
          valeur: journalActif,
          erreurEcriture: erreurEcriture,
          onEcrit: onEcrit,
        ),
      ],
    ),
  ];
}

/// La section « Ecrire a la classe » : la longueur et le nombre des phrases.
List<Widget> _sectionPhraseClasse(
  TextTheme textes,
  Map<String, int> v,
  String Function(String message) erreurEcriture,
  VoidCallback onEcrit,
) {
  final r = t.salle.phraseClasse.reglages;
  ConfigLigneEntiere ligne(
    String titre,
    String detail,
    String cle,
    int min,
    int max,
    String aide,
  ) => ConfigLigneEntiere(
    key: ValueKey<String>('regles-$cle'),
    titre: titre,
    description: detail,
    cle: cle,
    valeur: v[cle] ?? 0,
    min: min,
    max: max,
    aideBornes: aide,
    affichage: (int n) => LibellesGroupe.valeurSeule('$n'),
    champValeur: t.admin.regles.champValeur,
    envoyer: t.admin.regles.envoyer,
    valeurInvalide: t.admin.regles.valeurInvalide,
    erreurEcriture: erreurEcriture,
    onEcrit: onEcrit,
  );
  return <Widget>[
    Ecart.vXl,
    Text(
      r.section,
      key: const ValueKey<String>('regles-phrase-classe'),
      style: textes.titleMedium,
    ),
    Ecart.vSm,
    Text(r.intro, style: textes.bodyMedium),
    Ecart.vMd,
    CarteLignes(
      lignes: <Widget>[
        ligne(
          r.longueur,
          r.longueurDetail,
          clePhraseClasseLongueur,
          20,
          1000,
          r.longueurBornes,
        ),
        ligne(
          r.nombre,
          r.nombreDetail,
          clePhraseClasseNombre,
          1,
          200,
          r.nombreBornes,
        ),
      ],
    ),
  ];
}

/// La section « Pause pendant la seance ». Quatre lignes ; le serveur ramene
/// une duree de pause au multiple de 5 le plus proche, de 5 a 30 (0 : pas de
/// pause).
List<Widget> _sectionPause(
  TextTheme textes,
  Map<String, int> v,
  String Function(String message) erreurEcriture,
  VoidCallback onEcrit,
) {
  final p = t.admin.regles.pause;
  ConfigLigneEntiere ligne({
    required String titre,
    required String description,
    required String cle,
    required int min,
    required int max,
    required String aide,
  }) => ConfigLigneEntiere(
    key: ValueKey<String>('regles-pause-$cle'),
    titre: titre,
    description: description,
    cle: cle,
    valeur: v[cle] ?? 0,
    min: min,
    max: max,
    aideBornes: aide,
    affichage: uniteMinutesRegle,
    champValeur: t.admin.regles.champValeur,
    envoyer: t.admin.regles.envoyer,
    valeurInvalide: t.admin.regles.valeurInvalide,
    erreurEcriture: erreurEcriture,
    onEcrit: onEcrit,
  );
  return <Widget>[
    Ecart.vXl,
    Text(
      p.section,
      key: const ValueKey<String>('regles-pause'),
      style: textes.titleMedium,
    ),
    Ecart.vSm,
    Text(p.intro, style: textes.bodyMedium),
    Ecart.vMd,
    CarteLignes(
      lignes: <Widget>[
        ligne(
          titre: p.adultes,
          description: p.adultesDetail,
          cle: clePauseAdultes,
          min: 0,
          max: 30,
          aide: p.bornesDuree,
        ),
        ligne(
          titre: p.enfants,
          description: p.enfantsDetail,
          cle: clePauseEnfants,
          min: 0,
          max: 30,
          aide: p.bornesDuree,
        ),
        ligne(
          titre: p.rappel,
          description: p.rappelDetail,
          cle: clePauseRappel,
          min: 1,
          max: 60,
          aide: p.bornesRappel,
        ),
        ligne(
          titre: p.reste,
          description: p.resteDetail,
          cle: clePauseResteMinimum,
          min: 0,
          max: 60,
          aide: p.bornesReste,
        ),
      ],
    ),
  ];
}

/// « le 1er », « le 10 » : un jour du mois suivant.
String jourDePaie(int n) => LibellesGroupe.valeurSeule(
  n == 1 ? t.admin.regles.paie.premier : t.admin.regles.paie.jour(n: '$n'),
);

/// La section « Paie des enseignants ». Deux lignes, chacune ecrit l'objet
/// entier `{"jourDebut", "jourFin"}` ; les bornes se tiennent l'une l'autre, et
/// le refus du declencheur serveur se dit en mots simples. Une troisieme ligne,
/// le plafond d'un montant fixe pour une seance (reglage
/// `paie.seance_montant_max_mineur`), saisi en unites entieres de la devise de
/// reference ; ses bornes sont celles du declencheur serveur.
///
/// En tete, les quatre reglages que la paie lit au moment ou elle compte une
/// seance ([durees]) ; leurs bornes sont celles du declencheur serveur.
List<Widget> _sectionPaie(
  TextTheme textes,
  ({int debut, int fin}) fenetre,
  Montant? plafond,
  List<({String cle, int min, int max, int valeur})> durees,
  int? contestation,
  String Function(String message) erreurEcriture,
  VoidCallback onEcrit,
) {
  final p = t.admin.regles.paie;
  String refus(String message) =>
      message.contains('jour de paie') ? p.refus : erreurEcriture(message);
  Future<void> ecrire(ServiceConfiguration s, int debut, int fin) => s.ecrire(
    clePaieFenetreVersement,
    <String, int>{'jourDebut': debut, 'jourFin': fin},
  );
  String j(int n) => sansAncre(jourDePaie(n));
  return <Widget>[
    Ecart.vXl,
    Text(
      p.section,
      key: const ValueKey<String>('regles-paie'),
      style: textes.titleMedium,
    ),
    if (durees.isNotEmpty) ...<Widget>[
      Ecart.vSm,
      Text(p.introDurees, style: textes.bodyMedium),
      Ecart.vMd,
      CarteLignes(
        lignes: <Widget>[
          for (final ({String cle, int min, int max, int valeur}) r in durees)
            _ligneDureePaie(r, erreurEcriture, onEcrit),
        ],
      ),
      Ecart.vLg,
    ],
    Ecart.vSm,
    Text(p.intro, style: textes.bodyMedium),
    Ecart.vMd,
    CarteLignes(
      lignes: <Widget>[
        ConfigLigneEntiere(
          key: const ValueKey<String>('regles-paie-debut'),
          titre: p.debut,
          description: p.debutDetail,
          cle: clePaieFenetreVersement,
          valeur: fenetre.debut,
          min: 1,
          max: fenetre.fin,
          aideBornes: p.bornesDebut(max: j(fenetre.fin)),
          affichage: jourDePaie,
          champValeur: t.admin.regles.champValeur,
          envoyer: t.admin.regles.envoyer,
          valeurInvalide: t.admin.regles.valeurInvalide,
          erreurEcriture: refus,
          onEcrit: onEcrit,
          ecrireValeur: (ServiceConfiguration s, int v) =>
              ecrire(s, v, fenetre.fin),
        ),
        ConfigLigneEntiere(
          key: const ValueKey<String>('regles-paie-fin'),
          titre: p.fin,
          description: p.finDetail,
          cle: clePaieFenetreVersement,
          valeur: fenetre.fin,
          min: fenetre.debut,
          max: 28,
          aideBornes: p.bornesFin(min: j(fenetre.debut)),
          affichage: jourDePaie,
          champValeur: t.admin.regles.champValeur,
          envoyer: t.admin.regles.envoyer,
          valeurInvalide: t.admin.regles.valeurInvalide,
          erreurEcriture: refus,
          onEcrit: onEcrit,
          ecrireValeur: (ServiceConfiguration s, int v) =>
              ecrire(s, fenetre.debut, v),
        ),
        if (plafond != null) _lignePlafond(plafond, erreurEcriture, onEcrit),
        if (contestation != null)
          _ligneContestation(contestation, erreurEcriture, onEcrit),
      ],
    ),
  ];
}

/// Le delai, en jours apres la fin du mois de paie d'une seance, pendant lequel
/// l'enseignant peut la contester. Le refus du declencheur serveur
/// (`reglage_paie_hors_bornes`) se dit en mots simples, avec ses bornes.
Widget _ligneContestation(
  int valeur,
  String Function(String message) erreurEcriture,
  VoidCallback onEcrit,
) {
  final p = t.admin.regles.paie;
  const ({int min, int max}) b = bornesPaieContestationJours;
  return ConfigLigneEntiere(
    key: const ValueKey<String>('regles-paie-contestation'),
    titre: p.contestation,
    description: p.contestationDetail,
    cle: clePaieContestationJours,
    valeur: valeur,
    min: b.min,
    max: b.max,
    aideBornes: LibellesGroupe.insecable(
      p.bornesJours(min: '${b.min}', max: '${b.max}'),
    ),
    affichage: (int n) =>
        LibellesGroupe.insecable(t.admin.finance.pol.jours(n: n)),
    champValeur: t.admin.regles.champValeur,
    envoyer: t.admin.regles.envoyer,
    valeurInvalide: t.admin.regles.valeurInvalide,
    erreurEcriture: (String message) =>
        message.contains('reglage_paie_hors_bornes')
        ? LibellesGroupe.insecable(
            p.refusJours(min: '${b.min}', max: '${b.max}'),
          )
        : erreurEcriture(message),
    onEcrit: onEcrit,
  );
}

/// Une ligne de reglage de la paie d'une seance (H13), en minutes. Le refus
/// du declencheur serveur (`reglage_paie_hors_bornes`) se dit en mots
/// simples, avec ses bornes.
Widget _ligneDureePaie(
  ({String cle, int min, int max, int valeur}) r,
  String Function(String message) erreurEcriture,
  VoidCallback onEcrit,
) {
  final p = t.admin.regles.paie;
  final (String titre, String detail, String nom) = switch (r.cle) {
    clePaieDureeEnfants => (p.dureeEnfants, p.dureeDetail, 'duree-enfants'),
    clePaieDureeAdultes => (p.dureeAdultes, p.dureeDetail, 'duree-adultes'),
    clePaiePresenceEleve => (
      p.presenceEleve,
      p.presenceEleveDetail,
      'presence-eleve',
    ),
    _ => (p.classeVide, p.classeVideDetail, 'classe-vide'),
  };
  return ConfigLigneEntiere(
    key: ValueKey<String>('regles-paie-$nom'),
    titre: titre,
    description: detail,
    cle: r.cle,
    valeur: r.valeur,
    min: r.min,
    max: r.max,
    aideBornes: LibellesGroupe.insecable(
      p.bornesMinutes(min: '${r.min}', max: '${r.max}'),
    ),
    affichage: uniteMinutesRegle,
    champValeur: t.admin.regles.champValeur,
    envoyer: t.admin.regles.envoyer,
    valeurInvalide: t.admin.regles.valeurInvalide,
    erreurEcriture: (String message) =>
        message.contains('reglage_paie_hors_bornes')
        ? LibellesGroupe.insecable(
            p.refusMinutes(min: '${r.min}', max: '${r.max}'),
          )
        : erreurEcriture(message),
    onEcrit: onEcrit,
  );
}

/// Le plafond d'un montant fixe pour une seance : la valeur est ecrite en
/// unite mineure (`paie.seance_montant_max_mineur`), saisie en unites
/// entieres ; le declencheur serveur garde ses bornes (de 100 a 100000 en
/// unite mineure) et son refus se dit en mots simples.
Widget _lignePlafond(
  Montant plafond,
  String Function(String message) erreurEcriture,
  VoidCallback onEcrit,
) {
  final p = t.admin.regles.paie;
  return _ligneMontant(
    key: const ValueKey<String>('regles-paie-plafond'),
    titre: p.plafond,
    description: p.plafondDetail,
    cle: clePaieSeanceMontantMax,
    montant: plafond,
    minMineur: 100,
    maxMineur: 100000,
    bornes: (String min, String max) => p.bornesPlafond(min: min, max: max),
    refus: (String min, String max, String message) =>
        message.contains("plafond d'une seance")
        ? p.refusPlafond(min: min, max: max)
        : erreurEcriture(message),
    onEcrit: onEcrit,
  );
}

/// Un montant regle en unites entieres, ecrit en unite mineure sous [cle],
/// entre les bornes du declencheur serveur ; [refus] dit son refus.
Widget _ligneMontant({
  required Key key,
  required String titre,
  required String description,
  required String cle,
  required Montant montant,
  required int minMineur,
  required int maxMineur,
  required String Function(String min, String max) bornes,
  required String Function(String min, String max, String message) refus,
  required VoidCallback onEcrit,
}) {
  final String devise = montant.devise;
  final int facteur = montantDepuisUnites(1, devise).mineur;
  final int min = (minMineur + facteur - 1) ~/ facteur;
  final int max = maxMineur ~/ facteur;
  String dire(int n) => formaterMontant(montantDepuisUnites(n, devise));
  return ConfigLigneEntiere(
    key: key,
    titre: titre,
    description: description,
    cle: cle,
    valeur: montant.mineur ~/ facteur,
    min: min,
    max: max,
    aideBornes: bornes(dire(min), dire(max)),
    affichage: dire,
    champValeur: t.admin.regles.champValeur,
    envoyer: t.admin.regles.envoyer,
    valeurInvalide: t.admin.regles.valeurInvalide,
    erreurEcriture: (String message) => refus(dire(min), dire(max), message),
    onEcrit: onEcrit,
    ecrireValeur: (ServiceConfiguration s, int v) =>
        s.ecrire(cle, montantDepuisUnites(v, devise).mineur),
  );
}

/// Un reglage en unite mineure, dans la devise de reference ; nul quand le
/// serveur ne rend pas l'un ou l'autre.
Montant? _montantDe(List<ValeurConfig> valeurs, String cle) => switch ((
  _valeur(valeurs, cle)?.valeur,
  _valeur(valeurs, cleDeviseReference)?.valeur,
)) {
  (final num mineur, final String devise) => Montant(mineur.toInt(), devise),
  _ => null,
};

ValeurConfig? _valeur(List<ValeurConfig> valeurs, String cle) {
  for (final ValeurConfig c in valeurs) {
    if (c.cle == cle) return c;
  }
  return null;
}

/// Chaque modele, ses champs, son texte dans les trois langues et « Modifier ».
/// Montree seulement quand le serveur rend les modeles (capacite
/// `reglages.generaux`).
class SectionModelesWhatsapp extends ConsumerWidget {
  /// Cree la section.
  const SectionModelesWhatsapp({super.key});

  /// La section (tests).
  static const Key cleSection = ValueKey<String>('regles-whatsapp');

  /// « Modifier » d'un modele dans une langue (tests).
  static Key cleModifier(String code, String langue) =>
      ValueKey<String>('regles-whatsapp-$code-$langue');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final m = t.whatsapp.modeles;
    final TextTheme textes = Theme.of(context).textTheme;
    final AsyncValue<List<ModeleReglage>> lecture = ref.watch(
      modelesWhatsappReglagesProvider,
    );
    final List<ModeleReglage>? modeles = lecture.value;
    if (lecture.hasError && modeles == null) {
      // Sans la capacite, le serveur refuse : la section n'existe pas.
      return const SizedBox.shrink();
    }
    if (modeles == null || modeles.isEmpty) return const SizedBox.shrink();
    return Column(
      key: cleSection,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Ecart.vXl,
        Text(m.reglagesSection, style: textes.titleMedium),
        Ecart.vSm,
        Text(m.reglagesIntro, style: textes.bodyMedium),
        Ecart.vMd,
        CarteLignes(
          lignes: <Widget>[
            for (final ModeleReglage x in modeles) _LigneModele(modele: x),
          ],
        ),
      ],
    );
  }
}

class _LigneModele extends ConsumerWidget {
  const _LigneModele({required this.modele});

  final ModeleReglage modele;

  String _libelleLangue(String l) => switch (l) {
    'en' => t.whatsapp.modeles.langues.en,
    'ar' => t.whatsapp.modeles.langues.ar,
    _ => t.whatsapp.modeles.langues.fr,
  };

  Future<void> _modifier(
    BuildContext context,
    WidgetRef ref,
    String langue,
  ) async {
    final ProviderContainer conteneur = ProviderScope.containerOf(
      context,
      listen: false,
    );
    await AppBottomSheet.ouvrir<void>(
      context,
      titre: isolerSens(nomModeleWhatsapp(modele.code)),
      constructeur: (BuildContext _) => UncontrolledProviderScope(
        container: conteneur,
        child: _FeuilleModele(
          modele: modele,
          langue: langue,
          libelleLangue: _libelleLangue(langue),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final m = t.whatsapp.modeles;
    final TextTheme textes = Theme.of(context).textTheme;
    final FaitWhatsapp? f = modele.modifie;
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(nomModeleWhatsapp(modele.code), style: textes.titleSmall),
          if (modele.variables.isNotEmpty)
            Text(
              m.champs(
                liste: modele.variables.map((String v) => '{$v}').join(', '),
              ),
              style: textes.bodySmall,
            ),
          if (f != null && f.le != null)
            Text(
              m.modifiePar(par: isolerSens(f.par), le: dateHeureDuGeste(f.le!)),
              style: textes.bodySmall,
            ),
          for (final String l in const <String>['fr', 'en', 'ar'])
            if (modele.textes[l] != null) ...<Widget>[
              Ecart.vSm,
              Text(_libelleLangue(l), style: textes.labelMedium),
              Directionality(
                textDirection: l == 'ar'
                    ? TextDirection.rtl
                    : TextDirection.ltr,
                child: Text(modele.textes[l]!, style: textes.bodyMedium),
              ),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: LienFleche(
                  key: SectionModelesWhatsapp.cleModifier(modele.code, l),
                  libelle: m.modifier,
                  fleche: false,
                  onPress: () => _modifier(context, ref, l),
                ),
              ),
            ],
        ],
      ),
    );
  }
}

class _FeuilleModele extends ConsumerStatefulWidget {
  const _FeuilleModele({
    required this.modele,
    required this.langue,
    required this.libelleLangue,
  });

  final ModeleReglage modele;
  final String langue;
  final String libelleLangue;

  @override
  ConsumerState<_FeuilleModele> createState() => _EtatFeuilleModele();
}

class _EtatFeuilleModele extends ConsumerState<_FeuilleModele> {
  late final TextEditingController _texte = TextEditingController(
    text: widget.modele.textes[widget.langue] ?? '',
  );
  // Gardee apres un echec (le renvoi ne fait pas deux ecritures).
  String _cle = const Uuid().v4();
  bool _enCours = false;
  String? _erreur;

  @override
  void dispose() {
    _texte.dispose();
    super.dispose();
  }

  Future<void> _enregistrer() async {
    final PortModelesWhatsapp? port = ref.read(portModelesWhatsappProvider);
    if (port == null || _enCours) return;
    final m = t.whatsapp.modeles;
    setState(() {
      _enCours = true;
      _erreur = null;
    });
    try {
      await port.modifier(
        widget.modele.code,
        widget.langue,
        _texte.text,
        cle: _cle,
      );
      _cle = const Uuid().v4();
      ref.read(avisEphemereProvider.notifier).reussite(m.enregistre);
      ref.invalidate(modelesWhatsappReglagesProvider);
      ref.invalidate(modelesWhatsappEleveProvider);
      if (mounted) Navigator.of(context).pop();
    } on GesteRefuse catch (e) {
      _cle = const Uuid().v4();
      final Object? inconnus = e.params['inconnus'];
      setState(() {
        _enCours = false;
        _erreur = inconnus is List && inconnus.isNotEmpty
            ? m.champsInconnus(
                liste: inconnus.map((Object? v) => '{$v}').join(', '),
              )
            : e.params['champ'] == 'crochets'
            ? m.crochets
            : messageDeRefus(e);
      });
    } on Object catch (e) {
      setState(() {
        _enCours = false;
        _erreur = messageDeRefus(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = t.whatsapp.modeles;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (widget.modele.variables.isNotEmpty)
          Text(
            m.champs(
              liste: widget.modele.variables
                  .map((String v) => '{$v}')
                  .join(', '),
            ),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        Ecart.vSm,
        ChampEtiquete(
          libelle: '${m.champTexte} (${widget.libelleLangue})',
          controller: _texte,
          maxLines: 10,
          erreur: _erreur,
          directionTexte: widget.langue == 'ar'
              ? TextDirection.rtl
              : TextDirection.ltr,
        ),
        Ecart.vMd,
        ActionPrincipale(
          libelle: m.enregistrer,
          pleineLargeur: false,
          enCours: _enCours,
          onPress: _enregistrer,
        ),
      ],
    );
  }
}
