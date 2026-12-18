// NOS-ENSEIGNANTS : la fiche d'une personne, ouverte depuis la liste. C'est un
// detail de profil : le pays du fuseau horaire s'y lit, nom ecrit en entier et
// drapeau a cote (`PaysEnseignant.duFuseau`, decision du directeur du 03/12/2026,
// 21 h 40 UTC : un seul pays, celui du fuseau ; le drapeau seulement dans le
// detail d'un profil, jamais sur un avatar).
//
// H21 (directeur, 18/12/2026, maquette B, « un mini CV ») : la fiche parle a
// la premiere personne. En haut, « Assalamou alaykum » et la bio, ecrite par
// la personne dans son Compte, ou, sans bio, le texte de l'academie
// (`texteAcademie`). Puis, toujours ecrits par l'academie a partir des
// reponses : « Qui je suis » (le pays et son drapeau, la langue maternelle,
// les langues des cours), « Le Coran » (memorisation, tajwid, ijaza), le
// tableau des riwayat, « Mes eleves » (ages, debutants). En bas, qui a ecrit
// quoi. Rien de negatif : une reponse « aucune » ou « non » n'a pas de ligne.
//
// Jamais : nom de famille (l'initiale seule), ville, age, coordonnees,
// disponibilites, classes voulues, date de debut, paie, versement, etat de la
// candidature, note de la direction, pays d'origine.
//
// Les cinq etats : chargement (squelette), contenu, personne absente (« n'est
// plus presentee »), erreur (« Reessayer »), hors ligne (bandeau de la page).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/accessibilite/texte_sans_coupure.dart'
    show largeurMotLePlusLong;
import '../../core/i18n/isolation_bidi.dart';
import '../../core/i18n/pays_du_fuseau.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/theme/app_gabarit.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/avatar_nom.dart';
import '../../core/widgets/bloc_asynchrone.dart';
import '../../core/widgets/carte_groupee.dart' show FiletCarte;
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/groupe_reglages.dart' show TitreGroupeReglages;
import '../../core/widgets/ligne_cle_valeur.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/pays_enseignant.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/texte_tout_lire.dart';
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

  /// La cle de la carte du haut : « Assalamou alaykum » et la bio.
  static const Key cleBio = ValueKey<String>('nos-enseignants-fiche-bio');

  /// La cle de « Qui je suis ».
  static const Key cleQuiJeSuis = ValueKey<String>(
    'nos-enseignants-fiche-qui-je-suis',
  );

  /// La cle de « Le Coran ».
  static const Key cleCoran = ValueKey<String>('nos-enseignants-fiche-coran');

  /// La cle du tableau des riwayat.
  static const Key cleRiwayat = ValueKey<String>(
    'nos-enseignants-fiche-riwayat',
  );

  /// La cle de « Mes eleves ».
  static const Key cleEleves = ValueKey<String>('nos-enseignants-fiche-eleves');

  /// La cle de la phrase du bas (qui a ecrit quoi).
  static const Key clePied = ValueKey<String>('nos-enseignants-fiche-pied');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool permis = ref.watch(peutOuvrirFicheVitrineProvider(id));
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
    final EnseignantVitrine? personne = lue.value?.personne;
    final String titre = personne == null
        ? t.nosEnseignants.fiche.titre
        : nomVitrine(personne);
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
    final f = t.nosEnseignants.fiche;
    final EnseignantVitrine p = fiche.personne;
    final ParcoursDeclare parcours = fiche.parcours;
    final String? bio = fiche.bio;
    final List<Widget> quiJeSuis = <Widget>[
      if (paysDuFuseau(fiche.fuseau) != null)
        _LignePays(cle: f.habite, fuseau: fiche.fuseau),
      if (langueMaternelleEnLigne(parcours.langueMaternelle)
          case final String langue)
        LigneCleValeur(
          cle: f.langueMaternelle,
          valeur: langue,
          valeurEnFin: true,
        ),
      if (languesEnLigne(p.langues) case final String langues)
        LigneCleValeur(cle: f.expliqueEn, valeur: langues, valeurEnFin: true),
    ];
    final List<Widget> coran = <Widget>[
      if (memorisationEnLigne(parcours.memorisation) case final String m)
        LigneCleValeur(cle: f.memorisation, valeur: m, valeurEnFin: true),
      if (tajwidEnLigne(parcours.lecture) case final String tajwid)
        LigneCleValeur(cle: f.tajwid, valeur: tajwid, valeurEnFin: true),
      if (ijazaEnLigne(parcours.ijaza) case final String ijaza)
        LigneCleValeur(cle: f.ijaza, valeur: ijaza, valeurEnFin: true),
    ];
    final List<LigneRiwaya> riwayat = riwayatEnTable(parcours.riwayat);
    final List<Widget> eleves = <Widget>[
      if (agesEnLigne(parcours.publics) case final String ages)
        LigneCleValeur(cle: f.ages, valeur: ages, valeurEnFin: true),
      if (debutantsEnLigne(parcours.debutants) case final String debutants)
        LigneCleValeur(cle: f.debutants, valeur: debutants, valeurEnFin: true),
    ];
    final TextStyle corps = palette.inkStrong.applyTo(
      textes.bodyLarge ?? const TextStyle(),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: AvatarNom.enLigne(
            prenom: p.prenom,
            nom: nomVitrine(p),
            role: libelleEnseignantVitrine(p),
            personneId: p.id,
            diametre: AppAvatar.grand,
          ),
        ),
        Ecart.vXl,
        AppCard(
          key: FicheEnseignantVitrinePage.cleBio,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Semantics(
                header: true,
                child: Text(
                  f.salutation,
                  style: palette.inkStrong.applyTo(
                    textes.titleMedium ?? const TextStyle(),
                  ),
                ),
              ),
              Ecart.vSm,
              // La bio garde le sens de son ecriture, ligne a ligne ; le
              // texte de l'academie est dans la langue de l'ecran. H24
              // (regle 7 du directeur) : une bio longue montre quatre
              // lignes, puis « Lire la suite » l'ouvre en entier.
              if (bio != null)
                TexteToutLire.portion(isolerDonnee(bio), style: corps)
              else
                Text(texteAcademie(fiche), style: corps),
            ],
          ),
        ),
        if (quiJeSuis.isNotEmpty)
          _Section(
            cle: FicheEnseignantVitrinePage.cleQuiJeSuis,
            titre: f.quiJeSuis,
            lignes: quiJeSuis,
          ),
        if (coran.isNotEmpty)
          _Section(
            cle: FicheEnseignantVitrinePage.cleCoran,
            titre: f.coran,
            lignes: coran,
          ),
        if (riwayat.isNotEmpty) ...<Widget>[
          _Section(
            cle: FicheEnseignantVitrinePage.cleRiwayat,
            titre: f.riwayat.titre,
            lignes: <Widget>[_TableauRiwayat(lignes: riwayat)],
          ),
          Ecart.vSm,
          Text(
            f.riwayat.note,
            style: palette.inkMuted.applyTo(
              textes.bodyMedium ?? const TextStyle(),
            ),
          ),
        ],
        if (eleves.isNotEmpty)
          _Section(
            cle: FicheEnseignantVitrinePage.cleEleves,
            titre: f.eleves,
            lignes: eleves,
          ),
        Ecart.vXxl,
        Text(
          piedDeFiche(fiche),
          key: FicheEnseignantVitrinePage.clePied,
          style: palette.inkMuted.applyTo(
            textes.bodyMedium ?? const TextStyle(),
          ),
        ),
      ],
    );
  }
}

/// Une partie de la fiche : son titre, puis une carte a lignes fines (K-55 :
/// contenus lies, une seule carte).
class _Section extends StatelessWidget {
  const _Section({
    required this.cle,
    required this.titre,
    required this.lignes,
  });

  final Key cle;
  final String titre;
  final List<Widget> lignes;

  @override
  Widget build(BuildContext context) => Padding(
    key: cle,
    padding: const EdgeInsetsDirectional.only(top: AppSpacing.xxl),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        TitreGroupeReglages(titre),
        Ecart.vSm,
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              for (final (int i, Widget ligne) in lignes.indexed) ...<Widget>[
                if (i > 0) const FiletCarte(),
                ligne,
              ],
            ],
          ),
        ),
      ],
    ),
  );
}

/// « J'habite » et le pays du fuseau, drapeau a cote du nom
/// (`PaysEnseignant.duFuseau`, le seul composant qui montre un drapeau) : la
/// meme disposition que `LigneCleValeur`, qui ne prend qu'un texte.
class _LignePays extends StatelessWidget {
  const _LignePays({required this.cle, required this.fuseau});

  final String cle;
  final String? fuseau;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final TextStyle styleCle = palette.inkMuted.applyTo(
      textes.bodyMedium ?? const TextStyle(),
    );
    return MergeSemantics(
      key: FicheEnseignantVitrinePage.clePays,
      child: _DeuxColonnes(
        texteDebut: cle,
        styleDebut: styleCle,
        finAuBord: true,
        debut: Text(cle, style: styleCle),
        fin: PaysEnseignant.duFuseau(
          fuseau: fuseau,
          style: palette.inkStrong.applyTo(
            textes.bodyLarge ?? const TextStyle(),
          ),
        ),
      ),
    );
  }
}

/// Deux colonnes, la premiere sur deux cinquiemes et la seconde sur trois,
/// separees de `AppSpacing.lg` : la regle de `LigneCleValeur`. Empilees des
/// que le texte est agrandi (`AppGabarit.seuilTexteColonne`) ou que le mot le
/// plus long de [texteDebut] ne tient pas dans sa colonne : a 320 points et
/// texte x2, deux colonnes couperaient « J'habite » ou « Warsh ».
class _DeuxColonnes extends StatelessWidget {
  const _DeuxColonnes({
    required this.debut,
    required this.fin,
    required this.texteDebut,
    required this.styleDebut,
    this.finAuBord = false,
  });

  final Widget debut;
  final Widget fin;

  /// Le texte de la premiere colonne, mesure pour choisir la disposition.
  final String texteDebut;
  final TextStyle styleDebut;

  /// Vrai : cote a cote, la seconde colonne se pose au bord de fin.
  final bool finAuBord;

  @override
  Widget build(BuildContext context) {
    final TextScaler echelle = MediaQuery.textScalerOf(context);
    final bool grandTexte =
        echelle.scale(AppSpacing.lg) / AppSpacing.lg >=
        AppGabarit.seuilTexteColonne;
    final double motLong = largeurMotLePlusLong(
      context,
      texteDebut,
      styleDebut,
      echelle,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: LigneCleValeur.margeVerticale,
      ),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints c) {
          final double colonne = (c.maxWidth - AppSpacing.lg) * 2 / 5;
          final bool empilee =
              grandTexte || (c.maxWidth.isFinite && motLong > colonne - 2);
          if (empilee) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[debut, Ecart.vXs, fin],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(flex: 2, child: debut),
              Ecart.hLg,
              Expanded(
                flex: 3,
                child: finAuBord
                    ? Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: fin,
                      )
                    : fin,
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Le tableau des riwayat : « Riwaya » et « Transmise d'après », une ligne par
/// riwaya declaree, dans l'ordre des dix lecteurs.
class _TableauRiwayat extends StatelessWidget {
  const _TableauRiwayat({required this.lignes});

  final List<LigneRiwaya> lignes;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final f = t.nosEnseignants.fiche.riwayat;
    final TextStyle entete = palette.inkMuted.applyTo(
      textes.bodySmall ?? const TextStyle(),
    );
    final TextStyle styleRiwaya = palette.inkStrong.applyTo(
      textes.titleSmall ?? const TextStyle(),
    );
    // La premiere colonne se mesure sur tous ses mots a la fois : l'en-tete
    // et toutes les riwayat passent ensemble cote a cote, ou s'empilent
    // ensemble (une colonne ne change pas de forme d'une ligne a l'autre).
    final String toutesRiwayat = lignes
        .map((LigneRiwaya l) => l.riwaya)
        .join(' ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        ExcludeSemantics(
          child: _DeuxColonnes(
            texteDebut: toutesRiwayat,
            styleDebut: styleRiwaya,
            debut: Text(f.riwaya, style: entete),
            fin: Text(f.transmise, style: entete),
          ),
        ),
        for (final LigneRiwaya l in lignes) ...<Widget>[
          const FiletCarte(),
          MergeSemantics(
            key: ValueKey<String>('nos-enseignants-fiche-riwaya-${l.code}'),
            child: _DeuxColonnes(
              texteDebut: toutesRiwayat,
              styleDebut: styleRiwaya,
              debut: Text(l.riwaya, style: styleRiwaya),
              fin: Text(
                l.lecteur,
                style: palette.inkMuted.applyTo(
                  textes.bodyMedium ?? const TextStyle(),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
