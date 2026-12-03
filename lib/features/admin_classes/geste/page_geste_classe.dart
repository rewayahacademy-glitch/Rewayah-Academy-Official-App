// GESTION-CLASSES, CL-E3 : la page d'un geste de classe (etude §4.3 et
// maquette `classes.html`, ecran « Geste »). Une page, jamais une fenetre par
// dessus : les champs, l'apercu de ce qui va se passer, le motif, la
// confirmation, puis le bouton. Chaque geste (changer d'enseignant, placer,
// fermer...) ne fait que remplir ce gabarit ; la page, elle, tient ce qui est
// commun :
//   - une cle d'idempotence generee UNE fois a l'ouverture de la page (un
//     rejeu apres un echec reseau envoie la meme cle : rien n'est fait deux
//     fois) ;
//   - le motif (obligatoire ou non) ;
//   - la reponse uniforme lue : un refus du serveur se dit en une phrase vraie
//     par code (`ge.codes.*`), un echec de reseau dit que rien n'est confirme ;
//   - l'attente d'un geste sensible avec l'animation du bouton
//     (`DECISION-FLUIDITE-2026-11-07`), la coche de reussite, puis le retour.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../../core/gestion_eleves/reponse_geste.dart';
import '../../../core/gestion_eleves/retour_geste.dart';
import '../../../core/i18n/strings.g.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/reseau/service_reseau.dart' show horsLigneProvider;
import '../../../core/theme/app_gabarit.dart';
import '../../../core/theme/app_mouvement.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/action_principale.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/case_a_cocher.dart';
import '../../../core/widgets/lien_fleche.dart';
import '../../../core/widgets/page_shell.dart';
import '../../../core/widgets/selecteur_motif.dart';
import '../../admin_inscriptions/libelles_inscriptions.dart' show phraseEchec;

/// Le ton d'une ligne de l'apercu : fait, attention ou information.
enum TonApercu {
  /// Ce qui arrivera, sans reserve.
  fait,

  /// Une consequence a lire avant de confirmer.
  attention,

  /// Une precision.
  info,
}

/// Une ligne de « Ce qui va se passer ».
@immutable
class LigneApercu {
  /// Cree la ligne.
  const LigneApercu(this.ton, this.texte);

  /// Le ton.
  final TonApercu ton;

  /// La phrase.
  final String texte;
}

/// Le motif d'un geste.
enum ModeMotif {
  /// Le serveur l'exige (3 a 500 signes) : il se saisit ou se choisit.
  obligatoire,

  /// Facultatif : le journal le garde s'il est donne.
  facultatif,
}

/// L'appel du geste au serveur, avec le motif et la cle de la page.
typedef AppelGeste = Future<ReponseGeste> Function(
  WidgetRef ref,
  String motif,
  String cle,
);

/// La page d'un geste de classe.
class PageGesteClasse extends ConsumerStatefulWidget {
  /// Cree la page.
  const PageGesteClasse({
    required this.titre,
    required this.libelleRetour,
    required this.adresseRetour,
    required this.formulaire,
    required this.apercu,
    required this.libelleBouton,
    required this.valider,
    required this.appeler,
    required this.apres,
    this.contexte,
    this.motif = ModeMotif.obligatoire,
    this.motifs = const <String>[],
    this.numeroMotif = 3,
    this.motifParDefaut,
    this.confirmation,
    this.destructif = false,
    this.etat,
    super.key,
  });

  /// La cle du bouton qui confirme.
  static const Key cleConfirmer = ValueKey<String>('geste-classe-confirmer');

  /// La cle de la phrase d'un refus ou d'un echec.
  static const Key cleErreur = ValueKey<String>('geste-classe-erreur');

  /// La cle de la case « j'ai compris ».
  static const Key cleCompris = ValueKey<String>('geste-classe-compris');

  /// Le titre de la page (le verbe et son objet).
  final String titre;

  /// Le mot du retour (« Classe Al-Fajr », « Classes »).
  final String libelleRetour;

  /// Ou le retour mene.
  final String adresseRetour;

  /// Une phrase de contexte sous le titre.
  final String? contexte;

  /// Les champs, dans l'ordre.
  final List<Widget> formulaire;

  /// Les consequences, lignes par lignes.
  final List<LigneApercu> apercu;

  /// Le verbe du bouton.
  final String libelleBouton;

  /// Le motif.
  final ModeMotif motif;

  /// Les motifs proposes (puces) ; « Autre » reste ouvert.
  final List<String> motifs;

  /// Le numero du champ du motif (« 3. Motif »).
  final int numeroMotif;

  /// Le motif envoye quand le motif est facultatif et que rien n'est ecrit.
  final String? motifParDefaut;

  /// La phrase de la case a cocher, quand la confirmation est irreversible.
  final String? confirmation;

  /// Un geste destructif : bouton d'alerte douce.
  final bool destructif;

  /// Un etat a montrer a la place du formulaire (aucun choix possible...).
  final Widget? etat;

  /// Ce qui manque avant de confirmer (la phrase), ou `null` si tout y est.
  final String? Function() valider;

  /// L'appel du geste. La cle et le motif viennent de la page.
  final AppelGeste appeler;

  /// Apres un succes : navigation et relecture. Rend la phrase que la page
  /// d'arrivee dira, avec son adresse.
  final RetourGeste Function(
    BuildContext context,
    WidgetRef ref,
    ReponseGeste r,
  )
  apres;

  @override
  ConsumerState<PageGesteClasse> createState() => _PageGesteClasseEtat();
}

class _PageGesteClasseEtat extends ConsumerState<PageGesteClasse> {
  /// Une seule cle par ouverture de la page : un rejeu ne refait rien.
  final String _cle = const Uuid().v4();
  final TextEditingController _motif = TextEditingController();
  bool _compris = false;
  bool _enCours = false;
  bool _fait = false;
  String? _manque;
  String? _echec;
  bool _refus = false;

  @override
  void dispose() {
    _motif.dispose();
    super.dispose();
  }

  String? get _motifSaisi {
    final String m = _motif.text.trim();
    return m.isEmpty ? null : m;
  }

  Future<void> _confirmer() async {
    if (_enCours || _fait) return;
    final String? manque = widget.valider();
    final String? motif = _motifSaisi ?? widget.motifParDefaut;
    final l = t.ge.classes.geste;
    String? probleme = manque;
    if (probleme == null &&
        widget.motif == ModeMotif.obligatoire &&
        (motif == null || motif.length < 3)) {
      probleme = l.motifManque;
    }
    if (probleme == null && widget.confirmation != null && !_compris) {
      probleme = l.comprisManque;
    }
    if (probleme != null) {
      setState(() {
        _manque = probleme;
        _echec = null;
      });
      return;
    }
    setState(() {
      _enCours = true;
      _manque = null;
      _echec = null;
    });
    try {
      final ReponseGeste r = await widget.appeler(ref, motif ?? '', _cle);
      if (!mounted) return;
      setState(() {
        _enCours = false;
        _fait = true;
      });
      // La coche se voit un instant avant de quitter la page.
      await Future<void>.delayed(AppMouvement.reussiteMaintien);
      if (!mounted) return;
      final RetourGeste retour = widget.apres(context, ref, r);
      ref.read(retourGesteProvider.notifier).poser(retour);
    } on GesteRefuse catch (e) {
      if (!mounted) return;
      setState(() {
        _enCours = false;
        _refus = true;
        _echec = phraseEchec(e);
      });
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _enCours = false;
        _refus = e is CapaciteManquante;
        _echec = e is CapaciteManquante ? phraseEchec(e) : l.nonConfirme;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = t.ge.classes.geste;
    final AppPalette p = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    final bool large =
        MediaQuery.sizeOf(context).width >= AppGabarit.seuilEtendu;

    final Widget motif = _ChampMotif(
      numero: widget.numeroMotif,
      facultatif: widget.motif == ModeMotif.facultatif,
      motifs: widget.motifs,
      controleur: _motif,
      erreur: _manque == l.motifManque ? l.motifManque : null,
      onChange: (String _) => setState(() => _manque = null),
    );
    final Widget compris = widget.confirmation == null
        ? const SizedBox.shrink()
        : CaseACocher(
            key: PageGesteClasse.cleCompris,
            valeur: _compris,
            libelle: widget.confirmation!,
            onChange: (bool v) => setState(() {
              _compris = v;
              _manque = null;
            }),
          );
    final Widget messages = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (_echec != null)
          _BandeMessage(
            key: PageGesteClasse.cleErreur,
            titre: _refus ? l.refuse : l.nonConfirmeTitre,
            texte: _echec!,
          ),
        // Le manque de motif se dit dans le champ du motif lui-meme.
        if (_manque != null && _manque != l.motifManque)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: Semantics(
              liveRegion: true,
              child: Text(
                _manque!,
                style: p.inkAlert.applyTo(textes.bodyMedium!),
              ),
            ),
          ),
      ],
    );
    final Widget actions = horsLigne
        ? Text(
            l.sansReseau(geste: widget.titre),
            style: p.inkMuted.applyTo(textes.bodyMedium!),
          )
        : Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.sm,
            alignment: WrapAlignment.end,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              LienFleche(
                libelle: l.annuler,
                fleche: false,
                onPress: () => context.go(widget.adresseRetour),
              ),
              ActionPrincipale(
                key: PageGesteClasse.cleConfirmer,
                libelle: widget.libelleBouton,
                niveau: widget.destructif
                    ? NiveauAction.destructive
                    : NiveauAction.principale,
                doux: widget.destructif,
                pleineLargeur: false,
                enCours: _enCours,
                reussite: _fait ? _cle : null,
                libelleAttente: widget.destructif ? l.enCours : null,
                onPress: _confirmer,
              ),
            ],
          );

    final Widget colonne = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (widget.etat != null)
          widget.etat!
        else ...<Widget>[
          for (final Widget c in widget.formulaire) ...<Widget>[c, Ecart.vXl],
          motif,
          Ecart.vLg,
          compris,
          if (widget.confirmation != null) Ecart.vLg,
          messages,
          if (!large) ...<Widget>[_Apercu(lignes: widget.apercu), Ecart.vLg],
          actions,
        ],
      ],
    );

    return PageShell(
      titre: widget.titre,
      onRetour: () => context.go(widget.adresseRetour),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1120),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (widget.contexte != null) ...<Widget>[
              // Un texte suivi ne depasse pas 720 : lisible, jamais etire.
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: Text(
                    widget.contexte!,
                    style: p.inkMuted.applyTo(textes.bodyMedium!),
                  ),
                ),
              ),
              Ecart.vLg,
            ],
            if (large && widget.etat == null)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(flex: 3, child: colonne),
                  Ecart.hXl,
                  Expanded(child: _Apercu(lignes: widget.apercu)),
                ],
              )
            else
              colonne,
          ],
        ),
      ),
    );
  }
}

/// Le champ « Motif » : puces proposees, puis le texte libre.
class _ChampMotif extends StatelessWidget {
  const _ChampMotif({
    required this.numero,
    required this.facultatif,
    required this.motifs,
    required this.controleur,
    required this.onChange,
    this.erreur,
  });

  final String? erreur;

  final int numero;
  final bool facultatif;
  final List<String> motifs;
  final TextEditingController controleur;
  final ValueChanged<String> onChange;

  @override
  Widget build(BuildContext context) {
    final l = t.ge.classes.geste;
    final TextTheme textes = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          '$numero. ${facultatif ? l.motifFacultatif : l.motifTitre}',
          style: textes.titleSmall,
        ),
        Ecart.vXs,
        Text(
          l.motifAide,
          style: AppPalette.of(context).inkMuted.applyTo(textes.bodySmall!),
        ),
        Ecart.vSm,
        SelecteurMotif(
          motifs: motifs,
          controleur: controleur,
          onChange: onChange,
          erreur: erreur,
        ),
      ],
    );
  }
}

/// « Ce qui va se passer » : les consequences, une par ligne.
class _Apercu extends StatelessWidget {
  const _Apercu({required this.lignes});

  final List<LigneApercu> lignes;

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    return Semantics(
      container: true,
      label: t.ge.classes.geste.apercu,
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(t.ge.classes.geste.apercu, style: textes.titleSmall),
            Ecart.vMd,
            for (final LigneApercu x in lignes) ...<Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  IconTheme(
                    data: switch (x.ton) {
                      TonApercu.fait => p.inkSuccess,
                      TonApercu.attention => p.inkWarning,
                      TonApercu.info => p.inkMuted,
                    }.asIconTheme(size: 20),
                    child: Icon(switch (x.ton) {
                      TonApercu.fait => AppIcons.succes.repos,
                      TonApercu.attention => AppIcons.avertissement.repos,
                      TonApercu.info => AppIcons.info.repos,
                    }),
                  ),
                  Ecart.hSm,
                  Expanded(child: Text(x.texte, style: textes.bodyMedium)),
                ],
              ),
              Ecart.vSm,
            ],
          ],
        ),
      ),
    );
  }
}

/// Une bande qui dit un refus ou un echec : ce qui s'est passe, puis la
/// phrase.
class _BandeMessage extends StatelessWidget {
  const _BandeMessage({required this.titre, required this.texte, super.key});

  final String titre;
  final String texte;

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: Semantics(
        liveRegion: true,
        container: true,
        child: DecoratedBox(
          decoration: p.washAlert.decoration(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Icon(AppIcons.avertissement.repos, size: 20),
                Ecart.hSm,
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(titre, style: textes.titleSmall),
                      Ecart.vXs,
                      Text(texte, style: textes.bodyMedium),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
