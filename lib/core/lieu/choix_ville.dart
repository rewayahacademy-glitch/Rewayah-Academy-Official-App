// HORLOGE-ET-LIEU, partie B (H5) : le choix de la ville, un seul composant.
//
// Utilise par la page `/ville` (tuteur, enseignant), par l'etape de ville de
// l'inscription et par la candidature. Un champ de recherche (les premieres
// lettres, avec ou sans accent), sous lui la liste, et avant toute frappe les
// plus grandes villes dont le fuseau a aujourd'hui le decalage de l'appareil :
// l'appareil ne donne jamais la position, seulement un decalage.
//
// Cinq etats : lecture (squelette), contenu, vide (ce qu'il faut essayer),
// erreur (ce qui manque et quoi faire), hors ligne (le bandeau de la page le
// dit, le bloc dit ce qui manque). Le credit GeoNames (CC BY 4.0) reste sous
// le champ, dans les deux langues.
//
// H20 (directeur, 18/12/2026 : « [un candidat] que je pense Gambien mais le
// systeme lit son pays "Costa-Rica" ») : quand la personne a declare le pays
// ou elle vit, les villes de ce pays viennent en tete, chaque ville ecrit son
// pays en toutes lettres, et une ville d'un autre pays (Liberia, au Costa
// Rica) n'est retenue qu'apres « Oui, c'est ma ville », sur une ligne sous le
// choix (jamais une boite au milieu de l'ecran) ; rien ne s'ecrit avant.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../i18n/pays_iso.dart';
import '../i18n/strings.g.dart';
import '../reseau/etat_sans_donnees.dart';
import '../reseau/service_reseau.dart';
import '../theme/app_mouvement.dart';
import '../theme/app_spacing.dart';
import '../widgets/action_principale.dart';
import '../widgets/champ_recherche.dart';
import '../widgets/choice_card_group.dart';
import '../widgets/etat_systeme.dart';
import '../widgets/skeleton.dart';
import 'lieu.dart';
import 'ville_pays.dart';

/// Le nom d'une ville dans la langue de l'interface : le nom arabe quand la
/// liste en donne un et que l'interface est en arabe.
String nomDeLaVille(Ville v) =>
    LocaleSettings.currentLocale == AppLocale.ar && v.nomAr != null
    ? v.nomAr!
    : v.nom;

/// « Region, Pays » : ce qui distingue deux villes du meme nom.
String detailDeLaVille(Ville v) {
  final String pays = nomDuPays(v.paysCode);
  final String? region = v.region;
  return region == null || region == v.nom ? pays : '$region, $pays';
}

/// H20 : les villes du pays declare [pays] d'abord ([duPays] dans l'ordre du
/// serveur, puis celles de [toutes] qui en sont), ensuite les autres, sans
/// doublon, [max] au plus. Sans pays declare, [toutes] telle quelle.
List<Ville> villesDuPaysDAbord(
  List<Ville> toutes,
  List<Ville> duPays,
  String? pays, {
  int max = 20,
}) {
  if (pays == null || pays.isEmpty) return toutes;
  final Set<int> vues = <int>{};
  final List<Ville> dedans = <Ville>[
    for (final Ville v in <Ville>[...duPays, ...toutes])
      if (v.paysCode == pays && vues.add(v.id)) v,
  ];
  final List<Ville> dehors = <Ville>[
    for (final Ville v in toutes)
      if (v.paysCode != pays && vues.add(v.id)) v,
  ];
  return <Ville>[...dedans, ...dehors].take(max).toList();
}

/// Le choix d'une ville.
class ChoixVille extends ConsumerStatefulWidget {
  /// Cree le choix.
  const ChoixVille({
    required this.onChoisie,
    this.initiale,
    this.onIndisponible,
    this.paysDeclare,
    this.onRetiree,
    super.key,
  });

  /// Appelee quand la personne choisit une ville (apres « Oui, c'est ma
  /// ville » quand elle n'est pas dans [paysDeclare]).
  final ValueChanged<Ville> onChoisie;

  /// H20 : le pays ou la personne a dit vivre (ISO 3166-1 alpha-2), ou `null`.
  final String? paysDeclare;

  /// H20 : appelee quand la personne touche une ville hors de [paysDeclare] :
  /// la ville d'avant n'est plus retenue tant qu'elle n'a pas repondu.
  final VoidCallback? onRetiree;

  /// La ville deja choisie, retenue d'emblee.
  final Ville? initiale;

  /// Appelee quand les fonctions du lieu ne sont pas installees sur le
  /// serveur : l'appelant montre alors son ancien chemin.
  final VoidCallback? onIndisponible;

  /// Cle du champ de recherche.
  static const Key cleChamp = ValueKey<String>('choix-ville-champ');

  /// Cle du texte de credit.
  static const Key cleCredit = ValueKey<String>('choix-ville-credit');

  /// H20 : la phrase qui demande de confirmer une ville hors du pays declare.
  static const Key cleConfirmation = ValueKey<String>(
    'choix-ville-confirmation',
  );

  /// H20 : « Oui, c'est ma ville ».
  static const Key cleOui = ValueKey<String>('choix-ville-oui');

  /// H20 : « Choisir une autre ville ».
  static const Key cleAutre = ValueKey<String>('choix-ville-autre');

  @override
  ConsumerState<ChoixVille> createState() => _EtatChoixVille();
}

class _EtatChoixVille extends ConsumerState<ChoixVille> {
  final TextEditingController _controleur = TextEditingController();
  Timer? _delai;
  int _requete = 0;
  bool _chargement = true;
  bool _erreur = false;
  List<Ville> _liste = const <Ville>[];
  bool _recherche = false;
  Ville? _choisie;
  final FocusNode _focusChamp = FocusNode();

  /// H20 : la ville touchee hors du pays declare, en attente de la reponse.
  Ville? _aConfirmer;

  /// H20 : les villes deja confirmees pendant ce choix (jamais redemande).
  final Set<int> _confirmees = <int>{};

  @override
  void initState() {
    super.initState();
    _choisie = widget.initiale;
    unawaited(_charger());
  }

  @override
  void didUpdateWidget(ChoixVille ancien) {
    super.didUpdateWidget(ancien);
    // Le pays declare arrive apres la premiere lecture : la liste se reordonne.
    if (ancien.paysDeclare != widget.paysDeclare) unawaited(_charger());
  }

  @override
  void dispose() {
    _delai?.cancel();
    _controleur.dispose();
    _focusChamp.dispose();
    super.dispose();
  }

  Future<void> _charger() async {
    final int cette = ++_requete;
    final String texte = _controleur.text.trim();
    final bool cherche = texte.length >= 2;
    final String? pays = widget.paysDeclare;
    setState(() {
      _chargement = true;
      _erreur = false;
      _recherche = cherche;
      _aConfirmer = null;
    });
    try {
      final PortLieu port = ref.read(portLieuProvider);
      final List<Ville> liste;
      if (cherche && pays != null && pays.isNotEmpty) {
        // H20 : les deux lectures partent ensemble ; le pays declare d'abord.
        final List<List<Ville>> lus = await Future.wait(<Future<List<Ville>>>[
          port.rechercher(texte),
          ref.read(portVillePaysProvider).rechercherDansLePays(texte, pays),
        ]);
        liste = villesDuPaysDAbord(lus[0], lus[1], pays);
      } else {
        liste = villesDuPaysDAbord(
          cherche
              ? await port.rechercher(texte)
              : await port.proposees(DateTime.now().timeZoneOffset.inMinutes),
          const <Ville>[],
          pays,
        );
      }
      if (!mounted || cette != _requete) return;
      setState(() {
        _liste = liste;
        _chargement = false;
      });
    } on LieuIndisponible {
      if (!mounted || cette != _requete) return;
      widget.onIndisponible?.call();
      setState(() {
        _erreur = true;
        _chargement = false;
      });
    } on Object {
      if (!mounted || cette != _requete) return;
      setState(() {
        _erreur = true;
        _chargement = false;
      });
    }
  }

  void _frappe(String _) {
    _delai?.cancel();
    _delai = Timer(AppMouvement.delaiFrappe, () => unawaited(_charger()));
  }

  void _choisir(ReponseChoix r) {
    if (r.valeurs.isEmpty) return;
    final int? id = int.tryParse(r.valeurs.first);
    final Ville? v = _liste.where((Ville x) => x.id == id).firstOrNull;
    if (v == null) return;
    // H20 : une ville hors du pays declare se confirme avant d'etre retenue ;
    // rien ne part d'ici avant la reponse.
    if (horsDuPaysDeclare(v, widget.paysDeclare) &&
        !_confirmees.contains(v.id)) {
      setState(() {
        _aConfirmer = v;
        _choisie = null;
      });
      widget.onRetiree?.call();
      return;
    }
    setState(() => _choisie = v);
    widget.onChoisie(v);
  }

  void _oui() {
    final Ville? v = _aConfirmer;
    if (v == null) return;
    setState(() {
      _confirmees.add(v.id);
      _aConfirmer = null;
      _choisie = v;
    });
    widget.onChoisie(v);
  }

  void _autre() {
    setState(() => _aConfirmer = null);
    _focusChamp.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final h = t.lieu;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        ChampRecherche(
          cleChamp: ChoixVille.cleChamp,
          controleur: _controleur,
          focusNode: _focusChamp,
          libelle: h.champ,
          aide: h.aide,
          onChange: _frappe,
        ),
        Padding(
          padding: const EdgeInsetsDirectional.only(top: AppSpacing.sm),
          child: Text(
            key: ChoixVille.cleCredit,
            h.credit,
            style: textes.bodySmall,
          ),
        ),
        Ecart.vLg,
        _contenu(context, textes),
      ],
    );
  }

  Widget _contenu(BuildContext context, TextTheme textes) {
    final h = t.lieu;
    if (_chargement) return const Skeleton.liste(lignes: 4);
    if (_erreur) {
      final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
      if (horsLigne) {
        return EtatSansDonnees(
          quoi: h.chargeEchec,
          onAction: () => unawaited(_charger()),
        );
      }
      return EtatSysteme(
        nature: NatureEtat.echecServeur,
        titre: h.chargeEchec,
        phrase: h.chargeEchecPhrase,
        libelleAction: t.commun.reessayer,
        onAction: () => unawaited(_charger()),
      );
    }
    if (_liste.isEmpty) {
      return Text(
        _recherche ? h.aucune(texte: _controleur.text.trim()) : h.aide,
        style: textes.bodyMedium,
      );
    }
    final Ville? enAttente = _aConfirmer;
    if (enAttente != null) return _confirmation(context, textes, enAttente);
    final Ville? retenue = _choisie;
    final bool retenueDansLaListe =
        retenue != null && _liste.any((Ville v) => v.id == retenue.id);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          _recherche ? h.resultats : h.propositions,
          style: textes.titleSmall,
        ),
        Ecart.vMd,
        ChoiceCardGroup(
          // Une autre liste, un autre groupe : la carte retenue se relit.
          key: ValueKey<String>(
            '${_recherche ? 'r' : 'p'}${_liste.map((Ville v) => v.id).join(',')}',
          ),
          autoriserSaisieLibre: false,
          // H12-TER : des cartes de meme largeur a toutes les tailles d'ecran
          // (jamais la grille bento, dont les tuiles sont inegales).
          compacte: true,
          valeurInitiale: retenueDansLaListe
              ? ReponseChoix(valeurs: <String>{'${retenue.id}'})
              : null,
          options: <OptionChoix>[
            for (final Ville v in _liste)
              OptionChoix(
                valeur: '${v.id}',
                libelle: nomDeLaVille(v),
                description: detailDeLaVille(v),
              ),
          ],
          onChange: _choisir,
        ),
      ],
    );
  }

  /// H20 : la liste repliee sur la ville touchee, la phrase dessous et les
  /// deux gestes, chacun avec son verbe.
  Widget _confirmation(BuildContext context, TextTheme textes, Ville v) {
    final h = t.lieu;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          _recherche ? h.resultats : h.propositions,
          style: textes.titleSmall,
        ),
        Ecart.vMd,
        ChoiceCardGroup(
          key: ValueKey<String>('confirmer-${v.id}'),
          autoriserSaisieLibre: false,
          compacte: true,
          valeurInitiale: ReponseChoix(valeurs: <String>{'${v.id}'}),
          options: <OptionChoix>[
            OptionChoix(
              valeur: '${v.id}',
              libelle: nomDeLaVille(v),
              description: detailDeLaVille(v),
            ),
          ],
          onChange: (ReponseChoix _) {},
        ),
        Ecart.vMd,
        Semantics(
          liveRegion: true,
          child: Text(
            key: ChoixVille.cleConfirmation,
            h.ecartConfirmation(
              ville: nomDeLaVille(v),
              paysVille: nomDuPays(v.paysCode),
              paysDeclare: nomDuPays(widget.paysDeclare ?? ''),
            ),
            style: textes.bodyMedium,
          ),
        ),
        Ecart.vLg,
        RangeeActions(
          children: <Widget>[
            ActionPrincipale(
              key: ChoixVille.cleAutre,
              libelle: h.ecartAutre,
              niveau: NiveauAction.tertiaire,
              pleineLargeur: false,
              onPress: _autre,
            ),
            ActionPrincipale(
              key: ChoixVille.cleOui,
              libelle: h.ecartOui,
              niveau: NiveauAction.secondaire,
              pleineLargeur: false,
              onPress: _oui,
            ),
          ],
        ),
      ],
    );
  }
}
