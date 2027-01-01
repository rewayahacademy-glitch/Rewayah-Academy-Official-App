import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;

import '../theme/app_spacing.dart';

/// Une heure a choisir d'un toucher dans une liste deroulante, ou a ecrire («
/// 17 », « 17:00 », « 17 h », chiffres arabes compris).
///
/// **un seul champ**, jamais une grille d'heures posee sur la page. La liste ne
/// s'ouvre que dans le menu du champ.
///
/// [ChampHeure.minutes] est le meme champ, au quart d'heure. On y choisit «
/// 21:30 » dans le menu, ou on l'ecrit (« 21:30 », « 21h30 », « 2130 »,
/// chiffres arabes compris) ; ecrire « 21 » ne garde dans le menu que 21:00,
/// 21:15, 21:30 et 21:45.
///
/// Le champ ne decide rien : il rend la valeur lue ou `null` quand le texte ne
/// se lit pas ; l'ecran dit alors pourquoi.
class ChampHeure extends StatefulWidget {
  /// Le champ a l'heure entiere : rend une heure de 0 a 23.
  const ChampHeure({
    required this.libelle,
    required this.valeur,
    required this.onChange,
    required this.libelleHeure,
    super.key,
    this.indice,
    this.erreurIllisible,
    this.heures = const <int>[
      0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, //
      12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23,
    ],
  }) : pas = null;

  /// Le champ a la minute : rend des minutes depuis minuit (21:30 rend
  /// 1290), toujours un multiple de [pas].
  const ChampHeure.minutes({
    required this.libelle,
    required int? minutes,
    required ValueChanged<int?> onChangeMinutes,
    required String Function(int minutes) libelleMinutes,
    super.key,
    this.indice,
    this.erreurIllisible,
    int this.pas = 15,
  }) : assert(pas > 0 && 60 % pas == 0, 'un pas qui divise l heure'),
       valeur = minutes,
       onChange = onChangeMinutes,
       libelleHeure = libelleMinutes,
       heures = const <int>[];

  /// Le nom du champ (« Heure de debut »).
  final String libelle;

  /// L'heure retenue (0 a 23), ou, au champ a la minute, les minutes depuis
  /// minuit ; `null` sinon.
  final int? valeur;

  /// Appele a chaque changement : la valeur lue, ou `null` (texte vide ou
  /// illisible).
  final ValueChanged<int?> onChange;

  /// Comment une valeur s'ecrit dans la liste et dans le champ (« 17:00 »,
  /// « 21:30 »).
  final String Function(int) libelleHeure;

  /// Les heures proposees dans la liste (champ a l'heure entiere).
  final List<int> heures;

  /// L'exemple sous le libelle (« Par exemple 17:00 »).
  final String? indice;

  /// La phrase dite sous le champ quand le texte ecrit ne se lit pas (« 25 »,
  /// « midi », « 21:20 » au quart d'heure) : ce qu'il faut ecrire.
  final String? erreurIllisible;

  /// Le pas des minutes, ou `null` pour le champ a l'heure entiere.
  final int? pas;

  /// La cle du champ, pour les tests.
  static const Key champKey = ValueKey<String>('champ-heure');

  /// Lit une heure entiere ecrite : « 17 », « 17:00 », « 17 h », « ١٧ ».
  /// `null` quand le texte ne se lit pas comme une heure de 0 a 23, ou quand
  /// il porte des minutes (« 17:30 ») : ce champ ne les garde pas, il ne les
  /// perd pas non plus en silence.
  static int? lire(String texte) {
    final int? m = lireMinutes(texte, pas: 1);
    return m != null && m % 60 == 0 ? m ~/ 60 : null;
  }

  /// Lit une heure et ses minutes : « 21 », « 21:30 », « 21h30 », « 21 h 30 »,
  /// « 21.30 », « 2130 », « 930 », « ٢١:٣٠ ». Rend les minutes depuis minuit,
  /// ou `null` quand le texte ne se lit pas, que l'heure depasse 23, ou que
  /// la minute n'est pas un multiple de [pas].
  static int? lireMinutes(String texte, {int pas = 15}) {
    final String a = _ascii(texte);
    int h;
    int mi = 0;
    final RegExpMatch? sep = RegExp(
      r'^(\d{1,2})(?:\s*(?:[:hH.]|\s)\s*(\d{2})?\s*)?$',
    ).firstMatch(a);
    if (sep != null) {
      h = int.parse(sep.group(1)!);
      if (sep.group(2) != null) mi = int.parse(sep.group(2)!);
    } else if (RegExp(r'^\d{3,4}$').hasMatch(a)) {
      h = int.parse(a.substring(0, a.length - 2));
      mi = int.parse(a.substring(a.length - 2));
    } else {
      return null;
    }
    if (h > 23 || mi > 59 || mi % pas != 0) return null;
    return h * 60 + mi;
  }

  /// Le texte sans espaces de bord, chiffres arabes (U+0660) et persans
  /// (U+06F0) ramenes a 0-9, marques de sens retirees (les libelles arabes
  /// isolent l'heure par U+2066 a U+2069 : le texte d'une ligne choisie dans
  /// le menu doit se relire).
  static String _ascii(String texte) {
    final StringBuffer ascii = StringBuffer();
    for (final int c in texte.trim().runes) {
      if (c == 0x061C ||
          c == 0x200E ||
          c == 0x200F ||
          (c >= 0x202A && c <= 0x202E) ||
          (c >= 0x2066 && c <= 0x2069)) {
        continue;
      } else if (c >= 0x0660 && c <= 0x0669) {
        ascii.writeCharCode(0x30 + c - 0x0660);
      } else if (c >= 0x06F0 && c <= 0x06F9) {
        ascii.writeCharCode(0x30 + c - 0x06F0);
      } else {
        ascii.writeCharCode(c);
      }
    }
    return ascii.toString().trim();
  }

  /// Les valeurs que le menu garde pour le texte ecrit, au champ a la minute.
  /// Vide : toutes. « 21 » ou « 21: » : les quarts de 21 h. « 21:3 » ou
  /// « 213 » : 21:30. « 2 » : les quarts de 2 h, puis 20:00 a 23:00.
  /// « 2130 » : 21:30. Une minute hors du pas (« 21:20 ») garde les quarts de
  /// son heure ; un texte qui ne se lit pas garde tout : le menu n'est jamais
  /// une boite vide.
  static List<int> valeursPour(String texte, {int pas = 15}) {
    final String a = _ascii(texte);
    final List<int> toutes = <int>[for (int m = 0; m < 1440; m += pas) m];
    if (a.isEmpty) return toutes;
    final int? exacte = lireMinutes(a, pas: pas);
    final String heure;
    final String mi;
    final bool separateur;
    final RegExpMatch? debut = RegExp(
      r'^(\d{1,2})(?:\s*(?:[:hH.]|\s)\s*(\d{0,2})\s*)?$',
    ).firstMatch(a);
    if (debut != null) {
      heure = debut.group(1)!;
      mi = debut.group(2) ?? '';
      separateur = debut.group(0)!.length > heure.length;
    } else if (RegExp(r'^\d{3,4}$').hasMatch(a)) {
      if (exacte != null) return <int>[exacte];
      heure = a.substring(0, 2);
      mi = a.substring(2);
      separateur = true;
    } else {
      return toutes;
    }
    final int h = int.parse(heure);
    if (h > 23) return toutes;
    final List<int> quarts = <int>[
      for (final int m in toutes)
        if (m ~/ 60 == h) m,
    ];
    final List<int> trouvees = <int>[
      for (final int m in quarts)
        if ((m % 60).toString().padLeft(2, '0').startsWith(mi)) m,
      // « 1 » ou « 2 » seul : aussi 10 h a 19 h ou 20 h a 23 h, au plein.
      if (!separateur && heure.length == 1)
        for (final int m in toutes)
          if (m % 60 == 0 && (m ~/ 60) ~/ 10 == h && m ~/ 60 >= 10) m,
    ];
    return trouvees.isEmpty ? quarts : trouvees;
  }

  @override
  State<ChampHeure> createState() => _ChampHeureState();
}

class _ChampHeureState extends State<ChampHeure> {
  late final TextEditingController _texte = TextEditingController(
    text: widget.valeur == null ? '' : widget.libelleHeure(widget.valeur!),
  );

  /// La valeur du premier affichage, seule passee au menu. Le menu reecrit son
  /// texte a chaque changement de sa selection : lui passer la valeur lue a
  /// chaque frappe changeait « 2 » en « 02:00 » avant le second chiffre.
  late final int? _initiale = widget.valeur;

  @override
  void initState() {
    super.initState();
    _texte.addListener(_lu);
  }

  /// La page qui porte le champ, quand elle defile.
  ScrollPosition? _page;

  /// La page a bouge d'elle-meme pendant que la liste etait ouverte : la liste
  /// se rouvre quand elle s'arrete.
  bool _aRouvrir = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final ScrollPosition? page = Scrollable.maybeOf(context)?.position;
    if (page == _page) return;
    _quitterPage();
    // Pose avant l'ecoute du menu (qui vit dessous) : ici, la liste qu'il va
    // fermer est encore ouverte.
    _page = page
      ?..addListener(_pageBouge)
      ..isScrollingNotifier.addListener(_pageDefile);
  }

  void _quitterPage() {
    _page
      ?..removeListener(_pageBouge)
      ..isScrollingNotifier.removeListener(_pageDefile);
    _page = null;
  }

  /// Un menu se ferme des que sa page defile. Or toucher un champ pres d'un
  /// bord, ou que le clavier va couvrir, fait glisser la page toute seule pour
  /// le montrer : la liste se fermait a l'instant ou elle s'ouvrait.
  void _pageDefile() {
    if (_page?.isScrollingNotifier.value ?? false) {
      if (_menu.isOpen) _aRouvrir = true;
      return;
    }
    if (!_aRouvrir) return;
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (!mounted || !_aRouvrir) return;
      if (_page?.isScrollingNotifier.value ?? false) return;
      _aRouvrir = false;
      if (!_menu.isOpen) _menu.open();
    });
  }

  /// La personne fait defiler la page elle-meme : la liste reste fermee.
  void _pageBouge() {
    if (_page?.userScrollDirection != ScrollDirection.idle) _aRouvrir = false;
  }

  /// Une valeur changee par l'ecran (et non par la frappe) s'ecrit dans le
  /// champ ; la valeur que le texte donne deja ne le touche pas.
  @override
  void didUpdateWidget(ChampHeure ancien) {
    super.didUpdateWidget(ancien);
    final int? v = widget.valeur;
    if (v == ancien.valeur || v == _lire(_texte.text.trim())) return;
    final String texte = v == null ? '' : widget.libelleHeure(v);
    _texte.value = TextEditingValue(
      text: texte,
      selection: TextSelection.collapsed(offset: texte.length),
    );
  }

  bool _illisible = false;
  final MenuController _menu = MenuController();

  bool get _aLaMinute => widget.pas != null;

  int? _lire(String texte) => _aLaMinute
      ? ChampHeure.lireMinutes(texte, pas: widget.pas!)
      : ChampHeure.lire(texte);

  /// Le texte a change : la valeur lue part a l'ecran, seulement si elle
  /// differe de celle qu'il connait (le menu reecrit le texte de la valeur
  /// choisie, qui ne change rien).
  void _lu() {
    final String texte = _texte.text.trim();
    final int? v = _lire(texte);
    // Au champ a la minute, une minute a moitie ecrite (« 21:3 ») n'est pas
    // encore une erreur : on attend le second chiffre.
    final bool enCours =
        _aLaMinute &&
        RegExp(r'^(?:\d{1,2}\s*(?:[:hH.]|\s)\s*\d|\d{3})$')
            .hasMatch(ChampHeure._ascii(texte));
    final bool illisible = texte.isNotEmpty && v == null && !enCours;
    if (illisible != _illisible) setState(() => _illisible = illisible);
    // Une valeur ecrite en entier (« 17 », « 09 », « 21:30 ») ferme la liste :
    // le bouton de la page reste a un toucher, et un toucher vise sur lui ne
    // tombe jamais sur une ligne du menu. Au champ a la minute, « 21: » (le
    // separateur ecrit) rouvre la liste sur les quarts de 21 h.
    final bool complete = _aLaMinute
        ? RegExp(r'^(?:\d{2}|\d{1,2}\s*(?:[:hH.]|\s)\s*\d{2}|\d{3,4})$')
              .hasMatch(ChampHeure._ascii(texte))
        : RegExp(r'\d{2}').hasMatch(texte);
    if (v != null && complete) _fermerApres();
    if (v != widget.valeur) widget.onChange(v);
  }

  /// Ferme la liste apres la frame : le menu se rouvre lui-meme a chaque
  /// frappe (`onChanged` du champ, appele apres ce rappel), une fermeture
  /// immediate ne tiendrait pas.
  void _fermerApres() {
    _aRouvrir = false;
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (mounted && _menu.isOpen) _menu.close();
    });
  }

  @override
  void dispose() {
    _quitterPage();
    _texte
      ..removeListener(_lu)
      ..dispose();
    super.dispose();
  }

  List<DropdownMenuEntry<int>> _entrees(Iterable<int> valeurs) =>
      <DropdownMenuEntry<int>>[
        for (final int v in valeurs)
          DropdownMenuEntry<int>(value: v, label: widget.libelleHeure(v)),
      ];

  @override
  Widget build(BuildContext context) {
    final int? pas = widget.pas;
    return DropdownMenu<int>(
      key: ChampHeure.champKey,
      controller: _texte,
      menuController: _menu,
      initialSelection: _initiale,
      requestFocusOnTap: true,
      enableFilter: true,
      keyboardType: TextInputType.datetime,
      expandedInsets: EdgeInsets.zero,
      // Cinq lignes visibles : la liste reste dans son menu, jamais sur la
      // page.
      menuHeight: AppTouchTarget.standard * 5,
      // L'exemple et la phrase d'erreur passent a la ligne plutot que d'etre
      // tronques.
      inputDecorationTheme: Theme.of(context).inputDecorationTheme
          .copyWith(helperMaxLines: 3, errorMaxLines: 8),
      label: Text(widget.libelle),
      helperText: widget.indice,
      errorText: _illisible ? widget.erreurIllisible : null,
      dropdownMenuEntries: pas == null
          ? _entrees(widget.heures)
          : _entrees(<int>[for (int m = 0; m < 1440; m += pas) m]),
      // Au champ a la minute, le menu se filtre sur les nombres lus, jamais
      // sur le texte des libelles (« 21 » garde 21:00 a 21:45, pas 02:15).
      filterCallback: pas == null
          ? null
          : (List<DropdownMenuEntry<int>> _, String texte) =>
                _entrees(ChampHeure.valeursPour(texte, pas: pas)),
      onSelected: (int? v) {
        if (v != null && v != widget.valeur) widget.onChange(v);
      },
    );
  }
}
