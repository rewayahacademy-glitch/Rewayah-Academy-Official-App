import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/i18n/indicatifs_telephoniques.dart';
import '../../../core/i18n/pays_iso.dart';
import '../../../core/i18n/strings.g.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/app_bottom_sheet.dart';
import '../../../core/widgets/pays_enseignant.dart'
    show cheminDrapeau, rapportDrapeau;
import '../../../core/widgets/pressable.dart';
import '../brouillon_inscription.dart';
import '../inscription_page.dart';

/// `/inscription/telephone` (CAND-04) : le telephone du candidat enseignant.
///
/// Deux reponses, la plus facile d'abord. **L'indicatif se choisit** dans la
/// liste des pays (cartes des pays courants, puis une recherche par nom en
/// francais ou en arabe, ou par l'indicatif lui-meme) ; **le numero se saisit**
/// sans l'indicatif, parce qu'un numero ne se choisit pas. Une fois le pays
/// retenu, la liste se replie en une ligne qui se touche pour le changer, et
/// le numero prend la place.
///
/// Le numero partira avec l'indicatif, au format que le serveur lit (`+`, puis
/// l'indicatif et le numero) : le « 0 » national est retire (`telephoneInternational`),
/// jamais deviné d'ailleurs. Aucune erreur ne s'affiche avant la premiere
/// tentative de continuer ; aucun signe n'indique qu'un numero est deja connu.
class TelephoneEtape extends ConsumerStatefulWidget {
  /// Cree l'etape.
  const TelephoneEtape({super.key});

  /// La cle du champ du numero (tests).
  static const Key numeroKey = ValueKey<String>('inscription-telephone-numero');

  /// La cle de la ligne qui rappelle le pays choisi (tests).
  static const Key paysChoisiKey = ValueKey<String>(
    'inscription-telephone-pays',
  );

  /// La cle du champ de recherche des pays (tests).
  static const Key rechercheKey = ValueKey<String>(
    'inscription-telephone-recherche',
  );

  /// La cle de la ligne d'un pays dans la liste.
  static Key paysKey(String code) =>
      ValueKey<String>('inscription-telephone-pays-$code');

  @override
  ConsumerState<TelephoneEtape> createState() => _TelephoneEtapeState();
}

class _TelephoneEtapeState extends ConsumerState<TelephoneEtape> {
  static const String _route = Routes.inscriptionTelephone;

  late final TextEditingController _numero;
  final FocusNode _focusNumero = FocusNode();

  /// Le pays retenu (code ISO), ou `null`.
  String? _pays;

  /// Les erreurs ne s'affichent qu'apres une premiere tentative.
  bool _tente = false;

  /// La phrase « Choisissez l'indicatif », que la page ramene a l'ecran : la
  /// liste des pays est longue, la phrase ne doit pas rester sous le pli.
  final GlobalKey _cleErreurPays = GlobalKey();

  @override
  void initState() {
    super.initState();
    final BrouillonInscription brouillon = ref.read(
      brouillonInscriptionProvider,
    );
    _pays = brouillon.paysTelephone;
    _numero = TextEditingController(text: brouillon.numeroTelephone);
  }

  @override
  void dispose() {
    _numero.dispose();
    _focusNumero.dispose();
    super.dispose();
  }

  String? get _indicatif => indicatifDuPays(_pays);

  /// Le numero international, ou `null` quand il ne se lit pas.
  String? get _international {
    final String? code = _indicatif;
    return code == null
        ? null
        : telephoneInternational(indicatif: code, saisie: _numero.text);
  }

  void _choisirPays(Set<String> codes) {
    if (codes.isEmpty) {
      return;
    }
    setState(() {
      _pays = codes.first;
    });
    // Le pays choisi, la suite naturelle est le numero.
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (mounted) {
        _focusNumero.requestFocus();
      }
    });
  }

  void _continuer() {
    final String? pays = _pays;
    if (pays == null || _international == null) {
      setState(() => _tente = true);
      if (pays == null) {
        WidgetsBinding.instance.addPostFrameCallback((Duration _) {
          final BuildContext? cible = _cleErreurPays.currentContext;
          if (mounted && cible != null && cible.mounted) {
            Scrollable.ensureVisible(cible);
          }
        });
      }
      return;
    }
    ref
        .read(brouillonInscriptionProvider.notifier)
        .saisirTelephone(pays: pays, numero: _numero.text);
    avancerDepuis(context, ref.read(brouillonInscriptionProvider), _route);
  }

  String? get _erreurNumero {
    if (!_tente || _pays == null) {
      return null;
    }
    if (_numero.text.trim().isEmpty) {
      return t.inscription.telephone.numeroManquant;
    }
    if (_international != null) {
      return null;
    }
    // NUMERO-LONGUEUR-PAYS (15/12/2026) : la longueur refusee pour le pays se
    // dit, chiffres comptes ; sinon la phrase du numero illisible.
    final LongueurRefusee? longueur = longueurRefusee(
      indicatif: _indicatif!,
      saisie: _numero.text,
    );
    return longueur == null
        ? t.inscription.telephone.numeroInvalide
        : phraseLongueurRefusee(longueur, pays: nomPaysTelephone(_pays!));
  }

  @override
  Widget build(BuildContext context) {
    final BrouillonInscription brouillon = ref.watch(
      brouillonInscriptionProvider,
    );
    if (rangEtape(brouillon, _route) == 0) {
      // Le telephone n'est demande qu'au candidat enseignant : un autre
      // brouillon (ou aucun) reprend a sa premiere etape manquante.
      final String premiere = brouillon.premiereEtapeManquante;
      final String manquante = premiere == Routes.inscriptionUsage
          ? routeInvitationEnCours(brouillon) ?? premiere
          : premiere;
      WidgetsBinding.instance.addPostFrameCallback((Duration _) {
        if (context.mounted) {
          context.go(manquante);
        }
      });
      return const SizedBox.shrink();
    }
    exigerEtapesPrecedentes(context, brouillon, _route);
    final r = t.inscription.telephone;

    return CoquilleEtape(
      route: _route,
      question: r.question,
      explication: r.explication,
      libelleAction: t.commun.continuer,
      onAction: _continuer,
      onRetour: reculerDepuis(context, brouillon, _route),
      enfant: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // Un seul champ, demande du directeur (23/10) : le drapeau du pays
          // a gauche ouvre la liste des pays (avec une recherche), le numero
          // se saisit a droite. Un numero s'ecrit de gauche a droite, meme en
          // arabe.
          Directionality(
            textDirection: TextDirection.ltr,
            child: ChampNumeroTelephone(
              controleur: _numero,
              focus: _focusNumero,
              pays: _pays,
              indicatif: _indicatif,
              erreur: _erreurNumero,
              onChanged: () => setState(() {}),
              onValider: _continuer,
              onChoisirPays: () async {
                final String? code = await choisirPays(context, _pays);
                if (code != null) {
                  _choisirPays(<String>{code});
                }
              },
            ),
          ),
          if (_tente && _pays == null) ...<Widget>[
            Ecart.vSm,
            KeyedSubtree(
              key: _cleErreurPays,
              child: _ErreurChamp(message: r.indicatifManquant),
            ),
          ],
          if (_erreurNumero case final String erreur) ...<Widget>[
            Ecart.vSm,
            _ErreurChamp(message: erreur),
          ],
        ],
      ),
    );
  }
}

/// Ouvre la liste des pays, avec une recherche en tete ; rend le code choisi.
///
/// FLUIDITE-2 (directeur, 03/12/2026) : la recherche reste en haut (en-tete
/// fixe) et la feuille garde sa hauteur, quel que soit le nombre de pays
/// trouves, clavier ouvert ou non.
Future<String?> choisirPays(BuildContext context, String? choisi) {
  final TextEditingController saisie = TextEditingController();
  return AppBottomSheet.ouvrir<String>(
    context,
    titre: t.inscription.telephone.choisirPays,
    hauteurPleine: true,
    rechercheFixe: saisie,
    enteteFixe: (BuildContext _) => LibererAvecLaFeuille(
      objets: <ChangeNotifier>[saisie],
      child: TextField(
        key: TelephoneEtape.rechercheKey,
        controller: saisie,
        autofocus: true,
        decoration: InputDecoration(
          prefixIcon: Icon(AppIcons.recherche.repos),
          hintText: t.inscription.telephone.rechercherPays,
        ),
      ),
    ),
    constructeur: (BuildContext contexte) =>
        _ListePays(choisi: choisi, saisie: saisie),
  );
}

/// La recherche (nom en francais ou en arabe, ou indicatif) puis les pays :
/// drapeau, nom, indicatif, et une coche sur le pays choisi.
class _ListePays extends StatelessWidget {
  const _ListePays({required this.choisi, required this.saisie});

  final String? choisi;

  /// La recherche, posee dans l'en-tete fixe de la feuille.
  final TextEditingController saisie;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: saisie,
    builder: (BuildContext context, Widget? _) => _liste(context),
  );

  Widget _liste(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    // PE-B8 : noms francais, arabe et anglais, autres noms courants, code et
    // indicatif, un mot n'importe ou dans le nom (`chercherPaysTelephone`).
    final List<PaysIso> pays = chercherPaysTelephone(saisie.text);
    // FLUIDITE-2 : une simple colonne ; le defilement est celui de la
    // feuille, sous la recherche fixe (plus de liste dans un cadre).
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (final PaysIso p in pays)
          Pressable(
            key: TelephoneEtape.paysKey(p.code),
            selectionne: p.code == choisi,
            libelleSemantique: '${p.nom}, +${indicatifDuPays(p.code)}',
            onPress: () => Navigator.of(context).pop(p.code),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: AppSpacing.sm,
              ),
              child: Row(
                children: <Widget>[
                  Drapeau(code: p.code),
                  Ecart.hMd,
                  Expanded(
                    child: Text(
                      '${p.nom} (${indicatifAffiche(indicatifDuPays(p.code)!)})',
                      style: p.code == choisi
                          ? textes.titleSmall
                          : textes.bodyLarge,
                    ),
                  ),
                  if (p.code == choisi)
                    IconTheme(
                      data: palette.inkAccent.asIconTheme(),
                      child: Icon(AppIcons.succes.repos),
                    ),
                ],
              ),
            ),
          ),
        if (pays.isEmpty)
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Text(
              t.recrutement.parcours.pays.aucun,
              style: palette.inkMuted.applyTo(
                textes.bodyMedium ?? const TextStyle(),
              ),
            ),
          ),
      ],
    );
  }
}

/// Un seul champ : le drapeau du pays et sa fleche a gauche (toucher ouvre la
/// liste des pays), puis le numero, l'indicatif en tete. Partage avec le
/// numero WhatsApp de la famille (WHATSAPP-FAMILLE) : un seul composant.
class ChampNumeroTelephone extends StatelessWidget {
  /// Cree le champ ; [cle] remplace la cle des tests de l'etape du candidat.
  const ChampNumeroTelephone({
    this.cle,
    this.sansIndice = false,
    super.key,
    required this.controleur,
    required this.focus,
    required this.pays,
    required this.indicatif,
    required this.erreur,
    required this.onChanged,
    required this.onValider,
    required this.onChoisirPays,
  });

  final Key? cle;

  /// Vrai : pas de mot « Numero » dans le champ vide (l'etiquette est au-dessus ;
  /// a 320 de large en texte x2, le mot serait coupe).
  final bool sansIndice;
  final TextEditingController controleur;
  final FocusNode focus;
  final String? pays;
  final String? indicatif;
  final String? erreur;
  final VoidCallback onChanged;
  final VoidCallback onValider;
  final VoidCallback onChoisirPays;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final String? code = pays;
    return TextField(
      key: cle ?? TelephoneEtape.numeroKey,
      controller: controleur,
      focusNode: focus,
      onChanged: (String _) => onChanged(),
      onSubmitted: (String _) => onValider(),
      keyboardType: TextInputType.phone,
      textInputAction: TextInputAction.done,
      autofillHints: const <String>[AutofillHints.telephoneNumberNational],
      decoration: InputDecoration(
        hintText: sansIndice ? null : t.inscription.telephone.numeroCourt,
        prefixText: indicatif == null
            ? null
            : '${indicatifAffiche(indicatif!)} ',
        error: erreur == null ? null : const SizedBox.shrink(),
        prefixIcon: Padding(
          padding: const EdgeInsetsDirectional.only(end: AppSpacing.sm),
          // Le filet qui separe le pays du numero est pose autour du
          // Pressable, jamais peint par lui (bouton-recompose), du cote de
          // fin pour suivre l'arabe.
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: BorderDirectional(
                end: palette.borderResting.asBorderSide(),
              ),
            ),
            child: Pressable(
              key: TelephoneEtape.paysChoisiKey,
              libelleSemantique: code == null
                  ? t.inscription.telephone.choisirPays
                  : '${t.inscription.telephone.pays} : ${nomPaysTelephone(code)}',
              onPress: onChoisirPays,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.md,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    if (code != null)
                      Drapeau(code: code)
                    else
                      Text(
                        t.inscription.telephone.pays,
                        style: palette.surfaceSunken.applyTo(
                          Theme.of(context).textTheme.bodyLarge ??
                              const TextStyle(),
                        ),
                      ),
                    Ecart.hXs,
                    IconTheme(
                      data: palette.inkMuted.asIconTheme(),
                      child: Icon(AppIcons.menuDeroulant.repos),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Le drapeau d'un pays, image embarquee 4:3 (flag-icons, MIT), decoratif.
class Drapeau extends StatelessWidget {
  /// Cree le drapeau du pays [code] (ISO, deux lettres).
  const Drapeau({required this.code, super.key});

  /// Le code ISO du pays.
  final String code;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(AppRadius.xs / 2),
    child: Image.asset(
      cheminDrapeau(code),
      width: AppSpacing.lg * rapportDrapeau,
      height: AppSpacing.lg,
      fit: BoxFit.fill,
      filterQuality: FilterQuality.medium,
      excludeFromSemantics: true,
      errorBuilder: (_, _, _) =>
          const SizedBox(width: AppSpacing.lg * rapportDrapeau),
    ),
  );
}

/// Une erreur sous un champ : une phrase, annoncee, qui dit quoi faire.
class _ErreurChamp extends StatelessWidget {
  const _ErreurChamp({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Text(
      message,
      style: AppPalette.of(context).inkAlert
          .applyTo(Theme.of(context).textTheme.bodyMedium ?? const TextStyle()),
    ),
  );
}
