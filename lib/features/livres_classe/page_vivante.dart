import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/accessibilite/effacement_barre_basse.dart'
    show SansBarreBasse;
import '../../core/i18n/strings.g.dart';
import '../../core/livres_classe/livre_classe.dart';
import '../../core/pages_vivantes/cadre_page_vivante.dart';
import '../../core/theme/app_color_pair.dart';
import '../../core/theme/app_delais.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/entete_page.dart' show DisqueRetour;
import '../../core/widgets/page_immersive.dart';
import 'acces_livres_classe.dart';
import 'etats_livre_classe.dart';
import 'libelles_livre_classe.dart';
import 'memoire_livres_classe.dart';

/// La page vivante d'un livre : on ecoute, on repete, on recite de memoire
/// (directeur, 22/12/2026, « garder » ; pilote, 26/12/2026 : « telle quelle,
/// servie comme fichiers de l'application »).
///
/// On l'ouvre depuis le livre : « Ecouter » pour le Coran, « Jouer » pour un livre
/// dessine. Qui peut ouvrir le livre peut l'ouvrir : le serveur le dit, comme
/// pour le lecteur ([accesLivreClasseProvider]). La page a sa barre et son retour des qu'elle
/// arrive ; avant, et si elle n'arrive pas, l'ecran a les siens.
class PageVivanteLivre extends ConsumerStatefulWidget {
  /// Cree la page vivante de [livre].
  const PageVivanteLivre({
    required this.livre,
    required this.age,
    super.key,
    this.endroit = const <String, String>{},
    this.lecon,
    this.onRetour,
  });

  /// Le fichier d'une lecon jouee du livre, quand ce n'est pas sa page a lui
  /// (la lecon qui ouvre « Apprendre a lire ») ; `null` : sa page.
  final String? lecon;

  /// Le livre.
  final LivreClasse livre;

  /// L'age choisi dans le livre : il change le ton (« tu », « vous ») et la
  /// couleur du haut, pas le texte.
  final AgeLivre age;

  /// Ou s'ouvrir, dans les mots de la page (`s` la sourate, `v` le verset) ;
  /// vide : la ou elle s'etait arretee.
  final Map<String, String> endroit;

  /// Le retour au livre.
  final VoidCallback? onRetour;

  /// La cle du retour, tant que la page n'a pas montre le sien.
  static const Key retourKey = ValueKey<String>('page-vivante-retour');

  /// La cle de la place donnee a la page.
  static const Key cadreKey = ValueKey<String>('page-vivante-cadre');

  /// La cle de l'attente.
  static const Key attenteKey = ValueKey<String>('page-vivante-attente');

  @override
  ConsumerState<PageVivanteLivre> createState() => _PageVivanteLivreEtat();
}

class _PageVivanteLivreEtat extends ConsumerState<PageVivanteLivre> {
  bool _dejaOuvert = false;

  /// Vrai des que la page a dit qu'elle est la.
  bool _arrivee = false;

  /// Vrai quand elle n'est pas arrivee.
  bool _absente = false;

  /// Combien de fois on l'a demandee : « Reessayer » en ouvre une neuve.
  int _essai = 0;
  Timer? _garde;

  /// L'adresse, prise une fois : un theme qui change pendant l'ecoute ne
  /// recharge pas la page.
  Uri? _page;
  late bool _sombre;

  @override
  void initState() {
    super.initState();
    unawaited(_seSouvenir());
    _attendre();
  }

  /// Sans nouvelle de la page, l'ecran le dit.
  void _attendre() => _garde = Timer(AppDelais.requeteMax, _manquer);

  Future<void> _seSouvenir() async {
    final bool ouvert = await ref
        .read(memoireLivresClasseProvider)
        .dejaOuvert(widget.livre);
    if (mounted) setState(() => _dejaOuvert = ouvert);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_page != null) return;
    _sombre = Theme.of(context).brightness == Brightness.dark;
    _page = adressePageVivante(
      widget.lecon ?? widget.livre.pageVivante ?? '',
      <String, String>{
        'ton': switch (widget.age) {
          AgeLivre.enfants => 'enfant',
          AgeLivre.adolescents => 'adolescent',
          AgeLivre.adultes => 'adulte',
        },
        // La page prend ses phrases dans cette langue, et seulement elles.
        if (LocaleSettings.currentLocale != AppLocale.fr)
          'langue': LocaleSettings.currentLocale.languageCode,
        if (_sombre && widget.livre.sEcoute) 'sombre': '1',
        ...widget.endroit,
      },
    );
  }

  @override
  void dispose() {
    _garde?.cancel();
    super.dispose();
  }

  void _recevoir(MotPageVivante mot) {
    switch (mot) {
      case MotPageVivante.arrivee:
        _garde?.cancel();
        if (!_arrivee) setState(() => _arrivee = true);
      case MotPageVivante.retour:
        widget.onRetour?.call();
    }
  }

  void _manquer() {
    _garde?.cancel();
    if (mounted && !_arrivee && !_absente) setState(() => _absente = true);
  }

  void _reessayer() {
    ref.invalidate(accesLivreClasseProvider(widget.livre));
    setState(() {
      _absente = false;
      _essai++;
    });
    _attendre();
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<bool> acces = ref.watch(
      accesLivreClasseProvider(widget.livre),
    );
    final CadrePageVivante? cadre = ref.watch(cadrePageVivanteProvider);
    final bool refuse = acces.value == false;
    final bool panne =
        cadre == null ||
        _absente ||
        (acces.hasError && !acces.isLoading && !_dejaOuvert);
    final bool ouvert = acces.value ?? _dejaOuvert;
    final AppPalette palette = AppPalette.of(context);
    // Le haut de la page touche la barre de l'appareil : la meme couleur.
    // Une lecon jouee a ses couleurs, celles de l'age, le jour comme la nuit.
    final AppColorPair surface =
        refuse || panne || (_sombre && widget.livre.sEcoute)
        ? palette.surfaceCanvas
        : switch (widget.age) {
            AgeLivre.enfants => AppPaletteJeu.mer,
            AgeLivre.adolescents => AppPaletteJeu.nuit,
            AgeLivre.adultes => AppPaletteJeu.jour,
          }.ciel;
    if (refuse || panne) {
      return PageImmersive(
        registre: RegistreImmersif.lecture,
        surface: surface,
        entete: Align(
          alignment: AlignmentDirectional.centerStart,
          child: _retour(),
        ),
        child: refuse
            ? EtatLivreClasse(
                message: t.tc.bibliotheque.introuvable.message,
                invitation: t.tc.bibliotheque.introuvable.invitation,
              )
            : EtatLivreClasse(
                message: t.livresClasse.illisible,
                invitation: t.livresClasse.illisibleDetail,
                libelleAction: t.tc.bibliotheque.indisponible.action,
                onAction: _reessayer,
              ),
      );
    }
    return SansBarreBasse(
      child: PageImmersive(
        registre: RegistreImmersif.lecture,
        surface: surface,
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints place) => Stack(
            children: <Widget>[
              // Un filet tant qu'elle n'a rien dit : elle se charge, et ne
              // couvre ni l'attente ni le retour. Puis toute la place.
              if (ouvert)
                PositionedDirectional(
                  key: PageVivanteLivre.cadreKey,
                  start: 0,
                  end: 0,
                  bottom: 0,
                  height: _arrivee ? place.maxHeight : 1,
                  child: KeyedSubtree(
                    key: ValueKey<int>(_essai),
                    child: cadre.ouvrir(
                      page: _page!,
                      titre: widget.lecon != null || widget.livre.seJoue
                          ? t.livresClasse.jouerLivre(
                              livre: titreLivreClasse(widget.livre),
                            )
                          : t.livresClasse.ecouterDetail(
                              livre: titreLivreClasse(widget.livre),
                            ),
                      surMot: _recevoir,
                      surAbsente: _manquer,
                    ),
                  ),
                ),
              if (!_arrivee)
                PositionedDirectional(
                  key: PageVivanteLivre.attenteKey,
                  start: 0,
                  end: 0,
                  top: 0,
                  bottom: 1,
                  child: Stack(
                    children: <Widget>[
                      Center(
                        child: Semantics(
                          label: t.eleve.coran.chargement,
                          child: SizedBox.square(
                            dimension: AppSpacing.xxxl,
                            child: CircularProgressIndicator(
                              color: surface.onBackground,
                            ),
                          ),
                        ),
                      ),
                      PositionedDirectional(
                        start: AppSpacing.sm,
                        top: AppSpacing.sm,
                        child: _retour(),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _retour() => widget.onRetour == null
      ? const SizedBox.shrink()
      : DisqueRetour(
          key: PageVivanteLivre.retourKey,
          libelleSemantique: t.livresClasse.jeuPoints.fermer,
          onPress: widget.onRetour!,
        );
}
