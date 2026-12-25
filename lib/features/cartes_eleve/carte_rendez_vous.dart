// « Le rendez-vous » : la carte de l'eleve adulte et du parent (pilote,
// 24/12/2026, images de la PR 1072). L'heure d'abord, l'enseignant ensuite,
// puis la page ou l'on reprend et la seule chose a revoir. Une ligne sans
// donnee n'est pas rendue : la carte n'invente rien.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/coran/pages_depart_sourates.dart';
import '../../core/i18n/isolat_bidi.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/suivi/ma_progression.dart';
import '../../core/tc_bibliotheque/couverture_ressource.dart';
import '../../core/tc_groupe/group_home_vm.dart' show SlotAction;
import '../../core/tc_groupe/libelles_tc_groupe.dart';
import '../../core/tc_horloge/creneau_chez_moi.dart' show nomFuseauClasse;
import '../../core/tc_horloge/mon_horloge.dart';
import '../../core/tc_horloge/session_clock_vm.dart' show HorlogeAffichee;
import '../../core/tc_outils/intention_pedagogique.dart';
import '../../core/tc_parcours/libelles_parcours.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/carte_groupee.dart' show FiletCarte;
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/texte_tout_lire.dart';
import '../tc_catalogue/vignette_ressource.dart';

/// « lundi » ecrit en tete de ligne : « Lundi ».
String _enTete(String mot) =>
    mot.isEmpty ? mot : mot[0].toUpperCase() + mot.substring(1);

/// Le debut [utc] a l'heure murale que le serveur a rendue ([heure], [date]) :
/// l'heure et le jour viennent ainsi de la meme source, jamais de l'appareil.
/// `null` quand l'heure ne se lit pas.
@visibleForTesting
DateTime? debutMural(DateTime utc, {required String heure, String? date}) {
  final RegExpMatch? m = RegExp(r'(\d{1,2}):(\d{2})').firstMatch(heure);
  if (m == null) return null;
  final DateTime u = utc.toUtc();
  // Un fuseau va de -12 h a +14 h : un seul jour convient, ou deux, que le
  // numero du jour rendu departage.
  final List<DateTime> possibles =
      <DateTime>[
        for (final int d in const <int>[0, 1, -1])
          DateTime.utc(
            u.year,
            u.month,
            u.day + d,
            int.parse(m.group(1)!),
            int.parse(m.group(2)!),
          ),
      ]..removeWhere((DateTime x) {
        final int minutes = x.difference(u).inMinutes;
        return minutes < -12 * 60 || minutes > 14 * 60;
      });
  if (possibles.isEmpty) return null;
  final int? numero = int.tryParse(
    RegExp(r'\d{1,2}').firstMatch(date ?? '')?.group(0) ?? '',
  );
  return possibles.where((DateTime x) => x.day == numero).firstOrNull ??
      possibles.reduce(
        (DateTime a, DateTime b) =>
            b.difference(u).abs() < a.difference(u).abs() ? b : a,
      );
}

/// L'instant [maintenantUtc] a l'heure murale ou se lit [debut] (le debut
/// [debutUtc]). Le fuseau de la personne donne son decalage de MAINTENANT, qui
/// n'est pas celui du cours quand l'heure change entre les deux ; si l'heure
/// affichee n'est pas la sienne, le decalage du cours.
@visibleForTesting
DateTime maintenantMural(
  DateTime maintenantUtc, {
  required DateTime debutUtc,
  required DateTime debut,
}) {
  DateTime murale(DateTime x) =>
      DateTime.utc(x.year, x.month, x.day, x.hour, x.minute, x.second);
  if (murale(chezMoi(debutUtc)) == debut) return murale(chezMoi(maintenantUtc));
  return maintenantUtc.toUtc().add(debut.difference(debutUtc.toUtc()));
}

/// L'heure du cours en grand, et dans combien de temps ; puis, discrets, le
/// lieu de cette heure et celle de La Mecque. Le jour et l'heure viennent de la
/// meme source.
class EnTeteRendezVous extends StatelessWidget {
  /// Cree l'en-tete.
  const EnTeteRendezVous({
    required this.surtitre,
    required this.debutUtc,
    required this.maintenantUtc,
    required this.heure,
    required this.lieu,
    super.key,
    this.date,
    this.classe,
    this.enCours,
    this.annulee = false,
    this.finie = false,
    this.focusNode,
  });

  /// L'heure ou le jour, en grand (tests).
  static const Key heureKey = ValueKey<String>('rendez-vous-heure');

  /// « An-Nour · Sayyid Idris ».
  final String surtitre;

  /// Le debut du cours.
  final DateTime debutUtc;

  /// L'heure du debut chez la personne, telle que le serveur la rend.
  final String heure;

  /// Le jour du debut, de la meme source que [heure].
  final String? date;

  /// L'heure de la classe, quand son fuseau n'est pas celui de la personne.
  final HorlogeAffichee? classe;

  /// La ligne de l'heure de la classe (tests).
  static const Key classeKey = ValueKey<String>('rendez-vous-heure-classe');

  /// Ou il est cette heure : « Heure de Paris », ou « Heure de cet appareil ».
  final String lieu;

  /// L'instant du serveur ; nul : aucun compte a rebours n'est dit.
  final DateTime? maintenantUtc;

  /// Ce qui se dit une fois l'heure passee, d'apres le serveur : « Séance en
  /// direct » si l'enseignant est la, sinon « C'est l'heure du cours ». Nul :
  /// rien ; la carte ne dit jamais d'elle-meme que le cours a commence.
  final String? enCours;

  /// Le cours est annule : l'heure est barree.
  final bool annulee;

  /// Le cours est fini : plus aucune duree.
  final bool finie;

  /// Recoit le focus quand « Rejoindre » disparait.
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final TextDirection sens = Directionality.of(context);
    final c = t.cartesEleve;
    final DateTime? debut = debutMural(debutUtc, heure: heure, date: date);
    // Maintenant, au meme decalage que l'heure affichee.
    final DateTime? ici = debut == null || maintenantUtc == null
        ? null
        : maintenantMural(maintenantUtc!, debutUtc: debutUtc, debut: debut);
    final int jours = ici == null
        ? 0
        : DateTime.utc(
            debut!.year,
            debut.month,
            debut.day,
          ).difference(DateTime.utc(ici.year, ici.month, ici.day)).inDays;
    final bool aujourdhui = ici != null && jours == 0;
    final String jour = debut == null
        ? (date ?? '')
        : ici != null && jours > 1 && jours < 7
        ? _enTete(t.disponibilites.joursLongs[debut.weekday - 1])
        : _enTete(
            t.historiqueSeances.date(
              jour: t.disponibilites.joursLongs[debut.weekday - 1],
              numero: '${debut.day}',
              mois: t.commun.dates.mois[debut.month - 1],
            ),
          );
    final String grand = aujourdhui || jour.isEmpty
        ? heure
        : LibellesGroupe.insecable(
            jours == 1
                ? c.demainA(heure: heure)
                : c.jourA(jour: jour, heure: heure),
          );
    final String? reste = annulee || finie || ici == null
        ? null
        : _reste(debutUtc.difference(maintenantUtc!).inSeconds, jours);
    // La Mecque en second, sauf quand l'heure affichee est deja la sienne.
    final String? mecque = switch (heureMecqueSiDifferente(debutUtc)) {
      final String m when !annulee && m != heure => c.aLaMecque(heure: m),
      _ => null,
    };
    // L'heure de la classe, si elle differe et que rien ne la dit deja.
    final HorlogeAffichee? k = classe;
    final bool classeALaMecque =
        k != null &&
        nomFuseauClasse(k.fuseauIana) == t.tc.groupe.horloges.laMecque;
    final String? heureClasse =
        k == null ||
            annulee ||
            k.heureLocaleRendue == heure ||
            (classeALaMecque && mecque != null)
        ? null
        : classeALaMecque
        ? c.aLaMecque(heure: k.heureLocaleRendue)
        : t.tuteur.accueil.heureClasse(
            heure: k.heureLocaleRendue,
            ville: k.libelleVille,
          );
    final TextStyle chiffres =
        (aujourdhui ? textes.displayMedium : textes.headlineSmall) ??
        const TextStyle();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          surtitre,
          style: palette.inkMuted.applyTo(
            textes.bodyLarge ?? const TextStyle(),
          ),
        ),
        Ecart.vXs,
        Focus(
          focusNode: focusNode,
          child: Semantics(
            header: true,
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.end,
              spacing: AppSpacing.md,
              children: <Widget>[
                Text(
                  isolerDansInterface(grand, sens),
                  key: heureKey,
                  style: (annulee ? palette.inkMuted : palette.inkStrong)
                      .applyTo(chiffres)
                      .copyWith(
                        decoration: annulee ? TextDecoration.lineThrough : null,
                      ),
                ),
                if (reste != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                    child: Text(
                      reste,
                      style: palette.inkAccent.applyTo(
                        textes.titleMedium ?? const TextStyle(),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        Ecart.vXs,
        Text(
          LibellesGroupe.joindre(lieu, mecque),
          style: palette.inkMuted.applyTo(
            textes.bodySmall ?? const TextStyle(),
          ),
        ),
        if (heureClasse != null)
          Text(
            heureClasse,
            key: classeKey,
            style: palette.inkMuted.applyTo(
              textes.bodySmall ?? const TextStyle(),
            ),
          ),
      ],
    );
  }

  String? _reste(int secondes, int jours) {
    final c = t.cartesEleve;
    if (secondes <= 0) return enCours;
    if (jours > 1) return c.dansJours(n: jours);
    final int minutes = (secondes / 60).ceil();
    if (minutes < 60) return c.dansMinutes(n: minutes);
    // « Demain a 18:00 » suffit ; juste apres minuit, les minutes se disent.
    if (jours == 1) return null;
    return LibellesGroupe.insecable(
      c.dansHeures(
        heures: minutes ~/ 60,
        minutes: (minutes % 60).toString().padLeft(2, '0'),
      ),
    );
  }
}

/// Une chose a savoir avant le cours, et le lien qui y mene.
@immutable
class LigneRendezVous {
  /// Cree la ligne.
  const LigneRendezVous({
    required this.cle,
    required this.titre,
    required this.valeur,
    this.detail,
    this.pastille,
    this.couverture = false,
    this.lien,
    this.libelleLecteur,
    this.onLien,
  });

  /// La cle de la ligne (tests).
  final String cle;

  /// « On reprend ».
  final String titre;

  /// « Page 602 ».
  final String valeur;

  /// « Quraych ».
  final String? detail;

  /// Une pastille devant le titre.
  final Widget? pastille;

  /// La couverture du Coran devant la ligne.
  final bool couverture;

  /// « Ouvrir la page » ; nul : aucun lien.
  final String? lien;

  /// Ce que le lecteur d'ecran dit du lien.
  final String? libelleLecteur;

  /// La destination du lien.
  final VoidCallback? onLien;
}

/// La page ou l'on reprend et le nom de sa sourate, si elle n'en porte qu'une ; nulle quand le serveur
/// n'en rend pas.
({int page, String? sourate})? repriseDe(MaProgression? progression) {
  final int? page = progression?.suivi?.pageReprise;
  if (page == null) return null;
  // Le nom seulement quand la page ne porte qu'une sourate : jamais devine.
  final int? numero = seuleSourateDeLaPage(page);
  return (
    page: page,
    sourate: progression!.chemin
        .where((SourateDuChemin s) => s.numero == numero)
        .firstOrNull
        ?.nomAffiche,
  );
}

/// « On reprend · Page 602 · Quraych », avec la couverture du Coran ; nulle
/// sans page.
LigneRendezVous? ligneReprise(
  MaProgression? progression, {
  required ValueChanged<int> onPage,
}) {
  final ({int page, String? sourate})? r = repriseDe(progression);
  if (r == null) return null;
  final c = t.cartesEleve;
  return LigneRendezVous(
    cle: 'reprise',
    titre: c.onReprend,
    valeur: c.page(page: r.page),
    detail: r.sourate,
    couverture: true,
    lien: c.ouvrirPage,
    libelleLecteur: c.ouvrirPageLecteur(page: r.page),
    onLien: () => onPage(r.page),
  );
}

/// Le premier travail donne par l'enseignant, ou nul. « Reprendre le cours »
/// n'en est pas un : la page de reprise a deja sa ligne.
SlotAction? premierTravail(List<SlotAction>? actions) =>
    actions?.where((SlotAction a) => a.intention != null).firstOrNull;

/// « À revoir avant le cours · Al-Mâ'ûn, versets 1 à 7 ». Chez le parent
/// ([ensemble]) : « À revoir ensemble avant le cours ».
LigneRendezVous ligneTravail(
  SlotAction travail, {
  required VoidCallback? onReviser,
  bool ensemble = false,
}) {
  final c = t.cartesEleve;
  final IntentionPedagogique intention = travail.intention!;
  final String mot = libelleIntentionParcours(intention);
  // Le libelle du travail commence par son intention, que le titre dit deja.
  final String debut = avecDeuxPoints(mot, '');
  return LigneRendezVous(
    cle: 'travail',
    titre: intention == IntentionPedagogique.pourEvaluation
        ? mot
        : ensemble
        ? c.ensemble(intention: mot)
        : c.avantLeCours(intention: mot),
    valeur: travail.libelle.startsWith(debut)
        ? travail.libelle.substring(debut.length)
        : travail.libelle,
    lien: c.reviser,
    onLien: onReviser,
  );
}

/// Les lignes de la carte : l'une sous l'autre avec un filet, ou cote a cote
/// quand chacune garde de quoi se lire.
class LignesRendezVous extends StatelessWidget {
  /// Cree les lignes.
  const LignesRendezVous({required this.lignes, super.key});

  /// Largeur minimale d'une ligne posee a cote d'une autre (texte a 100 %).
  static const double largeurMin = 260;

  /// Largeur minimale pour poser le lien a cote des mots, sans en couper un.
  static const double largeurLien = 290;

  /// Au-dela, une valeur (la consigne ecrite par l'enseignant) se replie et
  /// prend toute la largeur (regle 7).
  static const int longueurMax = 80;

  /// Les lignes, dans l'ordre.
  final List<LigneRendezVous> lignes;

  @override
  Widget build(BuildContext context) {
    if (lignes.isEmpty) return const SizedBox.shrink();
    final AppPalette palette = AppPalette.of(context);
    final double echelle = math.max(
      1,
      MediaQuery.textScalerOf(context).scale(1),
    );
    return LayoutBuilder(
      builder: (BuildContext _, BoxConstraints contraintes) {
        final bool coteACote =
            lignes.length == 2 &&
            lignes.every(
              (LigneRendezVous l) => l.valeur.length <= longueurMax,
            ) &&
            (contraintes.maxWidth - AppSpacing.lg) / 2 >= largeurMin * echelle;
        if (!coteACote) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              for (final LigneRendezVous l in lignes) ...<Widget>[
                Ecart.vLg,
                const FiletCarte(),
                Ecart.vLg,
                _Ligne(
                  ligne: l,
                  lienDessous: contraintes.maxWidth < largeurLien * echelle,
                ),
              ],
            ],
          );
        }
        return Padding(
          padding: const EdgeInsets.only(top: AppSpacing.xl),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (final (int i, LigneRendezVous l)
                    in lignes.indexed) ...<Widget>[
                  if (i > 0) Ecart.hLg,
                  Expanded(
                    child: DecoratedBox(
                      decoration: palette.surfaceSunken.decoration(
                        borderRadius: AppRadius.arrondiMd,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        child: _Ligne(ligne: l, lienDessous: true),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Ligne extends StatelessWidget {
  const _Ligne({required this.ligne, this.lienDessous = false});

  final LigneRendezVous ligne;
  final bool lienDessous;

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final TextDirection sens = Directionality.of(context);
    final TextStyle discret = palette.inkMuted.applyTo(
      textes.bodyMedium ?? const TextStyle(),
    );
    final TextStyle fort = palette.inkStrong.applyTo(
      textes.titleMedium ?? const TextStyle(),
    );
    final Widget mots = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            ?ligne.pastille,
            Text(ligne.titre, style: discret),
          ],
        ),
        if (ligne.valeur.length <= LignesRendezVous.longueurMax)
          Text(isolerSiAutreSens(ligne.valeur, sens), style: fort)
        else
          TexteToutLire.portion(
            isolerSiAutreSens(ligne.valeur, sens),
            lignesRepliees: TexteToutLire.lignes,
            style: fort,
          ),
        if (ligne.detail case final String detail)
          Text(isolerSiAutreSens(detail, sens), style: discret),
      ],
    );
    final VoidCallback? ouvrir = ligne.onLien;
    final Widget? lien = ouvrir == null || ligne.lien == null
        ? null
        : LienFleche(
            libelle: ligne.lien!,
            libelleSemantique: ligne.libelleLecteur,
            fleche: false,
            annonceLien: true,
            alignerEnDebut: lienDessous,
            onPress: ouvrir,
          );
    return Row(
      key: ValueKey<String>('rendez-vous-${ligne.cle}'),
      crossAxisAlignment: lienDessous
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.center,
      children: <Widget>[
        if (ligne.couverture) ...<Widget>[
          SizedBox(
            width: AppSpacing.respiration,
            child: VignetteRessource(
              titre: t.apprendre.bibliotheque.coran.titre,
              couverture: const CouvertureRessource.coran(),
              compacte: true,
            ),
          ),
          Ecart.hLg,
        ],
        Expanded(
          child: lienDessous && lien != null
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[mots, lien],
                )
              : mots,
        ),
        if (!lienDessous && lien != null) ...<Widget>[Ecart.hMd, lien],
      ],
    );
  }
}
