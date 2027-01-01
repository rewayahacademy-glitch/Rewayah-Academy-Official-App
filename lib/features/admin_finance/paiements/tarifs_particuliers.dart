// La direction saisit tout ici, eleve par eleve : la nature, le prix par mois
// hors taxes ou la reduction en % (prix special), le dernier mois couvert et la
// raison. L'ecran ne calcule rien : le serveur verifie, la facture du mois
// applique la remise (ligne « bourse » existante).
//
// Un prix special est la somme que l'eleve paie (directeur, 24/12/2026 : « $5,
// ça veut dire que l'application doit me faire payer $5 ») : la fiche s'ouvre
// sur « Prix par mois », meme pour un eleve sans aucune facture ; la reduction
// en % est un choix a part, sous son vrai nom.
//
// Deux gestes : accorder (depuis la fiche de paiement d'un eleve, ou la liste
// n'a pas de selecteur d'eleve en plus) et retirer (depuis la liste des remises
// actives, en tete de l'onglet). Le serveur n'accepte qu'une remise par eleve :
// quand il en a deja une, la fiche dit laquelle et ouvre son retrait, au lieu
// de laisser remplir ce qui sera refuse.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderOrFamily;

import '../../../core/capacites/port_tarifs_particuliers.dart';
import '../../../core/finance/format_montant.dart';
import '../../../core/finance/montant.dart';
import '../../../core/finance/tarifs_publics.dart';
import '../../../core/i18n/elision.dart';
import '../../../core/i18n/strings.g.dart';
import '../../../core/reseau/service_reseau.dart';
import '../../../core/tc_groupe/libelles_tc_groupe.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/action_principale.dart';
import '../../../core/widgets/app_bottom_sheet.dart';
import '../../../core/widgets/bandeau_attention.dart';
import '../../../core/widgets/carte_lignes.dart';
import '../../../core/widgets/champ_etiquete.dart';
import '../../../core/widgets/controle_segmente.dart';
import '../../../core/widgets/etat_systeme.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/selecteur_mois.dart';
import '../../../core/widgets/setting_row.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/status_pill.dart';
import '../reserve_delegation/composants_politique.dart' show BlocPolitique;
import 'paiements_page.dart' show mineurDepuisSaisie;

/// Les remises actives, rendues par la source.
final FutureProvider<List<TarifParticulier>> tarifsParticuliersProvider =
    FutureProvider<List<TarifParticulier>>(
      (Ref ref) => ref.watch(portTarifsParticuliersProvider).liste(),
      retry: (int _, Object _) => null,
      dependencies: <ProviderOrFamily>[portTarifsParticuliersProvider],
    );

/// La valeur d'une remise : « Accès offert jusqu'à fin janvier 2027 »,
/// « Moins 35 % jusqu'à fin janvier 2027 », « 40,00 $ par mois jusqu'à fin
/// janvier 2027 ».
String valeurTarif(TarifParticulier r) {
  final String mois = SelecteurMois.enMots(r.moisFin);
  final Montant? montant = r.montantMensuel;
  final int pourMille = r.pourMille ?? 0;
  if (montant != null) {
    return t.admin.finance.tarifs.valeurMontant(
      montant: formaterMontant(montant),
      mois: mois,
    );
  }
  return r.nature == NatureTarif.accesOffert || pourMille >= 1000
      ? t.admin.finance.tarifs.valeurOffert(mois: mois)
      : LibellesGroupe.insecable(
          t.admin.finance.tarifs.valeurPrix(
            pourcent: _pourcent(pourMille),
            mois: mois,
          ),
        );
}

String _pourcent(int pourMille) => pourMille % 10 == 0
    ? '${pourMille ~/ 10}'
    : '${pourMille ~/ 10},${pourMille % 10}';

/// Les mois qu'on peut choisir comme fin : le mois de [maintenant] et les
/// 23 suivants (premier jour de chaque mois).
List<DateTime> moisDeFin(DateTime maintenant) => <DateTime>[
  for (int i = 0; i < 24; i++) DateTime(maintenant.year, maintenant.month + i),
];

/// La reduction saisie, en pour mille, ou `null` si ce n'est pas un nombre
/// entier de 1 a 99.
int? pourMilleDepuisSaisie(String saisie) {
  final int? n = int.tryParse(saisie.trim().replaceAll('%', '').trim());
  if (n == null || n < 1 || n > 99) return null;
  return n * 10;
}

/// La liste des remises actives, en tete de l'onglet « Paiements ».
class BlocTarifsParticuliers extends ConsumerWidget {
  /// Cree le bloc.
  const BlocTarifsParticuliers({super.key});

  /// La cle de la phrase « aucune remise ».
  static const Key cleVide = ValueKey<String>('tarifs-vide');

  /// La cle de la ligne d'une remise.
  static Key cleLigne(String profilId) => ValueKey<String>('tarifs-$profilId');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final p = t.admin.finance.tarifs;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        SectionHeader(titre: p.titre),
        Ecart.vSm,
        Text(
          p.phrase,
          style: palette.inkMuted.applyTo(
            textes.bodyMedium ?? const TextStyle(),
          ),
        ),
        Ecart.vMd,
        BlocPolitique<List<TarifParticulier>>(
          fournisseur: tarifsParticuliersProvider,
          construire: (List<TarifParticulier> remises) {
            final List<TarifParticulier> particulieres = <TarifParticulier>[
              for (final TarifParticulier r in remises)
                if (r.nature != NatureTarif.bourse) r,
            ];
            if (particulieres.isEmpty) {
              return Text(
                p.vide,
                key: cleVide,
                style: palette.inkMuted.applyTo(
                  textes.bodyMedium ?? const TextStyle(),
                ),
              );
            }
            return CarteLignes(
              lignes: <Widget>[
                for (final TarifParticulier r in particulieres)
                  SettingRow(
                    key: cleLigne(r.profilId),
                    title: r.nom == null || r.nom!.isEmpty
                        ? r.prenom
                        : '${r.prenom} ${r.nom}',
                    description: r.motif,
                    value: valeurTarif(r),
                    lien: true,
                    onPress: () async {
                      final bool change = await ouvrirRetraitTarif(context, r);
                      if (change) ref.invalidate(tarifsParticuliersProvider);
                    },
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

/// Ouvre la fiche « Accès offert ou prix spécial » pour un eleve ; rend vrai si
/// la liste des remises est a relire. [devise] : celle des factures de l'eleve ;
/// nulle, celle de la politique de prix. [report] : « Reporter » est le meme
/// geste que l'acces offert, pose en un seul choix : le dernier mois sans
/// paiement, et une raison deja ecrite.
Future<bool> ouvrirTarifParticulier(
  BuildContext context, {
  required String profilId,
  required String prenom,
  required String? devise,
  bool report = false,
  NatureTarif? nature,
}) async {
  final ProviderContainer portee = ProviderScope.containerOf(
    context,
    listen: false,
  );
  // La fiche dit la remise que l'eleve a deja : elle se relit a l'ouverture.
  portee.invalidate(tarifsParticuliersProvider);
  final Object? issue = await AppBottomSheet.ouvrir<Object>(
    context,
    titre: report
        ? t.admin.finance.tarifs.reporterTitre(dePrenom: deDevant(prenom))
        : t.admin.finance.tarifs.feuilleTitre(prenom: prenom),
    constructeur: (BuildContext _) => UncontrolledProviderScope(
      container: portee,
      child: FeuilleTarifParticulier(
        profilId: profilId,
        prenom: prenom,
        devise: devise,
        report: report,
        natureInitiale: nature,
      ),
    ),
  );
  // « Retirer » : la fiche se ferme, celle du retrait s'ouvre. Fermee par la
  // croix ou a cote (nul), elle a pu accorder : la liste se relit aussi.
  final bool change = issue is TarifParticulier
      ? context.mounted && await ouvrirRetraitTarif(context, issue)
      : issue != false;
  if (change) portee.invalidate(tarifsParticuliersProvider);
  return change;
}

/// Ouvre la fiche de retrait d'une remise ; rend vrai si la liste des remises
/// est a relire (retiree, reponse non recue, ou fermee par la croix).
Future<bool> ouvrirRetraitTarif(
  BuildContext context,
  TarifParticulier r,
) async {
  final ProviderContainer portee = ProviderScope.containerOf(
    context,
    listen: false,
  );
  // Une page de paiement a pu s'ouvrir depuis : la liste se relit juste avant.
  portee.invalidate(tarifsParticuliersProvider);
  final bool? change = await AppBottomSheet.ouvrir<bool>(
    context,
    titre: t.admin.finance.tarifs.retirerTitre(prenom: r.prenom),
    constructeur: (BuildContext _) => UncontrolledProviderScope(
      container: portee,
      child: FeuilleTarifParticulier(
        profilId: r.profilId,
        prenom: r.prenom,
        retrait: r,
      ),
    ),
  );
  return change ?? true;
}

enum _Phase { saisie, envoi, faite, refusee, inconnue }

/// Comment se dit un prix special.
enum FormePrix {
  /// La somme que l'eleve paie chaque mois, hors taxes : le choix d'office.
  montant,

  /// Une reduction en pourcentage du prix normal.
  pourcentage,
}

/// La fiche : accorder (sans [retrait]) ou retirer (avec [retrait]).
class FeuilleTarifParticulier extends ConsumerStatefulWidget {
  /// Cree la fiche.
  const FeuilleTarifParticulier({
    required this.profilId,
    required this.prenom,
    this.devise,
    this.retrait,
    this.report = false,
    this.natureInitiale,
    super.key,
  });

  /// Vrai pour « Reporter » : un acces offert, sans choix de nature, avec une
  /// raison deja ecrite.
  final bool report;

  /// La nature proposee d'abord (acces offert par defaut) ; la fiche de
  /// l'eleve ouvre « Prix special » ou « Exonerer » directement.
  final NatureTarif? natureInitiale;

  /// L'eleve.
  final String profilId;

  /// Son prenom.
  final String prenom;

  /// La devise des factures de l'eleve ; nulle (aucune facture encore) : celle
  /// de la politique de prix, que l'application lit deja.
  final String? devise;

  /// La remise a retirer ; nulle : la fiche accorde.
  final TarifParticulier? retrait;

  /// La cle du champ du prix par mois.
  static const Key cleMontant = ValueKey<String>('tarif-montant');

  /// La cle du champ de la reduction.
  static const Key cleReduction = ValueKey<String>('tarif-reduction');

  /// La cle du champ de la raison.
  static const Key cleRaison = ValueKey<String>('tarif-raison');

  /// La cle de la phrase qui dit ce que l'eleve paiera.
  static const Key cleApercu = ValueKey<String>('tarif-apercu');

  /// La cle de la phrase qui dit que l'ancien prix est garde ce mois.
  static const Key clePrixGarde = ValueKey<String>('tarif-prix-garde');

  /// La cle du bouton qui ouvre le retrait de la remise deja active.
  static const Key cleRetirer = ValueKey<String>('tarif-retirer');

  /// La cle du bouton qui envoie.
  static const Key cleEnvoyer = ValueKey<String>('tarif-envoyer');

  @override
  ConsumerState<FeuilleTarifParticulier> createState() =>
      _FeuilleTarifParticulierState();
}

class _FeuilleTarifParticulierState
    extends ConsumerState<FeuilleTarifParticulier> {
  final TextEditingController _reduction = TextEditingController();
  final TextEditingController _montant = TextEditingController();
  FormePrix _forme = FormePrix.montant;
  String? _erreurMontant;
  final TextEditingController _raison = TextEditingController();
  late final List<DateTime> _mois = moisDeFin(DateTime.now());
  late NatureTarif _nature = widget.report
      ? NatureTarif.accesOffert
      : widget.natureInitiale ?? NatureTarif.accesOffert;
  late DateTime _moisFin = widget.report ? _mois[0] : _mois[2];
  _Phase _phase = _Phase.saisie;
  String? _erreurReduction;
  String? _erreurRaison;
  MotifRefusTarif? _refus;
  final GlobalKey _cleIssue = GlobalKey();

  /// La remise accordee : celle que le serveur dit avoir enregistree, sinon
  /// celle qu'il vient d'accepter.
  TarifParticulier? _accordee;

  bool get _retrait => widget.retrait != null;

  /// La remise que l'eleve a deja, meme finie, tant qu'elle n'est pas retiree :
  /// le serveur refuserait la suivante. Nulle quand la liste ne la dit pas ou
  /// ne se lit pas : le serveur reste juge.
  TarifParticulier? _dejaActive() {
    if (_retrait) return null;
    final List<TarifParticulier>? remises = ref
        .watch(tarifsParticuliersProvider)
        .value;
    final bool aDire =
        _phase == _Phase.saisie ||
        (_phase == _Phase.refusee && _refus == MotifRefusTarif.dejaActive);
    if (!aDire) return null;
    for (final TarifParticulier r in remises ?? const <TarifParticulier>[]) {
      if (r.profilId == widget.profilId) return r;
    }
    return null;
  }

  /// Au retrait : ce que la famille garde de l'ancien prix, lu dans la liste
  /// qui vient d'etre relue. Nulle : rien n'est garde, la liste ne le dit pas,
  /// ou elle n'est pas (encore) lue.
  String? _phrasePrixGarde() {
    if (!_retrait) return null;
    final AsyncValue<List<TarifParticulier>> remises = ref.watch(
      tarifsParticuliersProvider,
    );
    if (remises.isLoading || remises.hasError) return null;
    final p = t.admin.finance.tarifs;
    for (final TarifParticulier r
        in remises.value ?? const <TarifParticulier>[]) {
      if (r.profilId != widget.profilId) continue;
      return switch (r.prixGarde) {
        null => null,
        PrixGarde(pageOuverte: true, premierMois: false) => p.gardePage,
        PrixGarde(pageOuverte: true) => p.gardePagePremierMois,
        PrixGarde(premierMois: false) => p.gardePaye,
        PrixGarde() => p.gardePayePremierMois,
      };
    }
    return null;
  }

  /// Un prix trop bas se corrige dans la fiche : rien de ce qui est rempli ne
  /// se perd, et l'acces offert reste a un geste.
  bool get _aCorriger =>
      _phase == _Phase.refusee && _refus == MotifRefusTarif.montantTropBas;

  /// Vrai quand la fiche demande le prix du mois.
  bool get _enMontant =>
      !_retrait &&
      _nature == NatureTarif.prixSpecial &&
      _forme == FormePrix.montant;

  /// La devise du prix du mois : celle des factures de l'eleve, sinon celle de
  /// la politique de prix. Nulle tant qu'elle n'est pas lue, et rien ne part
  /// alors : jamais une devise ecrite ici.
  String? _deviseDe(AsyncValue<PrixPublics?>? politique) =>
      widget.devise ?? politique?.value?.enfant.devise;

  @override
  void initState() {
    super.initState();
    if (widget.report) {
      _raison.text = t.admin.finance.tarifs.reporterRaison;
    }
  }

  @override
  void dispose() {
    _reduction.dispose();
    _montant.dispose();
    _raison.dispose();
    super.dispose();
  }

  Future<void> _envoyer() async {
    if (_phase == _Phase.envoi) return;
    final p = t.admin.finance.tarifs;
    final String raison = _raison.text.trim();
    final bool prix = !_retrait && _nature == NatureTarif.prixSpecial;
    final bool enMontant = _enMontant;
    final String? devise = enMontant
        ? _deviseDe(
            widget.devise == null ? ref.read(prixPublicsProvider) : null,
          )
        : null;
    if (enMontant && devise == null) return;
    final int? pourMille = prix && !enMontant
        ? pourMilleDepuisSaisie(_reduction.text)
        : null;
    final int? mineur = devise == null
        ? null
        : mineurDepuisSaisie(_montant.text, devise);
    setState(() {
      _erreurRaison = raison.isEmpty ? p.erreurRaison : null;
      _erreurReduction = prix && !enMontant && pourMille == null
          ? p.erreurReduction
          : null;
      _erreurMontant = enMontant && mineur == null ? p.erreurMontant : null;
    });
    if (_erreurRaison != null ||
        _erreurReduction != null ||
        _erreurMontant != null) {
      return;
    }
    setState(() => _phase = _Phase.envoi);
    final PortTarifsParticuliers port = ref.read(
      portTarifsParticuliersProvider,
    );
    try {
      if (_retrait) {
        await port.retirer(profilId: widget.profilId, motif: raison);
      } else {
        final Montant? montant = mineur == null || devise == null
            ? null
            : Montant(mineur, devise);
        final TarifParticulier? enregistree = await port.accorder(
          profilId: widget.profilId,
          nature: _nature,
          moisFin: _moisFin,
          motif: raison,
          pourMille: pourMille,
          montant: montant,
        );
        _accordee =
            enregistree ??
            TarifParticulier(
              profilId: widget.profilId,
              prenom: widget.prenom,
              nature: _nature,
              moisFin: _moisFin,
              motif: raison,
              pourMille: pourMille,
              montantMensuel: montant,
            );
      }
      if (!mounted) return;
      setState(() => _phase = _Phase.faite);
    } on RefusTarif catch (refus) {
      if (!mounted) return;
      if (refus.motif == MotifRefusTarif.dejaActive) {
        ref.invalidate(tarifsParticuliersProvider);
      }
      setState(() {
        _refus = refus.motif;
        _phase = _Phase.refusee;
      });
      // La phrase est au-dessus de ce qui est rempli : la montrer tout de suite.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final BuildContext? issue = _cleIssue.currentContext;
        if (issue != null) unawaited(Scrollable.ensureVisible(issue));
      });
    } on Object {
      if (!mounted) return;
      setState(() => _phase = _Phase.inconnue);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = t.admin.finance.tarifs;
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final TarifParticulier? deja = _dejaActive();
    final String? garde = _phrasePrixGarde();
    final bool saisie =
        deja == null &&
        (_phase == _Phase.saisie || _phase == _Phase.envoi || _aCorriger);
    final TarifParticulier? r = widget.retrait;
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    // Lue seulement quand l'eleve n'a aucune facture qui dise la devise.
    final AsyncValue<PrixPublics?>? politique =
        _enMontant && widget.devise == null
        ? ref.watch(prixPublicsProvider)
        : null;
    final String? devise = _deviseDe(politique);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (_aCorriger) ...<Widget>[
          KeyedSubtree(key: _cleIssue, child: _issue(garde).single),
          Ecart.vLg,
        ],
        if (saisie && r != null) ...<Widget>[
          Text(valeurTarif(r), style: textes.titleMedium ?? const TextStyle()),
          Ecart.vSm,
          Text(
            p.retirerPhrase(dePrenom: deDevant(widget.prenom)),
            style: palette.inkMuted.applyTo(
              textes.bodyMedium ?? const TextStyle(),
            ),
          ),
          if (garde != null) ...<Widget>[
            Ecart.vSm,
            Text(
              garde,
              key: FeuilleTarifParticulier.clePrixGarde,
              style: textes.bodyMedium ?? const TextStyle(),
            ),
          ],
          Ecart.vLg,
        ],
        if (saisie && r == null && widget.report) ...<Widget>[
          Text(
            p.reporterPhrase,
            style: palette.inkMuted.applyTo(
              textes.bodyMedium ?? const TextStyle(),
            ),
          ),
          Ecart.vLg,
          Text(p.reporterMois, style: textes.titleSmall ?? const TextStyle()),
          Ecart.vSm,
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: SelecteurMois(
              mois: _mois,
              choisi: _moisFin,
              onChoix: (DateTime m) => setState(() => _moisFin = m),
            ),
          ),
          Ecart.vLg,
        ],
        if (saisie && r == null && !widget.report) ...<Widget>[
          ControleSegmente<NatureTarif>(
            segments: <Segment<NatureTarif>>[
              Segment<NatureTarif>(
                valeur: NatureTarif.accesOffert,
                libelle: p.choixOffert,
              ),
              Segment<NatureTarif>(
                valeur: NatureTarif.prixSpecial,
                libelle: p.choixPrix,
              ),
            ],
            valeur: _nature,
            onChange: (NatureTarif n) => setState(() => _nature = n),
          ),
          Ecart.vLg,
          if (_nature == NatureTarif.accesOffert)
            Text(
              p.offertAide(prenom: widget.prenom),
              style: palette.inkMuted.applyTo(
                textes.bodyMedium ?? const TextStyle(),
              ),
            )
          else ...<Widget>[
            ControleSegmente<FormePrix>(
              segments: <Segment<FormePrix>>[
                Segment<FormePrix>(
                  valeur: FormePrix.montant,
                  libelle: p.choixMontant,
                ),
                Segment<FormePrix>(
                  valeur: FormePrix.pourcentage,
                  libelle: p.choixPourcentage,
                ),
              ],
              valeur: _forme,
              onChange: (FormePrix f) => setState(() => _forme = f),
            ),
            Ecart.vLg,
            if (_enMontant)
              _prixDuMois(
                devise,
                enLecture: politique?.isLoading ?? false,
                horsLigne: horsLigne,
              )
            else
              ChampEtiquete(
                key: FeuilleTarifParticulier.cleReduction,
                libelle: p.reduction,
                controller: _reduction,
                keyboardType: TextInputType.number,
                obligatoire: true,
                aide: _erreurReduction ?? p.reductionAide,
              ),
          ],
          Ecart.vLg,
          Text(p.moisFin, style: textes.titleSmall ?? const TextStyle()),
          Ecart.vSm,
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: SelecteurMois(
              mois: _mois,
              choisi: _moisFin,
              onChoix: (DateTime m) => setState(() => _moisFin = m),
            ),
          ),
          Ecart.vLg,
        ],
        if (saisie) ...<Widget>[
          ChampEtiquete(
            key: FeuilleTarifParticulier.cleRaison,
            libelle: p.raison,
            controller: _raison,
            obligatoire: true,
            aide: _erreurRaison ?? p.raisonAide,
          ),
          Ecart.vLg,
          _apercu(devise),
        ],
        if (!_aCorriger) ..._issue(garde),
        if (deja != null) ...<Widget>[
          if (_phase == _Phase.refusee) Ecart.vLg,
          Text(
            valeurTarif(deja),
            style: textes.titleMedium ?? const TextStyle(),
          ),
          // Apres un refus, le bandeau vient de le dire.
          if (_phase == _Phase.saisie) ...<Widget>[
            Ecart.vSm,
            Text(
              p.dejaPhrase(prenom: widget.prenom),
              style: palette.inkMuted.applyTo(
                textes.bodyMedium ?? const TextStyle(),
              ),
            ),
          ],
        ],
        Ecart.vXl,
        // Sans devise lue, le prix du mois ne peut pas partir : pas de bouton.
        _actions(
          context,
          horsLigne: horsLigne,
          pret: !_enMontant || devise != null,
          deja: deja,
        ),
      ],
    );
  }

  /// Le champ du prix du mois, dans la devise lue. Tant qu'elle se lit, son
  /// squelette ; illisible, la fiche le dit et propose de relire.
  Widget _prixDuMois(
    String? devise, {
    required bool enLecture,
    required bool horsLigne,
  }) {
    final p = t.admin.finance.tarifs;
    if (devise != null) {
      return ChampEtiquete(
        key: FeuilleTarifParticulier.cleMontant,
        libelle: p.montant(devise: devise),
        controller: _montant,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        obligatoire: true,
        aide: _erreurMontant ?? p.montantAide,
      );
    }
    if (enLecture) {
      return const Skeleton(hauteur: AppPage.hauteurBouton);
    }
    return EtatSysteme(
      nature: NatureEtat.echecServeur,
      titre: p.deviseTitre,
      phrase: p.devisePhrase,
      onAction: horsLigne ? null : () => ref.invalidate(prixPublicsProvider),
    );
  }

  /// Ce que l'eleve paiera, dit juste au-dessus de « Accorder » : la somme
  /// saisie, ou la part du prix normal qui reste. Son prix normal n'est pas lu
  /// ici (l'age, un cours individuel le changent) : une reduction se dit en
  /// mots, jamais en montant calcule par l'ecran. Rien tant que la saisie ne
  /// peut pas partir.
  String? _phraseApercu(String? devise) {
    if (_retrait || _nature != NatureTarif.prixSpecial) return null;
    final p = t.admin.finance.tarifs;
    final String mois = SelecteurMois.enMots(_moisFin);
    if (_enMontant) {
      final int? mineur = devise == null
          ? null
          : mineurDepuisSaisie(_montant.text, devise);
      return mineur == null || devise == null
          ? null
          : p.apercuMontant(
              prenom: widget.prenom,
              montant: formaterMontant(Montant(mineur, devise)),
              mois: mois,
            );
    }
    final int? pourMille = pourMilleDepuisSaisie(_reduction.text);
    return pourMille == null
        ? null
        : p.apercuReduction(
            prenom: widget.prenom,
            reste: _pourcent(1000 - pourMille),
            mois: mois,
          );
  }

  Widget _apercu(String? devise) => ListenableBuilder(
    listenable: Listenable.merge(<Listenable>[_montant, _reduction]),
    builder: (BuildContext context, Widget? _) {
      final String? phrase = _phraseApercu(devise);
      if (phrase == null) return const SizedBox.shrink();
      final TextTheme textes = Theme.of(context).textTheme;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            phrase,
            key: FeuilleTarifParticulier.cleApercu,
            style: textes.titleSmall ?? const TextStyle(),
          ),
          Ecart.vXs,
          // Le premier mois se paie au prorata des seances : le dire, sans
          // promettre un montant.
          Text(
            t.admin.finance.tarifs.apercuEntree,
            style: AppPalette.of(context).inkMuted
                .applyTo(textes.bodyMedium ?? const TextStyle()),
          ),
        ],
      );
    },
  );

  List<Widget> _issue(String? garde) {
    final p = t.admin.finance.tarifs;
    switch (_phase) {
      case _Phase.faite:
        final TarifParticulier? accordee = _accordee;
        return <Widget>[
          BandeauAttention(
            titre: accordee == null ? p.retireTitre : p.faitTitre,
            message: accordee == null
                ? <String>[
                    p.retirerPhrase(dePrenom: deDevant(widget.prenom)),
                    ?garde,
                  ].join(' ')
                : p.faitPhrase(valeur: valeurTarif(accordee)),
            ton: TonEtat.succes,
          ),
        ];
      case _Phase.refusee:
        return <Widget>[
          BandeauAttention(
            titre: p.refusTitre,
            message: switch (_refus) {
              MotifRefusTarif.droits => p.refusDroits,
              MotifRefusTarif.dejaActive => p.refusDejaActive(
                prenom: widget.prenom,
              ),
              MotifRefusTarif.montantTropHaut => p.refusMontant(
                dePrenom: deDevant(widget.prenom),
              ),
              MotifRefusTarif.montantTropBas => p.refusTropBas,
              _ => p.refusInvalide,
            },
            ton: TonEtat.alerte,
          ),
        ];
      case _Phase.inconnue:
        return <Widget>[
          BandeauAttention(
            titre: p.inconnuTitre,
            message: p.inconnuPhrase,
            ton: TonEtat.alerte,
          ),
        ];
      case _Phase.saisie:
      case _Phase.envoi:
        return const <Widget>[];
    }
  }

  Widget _actions(
    BuildContext context, {
    required bool horsLigne,
    required bool pret,
    required TarifParticulier? deja,
  }) {
    final p = t.admin.finance.tarifs;
    final pai = t.admin.finance.pai;
    final bool envoi = _phase == _Phase.envoi;
    final bool fini = _phase == _Phase.faite;
    final bool saisie =
        deja == null && (_phase == _Phase.saisie || envoi || _aCorriger);
    // Ce que la fiche rend en se fermant : la liste des remises a change, ou
    // personne ne sait si elle a change.
    final bool aRelire =
        fini ||
        _phase == _Phase.inconnue ||
        _refus == MotifRefusTarif.dejaActive;
    final List<Widget> boutons = <Widget>[
      ActionPrincipale(
        libelle: saisie ? pai.annuler : pai.fermer,
        niveau: NiveauAction.tertiaire,
        onPress: envoi ? null : () => Navigator.of(context).pop(aRelire),
      ),
      // Une seule action pleine : ouvrir le retrait de la remise deja active,
      // ou envoyer ce qui est rempli.
      if (!horsLigne && (deja != null || (saisie && pret)))
        ActionPrincipale(
          key: deja != null
              ? FeuilleTarifParticulier.cleRetirer
              : FeuilleTarifParticulier.cleEnvoyer,
          libelle: deja != null || _retrait ? p.retirer : p.enregistrer,
          enCours: envoi,
          onPress: deja == null
              ? _envoyer
              : () => Navigator.of(context).pop(deja),
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (horsLigne && !fini) ...<Widget>[
          Text(
            pai.horsLigne,
            style: AppPalette.of(context).inkMuted.applyTo(
              Theme.of(context).textTheme.bodyMedium ?? const TextStyle(),
            ),
          ),
          Ecart.vMd,
        ],
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          alignment: WrapAlignment.end,
          children: boutons,
        ),
      ],
    );
  }
}
