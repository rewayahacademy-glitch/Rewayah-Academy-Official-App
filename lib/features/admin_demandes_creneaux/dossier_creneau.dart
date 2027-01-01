/// Le dossier d'un creneau de demandes, a la place de la liste « Par creneau »
/// (maquette B : « la liste en pleine page, puis le dossier a sa place »,
/// precedent et suivant pour enchainer sans revenir).
///
/// Ce qu'il montre, sans rien calculer : la phrase d'etat du creneau (lue des
/// drapeaux du serveur), ce qui manque face au reglage du minimum d'ouverture
/// (`groupe.minimum_lancement`, rendu par le serveur dans `seuil`) et au
/// maximum d'une classe (`groupe.capacite_*`, rendu dans `taille_classe`), ses
/// eleves (chacun ouvre sa demande), et ses enseignants possibles, lus par le
/// moteur. Le geste : « Creer la classe avec ces demandes », seulement quand le
/// serveur le permet.
///
/// Regarder n'ecrit rien : ouvrir le dossier ne fait qu'une lecture.
///
/// Etats des enseignants : chargement (`Skeleton`), contenu, vide, erreur («
/// Reessayer »), droit manquant (`EtatSysteme`).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../../core/gestion_eleves/port_conseils.dart';
import '../../core/gestion_eleves/port_demandes_creneaux.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/offres/offre_horaire.dart' show LangueCours;
import '../../core/tc_groupe/libelles_tc_groupe.dart' show LibellesGroupe;
import '../../core/tc_horloge/creneau_chez_moi.dart'
    show fuseauxDesCreneaux;
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/avatar_nom.dart';
import '../../core/widgets/barre_precedent_suivant.dart';
import '../../core/widgets/entete_page.dart' show DisqueRetour;
import '../../core/widgets/etat_systeme.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/ligne_cle_valeur.dart';
import '../../core/widgets/pile_cartes.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/status_pill.dart';
import '../parcours_offres/libelles_vitrine.dart' show joindre, majuscule;
import 'libelles_demandes_creneaux.dart';

/// Le projet de classe d'un creneau, tel que le moteur le lit
/// (`enseignants_conseilles`, `p_projet`). L'egalite porte sur la cle du
/// creneau : une relecture de la liste ne relance pas la lecture.
@immutable
class ProjetCreneau {
  /// Cree le projet du creneau [g].
  ProjetCreneau(GroupeCreneau g) : cle = g.cle, projet = projetDuCreneau(g);

  /// La cle du creneau.
  final String cle;

  /// Le projet envoye au moteur.
  final Map<String, Object?> projet;

  @override
  bool operator ==(Object other) => other is ProjetCreneau && other.cle == cle;

  @override
  int get hashCode => cle.hashCode;
}

/// Le projet d'une classe pas encore creee, depuis un creneau : son public,
/// le genre de la classe (`hommes` ou `femmes`, comme une classe creee depuis
/// des demandes), sa langue, son fuseau, ses jours et heures, ses eleves.
/// Pure.
Map<String, Object?> projetDuCreneau(GroupeCreneau g) {
  final bool chezFamille = g.creneauFamille.isNotEmpty;
  final List<JourHeure> creneau = chezFamille
      ? g.creneauFamille
      : g.creneauParis;
  return <String, Object?>{
    'type_public': g.public.typePublic,
    'genre_public': switch (g.public.cote) {
      'garcons' || 'hommes' => 'hommes',
      'filles' || 'femmes' => 'femmes',
      _ => null,
    },
    'langue_code': g.langue,
    'fuseau': chezFamille ? g.fuseauFamille : 'Europe/Paris',
    // L'heure et sa minute : 19 h 30 n'est pas 19 h.
    'creneaux': <Map<String, int>>[
      for (final JourHeure c in creneau)
        <String, int>{'jour': c.jour, 'heure': c.heure, 'minute': c.minute},
    ],
    'eleves': <String>[
      for (final DemandeDuCreneau d in g.demandes)
        if (d.eleveId.isNotEmpty) d.eleveId,
    ],
  };
}

/// Les enseignants possibles d'un creneau, lus une fois a l'ouverture du
/// dossier (lecture seule).
final FutureProviderFamily<EnseignantsDuCreneau, ProjetCreneau>
enseignantsDuCreneauProvider = FutureProvider.autoDispose
    .family<EnseignantsDuCreneau, ProjetCreneau>(
      (Ref ref, ProjetCreneau p) =>
          ref.watch(portConseilsProvider).enseignantsPourCreneau(p.projet),
    );

/// Ce qui manque a un creneau pour ouvrir sa classe, dans l'ordre ou il faut
/// le regler. Rien n'est decide ici : chaque manque se lit dans un nombre ou un
/// drapeau du serveur. Pure.
List<String> manquesDuCreneau(GroupeCreneau g) {
  final k = t.cy.dossier;
  return <String>[
    if (g.nbDemandes < g.seuil)
      LibellesGroupe.insecable(
        k.manqueEleves(
          n: g.seuil - g.nbDemandes,
          nb: '${g.nbDemandes}',
          seuil: '${g.seuil}',
        ),
      ),
    if (g.familles != null && g.familles! <= 1) k.manqueFamille,
    if (g.enseignantsActifs <= 0)
      g.creerPossible ? k.manqueEnseignantCreer : k.manqueEnseignant,
  ];
}

/// Les enseignants d'un creneau en une phrase, la meme dans la ligne de la
/// liste, le dossier du creneau et la page d'une demande : « 1 enseignant
/// libre » (les actifs seulement), puis « 1 candidat a recevoir », jamais l'un
/// pour l'autre. Dans une phrase ([enTete] faux), elle commence en minuscule.
/// Le serveur arrete ses nombres a 21 : au-dela de 20, « plus de 20 », sauf si
/// [candidatsLus] donne le nombre entier, celui du moteur, qui passe devant.
/// Pure.
String phraseEnseignantsCreneau(
  int libres, {
  int candidats = 0,
  int? candidatsLus,
  bool enTete = true,
}) {
  final k = t.cy.dossier;
  final int aRecevoir = candidatsLus ?? candidats;
  final String phrase = LibellesGroupe.insecable(
    joindre(<String>[
      if (libres <= 0)
        k.aucunEnseignantLibre
      else if (libres > 20)
        k.plusDe20Libres
      else
        k.enseignantsLibres(n: libres),
      if (candidatsLus == null && candidats > 20)
        k.plusDe20Candidats
      else if (aRecevoir > 0)
        k.candidatsARecevoir(n: aRecevoir),
    ]),
  );
  return enTete ? majuscule(phrase) : phrase;
}

/// La phrase d'etat du creneau, la meme que la pastille de la liste, dite en
/// une phrase (qui, quoi, combien). Pure.
String phraseEtatCreneau(GroupeCreneau g, {int? candidatsLus}) {
  final k = t.cy.dossier;
  final String nb = '${g.nbDemandes}';
  final String seuil = '${g.seuil}';
  // Le meme fait, la meme phrase : « 1 enseignant libre », comme la colonne
  // de la liste et la page d'une demande.
  final String ens = phraseEnseignantsCreneau(
    g.enseignantsActifs,
    candidats: g.candidatsARecevoir,
    candidatsLus: candidatsLus,
    enTete: false,
  );
  return LibellesGroupe.insecable(switch (g) {
    GroupeCreneau(pretAvecActif: true, creerPossible: true) => k.phrasePret(
      nb: nb,
      seuil: seuil,
      ens: ens,
    ),
    GroupeCreneau(seuilAtteint: true) => k.phraseSeuil(
      nb: nb,
      seuil: seuil,
      ens: ens,
    ),
    _ => k.phraseAttente(nb: nb, seuil: seuil, ens: ens),
  });
}

/// Le dossier d'un creneau.
class DossierCreneau extends ConsumerWidget {
  /// Cree le dossier du creneau [groupe], a la [position] (de 1 a [total]).
  const DossierCreneau({
    required this.groupe,
    required this.position,
    required this.total,
    required this.lues,
    required this.onRetour,
    required this.onCreer,
    required this.onOuvrirDemande,
    this.onPrecedent,
    this.onSuivant,
    super.key,
  });

  /// Le creneau.
  final GroupeCreneau groupe;

  /// Sa position dans la liste lue, a partir de 1.
  final int position;

  /// Le nombre de creneaux lus.
  final int total;

  /// Les langues de cours, pour dire la langue en mots.
  final List<LangueCours> lues;

  /// Revenir a la liste, a la meme place.
  final VoidCallback onRetour;

  /// Le creneau precedent, `null` au premier.
  final VoidCallback? onPrecedent;

  /// Le creneau suivant, `null` au dernier.
  final VoidCallback? onSuivant;

  /// « Creer la classe avec ces demandes ».
  final Future<void> Function(GroupeCreneau g) onCreer;

  /// Ouvrir une demande du creneau.
  final ValueChanged<String> onOuvrirDemande;

  /// En deca, une seule colonne.
  static const double largeurDeuxColonnes = 900;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    fuseauxDesCreneaux(ref, <String>[?groupe.fuseauFamille]);
    final k = t.cy.dossier;
    final Widget barre = Wrap(
      key: const ValueKey<String>('cy-dossier-barre'),
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppSpacing.lg,
      runSpacing: AppSpacing.sm,
      children: <Widget>[
        // Le disque de retour commun (celui de l'en-tete des pages), pas un
        // lien a fleche vers l'avant.
        DisqueRetour(
          key: const ValueKey<String>('cy-dossier-retour'),
          libelleSemantique: k.retour,
          onPress: onRetour,
        ),
        BarrePrecedentSuivant(
          etendue: false,
          garderPlace: false,
          position: LibellesGroupe.insecable(
            k.position(n: '$position', total: '$total'),
          ),
          libellePrecedent: k.precedent,
          libelleSuivant: k.suivant,
          onPrecedent: onPrecedent,
          onSuivant: onSuivant,
        ),
      ],
    );
    // Un seul nombre de candidats sur le dossier : celui de la liste a cote.
    final Widget etat = _carteEtat(
      context,
      ref
          .watch(enseignantsDuCreneauProvider(ProjetCreneau(groupe)))
          .value
          ?.aRecevoir,
    );
    final Widget eleves = _carteEleves(context);
    final Widget enseignants = _CarteEnseignants(groupe: groupe);
    final Widget? gestes = groupe.creerPossible ? _carteGestes() : null;
    return LayoutBuilder(
      key: ValueKey<String>('cy-dossier-${groupe.cle}'),
      builder: (BuildContext _, BoxConstraints c) {
        if (c.maxWidth < largeurDeuxColonnes) {
          return PileCartes(
            children: <Widget>[barre, etat, eleves, enseignants, ?gestes],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            barre,
            Ecart.vLg,
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(child: PileCartes(children: <Widget>[etat, eleves])),
                Ecart.hXl,
                SizedBox(
                  width: AppPage.largeurVolet,
                  child: PileCartes(children: <Widget>[?gestes, enseignants]),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  TextStyle _muet(BuildContext c) =>
      AppPalette.of(c).inkMuted
          .applyTo(Theme.of(c).textTheme.bodyMedium ?? const TextStyle());

  Widget _carteEtat(BuildContext context, int? candidatsLus) {
    final k = t.cy.dossier;
    final GroupeCreneau g = groupe;
    final List<String> manques = manquesDuCreneau(g);
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    return AppCard(
      key: const ValueKey<String>('cy-dossier-etat'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          SectionHeader(titre: k.titre),
          Ecart.vSm,
          StatusPill(
            key: const ValueKey<String>('cy-dossier-pastille'),
            libelle: g.pretAvecActif
                ? t.cy.creneau.pret
                : g.seuilAtteint
                ? t.cy.creneau.seuilAtteint
                : t.cy.creneau.enAttente,
            ton: g.pretAvecActif
                ? TonEtat.succes
                : g.seuilAtteint
                ? TonEtat.avertissement
                : TonEtat.neutre,
          ),
          Ecart.vSm,
          Text(
            phraseEtatCreneau(g, candidatsLus: candidatsLus),
            key: const ValueKey<String>('cy-dossier-phrase'),
            style: textes.bodyMedium,
          ),
          Ecart.vMd,
          LigneCleValeur(
            cle: t.cy.creneau.creneau,
            valeur: creneauDeuxHeures(g.creneauFamille, g.fuseauFamille, paris: g.creneauParis),
          ),
          LigneCleValeur(
            cle: t.cy.creneau.public,
            valeur: publicEnMots(g.public),
          ),
          LigneCleValeur(
            cle: t.cy.creneau.langue,
            valeur: langueEnMots(g.langue, lues),
          ),
          LigneCleValeur(
            key: const ValueKey<String>('cy-dossier-seuil'),
            cle: k.ouverture,
            valeur: LibellesGroupe.insecable(
              t.cy.creneau.nbSurSeuil(
                nb: '${g.nbDemandes}',
                seuil: '${g.seuil}',
              ),
            ),
          ),
          if (g.tailleClasse case final int taille)
            LigneCleValeur(
              key: const ValueKey<String>('cy-dossier-taille'),
              cle: k.taille,
              valeur: LibellesGroupe.insecable(
                k.tailleValeur(nb: '${g.nbDemandes}', taille: '$taille'),
              ),
            ),
          LigneCleValeur(
            key: const ValueKey<String>('cy-dossier-enseignants-phrase'),
            cle: t.cy.creneau.enseignants,
            valeur: phraseEnseignantsCreneau(
              g.enseignantsActifs,
              candidats: g.candidatsARecevoir,
              candidatsLus: candidatsLus,
            ),
          ),
          Ecart.vMd,
          SectionHeader(titre: k.manque),
          Ecart.vXs,
          if (manques.isEmpty)
            Text(
              k.rienNeManque,
              key: const ValueKey<String>('cy-dossier-rien-ne-manque'),
              style: _muet(context),
            )
          else
            for (final (int i, String m) in manques.indexed)
              Padding(
                key: ValueKey<String>('cy-dossier-manque-$i'),
                padding: const EdgeInsets.only(top: AppSpacing.xs),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    ExcludeSemantics(
                      child: Icon(
                        AppIcons.avertissement.repos,
                        size: AppSpacing.lg,
                        color: palette.inkAlert.asIconTheme().color,
                      ),
                    ),
                    Ecart.hXs,
                    Expanded(child: Text(m, style: textes.bodyMedium)),
                  ],
                ),
              ),
        ],
      ),
    );
  }

  Widget _carteEleves(BuildContext context) {
    final k = t.cy.dossier;
    return AppCard(
      key: const ValueKey<String>('cy-dossier-eleves'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          SectionHeader(titre: k.eleves),
          Ecart.vSm,
          if (groupe.demandes.isEmpty)
            Text(k.elevesVide, style: _muet(context))
          else
            for (final DemandeDuCreneau d in groupe.demandes)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: LienFleche(
                  key: ValueKey<String>('cy-dossier-eleve-${d.id}'),
                  libelle: d.creeLe == null
                      ? (d.prenom ?? t.cy.ligne.sansNom)
                      : t.cy.creneau.demandeDe(
                          prenom: d.prenom ?? t.cy.ligne.sansNom,
                          date: dateDansPhrase(d.creeLe!),
                        ),
                  onPress: () => onOuvrirDemande(d.id),
                ),
              ),
        ],
      ),
    );
  }

  Widget _carteGestes() => AppCard(
    key: const ValueKey<String>('cy-dossier-gestes'),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        SectionHeader(titre: t.cy.detail.gestes),
        Ecart.vMd,
        // Le seul bouton plein de l'ecran (K-56).
        ActionPrincipale(
          key: ValueKey<String>('cy-dossier-creer-${groupe.cle}'),
          libelle: t.cy.creneau.creer,
          onPress: () => unawaited(onCreer(groupe)),
        ),
      ],
    ),
  );
}

/// Les enseignants possibles du creneau, lus par le moteur.
class _CarteEnseignants extends ConsumerWidget {
  const _CarteEnseignants({required this.groupe});

  final GroupeCreneau groupe;

  static String _nom(EnseignantPossible e) {
    final String nom = <String>[
      if (e.prenom case final String p when p.trim().isNotEmpty) p.trim(),
      if (e.nom case final String n when n.trim().isNotEmpty) n.trim(),
    ].join(' ');
    if (nom.isNotEmpty) return nom;
    return e.titrePublic ?? t.cy.dossier.enseignantMasque;
  }

  /// Le genre de l'enseignant, quand il est connu. Le moteur du lot 1-B
  /// (`enseignants_conseilles`, migration `20261213351000`) ne rend aujourd'hui
  /// aucun champ `genre` : [EnseignantPossible.genre] reste nul et ne sert que
  /// si un serveur le rend un jour. Le genre est donc deduit : en mode
  /// creation, le moteur pose un blocage `genre_*` sur tout enseignant dont le
  /// genre ne convient pas a la classe ; sans ce blocage, une classe de femmes
  /// n'a que des enseignantes possibles (« female »), une classe d'hommes que
  /// des enseignants. Un blocage de genre, ou une classe mixte : nul.
  static bool? _femme(EnseignantPossible e, String? genreClasse) {
    switch (e.genre) {
      case 'female':
        return true;
      case 'male':
        return false;
    }
    if (e.blocages.any((String b) => b.startsWith('genre_'))) return null;
    return switch (genreClasse) {
      'femmes' => true,
      'hommes' => false,
      _ => null,
    };
  }

  static String _dossier(EnseignantPossible e, String? genreClasse) {
    final bool f = _femme(e, genreClasse) ?? false;
    final d = t.cy.dossier.dossiers;
    final w = t.cy.dossier.dossiersFemme;
    return switch (e.dossier) {
      'admis' => f ? w.admis : d.admis,
      'a_recevoir_en_entretien' => f ? w.aRecevoir : d.aRecevoir,
      'entretien_planifie' => f ? w.entretienPlanifie : d.entretienPlanifie,
      'decision_en_attente' => f ? w.decisionAttendue : d.decisionAttendue,
      'dossier_a_completer' => f ? w.aCompleter : d.aCompleter,
      'dossier_en_examen' => f ? w.enExamen : d.enExamen,
      'candidature_recue' => f ? w.recue : d.recue,
      _ => f ? w.candidat : d.candidat,
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = t.cy.dossier;
    final ProjetCreneau projet = ProjetCreneau(groupe);
    final AsyncValue<EnseignantsDuCreneau> lue = ref.watch(
      enseignantsDuCreneauProvider(projet),
    );
    final TextStyle muet = AppPalette.of(context).inkMuted
        .applyTo(Theme.of(context).textTheme.bodyMedium ?? const TextStyle());
    final Widget corps;
    if (lue.hasValue) {
      final EnseignantsDuCreneau e = lue.requireValue;
      corps = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (e.lignes.isEmpty)
            Text(
              k.enseignantsVide,
              key: const ValueKey<String>('cy-dossier-enseignants-vide'),
              style: muet,
            )
          else
            for (final EnseignantPossible x in e.lignes)
              Padding(
                key: ValueKey<String>('cy-dossier-enseignant-${x.id}'),
                padding: const EdgeInsets.only(top: AppSpacing.sm),
                child: AvatarNom.enLigne(
                  prenom: _nom(x),
                  role: <String>[
                    _dossier(
                      x,
                      projetDuCreneau(groupe)['genre_public'] as String?,
                    ),
                    if (x.bande == BandeConseil.conseille) k.conseille,
                    if (x.admis)
                      LibellesGroupe.insecable(k.classes(n: x.classes)),
                  ].join(' · '),
                  diametre: AppAvatar.petit,
                ),
              ),
          if (e.aRecevoir > 0) ...<Widget>[
            Ecart.vSm,
            Text(
              LibellesGroupe.insecable(k.aRecevoir(n: e.aRecevoir)),
              key: const ValueKey<String>('cy-dossier-a-recevoir'),
              style: muet,
            ),
          ],
        ],
      );
    } else if (lue.hasError) {
      final Object erreur = lue.error!;
      corps = erreur is PostgrestException && erreur.code == '42501'
          ? EtatSysteme(
              key: const ValueKey<String>('cy-dossier-enseignants-droit'),
              nature: NatureEtat.accesRefuse,
              phrase: k.enseignantsDroit,
            )
          : EtatSysteme(
              key: const ValueKey<String>('cy-dossier-enseignants-erreur'),
              nature: NatureEtat.echecServeur,
              phrase: k.enseignantsErreur,
              onAction: () =>
                  ref.invalidate(enseignantsDuCreneauProvider(projet)),
            );
    } else {
      corps = const Skeleton.liste(lignes: 3);
    }
    return AppCard(
      key: const ValueKey<String>('cy-dossier-enseignants'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          SectionHeader(titre: k.enseignants),
          corps,
        ],
      ),
    );
  }
}
