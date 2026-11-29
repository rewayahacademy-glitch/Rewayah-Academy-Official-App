// V1-BRANCHER-NOMS (directeur, 29/11/2026) : ce que les pages Eleves, Familles,
// Famille et le dossier montrent des noms a verifier (`noms_a_verifier`, lot
// V1-NOMS-DOUBLES) : la pastille « Nom a verifier », la vue qui liste
// exactement ces lignes, et le lien de l'enfant avec le titulaire.
//
// Une detection n'est jamais une correction (N2) : rien ici ne change un nom.
// La correction est le geste « Corriger le nom » du dossier, avec un motif.
// Le chiffre de la pastille de filtre est le nombre de lignes de la vue : les
// deux viennent de la meme lecture (`nomsAVerifierParIdProvider`).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/gestion_eleves/modeles_eleves_familles.dart';
import '../../core/gestion_eleves/port_noms.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/identite/lien_titulaire.dart';
import '../../core/identite/nom_a_verifier.dart';
import '../../core/router/routes_gestion_eleves.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/bloc_asynchrone.dart';
import '../../core/widgets/data_collection.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/filter_pill.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/status_pill.dart';
import 'libelles_eleves.dart' show nomComplet;

/// Le profil d'un eleve (`student`) dans `noms_a_verifier`.
const String roleNomEleve = 'student';

/// Le profil d'un titulaire (`guardian`) dans `noms_a_verifier`.
const String roleNomTitulaire = 'guardian';

/// Le motif d'une ligne, dit en mots : un phrase par motif, dans l'ordre du
/// serveur, puis le nom suppose d'une demande ancienne.
String phraseMotifsNom(LigneNomAVerifier l) {
  final k = t.nomsDoubles.verif.motif;
  final List<String> phrases = <String>[
    for (final MotifNom m in l.motifs)
      switch (m) {
        MotifNom.motRepeteDansNom => k.motRepeteDansNom,
        MotifNom.nomDansPrenom => k.nomDansPrenom,
        MotifNom.motRepeteDansPrenom => k.motRepeteDansPrenom,
      },
    if (l.nomSuppose) k.nomSuppose,
  ];
  return phrases.isEmpty ? k.autre : phrases.join(' ');
}

/// Le lien d'un enfant, dit en mots (« nièce », « parent »...) ; nul sans
/// lien : rien n'est suppose.
String? motLien(LienEnfant? lien) {
  if (lien == null) return null;
  final k = t.nomsDoubles.verif.lien;
  return switch (lien.lien) {
    LienTitulaire.parent => k.parent,
    LienTitulaire.grandParent => k.grandParent,
    LienTitulaire.oncleTante => k.oncleTante,
    LienTitulaire.frereSoeur => k.frereSoeur,
    LienTitulaire.autre => lien.precision,
  };
}

/// « Lien avec le titulaire : nièce » ; nul sans lien.
String? phraseLien(LienEnfant? lien) {
  final String? mot = motLien(lien);
  return mot == null ? null : t.nomsDoubles.verif.lien.titre(lien: mot);
}

/// La pastille « Nom a verifier ». Le motif est lu avec elle par le lecteur
/// d'ecran ; il est dit en entier dans la vue et dans le dossier.
class PastilleNomAVerifier extends StatelessWidget {
  /// Cree la pastille de [ligne].
  const PastilleNomAVerifier({required this.ligne, super.key});

  /// Ce que le serveur dit de la personne.
  final LigneNomAVerifier ligne;

  /// La cle de la pastille d'une personne.
  static Key cleDe(String id) => ValueKey<String>('nom-a-verifier-$id');

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: '${t.nomsDoubles.verif.pastille}. ${phraseMotifsNom(ligne)}',
      child: ExcludeSemantics(
        child: StatusPill(
          key: cleDe(ligne.id),
          libelle: t.nomsDoubles.verif.pastille,
          ton: TonEtat.avertissement,
        ),
      ),
    );
  }
}

/// La pastille de filtre « Noms a verifier (n) » : `n` est le nombre de
/// lignes de la vue de ce [role]. Rien n'est rendu quand la lecture a echoue
/// (pas de capacite) ou qu'aucun nom n'est a verifier et que la vue est
/// fermee.
class FiltreNomsAVerifier extends ConsumerWidget {
  /// Cree le filtre.
  const FiltreNomsAVerifier({
    required this.role,
    required this.retenu,
    required this.onPress,
    super.key,
  });

  /// `student` ou `guardian`.
  final String role;

  /// Vrai quand la vue est ouverte.
  final bool retenu;

  /// Ouvre ou ferme la vue.
  final VoidCallback onPress;

  /// La cle du filtre.
  static const Key cle = ValueKey<String>('filtre-noms-a-verifier');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Map<String, LigneNomAVerifier>? lues = ref
        .watch(nomsAVerifierParIdProvider)
        .value;
    if (lues == null) return const SizedBox.shrink();
    final int n = lues.values
        .where((LigneNomAVerifier l) => l.role == role)
        .length;
    if (n == 0 && !retenu) return const SizedBox.shrink();
    return FilterPill(
      key: cle,
      libelle: t.nomsDoubles.verif.filtre,
      compteur: n,
      retenue: retenu,
      onPress: onPress,
    );
  }
}

/// La vue « Noms a verifier » : exactement les lignes de `noms_a_verifier`
/// pour ce [role], une ligne ouvre le dossier (eleve) ou la famille
/// (titulaire). La tete [tete] porte les commandes de la page ; la liste est
/// la page (une seule barre de defilement).
class VueNomsAVerifier extends ConsumerWidget {
  /// Cree la vue.
  const VueNomsAVerifier({required this.role, required this.tete, super.key});

  /// `student` ou `guardian`.
  final String role;

  /// Les commandes de la page, avec le filtre retenu.
  final Widget tete;

  /// La cle de la vue.
  static const Key cle = ValueKey<String>('vue-noms-a-verifier');

  /// La cle d'une ligne.
  static Key cleLigne(String id) => ValueKey<String>('nom-verifier-$id');

  void _ouvrir(BuildContext context, LigneNomAVerifier l) {
    if (l.role == roleNomEleve) {
      context.push(RoutesGestionEleves.elevePour(l.id));
    } else if (l.foyer != null) {
      context.push(RoutesGestionEleves.famillePour(l.foyer!));
    }
  }

  String _nom(LigneNomAVerifier l) => l.prenom == null || l.nom == null
      ? (l.matricule ?? t.nomsDoubles.verif.vue.identiteMasquee)
      : nomComplet(l.prenom!, l.nom!);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<Map<String, LigneNomAVerifier>> lue = ref.watch(
      nomsAVerifierParIdProvider,
    );
    final k = t.nomsDoubles.verif.vue;
    return BlocAsynchrone<Map<String, LigneNomAVerifier>>(
      key: cle,
      valeur: lue,
      squelette: const Skeleton.tableDense(lignes: 6),
      titreEchec: k.erreur,
      onReessayer: () => ref.invalidate(nomsAVerifierParIdProvider),
      construire: (Map<String, LigneNomAVerifier> m) {
        final List<LigneNomAVerifier> lignes = <LigneNomAVerifier>[
          for (final LigneNomAVerifier l in m.values)
            if (l.role == role) l,
        ];
        final Widget intro = Text(
          k.intro,
          style: AppPalette.of(context).inkMuted
              .applyTo(Theme.of(context).textTheme.bodyMedium!),
        );
        final Widget commandes = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Align(alignment: AlignmentDirectional.centerStart, child: tete),
            Ecart.vMd,
            intro,
            Ecart.vMd,
          ],
        );
        if (lignes.isEmpty) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              commandes,
              EmptyState(
                key: const ValueKey<String>('noms-vide'),
                message: k.vide,
                invitation: k.videDetail,
                registre: RegistreVide.subi,
              ),
            ],
          );
        }
        return DataCollection<LigneNomAVerifier>(
          prendTeteDePage: true,
          tete: commandes,
          densiteTelephone: true,
          lignesCartes: true,
          lignes: lignes,
          cle: (LigneNomAVerifier l) => cleLigne(l.id),
          onSelectionner: (LigneNomAVerifier l) => _ouvrir(context, l),
          colonnes: <ColonneDonnees<LigneNomAVerifier>>[
            ColonneDonnees<LigneNomAVerifier>(
              titre: k.colPersonne,
              role: RoleColonne.identifiante,
              flex: 3,
              texte: _nom,
            ),
            ColonneDonnees<LigneNomAVerifier>(
              titre: k.colRole,
              flex: 2,
              texte: (LigneNomAVerifier l) => l.role == roleNomEleve
                  ? t.nomsDoubles.verif.role.student
                  : t.nomsDoubles.verif.role.guardian,
            ),
            ColonneDonnees<LigneNomAVerifier>(
              titre: k.colMotif,
              role: RoleColonne.aPart,
              flex: 6,
              texte: phraseMotifsNom,
              rendu: (BuildContext _, LigneNomAVerifier l) => Wrap(
                spacing: AppSpacing.md,
                runSpacing: AppSpacing.xs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  PastilleNomAVerifier(ligne: l),
                  Text(
                    phraseMotifsNom(l),
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
