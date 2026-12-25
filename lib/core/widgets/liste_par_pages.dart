import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../gestion_eleves/page_curseur.dart';
import '../mouvement/hauteur_tenue.dart';
import '../reseau/etat_sans_donnees.dart';
import '../reseau/service_reseau.dart';
import '../theme/app_spacing.dart';
import 'bloc_asynchrone.dart';
import 'pied_de_liste.dart';
import 'skeleton.dart';

/// Une liste du serveur, lue page par page, avec son pied (« 1-20 sur 156 »).
///
/// Directeur, 25/12/2026 : « elle ne se finit jamais. Les éléments
/// s'entassent ». L'ecran dit comment lire une page et comment montrer ses
/// lignes ; ce composant tient le reste, une fois pour toutes les listes :
///
/// - une page a la fois est demandee et montree : la liste ne s'allonge pas ;
/// - tourner la page se voit tout de suite : la tranche change, la place des
/// lignes attend, l'ecran revient au debut de la liste ;
/// - un echec ne perd pas la place : « Reessayer » relit cette page, et la
/// fleche de retour reste ;
/// - une page videe (sa derniere ligne vient d'etre traitee) ramene a la
/// precedente ;
/// - hors ligne, une page deja lue reste ; une page jamais lue le dit.
///
/// Aucun defilement propre : la liste est la page (DECISION-DEFILEMENT).
class ListeParPages<P extends PageCurseur<Object?>>
    extends ConsumerStatefulWidget {
  /// Cree la liste.
  const ListeParPages({
    required this.lecture,
    required this.construire,
    required this.vide,
    required this.titreEchec,
    super.key,
    this.filtre,
    this.tete,
    this.etatEchec,
    this.squelette = const Skeleton.liste(lignes: 5),
    this.piedToujours = false,
  });

  /// La lecture de la page qui commence a [curseur] ; `null` : la premiere.
  final FutureProvider<P> Function(String? curseur) lecture;

  /// Les lignes d'une page, jamais vide.
  final Widget Function(P page) construire;

  /// Ce qui se dit quand la liste n'a aucune ligne.
  final Widget vide;

  /// Ce qui se dit quand une page n'a pas pu etre lue, en une phrase.
  final String titreEchec;

  /// Un echec qui a sa propre phrase (un droit refuse, une fonction absente) ;
  /// `null`, ou un rendu nul : [titreEchec].
  final Widget? Function(Object erreur, VoidCallback? reessayer)? etatEchec;

  /// Ce qui choisit les lignes (une vue, une classe, une periode). Quand il
  /// change, la liste repart de sa premiere page.
  final Object? filtre;

  /// Ce qui precede les lignes et reste pendant qu'une page arrive (des filtres
  /// et leurs comptes). Recoit la derniere page lue, `null` avant la premiere.
  final Widget Function(P? derniere)? tete;

  /// La forme des lignes pendant la lecture.
  final Widget squelette;

  /// Vrai : le pied dit le total meme quand tout tient sur une page (listes de
  /// la direction). Faux : il n'apparait qu'a partir de deux pages.
  final bool piedToujours;

  @override
  ConsumerState<ListeParPages<P>> createState() => _ListeParPagesEtat<P>();
}

class _ListeParPagesEtat<P extends PageCurseur<Object?>>
    extends ConsumerState<ListeParPages<P>> {
  /// Le curseur de chaque page ouverte, de la premiere a celle qu'on montre.
  List<String?> _curseurs = <String?>[null];

  /// La derniere page lue, pour [ListeParPages.tete].
  P? _derniere;

  /// Le total et la taille de page, connus des la premiere reponse : la tranche
  /// se dit pendant que la page suivante arrive.
  ({int total, int taille})? _mesure;

  @override
  void didUpdateWidget(ListeParPages<P> ancienne) {
    super.didUpdateWidget(ancienne);
    if (ancienne.filtre != widget.filtre) {
      _curseurs = <String?>[null];
      _mesure = null;
    }
  }

  void _tourner(List<String?> curseurs) {
    setState(() => _curseurs = curseurs);
    WidgetsBinding.instance.addPostFrameCallback((Duration _) => _remonter());
  }

  /// L'ecran revient au debut de la liste ; jusqu'en haut de la page quand la
  /// liste commence dans la premiere moitie de l'ecran. Une section posee plus
  /// bas (les annonces d'une classe) y serait sinon ramenee sous le pouce.
  void _remonter() {
    if (!mounted) return;
    final RenderObject? boite = context.findRenderObject();
    final ScrollPosition? page = Scrollable.maybeOf(context)?.position;
    if (boite == null || page == null) return;
    final double debut = RenderAbstractViewport.of(boite)
        .getOffsetToReveal(boite, 0)
        .offset;
    if (debut >= page.pixels) return;
    page.jumpTo(
      debut <= page.viewportDimension / 2 ? page.minScrollExtent : debut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final String? curseur = _curseurs.last;
    final FutureProvider<P> source = widget.lecture(curseur);
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    final AsyncValue<P> lecture = lectureHorsLigne(
      ref.watch(source),
      horsLigne: horsLigne,
    );
    final P? page = lecture.hasError ? null : lecture.value;
    if (page != null) {
      _derniere = page;
      _mesure = (total: page.total, taille: page.taille);
      if (page.lignes.isEmpty && _curseurs.length > 1) {
        WidgetsBinding.instance.addPostFrameCallback((Duration _) {
          if (mounted && _curseurs.length > 1 && _curseurs.last == curseur) {
            _tourner(_curseurs.sublist(0, _curseurs.length - 1));
          }
        });
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        ?widget.tete?.call(_derniere),
        // La hauteur de la page qu'on quitte reste tant que la suivante n'est
        // pas la : l'ecran ne glisse pas au-dessus de la liste.
        HauteurTenue(
          tenir: !lecture.hasValue && !lecture.hasError,
          child: BlocAsynchrone<P>(
            // Une page, une attente : elle ne reprend pas le delai de la
            // precedente.
            key: ValueKey<(Object?, String?)>((widget.filtre, curseur)),
            valeur: lecture,
            squelette: widget.squelette,
            titreEchec: widget.titreEchec,
            onReessayer: () => ref.invalidate(source),
            erreurVersEtat: (Object erreur, VoidCallback? reessayer) =>
                widget.etatEchec?.call(erreur, reessayer) ??
                (sansDonneesHorsLigne(lecture, horsLigne: horsLigne)
                    ? EtatSansDonnees(
                        quoi: widget.titreEchec,
                        onAction: reessayer,
                      )
                    : null),
            construire: (P page) =>
                switch ((page.lignes.isEmpty, _curseurs.length > 1)) {
                  (false, _) => widget.construire(page),
                  (true, false) => widget.vide,
                  // La page precedente arrive.
                  (true, true) => widget.squelette,
                },
          ),
        ),
        ?_pied(page),
      ],
    );
  }

  Widget? _pied(P? page) {
    final ({int total, int taille})? mesure = _mesure;
    if (mesure == null) return null;
    final int rang = _curseurs.length - 1;
    if (rang == 0 && page?.suivant == null && !widget.piedToujours) return null;
    final int debut = rang * mesure.taille + 1;
    final int fin = page == null
        ? math.min(debut + mesure.taille - 1, mesure.total)
        : debut + page.lignes.length - 1;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md),
      child: PiedDeListe(
        debut: debut,
        fin: math.max(fin, debut),
        // Des lignes ont pu s'ajouter depuis la premiere page.
        total: math.max(mesure.total, fin),
        onPrecedent: rang == 0
            ? null
            : () => _tourner(_curseurs.sublist(0, rang)),
        onSuivant: switch (page?.suivant) {
          final String suivant => () => _tourner(<String?>[
            ..._curseurs,
            suivant,
          ]),
          _ => null,
        },
      ),
    );
  }
}
