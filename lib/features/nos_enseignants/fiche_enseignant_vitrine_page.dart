// NOS-ENSEIGNANTS : la fiche d'une personne, ouverte depuis la liste. C'est un
// detail de profil : le pays du fuseau horaire s'y lit, nom ecrit en entier et
// drapeau a cote (`PaysEnseignant.duFuseau`, decision du directeur du 03/12/2026,
// 21 h 40 UTC : un seul pays, celui du fuseau ; le drapeau seulement dans le
// detail d'un profil, jamais sur un avatar).
//
// Ce que la fiche montre, et rien d'autre : le prenom et l'initiale du nom, la
// photo, « Enseignant(e) de l'academie » (jamais un statut interne), les langues, le pays du
// fuseau, le genre, le mot de presentation, le parcours coranique declare.
// Jamais : nom complet, coordonnees, piece d'identite, versement, note interne.
//
// Les cinq etats : chargement (squelette), contenu, personne absente (« n'est
// plus presentee »), erreur (« Reessayer »), hors ligne (bandeau de la page).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/isolat_bidi.dart';
import '../../core/i18n/isolation_bidi.dart';
import '../../core/i18n/pays_du_fuseau.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/avatar_nom.dart';
import '../../core/widgets/bloc_asynchrone.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/groupe_reglages.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/pays_enseignant.dart';
import '../../core/widgets/skeleton.dart';
import '../compte/carte_rubriques.dart' show ColonneSousPage;
import 'libelles_nos_enseignants.dart';
import 'port_nos_enseignants.dart';

/// La fiche d'une personne de « Nos enseignants ».
class FicheEnseignantVitrinePage extends ConsumerWidget {
  /// Cree la fiche de la personne [id]. [onRetour] ramene a la liste.
  const FicheEnseignantVitrinePage({
    required this.id,
    super.key,
    this.onRetour,
  });

  /// L'identifiant de profil de la personne.
  final String id;

  /// Le retour a la liste.
  final VoidCallback? onRetour;

  /// La cle de la page.
  static const Key clePage = ValueKey<String>('nos-enseignants-fiche');

  /// La cle de la ligne du pays.
  static const Key clePays = ValueKey<String>('nos-enseignants-fiche-pays');

  /// La cle du mot de presentation.
  static const Key cleMot = ValueKey<String>('nos-enseignants-fiche-mot');

  /// La cle du parcours declare.
  static const Key cleParcours = ValueKey<String>(
    'nos-enseignants-fiche-parcours',
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool permis = ref.watch(peutOuvrirNosEnseignantsProvider);
    if (!permis) {
      return PageShell(
        key: clePage,
        titre: t.nosEnseignants.fiche.titre,
        onRetour: onRetour,
        child: EmptyState(
          message: t.nosEnseignants.indisponible,
          registre: RegistreVide.subi,
          icone: AppIcons.verrou,
        ),
      );
    }
    final AsyncValue<FicheEnseignantVitrine?> lue = ref.watch(
      ficheVitrineProvider(id),
    );
    final String? nom = lue.value?.personne.nomAffiche;
    final String titre = nom == null
        ? t.nosEnseignants.fiche.titre
        : isolerSens(nom);
    return PageShell(
      key: clePage,
      titre: titre,
      onRetour: onRetour,
      child: ColonneSousPage(
        child: BlocAsynchrone<FicheEnseignantVitrine?>(
          valeur: lue,
          squelette: const Skeleton.liste(lignes: 5),
          titreEchec: t.nosEnseignants.fiche.erreur,
          onReessayer: () => ref.invalidate(ficheVitrineProvider(id)),
          construire: (FicheEnseignantVitrine? fiche) => fiche == null
              ? EmptyState(
                  key: const ValueKey<String>('nos-enseignants-fiche-absente'),
                  message: t.nosEnseignants.fiche.introuvable,
                  invitation: t.nosEnseignants.fiche.introuvableDetail,
                  libelleAction: onRetour == null
                      ? null
                      : t.nosEnseignants.fiche.retour,
                  onAction: onRetour,
                  registre: onRetour == null
                      ? RegistreVide.subi
                      : RegistreVide.actionnable,
                  icone: AppIcons.rienAAfficher,
                )
              : _ContenuFiche(fiche: fiche),
        ),
      ),
    );
  }
}

class _ContenuFiche extends StatelessWidget {
  const _ContenuFiche({required this.fiche});

  final FicheEnseignantVitrine fiche;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final TextStyle corps = textes.bodyMedium ?? const TextStyle();
    final EnseignantVitrine p = fiche.personne;
    final String langues = languesVitrine(p.langues);
    final String? genre = libelleGenreVitrine(p.genre);
    final bool paysConnu = paysDuFuseau(fiche.fuseau) != null;
    final ParcoursDeclare parcours = fiche.parcours;
    final String? memorisation = libelleMemorisation(parcours.memorisation);
    final String? lecture = libelleLecture(parcours.lecture);
    final String? riwayat = libelleRiwayat(parcours.riwayat);
    final String? ijaza = libelleIjaza(parcours.ijaza);
    final List<LigneRubrique> lignesParcours = <LigneRubrique>[
      if (memorisation != null)
        LigneRubrique(
          icone: AppIcons.coran,
          libelle: t.nosEnseignants.fiche.memorisation,
          valeur: memorisation,
        ),
      if (lecture != null)
        LigneRubrique(
          icone: AppIcons.reciter,
          libelle: t.nosEnseignants.fiche.lecture,
          valeur: lecture,
        ),
      if (riwayat != null)
        LigneRubrique(
          icone: AppIcons.livreOuvert,
          libelle: t.nosEnseignants.fiche.riwayat,
          valeur: riwayat,
        ),
      if (ijaza != null)
        LigneRubrique(
          icone: AppIcons.etoile,
          libelle: t.nosEnseignants.fiche.ijaza,
          valeur: ijaza,
        ),
    ];
    final String? mot = fiche.mot;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: AvatarNom.enLigne(
            prenom: p.prenom,
            nom: isolerSens(p.nomAffiche),
            role: libelleEnseignantVitrine(p),
            personneId: p.id,
            diametre: AppAvatar.grand,
          ),
        ),
        Ecart.vLg,
        GroupeReglages(
          lignes: <LigneRubrique>[
            if (langues.isNotEmpty)
              LigneRubrique(
                icone: AppIcons.bulle,
                libelle: t.nosEnseignants.fiche.langues,
                valeur: langues,
              ),
            if (paysConnu)
              LigneRubrique(
                cle: FicheEnseignantVitrinePage.clePays,
                icone: AppIcons.langue,
                libelle: t.nosEnseignants.fiche.pays,
                marque: PaysEnseignant.duFuseau(
                  fuseau: fiche.fuseau,
                  style: palette.inkMuted.applyTo(corps),
                ),
              ),
            if (genre != null)
              LigneRubrique(
                icone: AppIcons.profil,
                libelle: t.nosEnseignants.fiche.genre,
                valeur: genre,
              ),
          ],
        ),
        if (mot != null) ...<Widget>[
          Ecart.vLg,
          Semantics(
            container: true,
            child: AppCard(
              key: FicheEnseignantVitrinePage.cleMot,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(t.nosEnseignants.fiche.mot, style: textes.titleSmall),
                  Ecart.vSm,
                  // Le mot garde le sens de son ecriture, ligne a ligne.
                  Text(
                    isolerDonnee(mot),
                    style: palette.inkStrong.applyTo(corps),
                  ),
                ],
              ),
            ),
          ),
        ],
        if (lignesParcours.isNotEmpty) ...<Widget>[
          Ecart.vLg,
          GroupeReglages(
            key: FicheEnseignantVitrinePage.cleParcours,
            titre: t.nosEnseignants.fiche.parcours,
            lignes: lignesParcours,
          ),
          Ecart.vSm,
          Text(
            t.nosEnseignants.fiche.parcoursDetail,
            style: palette.inkMuted.applyTo(corps),
          ),
        ],
      ],
    );
  }
}
