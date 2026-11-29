// L'arbre d'une famille (DECISIONS-ARBITREES F5, directeur, 28/11/2026 : « une
// arborescence visuelle qui permet de visualiser les liens entre tuteur et
// enfants »).
//
// Le titulaire est la racine. Dessous, d'un trait : le second adulte, puis les
// enfants, puis les autres adultes qui apprennent. Un adulte qui apprend
// porte, sous sa carte, sa propre fiche d'eleve. Chaque carte qui a une
// personne a ouvrir est touchable ; aucune ne l'est sans fiche (aucun
// controle qui ne mene nulle part). Les traits sont des bordures de
// `AppPalette`, jamais une couleur litterale.

import 'package:flutter/material.dart';

import '../../core/gestion_eleves/modeles_eleves_familles.dart';
import '../../core/gestion_eleves/modeles_personnes.dart';
import '../../core/i18n/identifiant_insecable.dart';
import '../../core/i18n/isolat_bidi.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/avatar_tile.dart';
import '../../core/widgets/status_pill.dart';
import '../admin_eleves/libelles_eleves.dart';

/// Un noeud a dessiner, deja prepare.
class _Noeud {
  const _Noeud({
    required this.cle,
    required this.role,
    required this.prenom,
    required this.nom,
    this.detail,
    this.phase,
    this.signaux = const <SignalEleve>[],
    this.etiquette,
    this.ouvrir,
    this.enfants = const <_Noeud>[],
  });

  final Key cle;
  final String role;
  final String prenom;
  final String nom;
  final String? detail;
  final PhaseEleve? phase;
  final List<SignalEleve> signaux;
  final String? etiquette;
  final VoidCallback? ouvrir;
  final List<_Noeud> enfants;
}

/// L'arbre d'une [Famille].
class ArbreFamille extends StatelessWidget {
  /// Cree l'arbre. [onOuvrirEleve] recoit l'identifiant du profil d'eleve.
  const ArbreFamille({
    required this.famille,
    required this.onOuvrirEleve,
    super.key,
  });

  /// La famille lue du serveur.
  final Famille famille;

  /// Ouvre le dossier d'un eleve.
  final void Function(String eleveId) onOuvrirEleve;

  /// La plus grande largeur d'une carte : au-dela, un grand ecran laisserait
  /// une carte de telephone etiree.
  static const double largeurCarte = 520;

  /// La cle de la carte d'une personne (adulte : son profil ; enfant : son
  /// profil d'eleve).
  static Key cleNoeud(String id) => ValueKey<String>('arbre-$id');

  _Noeud _eleve(NoeudEnfant e, String role) => _Noeud(
    cle: cleNoeud(e.id),
    role: role,
    prenom: e.prenom,
    nom: e.nom,
    detail: _detailEleve(e),
    phase: e.phase,
    signaux: e.signaux,
    ouvrir: () => onOuvrirEleve(e.id),
  );

  String? _detailEleve(NoeudEnfant e) {
    final List<String> p = <String>[
      ?e.matricule,
      ?e.classe?.libelle,
      if (e.anneeNaissance != null)
        t.ge.personnes.ageAnnee(annee: '${e.anneeNaissance}'),
    ];
    return p.isEmpty ? null : p.join(' · ');
  }

  _Noeud _adulte(NoeudAdulte a, String role) {
    final NoeudEnfant? fiche = a.eleve;
    return _Noeud(
      cle: cleNoeud(a.id),
      role: role,
      prenom: a.prenom,
      nom: a.nom,
      detail: a.matricule,
      etiquette: a.invitationStatut == null
          ? (a.apprend ? t.ge.familles.page.apprend : null)
          : t.ge.familles.page.invitation(statut: a.invitationStatut!),
      enfants: <_Noeud>[
        if (fiche != null) _eleve(fiche, t.ge.familles.page.roleAutreAdulte),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final _Noeud racine = _Noeud(
      cle: cleNoeud(famille.titulaire.id),
      role: t.ge.familles.page.roleTitulaire,
      prenom: famille.titulaire.prenom,
      nom: famille.titulaire.nom,
      detail: famille.titulaire.matricule,
      etiquette: famille.titulaire.apprend ? t.ge.familles.page.apprend : null,
      enfants: <_Noeud>[
        if (famille.titulaire.eleve != null)
          _eleve(famille.titulaire.eleve!, t.ge.familles.page.roleAutreAdulte),
        if (famille.secondAdulte != null)
          _adulte(famille.secondAdulte!, t.ge.familles.page.roleSecondAdulte),
        for (final NoeudEnfant e in famille.enfants)
          _eleve(e, t.ge.familles.page.roleEnfant),
        for (final NoeudAdulte a in famille.autresAdultes)
          _adulte(a, t.ge.familles.page.roleAutreAdulte),
      ],
    );
    return _Branches(noeud: racine);
  }
}

/// Un noeud et, dessous, ses enfants relies par un trait.
class _Branches extends StatelessWidget {
  const _Branches({required this.noeud});

  final _Noeud noeud;

  @override
  Widget build(BuildContext context) {
    final int n = noeud.enfants.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _CarteNoeud(noeud: noeud),
        for (int i = 0; i < n; i++)
          _Trait(
            derniere: i == n - 1,
            child: _Branches(noeud: noeud.enfants[i]),
          ),
      ],
    );
  }
}

/// Le trait vertical (continu, ou arrete au milieu pour la derniere branche)
/// et le petit trait horizontal qui mene a la carte.
class _Trait extends StatelessWidget {
  const _Trait({required this.child, required this.derniere});

  final Widget child;
  final bool derniere;

  static const double _epaisseur = 2;

  @override
  Widget build(BuildContext context) {
    // Sur un petit ecran, le retrait se reduit : chaque niveau garde de la
    // place pour le nom.
    final double retrait = MediaQuery.sizeOf(context).width < 600
        ? AppSpacing.xxl
        : AppSpacing.xxxl;
    final BorderSide trait = AppPalette.of(context).borderStrong
        .asBorderSide(width: _epaisseur);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SizedBox(
            width: retrait,
            child: Stack(
              children: <Widget>[
                Align(
                  alignment: AlignmentDirectional.topStart,
                  child: FractionallySizedBox(
                    heightFactor: derniere ? 0.5 : 1,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        border: BorderDirectional(start: trait),
                      ),
                      child: const SizedBox(width: _epaisseur),
                    ),
                  ),
                ),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: DecoratedBox(
                    decoration: BoxDecoration(border: Border(top: trait)),
                    child: const SizedBox(
                      width: AppSpacing.xl,
                      height: _epaisseur,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: AppSpacing.sm),
              child: child,
            ),
          ),
        ],
      ),
    );
  }
}

/// La carte d'une personne.
class _CarteNoeud extends StatelessWidget {
  const _CarteNoeud({required this.noeud});

  final _Noeud noeud;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: ArbreFamille.largeurCarte),
        child: _carte(context),
      ),
    );
  }

  Widget _carte(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final String nom = nomComplet(noeud.prenom, noeud.nom);
    return AppCard(
      key: noeud.cle,
      onPress: noeud.ouvrir,
      libelleSemantique: noeud.ouvrir == null
          ? null
          : t.ge.personnes.ouvrirPersonne(nom: nom),
      child: Row(
        children: <Widget>[
          AvatarTile(
            prenom: noeud.prenom,
            diametre: MediaQuery.sizeOf(context).width < 600
                ? AppSpacing.xxxl
                : AppSpacing.xxxl + AppSpacing.lg,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  noeud.role,
                  style: palette.inkMuted.applyTo(textes.labelMedium!),
                ),
                Text(nom, style: textes.titleSmall),
                if (noeud.detail != null)
                  Text(
                    enTeteArabe(identifiantInsecable(noeud.detail!)),
                    style: palette.inkMuted.applyTo(textes.bodyMedium!),
                  ),
                if (noeud.phase != null ||
                    noeud.signaux.isNotEmpty ||
                    noeud.etiquette != null) ...<Widget>[
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.xs,
                    children: <Widget>[
                      if (noeud.phase != null)
                        StatusPill(
                          libelle: libellePhase(noeud.phase!),
                          ton: tonPhase(noeud.phase!),
                        ),
                      for (final SignalEleve s in noeud.signaux)
                        StatusPill(
                          libelle: libelleSignal(s),
                          ton: tonSignal(s),
                        ),
                      if (noeud.etiquette != null)
                        StatusPill(
                          libelle: noeud.etiquette!,
                          ton: TonEtat.accent,
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
