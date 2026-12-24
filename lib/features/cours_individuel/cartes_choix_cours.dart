// « En classe » ou « Cours individuel » : les cartes du choix, a l'inscription
// et sur la page des creneaux (images de la PR 1084). Tous les nombres sont lus
// au serveur ; un nombre pas lu ne s'ecrit pas.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/calendrier/libelles_calendrier.dart' show moisEnMots;
import '../../core/finance/format_montant.dart';
import '../../core/finance/montant.dart';
import '../../core/finance/tarifs_publics.dart';
import '../../core/i18n/isolat_bidi.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/magasin/version_magasin.dart';
import '../../core/offres/format_cours.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/status_pill.dart';

/// De qui l'on parle : [prenom] nul, c'est la personne qui lit.
@immutable
class SujetCours {
  /// Cree le sujet.
  const SujetCours({
    required this.prenom,
    required this.feminin,
    required this.adulte,
    this.accorde,
  });

  /// Le prenom de l'eleve, ou `null` pour la personne elle-meme.
  final String? prenom;

  /// Une fille ou une femme.
  final bool feminin;

  /// Le prix et la taille d'une classe d'adultes.
  final bool adulte;

  /// Le prix que la direction lui a accorde ; `null` : le prix public.
  final PrixAccorde? accorde;
}

/// « Un enseignant pour Bilal, sans autre eleve ».
String _seul(SujetCours s) {
  final c = t.choixCours;
  final String? p = s.prenom;
  if (p == null) return c.seulMoi;
  final String nom = isolerSens(p);
  return s.feminin ? c.seulElle(prenom: nom) : c.seul(prenom: nom);
}

/// « 5 $ par mois », puis, quand la direction a accorde un prix, jusqu'a quand
/// et le prix public ensuite.
({String prix, String? ensuite}) phrasesPrix(
  Montant public, {
  required PrixAccorde? accorde,
  required FormatCours format,
}) {
  final c = t.choixCours;
  final String plein = formaterMontant(public);
  final Montant? sien = switch (format) {
    FormatCours.classe => accorde?.classe,
    FormatCours.individuel => accorde?.individuel,
  };
  if (accorde == null || sien == null || sien == public) {
    return (prix: c.prixMois(prix: plein), ensuite: null);
  }
  final String mois = moisEnMots(accorde.dernierMois);
  return (
    prix: c.prixMois(prix: formaterMontant(sien)),
    ensuite: accorde.offert
        ? c.prixOffertPuis(mois: mois, prix: plein)
        : c.prixAccordePuis(mois: mois, prix: plein),
  );
}

/// Le prix du mois ; rien dans la version des magasins, ou s'il n'est pas lu.
class _Prix extends StatelessWidget {
  const _Prix(
    this.montant, {
    required this.accorde,
    required this.format,
    this.grand = false,
  });

  /// Le prix public.
  final Montant? montant;
  final PrixAccorde? accorde;
  final FormatCours format;
  final bool grand;

  @override
  Widget build(BuildContext context) {
    final Montant? m = montant;
    if (m == null || VersionMagasin.active) return const SizedBox.shrink();
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final ({String prix, String? ensuite}) p = phrasesPrix(
      m,
      accorde: accorde,
      format: format,
    );
    return Padding(
      padding: EdgeInsets.only(
        top: grand ? 0 : AppSpacing.xs,
        bottom: grand ? AppSpacing.md : 0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            p.prix,
            style: palette.inkStrong.applyTo(
              (grand ? textes.headlineMedium : textes.titleMedium) ??
                  const TextStyle(),
            ),
          ),
          if (p.ensuite case final String ensuite)
            Text(
              ensuite,
              style: palette.inkMuted.applyTo(
                textes.bodyMedium ?? const TextStyle(),
              ),
            ),
        ],
      ),
    );
  }
}

/// Ce que donne une classe : le choix deja fait.
class CarteEnClasse extends ConsumerWidget {
  /// Cree la carte.
  const CarteEnClasse({
    required this.sujet,
    super.key,
    this.retenue = true,
    this.onChoisir,
  });

  /// La carte (tests).
  static const Key cleCarte = ValueKey<String>('choix-en-classe');

  /// L'eleve.
  final SujetCours sujet;

  /// Vrai quand la classe est le choix en cours.
  final bool retenue;

  /// Retenir la classe d'un appui ; nul : la carte se lit seulement.
  final VoidCallback? onChoisir;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final offre = ref.watch(offreDesCoursProvider).value;
    final tailles = offre?.tailles;
    final TextTheme textes = Theme.of(context).textTheme;
    final TextStyle discret = AppPalette.of(context).inkMuted
        .applyTo(textes.bodyMedium ?? const TextStyle());
    return AppCard(
      key: cleCarte,
      selectionnee: retenue,
      onPress: onChoisir,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (retenue) ...<Widget>[
            IconTheme(
              data: AppPalette.of(context).inkAccent.asIconTheme(),
              child: Icon(AppIcons.succes.repos),
            ),
            Ecart.hMd,
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(t.choixCours.enClasse, style: textes.titleLarge),
                _Prix(
                  offre?.classe?.pour(adulte: sujet.adulte),
                  accorde: sujet.accorde,
                  format: FormatCours.classe,
                ),
                Ecart.vSm,
                Text(
                  tailles == null
                      ? t.vitrine.avecAutres
                      : t.vitrine.elevesAuPlus(
                          n: sujet.adulte ? tailles.adulte : tailles.enfant,
                        ),
                  style: discret,
                ),
                Text(t.choixCours.memeEnseignant, style: discret),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Le cours individuel, dessous et plus petit. Rien tant que l'offre n'est pas
/// lue : la classe reste possible.
class CarteSurDemande extends ConsumerWidget {
  /// Cree la carte.
  const CarteSurDemande({
    required this.sujet,
    required this.onDemander,
    super.key,
    this.retenue = false,
    this.aChoisir = false,
  });

  /// Le lien (tests).
  static const Key cleLien = ValueKey<String>('choix-demander-individuel');

  /// La carte a choisir (tests).
  static const Key cleCarte = ValueKey<String>('choix-individuel');

  /// L'eleve.
  final SujetCours sujet;

  /// Ouvrir la page du cours individuel, ou le retenir ([aChoisir]).
  final VoidCallback onDemander;

  /// Vrai quand le cours individuel est le choix en cours.
  final bool retenue;

  /// Vrai quand la carte entiere est un choix, a cote de la classe : un appui
  /// la retient, et le lien « Demander » ne s'y redit pas.
  final bool aChoisir;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final OffreIndividuelle? o = ref
        .watch(offreDesCoursProvider)
        .value
        ?.individuel;
    if (o == null) return const SizedBox.shrink();
    final c = t.choixCours;
    final TextTheme textes = Theme.of(context).textTheme;
    final TextStyle discret = AppPalette.of(context).inkMuted
        .applyTo(textes.bodyMedium ?? const TextStyle());
    return AppCard(
      key: aChoisir ? cleCarte : null,
      selectionnee: retenue,
      onPress: aChoisir ? onDemander : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          StatusPill(libelle: c.surDemande, ton: TonEtat.accent),
          Ecart.vSm,
          Text(c.individuel, style: textes.titleMedium),
          Ecart.vXs,
          Text(_seul(sujet), style: discret),
          Text(
            c.seances(n: o.seancesParSemaine, minutes: o.dureeMinutes),
            style: discret,
          ),
          _Prix(
            o.prix.pour(adulte: sujet.adulte),
            accorde: sujet.accorde,
            format: FormatCours.individuel,
          ),
          if (!aChoisir) ...<Widget>[
            Ecart.vSm,
            LienFleche(key: cleLien, libelle: c.demander, onPress: onDemander),
          ],
        ],
      ),
    );
  }
}

/// Tout ce qu'il faut savoir avant de demander un cours individuel.
class FaitsCoursIndividuel extends ConsumerWidget {
  /// Cree la carte.
  const FaitsCoursIndividuel({required this.sujet, super.key});

  /// La carte (tests).
  static const Key cleCarte = ValueKey<String>('choix-faits-individuel');

  /// L'eleve.
  final SujetCours sujet;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final OffreIndividuelle? o = ref
        .watch(offreDesCoursProvider)
        .value
        ?.individuel;
    final c = t.choixCours;
    final TextTheme textes = Theme.of(context).textTheme;
    final TextStyle discret = AppPalette.of(context).inkMuted
        .applyTo(textes.bodyMedium ?? const TextStyle());
    final List<(String, String)> faits = <(String, String)>[
      (_seul(sujet), c.memeEnseignant),
      if (o != null)
        (
          c.seances(n: o.seancesParSemaine, minutes: o.dureeMinutes),
          c.vosJours,
        ),
      (c.cherche, c.chercheDetail),
    ];
    return AppCard(
      key: cleCarte,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          StatusPill(libelle: c.surDemande, ton: TonEtat.accent),
          Ecart.vMd,
          _Prix(
            o?.prix.pour(adulte: sujet.adulte),
            accorde: sujet.accorde,
            format: FormatCours.individuel,
            grand: true,
          ),
          for (final (int i, (String titre, String detail))
              in faits.indexed) ...<Widget>[
            if (i > 0) const Divider(height: AppSpacing.xl),
            Text(titre, style: textes.titleMedium),
            Ecart.vXs,
            Text(detail, style: discret),
          ],
        ],
      ),
    );
  }
}
