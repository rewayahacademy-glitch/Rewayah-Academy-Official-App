import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/capacites/capacite_indisponible.dart';
import '../../core/capacites/port_classes_foyer.dart';
import '../../core/foyer/selection_eleve.dart';
import '../../core/fraicheur/ecran_garde.dart';
import '../../core/i18n/elision.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/salle_attente/ligne_absence_annoncee.dart';
import '../../core/salle_attente/ligne_enseignant_en_classe.dart';
import '../../core/salle_attente/ligne_remplacant_seance.dart';
import '../../core/seance_famille/seance_famille.dart';
import '../../core/tc_groupe/group_summary_vm.dart';
import '../../core/tc_groupe/libelles_tc_groupe.dart';
import '../../core/tc_horloge/session_clock_vm.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/pastille_etat_seance.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/skeleton.dart';
import '../cartes_eleve/carte_rendez_vous.dart';
import '../classe_tuteur/rejoindre_avec_eleve.dart';
import 'bloc_seance.dart';

/// La carte de la prochaine seance, sur l'Accueil du parent : l'enfant, sa
/// classe et son enseignant en une ligne, l'heure en grand, puis ce qui se
/// prepare (« Le rendez-vous », pilote, 24/12/2026, images de la PR 1072).
///
/// Chaque chose a son lien ; la carte entiere n'en est pas un. « Voir la
/// classe » ferme la carte, quand la classe est connue.
class CarteClasseSeance extends StatelessWidget {
  /// Cree la carte.
  const CarteClasseSeance({
    required this.profil,
    required this.classe,
    required this.seance,
    required this.maintenantServeurUtc,
    required this.compact,
    required this.onVoirClasse,
    required this.onReessayerClasse,
    required this.onReessayerSeance,
    super.key,
    this.horlogeClasse,
    this.onRecharger,
    this.lignes = const <LigneRendezVous>[],
    this.onVoirHistorique,
  });

  /// L'heure d'ouverture de la salle, avant la porte (tests).
  static const Key salleOuvreKey = ValueKey<String>('carte-classe-salle-ouvre');

  /// Le lien « Voir la classe » (tests).
  static const Key voirClasseKey = ValueKey<String>('carte-classe-voir');

  /// L'appui sur la carte, hors de ses boutons.
  static const Key appuiCarteKey = ValueKey<String>('carte-classe-appui');

  /// L'eleve selectionne.
  final ProfilEleveFoyer profil;

  /// Sa classe courante (K6), `null` s'il n'en a pas.
  final AsyncValue<ClasseFoyer?> classe;

  /// Sa prochaine seance (K2), `null` s'il n'en a pas.
  final AsyncValue<SeanceFamille?> seance;

  /// L'instant serveur, `null` sans horloge serveur.
  final DateTime? maintenantServeurUtc;

  /// L'horloge de la classe lue au serveur, quand l'Accueil l'a deja (elle
  /// ouvre « Rejoindre la salle avec ») ; elle confirme alors l'etat que la
  /// seance seule ne sait pas dire.
  final SessionClockVM? horlogeClasse;

  /// Relit l'instant serveur et la seance quand l'ouverture de la salle ne
  /// se verifie pas a l'heure du cours (« Recharger »).
  final VoidCallback? onRecharger;

  /// Vrai sur telephone.
  final bool compact;

  /// Ouvre la classe.
  final ValueChanged<String> onVoirClasse;

  /// Relit la classe.
  final VoidCallback onReessayerClasse;

  /// Relit la seance.
  final VoidCallback onReessayerSeance;

  /// Ce qui se prepare et ce qui s'est passe la derniere fois.
  final List<LigneRendezVous> lignes;

  /// Ouvre l'historique, quand la carte dit deja « La derniere fois » et que la
  /// section qui portait ce lien n'est plus la ; nul sinon.
  final VoidCallback? onVoirHistorique;

  /// Le lien vers l'historique (tests).
  static const Key voirHistoriqueKey = ValueKey<String>(
    'carte-classe-historique',
  );

  @override
  Widget build(BuildContext context) {
    final ClasseFoyer? laClasse = classe.value;
    final GroupSummaryVM? c = laClasse?.classe;
    final Widget carte = AppCard(
      surface: AppPalette.of(context).surfaceRaised,
      marge: compact ? AppSpacing.lg : AppSpacing.xxl,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          _Seance(
            surtitre: LibellesGroupe.joindre(
              profil.prenom,
              c == null
                  ? null
                  : LibellesGroupe.joindre(
                      c.libelle,
                      LibellesGroupe.enseignantNomme(c.enseignant),
                    ),
            ),
            groupeId: c?.groupeId,
            profil: profil,
            seance: seance,
            maintenantServeurUtc: maintenantServeurUtc,
            horlogeClasse: horlogeClasse,
            onReessayer: onReessayerSeance,
            onRecharger: onRecharger,
          ),
          if (erreurARemplacer(classe)) ..._classeIllisible(context),
          LignesRendezVous(lignes: lignes),
          if (c != null || onVoirHistorique != null) ...<Widget>[
            Ecart.vLg,
            Wrap(
              spacing: AppSpacing.xl,
              children: <Widget>[
                if (c != null)
                  LienFleche(
                    key: voirClasseKey,
                    libelle: t.tuteur.accueil.voirLaClasse,
                    alignerEnDebut: true,
                    annonceLien: true,
                    onPress: () => onVoirClasse(c.groupeId),
                  ),
                if (onVoirHistorique case final VoidCallback voir)
                  LienFleche(
                    key: voirHistoriqueKey,
                    libelle: t.tuteur.accueil.voirHistorique,
                    alignerEnDebut: true,
                    annonceLien: true,
                    onPress: voir,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
    if (c == null || erreurARemplacer(classe) || erreurARemplacer(seance)) {
      return carte;
    }
    // Un appui sur la carte, hors de ses boutons, ouvre la classe : chaque
    // bouton garde le sien, l'appui ne passe pas au travers. Au lecteur d'ecran
    // et au clavier, c'est « Voir la classe » qui le dit, une seule fois.
    return Pressable(
      key: appuiCarteKey,
      repete: true,
      respecterCibleTactile: false,
      onPress: () => onVoirClasse(c.groupeId),
      child: carte,
    );
  }

  List<Widget> _classeIllisible(BuildContext context) {
    final bool indisponible = classe.error is CapaciteIndisponible;
    return <Widget>[
      Ecart.vMd,
      Text(
        indisponible
            ? t.tuteur.accueil.classeIndisponible
            : t.tuteur.accueil.classeIllisible,
        style: AppPalette.of(context).inkMuted.applyTo(
          Theme.of(context).textTheme.bodyMedium ?? const TextStyle(),
        ),
      ),
      if (!indisponible)
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: ActionPrincipale(
            libelle: t.commun.reessayer,
            onPress: onReessayerClasse,
            niveau: NiveauAction.tertiaire,
            pleineLargeur: false,
          ),
        ),
    ];
  }
}

/// La partie seance de la carte : le bloc seance, ou l'etat honnete qui le
/// remplace (chargement, echec, capacite absente, aucune seance).
class _Seance extends ConsumerWidget {
  const _Seance({
    required this.surtitre,
    required this.groupeId,
    required this.profil,
    required this.seance,
    required this.maintenantServeurUtc,
    required this.onReessayer,
    this.horlogeClasse,
    this.onRecharger,
  });

  /// « Yasmine · An-Nour · Sayyid Idris ».
  final String surtitre;

  /// La classe, pour lire son horloge ; `null` tant qu'elle n'est pas lue.
  final String? groupeId;
  final ProfilEleveFoyer profil;
  final AsyncValue<SeanceFamille?> seance;
  final DateTime? maintenantServeurUtc;
  final SessionClockVM? horlogeClasse;
  final VoidCallback onReessayer;
  final VoidCallback? onRecharger;

  @override
  Widget build(BuildContext context, WidgetRef ref) => LectureAncienne(
    source: profil.eleveId,
    valeurs: <AsyncValue<Object?>>[seance],
    onReessayer: onReessayer,
    child: _contenu(context, ref),
  );

  Widget _contenu(BuildContext context, WidgetRef ref) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final TextStyle discret = palette.inkMuted.applyTo(
      textes.bodyMedium ?? const TextStyle(),
    );

    // Une relecture ratee ne remplace pas un ecran deja juste ; un refus, oui.
    if (erreurARemplacer(seance)) {
      final bool indisponible = seance.error is CapaciteIndisponible;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(surtitre, style: discret),
          Ecart.vXs,
          Text(t.tuteur.accueil.seanceIllisible, style: discret),
          if (!indisponible)
            ActionPrincipale(
              libelle: t.commun.reessayer,
              onPress: onReessayer,
              niveau: NiveauAction.tertiaire,
              pleineLargeur: false,
            ),
        ],
      );
    }
    if (!seance.hasValue) {
      return const Skeleton(hauteur: AppSpacing.respiration * 2);
    }
    final SeanceFamille? laSeance = seance.value;
    if (laSeance == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(surtitre, style: discret),
          Ecart.vXs,
          Text(
            t.tuteur.accueil.aucuneSeance,
            style: palette.inkStrong.applyTo(
              textes.titleMedium ?? const TextStyle(),
            ),
          ),
          Ecart.vXs,
          Text(
            t.tuteur.accueil.aucuneSeanceDetail(
              dePrenom: deDevant(profil.prenom),
            ),
            style: discret,
          ),
        ],
      );
    }
    AffichageSeance lire({bool enseignantEnClasse = false}) =>
        AffichageSeance.depuis(
          laSeance,
          maintenantServeurUtc: maintenantServeurUtc,
          groupeId: groupeId,
          horlogeClasse: horlogeClasse,
          enseignantEnClasse: enseignantEnClasse,
        );
    final AffichageSeance affichage = lire(
      enseignantEnClasse: enseignantLuEnClasse(ref, lire().seanceASuivre),
    );
    // Avant la porte du serveur, l'heure d'ouverture de la salle ; le bouton
    // pour y entrer vit hors de la carte.
    final bool aVenir = affichage.etat == EtatSeanceFamille.aVenir;
    final String? ouvre = aVenir ? heureOuvertureSalle(laSeance) : null;
    final DateTime? maintenant = maintenantServeurUtc;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        RendezVousFamille(
          surtitre: surtitre,
          affichage: affichage,
          maintenantUtc: maintenant,
          onRecharger: onRecharger,
        ),
        if (ouvre != null) ...<Widget>[
          Ecart.vSm,
          Text(
            // L'avant-salle d'abord, la classe 5 minutes avant.
            t.avantSalle.carteOuvre(
              heure: ouvre,
              classe: heureOuvertureClasse(laSeance) ?? ouvre,
            ),
            key: CarteClasseSeance.salleOuvreKey,
            style: discret,
          ),
        ],
        // Le conseil d'appareil ne sert plus le jour du cours.
        if (aVenir &&
            maintenant != null &&
            laSeance.debutUtc.difference(maintenant) >
                const Duration(days: 1)) ...<Widget>[
          Ecart.vMd,
          const ConseilAppareil(),
        ],
      ],
    );
  }
}

/// L'heure en grand, l'enseignant en classe, et ce que l'heure ne sait pas
/// dire (annulee, finie, ouverture non verifiee).
class RendezVousFamille extends StatelessWidget {
  /// Cree le bloc.
  const RendezVousFamille({
    required this.surtitre,
    required this.affichage,
    required this.maintenantUtc,
    super.key,
    this.onRecharger,
  });

  /// « Yasmine · An-Nour · Sayyid Idris ».
  final String surtitre;

  /// Ce qu'il faut afficher.
  final AffichageSeance affichage;

  /// L'instant serveur, `null` sans horloge serveur.
  final DateTime? maintenantUtc;

  /// Relit l'ouverture de la salle.
  final VoidCallback? onRecharger;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final EtatSeanceFamille etat = affichage.etat;
    final bool annulee =
        etat == EtatSeanceFamille.annulee ||
        etat == EtatSeanceFamille.annuleeTardive;
    // L'heure en grand dit deja quand ; la ligne d'etat ne reste que pour ce
    // qu'elle ne sait pas dire.
    final bool quandDit = switch (etat) {
      EtatSeanceFamille.aVenir => affichage.restant != null,
      EtatSeanceFamille.salleOuverte || EtatSeanceFamille.enDirect => true,
      _ => false,
    };
    final Widget? pastille = switch (etat) {
      EtatSeanceFamille.aVenir ||
      EtatSeanceFamille.salleOuverte ||
      EtatSeanceFamille.enDirect => null,
      _ => affichage.widgetPastille,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (pastille != null) ...<Widget>[
          Align(alignment: AlignmentDirectional.centerStart, child: pastille),
          Ecart.vMd,
        ],
        EnTeteRendezVous(
          surtitre: surtitre,
          debutUtc: affichage.debutUtc!,
          heure: affichage.heure,
          date: affichage.date,
          lieu: affichage.fuseau,
          classe: affichage.horlogeClasse,
          enCours: etat == EtatSeanceFamille.enDirect
              ? affichage.ligneEtat
              : null,
          maintenantUtc: quandDit || annulee ? maintenantUtc : null,
          annulee: annulee,
          finie: !quandDit,
        ),
        if (!annulee) LigneRemplacantSeance(seanceId: affichage.seanceId),
        LigneAbsenceAnnoncee(notee: affichage.absenceADire),
        if (!quandDit) ...<Widget>[
          Ecart.vMd,
          Text(
            affichage.ligneEtat,
            style: palette.inkStrong.applyTo(
              textes.bodyLarge ?? const TextStyle(),
            ),
          ),
        ],
        LigneEnseignantEnClasse(
          seanceId: affichage.seanceASuivre,
          entreePossible: !affichage.essaiSeulement,
        ),
        // Le motif ecrit sur la seance annulee, resume puis « Lire la suite »
        // quand il est long (regle 7).
        if (affichage.raisonAnnulation case final String raison) ...<Widget>[
          Ecart.vSm,
          LigneRaisonSeance(
            key: ClesSeance.motif,
            raison: raison,
            repliable: true,
          ),
        ],
        if (affichage.aRecharger && onRecharger != null) ...<Widget>[
          Ecart.vSm,
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: LienFleche(
              key: ClesSeance.recharger,
              libelle: t.miseAJour.recharger,
              onPress: onRecharger!,
            ),
          ),
        ],
      ],
    );
  }
}
