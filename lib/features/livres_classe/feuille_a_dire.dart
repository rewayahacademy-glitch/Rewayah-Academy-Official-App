import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/domain/enums.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/livres_classe/feuille_enseignant.dart';
import '../../core/livres_classe/livre_classe.dart';
import '../../core/livres_classe/livre_lu.dart';
import '../../core/livres_classe/livres_classe_providers.dart';
import '../../core/passage/reperes_livres.g.dart';
import '../../core/session/session_controleur.dart';
import '../../core/session/session_state.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/skeleton.dart';

/// Vrai pour qui enseigne, et pour la direction : ils lisent la feuille « A
/// dire » (pilote, 23/12/2026 : « pour les enseignants seulement »). Une session
/// illisible ne l'a pas.
final Provider<bool> feuilleEnseignantPermiseProvider = Provider<bool>((
  Ref ref,
) {
  try {
    return ref.watch(
      sessionProvider.select(
        (SessionState s) =>
            s.role == AppRole.teacher || s.role == AppRole.admin,
      ),
    );
  } on Object {
    return false;
  }
});

/// Ce que la feuille dit du chapitre (« Apprendre a lire ») ou de la partie
/// (un livre dessine) de ce numero.
String _chapitre(String numero) => 'C$numero';

/// Les dernieres pages d'un livre dessine : ses gestes ensemble, la pratique.
const String _ensemble = 'E';

/// L'endroit de la page [numero], tel que la feuille le nomme, le meme dans
/// toutes les langues : le code de la seance (`L3`), le numero de la sourate ;
/// pour l'annonce et la fin d'un chapitre, et pour chaque page d'un livre
/// dessine, le chapitre ou la partie (`C2`). `null` : la partie n'est pas lue,
/// ou cette page n'a pas d'endroit (l'ouverture du livre).
String? endroitDeLaPage(
  LivreLu? lu,
  ReglageLivre reglage,
  LivreClasse livre,
  int numero,
) {
  final VoletLivre volet = reglage.plan(livre).voletDe(numero);
  final int rang = numero - volet.etat.premier;
  if (livre.dessine) return _partieDessinee(volet.partie, rang);
  if (lu == null) return null;
  final LieuLivre lieu = lu.page(reglage.version(livre), rang + 1).lieu;
  if (lu.coran) return '${lieu.chapitre}';
  final String? code = codesDesLecons[volet.partie]!.elementAtOrNull(
    lieu.chapitre - 1,
  );
  return code != null && code.startsWith('F')
      ? _chapitre(code.substring(1))
      : code;
}

final RegExp _annonce = RegExp(r'^Partie (\d+)');
final RegExp _revision = RegExp(r'^Révision \d+$');

/// La partie d'un livre dessine ou est la page de rang [rang].
String? _partieDessinee(PartieLivre partie, int rang) {
  final List<String> moments = momentsDesPages[partie]!;
  for (int i = rang; i >= 0; i--) {
    if (i < rang && _revision.hasMatch(moments[i])) return _ensemble;
    final RegExpMatch? m = _annonce.firstMatch(moments[i]);
    if (m != null) return _chapitre(m[1]!);
  }
  return null;
}

/// « A dire » : les remarques de la page ouverte, puis celles qui valent pour
/// tout le livre. Le reste de la feuille se deplie a la demande.
class FeuilleADire extends ConsumerStatefulWidget {
  /// Cree la feuille pour la page [numero] de [livre].
  const FeuilleADire({
    required this.livre,
    required this.reglage,
    required this.numero,
    super.key,
  });

  /// Le livre ouvert.
  final LivreClasse livre;

  /// Son reglage : la page change avec la taille.
  final ReglageLivre reglage;

  /// Le numero de la page ouverte.
  final int numero;

  /// La cle de « Voir toute la feuille ».
  static const Key toutKey = ValueKey<String>('a-dire-tout');

  /// Ouvre la feuille, sur l'appareil de l'enseignant seulement.
  static Future<void> ouvrir(
    BuildContext context, {
    required LivreClasse livre,
    required ReglageLivre reglage,
    required int numero,
  }) => AppBottomSheet.ouvrir<void>(
    context,
    titre: t.livresClasse.aDireTitre,
    constructeur: (BuildContext _) =>
        FeuilleADire(livre: livre, reglage: reglage, numero: numero),
  );

  @override
  ConsumerState<FeuilleADire> createState() => _FeuilleADireEtat();
}

class _FeuilleADireEtat extends ConsumerState<FeuilleADire> {
  bool _tout = false;

  @override
  Widget build(BuildContext context) {
    final VoletLivre volet = widget.reglage
        .plan(widget.livre)
        .voletDe(widget.numero);
    final AsyncValue<FeuilleEnseignant> lecture = ref.watch(
      feuilleEnseignantProvider,
    );
    final AsyncValue<LivreLu> livre = ref.watch(livreLuProvider(volet.fichier));
    if (lecture.hasError && !lecture.isLoading) {
      return EmptyState(
        message: t.livresClasse.aDireEchec,
        invitation: t.livresClasse.illisibleDetail,
        icone: AppIcons.attente,
        libelleAction: t.commun.reessayer,
        onAction: () => ref.invalidate(feuilleEnseignantProvider),
      );
    }
    final FeuilleEnseignant? feuille = lecture.value;
    if (feuille == null || livre.isLoading) return const Skeleton.liste();
    final List<RemarqueEnseignant> ici = feuille.ici(
      volet.partie,
      endroitDeLaPage(livre.value, widget.reglage, widget.livre, widget.numero),
    );
    final List<RemarqueEnseignant> partout = feuille.partout(volet.partie);
    final List<RemarqueEnseignant> reste = <RemarqueEnseignant>[
      for (final RemarqueEnseignant r in feuille.de(volet.partie))
        if (!ici.contains(r) && !r.estPartout) r,
    ];
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final TextStyle discret = palette.inkMuted.applyTo(
      textes.bodyMedium ?? const TextStyle(),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(t.livresClasse.aDireStatut, style: discret),
        if (ici.isEmpty) ...<Widget>[
          Ecart.vLg,
          Text(t.livresClasse.aDireRien, style: textes.bodyLarge),
        ],
        for (final RemarqueEnseignant r in <RemarqueEnseignant>[
          ...ici,
          ...partout,
          if (_tout) ...reste,
        ])
          _Remarque(remarque: r),
        if (reste.isNotEmpty && !_tout) ...<Widget>[
          Ecart.vLg,
          LienFleche(
            key: FeuilleADire.toutKey,
            libelle: t.livresClasse.aDireTout,
            alignerEnDebut: true,
            onPress: () => setState(() => _tout = true),
          ),
        ],
      ],
    );
  }
}

/// Un endroit : son titre, puis une idee par ligne.
class _Remarque extends StatelessWidget {
  const _Remarque({required this.remarque});

  final RemarqueEnseignant remarque;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final TextStyle corps = palette.inkStrong.applyTo(
      textes.bodyLarge ?? const TextStyle(),
    );
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Semantics(
            header: true,
            child: Text.rich(
              _mixte(
                remarque.titre,
                palette.inkStrong.applyTo(
                  textes.titleMedium ?? const TextStyle(),
                ),
              ),
            ),
          ),
          for (final String note in remarque.notes) ...<Widget>[
            Ecart.vSm,
            Text.rich(_mixte(note, corps)),
          ],
        ],
      ),
    );
  }
}

/// Un signe ecrit seul : ni lettre ni autre signe devant lui.
final RegExp _signeSeul = RegExp(
  r'(^|[^\u0621-\u06FF\u08A0-\u08FF])'
  r'([\u064B-\u065F\u0670\u06D6-\u06DC\u06DF-\u06E8\u06EA-\u06ED\u08D3-\u08FF]+)',
);

/// Un signe ecrit seul ne se lit presque pas : il se pose sur une lettre, la ou
/// l'eleve le verra, l'allongement sur un alif, un autre sur un ba (pilote,
/// 24/12/2026).
@visibleForTesting
String signesSurUneLettre(String texte) => texte.replaceAllMapped(
  _signeSeul,
  (Match m) => '${m[1]}${m[2]!.startsWith('\u0653') ? 'ا' : 'ب'}${m[2]}',
);

/// L'arabe d'une phrase francaise ou anglaise : la police du Mushaf, un peu plus
/// grande que le texte qui l'entoure.
final RegExp _arabe = RegExp(
  r'[\u0600-\u06FF\u08A0-\u08FF][\u0600-\u06FF\u08A0-\u08FF ]*',
);

/// Dans une phrase arabe, ce qui vient du livre : `a-dire.py` le met entre deux
/// signes invisibles. Le reste a la police des phrases.
final RegExp _encadre = RegExp(r'\u2068([^\u2069]*)\u2069');

/// Le soukoun de tous les jours, sur une consonne : le nom d'une regle n'est pas
/// du Coran, son ya final garde ses deux points. Dans un mot du Mushaf, ce signe
/// n'est que sur un alif ou un waw qu'on ne dit pas.
final RegExp _tousLesJours = RegExp(r'[^\u0627\u0648]\u0652');

TextSpan _mixte(String brut, TextStyle style) {
  final String texte = signesSurUneLettre(brut);
  final TextStyle grand = AppTypography.document(
    taille: (style.fontSize ?? AppSpacing.lg) * 1.4,
    interligne: 1.4,
  );
  final List<InlineSpan> suite = <InlineSpan>[];
  final bool phraseArabe = LocaleSettings.currentLocale == AppLocale.ar;
  int ici = 0;
  for (final RegExpMatch m in (phraseArabe ? _encadre : _arabe).allMatches(
    texte,
  )) {
    final String mot = phraseArabe ? m[1]! : m[0]!.trimRight();
    if (m.start > ici) {
      suite.add(TextSpan(text: texte.substring(ici, m.start)));
    }
    suite.add(
      TextSpan(
        text: mot,
        style:
            (_tousLesJours.hasMatch(mot)
                    ? grand
                    : AppTypography.arabeContenu(grand))
                .copyWith(color: style.color),
      ),
    );
    ici = phraseArabe ? m.end : m.start + mot.length;
  }
  suite.add(TextSpan(text: texte.substring(ici)));
  return TextSpan(style: style, children: suite);
}
