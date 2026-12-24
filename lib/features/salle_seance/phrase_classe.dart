// « Ecrire a la classe » dans la salle : la bande que tout le monde lit, et la
// feuille de l'enseignant. La bande prend sa place au-dessus de la salle :
// jamais sur une page du Coran.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/i18n/isolat_bidi.dart' show isolerSens;
import '../../core/i18n/strings.g.dart';
import '../../core/phrase_classe/port_phrase_classe.dart';
import '../../core/tc_horloge/mon_horloge.dart' show heureChezMoi;
import '../../core/theme/app_color_pair.dart';
import '../../core/theme/app_delais.dart';
import '../../core/theme/app_gabarit.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/video/livekit_session_provider.dart'
    show moteurSalleProvider;
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/commande_salle.dart' show motEtatVisible;
import '../../core/widgets/lien_fleche.dart' show EncreLienSurFond;
import '../../core/widgets/texte_tout_lire.dart';
import '../../core/widgets/zone_saisie.dart';

/// La longueur telle que la base la compte (`char_length`) : chaque voyelle
/// arabe y compte pour un signe, alors qu'elle s'affiche sur sa lettre.
int longueurServeur(String texte) => texte.runes.length;

/// La salle, la phrase de l'enseignant au-dessus quand il y en a une.
class AvecPhraseClasse extends ConsumerWidget {
  /// Cree l'ensemble.
  const AvecPhraseClasse({
    required this.seanceId,
    required this.child,
    this.grande = false,
    super.key,
  });

  /// La seance.
  final String seanceId;

  /// L'enfant en Interface guidee lit plus grand.
  final bool grande;

  /// La salle.
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool visible = ref.watch(
      phraseClasseProvider(seanceId)
          .select((AsyncValue<EtatPhraseClasse?> e) => e.value?.phrase != null),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        BandePhraseClasse(seanceId: seanceId, grande: grande, sousLHeure: true),
        Expanded(
          // La bande a deja laisse la place de l'heure du telephone.
          child: MediaQuery.removePadding(
            context: context,
            removeTop: visible,
            child: child,
          ),
        ),
      ],
    );
  }
}

/// La bande : la phrase, et pour l'enseignant quand elle est partie et de quoi
/// la retirer. Rien sans phrase.
class BandePhraseClasse extends ConsumerStatefulWidget {
  /// Cree la bande.
  const BandePhraseClasse({
    required this.seanceId,
    this.grande = false,
    this.sousLHeure = false,
    super.key,
  });

  /// La seance.
  final String seanceId;

  /// En plus grand.
  final bool grande;

  /// Vrai en haut de l'ecran : elle laisse la place de l'heure du telephone.
  final bool sousLHeure;

  /// La cle de la bande.
  static const Key cle = ValueKey<String>('phrase-classe-bande');

  /// La cle de « Retirer ».
  static const Key cleRetirer = ValueKey<String>('phrase-classe-retirer');

  @override
  ConsumerState<BandePhraseClasse> createState() => _EtatBande();
}

class _EtatBande extends ConsumerState<BandePhraseClasse> {
  bool _enCours = false;
  bool _echec = false;

  static Future<bool> _echoue(Future<void> geste) async {
    try {
      await geste.timeout(AppDelais.requeteMax);
      return false;
    } on Object {
      return true;
    }
  }

  Future<void> _retirer(PhraseClasse phrase) async {
    final PortPhraseClasse? port = ref.read(portPhraseClasseProvider);
    if (port == null || _enCours) return;
    setState(() {
      _enCours = true;
      _echec = false;
    });
    final bool echec = await _echoue(port.retirer(widget.seanceId, phrase.id));
    if (!mounted) return;
    if (!echec) {
      ref.invalidate(phraseClasseProvider(widget.seanceId));
      unawaited(signalerPhraseClasse(ref.read(moteurSalleProvider)));
    }
    setState(() {
      _enCours = false;
      _echec = echec;
    });
  }

  @override
  Widget build(BuildContext context) {
    final EtatPhraseClasse? etat = ref
        .watch(phraseClasseProvider(widget.seanceId))
        .value;
    final PhraseClasse? phrase = etat?.phrase;
    if (phrase == null) return const SizedBox.shrink();
    final AppColorPair paire = AppPalette.of(context).washAccent;
    final TextTheme textes = Theme.of(context).textTheme;
    final TextStyle petit = paire.applyTo(
      textes.bodySmall ?? const TextStyle(),
    );
    final bool grosTexte = !motEtatVisible(context);
    final Widget phraseLue = Semantics(
      liveRegion: true,
      child: EncreLienSurFond(
        encre: paire.applyTo,
        // Un texte long ou tres agrandi se replie : la page garde sa
        // place, « Lire la suite » ouvre le reste.
        child: TexteToutLire.portion(
          isolerSens(phrase.texte),
          key: ValueKey<String>(phrase.id),
          lignesRepliees: grosTexte ? 2 : null,
          style: paire.applyTo(
            (widget.grande ? textes.titleLarge : textes.titleSmall) ??
                const TextStyle(),
          ),
        ),
      ),
    );
    final Widget? geste = !etat!.peutEcrire
        ? null
        : Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.sm,
            children: <Widget>[
              if (_echec || !grosTexte)
                Text(
                  _echec
                      ? t.salle.phraseClasse.retirerEchec
                      : t.salle.phraseClasse.vueDepuis(
                          heure: heureChezMoi(phrase.envoyeeLe),
                        ),
                  style: petit,
                ),
              ActionPrincipale(
                key: BandePhraseClasse.cleRetirer,
                libelle: t.salle.phraseClasse.retirer,
                niveau: NiveauAction.tertiaire,
                pleineLargeur: false,
                compacte: true,
                encre: paire,
                enCours: _enCours,
                onPress: () => unawaited(_retirer(phrase)),
              ),
            ],
          );
    // Sur ordinateur, tout tient sur une ligne : la salle garde sa hauteur.
    final bool large = !grosTexte && AppGabarit.de(context) != Gabarit.mobile;
    final Widget contenu = Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      child: large
          ? Row(
              children: <Widget>[
                Expanded(child: phraseLue),
                if (geste != null) ...<Widget>[Ecart.hSm, geste],
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[phraseLue, ?geste],
            ),
    );
    return DecoratedBox(
      key: BandePhraseClasse.cle,
      decoration: paire.decoration(),
      child: widget.sousLHeure
          ? SafeArea(bottom: false, child: contenu)
          : contenu,
    );
  }
}

/// Ouvre « Ecrire a la classe ». [page] : la page du Coran a l'ecran, pour la
/// phrase prete.
Future<void> ouvrirEcrireALaClasse(
  BuildContext context, {
  required String seanceId,
  int? page,
}) => AppBottomSheet.ouvrir<void>(
  context,
  titre: t.salle.phraseClasse.titre,
  constructeur: (BuildContext _) =>
      FeuilleEcrireALaClasse(seanceId: seanceId, page: page),
);

/// Le contenu de la feuille : les phrases pretes, le champ, l'envoi.
class FeuilleEcrireALaClasse extends ConsumerStatefulWidget {
  /// Cree la feuille.
  const FeuilleEcrireALaClasse({required this.seanceId, this.page, super.key});

  /// La seance.
  final String seanceId;

  /// La page a l'ecran.
  final int? page;

  /// La cle du champ.
  static const Key cleChamp = ValueKey<String>('phrase-classe-champ');

  /// La cle de l'envoi.
  static const Key cleEnvoyer = ValueKey<String>('phrase-classe-envoyer');

  @override
  ConsumerState<FeuilleEcrireALaClasse> createState() => _EtatFeuille();
}

class _EtatFeuille extends ConsumerState<FeuilleEcrireALaClasse> {
  final TextEditingController _texte = TextEditingController();
  // La meme cle tant que le texte n'a pas change : un second essai apres une
  // coupure n'ecrit pas deux phrases.
  String _cle = const Uuid().v4();
  bool _enCours = false;
  String? _erreur;

  @override
  void dispose() {
    _texte.dispose();
    super.dispose();
  }

  void _change() => setState(() {
    _cle = const Uuid().v4();
    _erreur = null;
  });

  /// La phrase de l'echec, ou `null`. A part, et non une variable changee dans
  /// le `catch` puis lue par `setState` : le compilateur du web (dart2js)
  /// relisait alors une ancienne valeur, et la feuille restait ouverte apres un
  /// envoi reussi (vu dans la vraie application le 23/12/2026).
  static Future<String?> _phraseEchec(Future<void> envoi) async {
    try {
      await envoi.timeout(AppDelais.requeteMax);
      return null;
    } on TropDePhrases {
      return t.salle.phraseClasse.tropDePhrases;
    } on SeanceFermee {
      return t.salle.phraseClasse.seanceFinie;
    } on Object {
      return t.salle.phraseClasse.echec;
    }
  }

  Future<void> _envoyer(int max) async {
    final PortPhraseClasse? port = ref.read(portPhraseClasseProvider);
    final String texte = _texte.text.trim();
    if (port == null || _enCours) return;
    if (texte.isEmpty || longueurServeur(texte) > max) {
      setState(
        () => _erreur = texte.isEmpty
            ? t.salle.phraseClasse.vide
            : t.salle.phraseClasse.tropLongue(max: max),
      );
      return;
    }
    setState(() {
      _enCours = true;
      _erreur = null;
    });
    final String? erreur = await _phraseEchec(
      port.envoyer(widget.seanceId, texte: texte, cle: _cle),
    );
    if (!mounted) return;
    if (erreur == null) {
      ref.invalidate(phraseClasseProvider(widget.seanceId));
      unawaited(signalerPhraseClasse(ref.read(moteurSalleProvider)));
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _enCours = false;
      _erreur = erreur;
    });
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final int max =
        ref.watch(phraseClasseProvider(widget.seanceId)).value?.maxCaracteres ??
        200;
    final int reste = max - longueurServeur(_texte.text.trim());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          t.salle.phraseClasse.quiLit,
          style: palette.inkMuted.applyTo(
            textes.bodyMedium ?? const TextStyle(),
          ),
        ),
        Ecart.vMd,
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: <Widget>[
            for (final String prete in <String>[
              if (widget.page case final int p)
                t.salle.phraseClasse.pretes.page(page: p),
              t.salle.phraseClasse.pretes.repetez,
              t.salle.phraseClasse.pretes.micro,
            ])
              ActionPrincipale(
                libelle: prete,
                niveau: NiveauAction.secondaire,
                pleineLargeur: false,
                compacte: true,
                onPress: () {
                  _texte.text = prete;
                  _change();
                },
              ),
          ],
        ),
        Ecart.vLg,
        ZoneSaisie(
          controleur: _texte,
          cleChamp: FeuilleEcrireALaClasse.cleChamp,
          libelle: t.salle.phraseClasse.champ,
          explication: reste < 0
              ? t.salle.phraseClasse.tropLongue(max: max)
              : t.salle.phraseClasse.reste(n: reste),
          erreur: _erreur,
          minLignes: 2,
          maxLignes: 4,
          onChanged: (String _) => _change(),
        ),
        Ecart.vLg,
        ActionPrincipale(
          key: FeuilleEcrireALaClasse.cleEnvoyer,
          libelle: t.salle.phraseClasse.envoyer,
          affirmee: true,
          enCours: _enCours,
          onPress: () => unawaited(_envoyer(max)),
        ),
      ],
    );
  }
}
