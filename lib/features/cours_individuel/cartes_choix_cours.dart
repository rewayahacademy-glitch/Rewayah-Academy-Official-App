// « En classe » ou « Cours individuel » : les cartes du choix, a l'inscription
// et sur la page des creneaux (images de la PR 1084). Tous les nombres sont lus
// au serveur ; un nombre pas lu ne s'ecrit pas.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/finance/format_montant.dart';
import '../../core/finance/montant.dart';
import '../../core/finance/tarifs_publics.dart';
import '../../core/i18n/isolat_bidi.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/magasin/version_magasin.dart';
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
  });

  /// Le prenom de l'eleve, ou `null` pour la personne elle-meme.
  final String? prenom;

  /// Une fille ou une femme.
  final bool feminin;

  /// Le prix et la taille d'une classe d'adultes.
  final bool adulte;
}

/// « Un enseignant pour Bilal, sans autre eleve ».
String _seul(SujetCours s) {
  final c = t.choixCours;
  final String? p = s.prenom;
  if (p == null) return c.seulMoi;
  final String nom = isolerSens(p);
  return s.feminin ? c.seulElle(prenom: nom) : c.seul(prenom: nom);
}

/// Le prix du mois ; rien dans la version des magasins, ou s'il n'est pas lu.
class _Prix extends StatelessWidget {
  const _Prix(this.montant, {this.grand = false});

  final Montant? montant;
  final bool grand;

  @override
  Widget build(BuildContext context) {
    final Montant? m = montant;
    if (m == null || VersionMagasin.active) return const SizedBox.shrink();
    final TextTheme textes = Theme.of(context).textTheme;
    return Padding(
      padding: EdgeInsets.only(
        top: grand ? 0 : AppSpacing.xs,
        bottom: grand ? AppSpacing.md : 0,
      ),
      child: Text(
        t.choixCours.prixMois(prix: formaterMontant(m)),
        style: AppPalette.of(context).inkStrong.applyTo(
          (grand ? textes.headlineMedium : textes.titleMedium) ??
              const TextStyle(),
        ),
      ),
    );
  }
}

/// Ce que donne une classe : le choix deja fait.
class CarteEnClasse extends ConsumerWidget {
  /// Cree la carte.
  const CarteEnClasse({required this.sujet, super.key, this.retenue = true});

  /// La carte (tests).
  static const Key cleCarte = ValueKey<String>('choix-en-classe');

  /// L'eleve.
  final SujetCours sujet;

  /// Vrai quand la classe est le choix en cours.
  final bool retenue;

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
                _Prix(offre?.classe?.pour(adulte: sujet.adulte)),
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
  });

  /// Le lien (tests).
  static const Key cleLien = ValueKey<String>('choix-demander-individuel');

  /// L'eleve.
  final SujetCours sujet;

  /// Ouvrir la page du cours individuel.
  final VoidCallback onDemander;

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
          _Prix(o.prix.pour(adulte: sujet.adulte)),
          Ecart.vSm,
          LienFleche(key: cleLien, libelle: c.demander, onPress: onDemander),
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
          _Prix(o?.prix.pour(adulte: sujet.adulte), grand: true),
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
