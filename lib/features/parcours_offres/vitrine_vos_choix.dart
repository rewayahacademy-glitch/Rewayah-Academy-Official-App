// VT-F : « Vos choix », l'ecran d'une demande envoyee (cas « Choix envoyes »,
// « Place », « 7 jours », « 14 jours », « Creneau disparu » de la maquette).
//
// Il est conduit par le suivi de l'attente que le serveur rend deja
// (`suivisAttenteProvider`) : la carte du creneau demande, la frise (cinq
// etapes, la meme que la page du suivi), les bandeaux de delai. Rien n'est
// invente : un cas que le serveur ne rend pas (la classe fermee, les creneaux
// voisins) n'a pas d'ecran ici.

import 'package:flutter/material.dart';

import '../../core/attente_classe/modele_attente.dart';
import '../../core/i18n/elision.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/offres/vitrine.dart';
import '../../core/theme/app_color_pair.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_card.dart';
import '../attente_classe/frise_attente.dart';
import 'vitrine_carte.dart';

/// La carte du creneau d'un suivi, telle que la vitrine la montrerait : un
/// panneau teinte, l'heure, les jours. L'etat vient des etapes du suivi.
CarteVitrine carteDeSuivi(SuiviAttente s) {
  final List<OccurrenceCreneau> occ =
      s.creneau?.occurrences ?? const <OccurrenceCreneau>[];
  final bool validee = s.etape(3).etat == EtatEtapeAttente.fait;
  return CarteVitrine(
    jeton: 'suivi-${s.demandeId}',
    etat: s.classe != null
        ? EtatCarteVitrine.place
        : validee
        ? EtatCarteVitrine.ouvreBientot
        : EtatCarteVitrine.enFormation,
    creneaux: <CreneauVitrine>[
      for (final OccurrenceCreneau o in occ)
        CreneauVitrine(jour: o.jourIso, heure: o.heure),
    ],
  );
}

class _Bandeau extends StatelessWidget {
  const _Bandeau({
    required this.titre,
    required this.detail,
    required this.paire,
  });

  final String titre;
  final String detail;
  final AppColorPair paire;

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: paire.decoration(borderRadius: AppRadius.arrondiMd),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Semantics(
          liveRegion: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(titre, style: paire.applyTo(textes.titleSmall!)),
              Ecart.vXs,
              Text(detail, style: paire.applyTo(textes.bodyMedium!)),
            ],
          ),
        ),
      ),
    );
  }
}

/// L'ecran d'une demande envoyee.
class VosChoixVitrine extends StatelessWidget {
  /// Cree l'ecran.
  const VosChoixVitrine({
    required this.suivi,
    required this.carte,
    required this.onChanger,
    this.quand,
    super.key,
  });

  /// Le suivi du serveur, ou `null` juste apres l'envoi (le suivi arrive).
  final SuiviAttente? suivi;

  /// La carte choisie (celle de la vitrine, ou celle du suivi).
  final CarteVitrine carte;

  /// Revient aux cartes.
  final VoidCallback onChanger;

  /// Le texte du premier cours, quand la classe est placee.
  final String? quand;

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final SuiviAttente? s = suivi;
    final bool place = s?.classe != null;
    final String prenom = s?.prenom ?? '';
    final DelaiFormation? delai = s?.delai;
    final List<Widget> bandeaux = <Widget>[
      if (delai != null && delai.depasse)
        _Bandeau(
          titre: t.vitrine.j14Titre,
          detail: t.vitrine.j14Detail,
          paire: palette.washWarning,
        )
      else if (delai != null && delai.pointPasse)
        _Bandeau(
          titre: t.vitrine.j7Titre,
          detail: t.vitrine.j7Detail,
          paire: palette.washAccent,
        ),
      if (s?.creneauChangeLe != null)
        _Bandeau(
          titre: t.vitrine.disparuTitre,
          detail: t.vitrine.disparuDetail,
          paire: palette.washWarning,
        ),
    ];

    final Widget carteChoix = place
        ? _SaClasse(carte: carte, classe: s!.classe!, quand: quand)
        : CarteVitrineVue(
            carte: carte,
            ouvert: false,
            rang: 0,
            lectureSeule: true,
            onBasculer: () {},
          );
    final Widget frise = s == null
        ? const SizedBox.shrink()
        : AppCard(
            key: const ValueKey<String>('vitrine-frise'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(t.vitrine.ouEnEst, style: textes.titleMedium),
                Ecart.vMd,
                FriseAttente(suivi: s),
              ],
            ),
          );
    final bool large = MediaQuery.sizeOf(context).width >= 720;
    return Column(
      key: const ValueKey<String>('vitrine-vos-choix'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            Expanded(
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.end,
                spacing: AppSpacing.md,
                children: <Widget>[
                  Semantics(
                    header: true,
                    child: Text(
                      place
                          ? t.vitrine.saClasseTitre(dePrenom: deDevant(prenom))
                          : t.vitrine.vosChoixTitre,
                      style: textes.headlineSmall,
                    ),
                  ),
                  if (!place && prenom.isNotEmpty)
                    Text(
                      t.vitrine.vosChoixPour(prenom: prenom),
                      style: textes.bodyMedium,
                    ),
                ],
              ),
            ),
            if (!place)
              ActionPrincipale(
                libelle: t.vitrine.changerChoix,
                niveau: NiveauAction.secondaire,
                pleineLargeur: false,
                onPress: onChanger,
              ),
          ],
        ),
        Ecart.vLg,
        for (final Widget b in bandeaux) ...<Widget>[b, Ecart.vMd],
        if (place)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: carteChoix,
            ),
          )
        else if (large)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(flex: 11, child: carteChoix),
              Ecart.hLg,
              Expanded(flex: 10, child: frise),
            ],
          )
        else ...<Widget>[carteChoix, Ecart.vLg, frise],
        if (place) ...<Widget>[
          Ecart.vLg,
          Text(
            t.vitrine.saClasseNote(prenom: prenom),
            style: textes.bodyMedium,
          ),
        ],
      ],
    );
  }
}

/// « Sa classe » : le nom de la classe, jamais celui de l'enseignant.
class _SaClasse extends StatelessWidget {
  const _SaClasse({required this.carte, required this.classe, this.quand});

  final CarteVitrine carte;
  final String classe;
  final String? quand;

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        CarteVitrineVue(
          carte: carte,
          ouvert: false,
          rang: 0,
          etiquetteRang: t.vitrine.saClasseBadge,
          lectureSeule: true,
          onBasculer: () {},
        ),
        Ecart.vSm,
        Text(classe, style: textes.titleMedium),
        if (quand != null)
          Text(
            t.vitrine.premierCoursLe(quand: quand!),
            style: textes.bodyMedium,
          ),
      ],
    );
  }
}
