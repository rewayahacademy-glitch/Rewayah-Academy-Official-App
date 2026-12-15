// WHATSAPP-FAMILLE (directeur, 23/11/2026) puis LOT 5A (14/12/2026, lignes 41
// et 42 de l'inventaire) : LE composant WhatsApp de la direction. Il est le
// seul : la feuille d'une demande d'admission, le dossier d'un eleve, la page
// d'une famille, la page d'une demande de creneau et le panneau des
// inscriptions le posent tel quel ; aucun ecran ne recompose une ligne
// WhatsApp a cote.
//
// Il montre le numero (« Ouvrir WhatsApp » par `ouvreurWhatsappProvider` :
// l'application sur Android, `https://wa.me/<numero sans +>` ailleurs), ce qui est ecrit sur l'objet (qui l'a demande, ajoute ou donne, et
// quand) et les deux gestes, « Demander le numero » et « Ajouter le numero »
// (ou « Corriger le numero »), seulement quand le serveur dit qu'ils peuvent
// aboutir. Sinon, une phrase vraie dit pourquoi (pas de demande d'admission,
// pas encore de compte famille). Un numero enregistre dont la longueur ne
// correspond pas a son pays le dit sous le numero (NUMERO-LONGUEUR-PAYS,
// 15/12/2026), « Corriger le numero » reste a sa place. Regarder n'ecrit
// rien : la lecture est tracee cote serveur, aucun geste ne part a
// l'ouverture. Etats : lecture en cours, numero, aucun numero, lecture
// impossible (avec « Reessayer »), masque (rien), hors ligne (aucun geste
// propose).
//
// WHATSAPP-LISTES (15/12/2026, plan WHATSAPP-LIENS partie 2) : la meme
// lecture sert l'entree « Ecrire sur WhatsApp » des menus de ligne (Eleves,
// Eleves filtres « Paiement en retard », membres d'une classe, demandes de
// creneau) : `whatsappDansLesListes`, `entreeEcrireWhatsapp`,
// `ecrireSurWhatsapp`. Le numero n'est jamais montre dans une ligne ; il est
// lu au toucher seulement, comme `BoutonWhatsappDossier`.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;
import 'package:uuid/uuid.dart';

import '../../core/admin/whatsapp_direction.dart';
import '../../core/fraicheur/avis_ephemere.dart';
import '../../core/gestion_eleves/capacites_direction.dart';
import '../../core/gestion_eleves/reponse_geste.dart';
import '../../core/i18n/dates_appareil.dart';
import '../../core/i18n/indicatifs_telephoniques.dart';
import '../../core/i18n/isolat_bidi.dart' show isolerSens;
import '../../core/i18n/pays_du_fuseau.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';

import '../../core/widgets/action_principale.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/ligne_cle_valeur.dart';
import '../../core/widgets/menu_actions.dart';
import '../admin_personnes/dossier/feuille_confirmation.dart';
import '../inscription/etapes/champ_whatsapp.dart';

/// La phrase ecrite sur l'objet : qui a donne, ajoute ou demande le numero,
/// et quand ; `null` s'il n'y a rien a dire.
String? phraseWhatsapp(FicheWhatsapp f) {
  final r = t.whatsapp;
  String quand(FaitWhatsapp x) => x.le == null ? '' : dateHeureDuGeste(x.le!);
  if (f.numero != null) {
    final FaitWhatsapp? a = f.ajout;
    if (a == null) return null;
    if (f.ajoutParLaFamille) return r.donneParFamille(le: quand(a));
    return r.ajoutePar(par: isolerSens(a.par), le: quand(a));
  }
  final FaitWhatsapp? d = f.demande;
  if (d == null) return null;
  final String phrase = d.par.isEmpty
      ? r.demandeParInconnu(le: quand(d))
      : r.demandePar(par: isolerSens(d.par), le: quand(d));
  return f.demandeAujourdhui ? '$phrase ${r.redemanderDemain}' : phrase;
}

/// NUMERO-LONGUEUR-PAYS (directeur, 15/12/2026) : la phrase d'un numero
/// enregistre dont la longueur ne correspond pas a son pays (« +221 » suivi
/// de 10 chiffres : le Senegal en a 9) ; `null` quand il est conforme
/// ou que son indicatif n'est pas dans la table.
String? phraseLongueurWhatsapp(String numero) {
  final refus = longueurEnregistreeRefusee(numero);
  if (refus == null) return null;
  final String pays = isolerSens(paysDeLIndicatif(refus.indicatif));
  final LongueurNationale a = refus.attendue;
  return a.min == a.max
      ? t.whatsapp.longueurACorriger(pays: pays, attendu: a.min)
      : t.whatsapp.longueurACorrigerPlage(pays: pays, min: a.min, max: a.max);
}

/// La phrase qui dit pourquoi aucun geste ne peut aboutir.
String phraseRaisonWhatsapp(RaisonWhatsapp r) => switch (r) {
  RaisonWhatsapp.sansDemandeAdmission => t.whatsapp.raisonSansDemande,
  RaisonWhatsapp.sansFamille => t.whatsapp.raisonSansFamille,
};

/// Le composant WhatsApp unique de la direction.
class LigneWhatsappDirection extends ConsumerStatefulWidget {
  /// Cree la ligne pour [cible].
  const LigneWhatsappDirection({
    required this.cible,
    this.retrait = true,
    this.siMasque,
    super.key,
  });

  /// La demande ou le profil dont on lit le numero.
  final CibleWhatsapp cible;

  /// Vrai dans une carte a lignes fines (le retrait des autres lignes) ;
  /// faux dans une carte qui a deja sa marge.
  final bool retrait;

  /// Ce qui s'affiche quand le serveur masque le numero a la personne
  /// connectee (ses droits) ; rien par defaut.
  final Widget? siMasque;

  /// La cle de la ligne (tests).
  static const Key cleLigne = ValueKey<String>('whatsapp-direction');

  /// La cle du lien « Ouvrir WhatsApp » (tests).
  static const Key cleOuvrir = ValueKey<String>('whatsapp-direction-ouvrir');

  /// « Demander le numero » (tests).
  static const Key cleDemander = ValueKey<String>(
    'whatsapp-direction-demander',
  );

  /// « Ajouter le numero » ou « Corriger le numero » (tests).
  static const Key cleAjouter = ValueKey<String>('whatsapp-direction-ajouter');

  /// La phrase ecrite sur l'objet (tests).
  static const Key clePhrase = ValueKey<String>('whatsapp-direction-phrase');

  /// La phrase d'un numero dont la longueur ne correspond pas a son pays
  /// (tests).
  static const Key cleLongueur = ValueKey<String>(
    'whatsapp-direction-longueur',
  );

  /// La phrase qui dit pourquoi aucun geste n'est propose (tests).
  static const Key cleRaison = ValueKey<String>('whatsapp-direction-raison');

  /// « Reessayer » apres une lecture impossible (tests).
  static const Key cleReessayer = ValueKey<String>(
    'whatsapp-direction-reessayer',
  );

  @override
  ConsumerState<LigneWhatsappDirection> createState() => _EtatLigne();
}

class _EtatLigne extends ConsumerState<LigneWhatsappDirection> {
  /// Une cle par intention : gardee apres un echec (le renvoi ne fait pas
  /// deux demandes), renouvelee apres une reponse.
  String _cleDemande = const Uuid().v4();
  bool _demandeEnCours = false;

  void _relire() => ref.invalidate(whatsappDirectionProvider(widget.cible));

  Future<void> _demander(String candidature) async {
    final PortWhatsappDirection? port = ref.read(portWhatsappDirectionProvider);
    if (port == null || _demandeEnCours) return;
    final AvisEphemereControleur avis = ref.read(avisEphemereProvider.notifier);
    setState(() => _demandeEnCours = true);
    try {
      final ReponseGeste r = await port.demander(candidature, cle: _cleDemande);
      _cleDemande = const Uuid().v4();
      // Le serveur rend le compte des tuteurs prevenus : jamais un envoi
      // pretendu quand personne n'a pu l'etre.
      final Object? n = r.donnees['notifies'];
      avis.reussite(
        n is num && n <= 0
            ? t.whatsapp.demandeSansNotification
            : t.whatsapp.demandeFaite,
      );
    } on GesteRefuse catch (e) {
      _cleDemande = const Uuid().v4();
      // Deja demande aujourd'hui : une information, pas un echec.
      if (e.code == 'deja_demande_aujourdhui') {
        avis.dire(messageDeRefus(e));
      } else {
        avis.echec(messageDeRefus(e));
      }
    } on Object catch (e) {
      avis.echec(messageDeRefus(e));
    } finally {
      _relire();
      if (mounted) setState(() => _demandeEnCours = false);
    }
  }

  Future<void> _ajouter(String candidature, {required bool corriger}) async {
    final PortWhatsappDirection? port = ref.read(portWhatsappDirectionProvider);
    if (port == null) return;
    final r = t.whatsapp;
    String? numero;
    String? refus;
    final bool? fait = await FeuilleConfirmation.ouvrir(
      context,
      titre: corriger ? r.corrigerTitre : r.ajoutTitre,
      phrase: r.ajoutPhrase,
      libelleAction: r.ajoutAction,
      fait: r.ajoutFait,
      details: <Widget>[
        ChampWhatsapp(
          paysInitial: paysPourIndicatif(),
          onChanged: (String? n) => numero = n,
          onRefus: (String? p) => refus = p,
        ),
      ],
      onConfirmer: (String motif, String cle) async {
        final String? n = numero;
        if (n == null) {
          // NUMERO-LONGUEUR-PAYS : la phrase du champ (longueur hors du
          // pays, chiffres comptes) quand il en a une.
          final String? p = refus;
          if (p != null) throw RefusLocal(p);
          throw const GesteRefuse('numero_illisible');
        }
        await port.ajouter(candidature, n, motif: motif, cle: cle);
      },
    );
    _relire();
    if (fait ?? false) {
      ref.read(avisEphemereProvider.notifier).reussite(r.ajoutFait);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = t.whatsapp;
    final AsyncValue<FicheWhatsapp> lecture = ref.watch(
      whatsappDirectionProvider(widget.cible),
    );
    final FicheWhatsapp? fiche = lecture.value;
    if (fiche != null && fiche.masque) {
      return widget.siMasque ?? const SizedBox.shrink();
    }
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    final String? numero = fiche?.numero;
    final String valeur = numero != null
        ? isolerSens(numero)
        : lecture.hasError
        ? r.illisible
        : fiche == null
        ? t.commun.chargement
        : r.absent;
    final TextTheme textes = Theme.of(context).textTheme;
    final TextStyle muet = AppPalette.of(context).inkMuted
        .applyTo(textes.bodySmall ?? const TextStyle());
    final String? phrase = fiche == null ? null : phraseWhatsapp(fiche);
    final String? longueur = numero == null
        ? null
        : phraseLongueurWhatsapp(numero);
    final RaisonWhatsapp? raison = fiche?.raison;
    final String? candidature = fiche?.candidatureId;
    final bool gestes = !horsLigne && candidature != null && raison == null;
    final bool demander = gestes && fiche!.peutDemander;
    final bool ajouter = gestes && fiche!.peutAjouter;
    return Padding(
      key: LigneWhatsappDirection.cleLigne,
      padding: EdgeInsets.symmetric(
        horizontal: widget.retrait ? AppSpacing.lg : 0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          LigneCleValeur(cle: r.direction, valeur: valeur, chiffres: true),
          if (numero != null)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: LienFleche(
                key: LigneWhatsappDirection.cleOuvrir,
                libelle: r.ouvrir,
                onPress: () => ref.read(ouvreurWhatsappProvider)(numero),
              ),
            ),
          if (longueur != null) ...<Widget>[
            Ecart.vXs,
            Text(
              longueur,
              key: LigneWhatsappDirection.cleLongueur,
              style: AppPalette.of(context).inkAlert
                  .applyTo(textes.bodySmall ?? const TextStyle()),
            ),
          ],
          if (lecture.hasError && fiche == null)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: LienFleche(
                key: LigneWhatsappDirection.cleReessayer,
                libelle: t.commun.reessayer,
                fleche: false,
                onPress: _relire,
              ),
            ),
          if (phrase != null) ...<Widget>[
            Ecart.vXs,
            Text(phrase, key: LigneWhatsappDirection.clePhrase, style: muet),
          ],
          if (raison != null) ...<Widget>[
            Ecart.vXs,
            Text(
              phraseRaisonWhatsapp(raison),
              key: LigneWhatsappDirection.cleRaison,
              style: muet,
            ),
          ],
          if (demander || ajouter) ...<Widget>[
            Ecart.vSm,
            Wrap(
              spacing: AppSpacing.md,
              runSpacing: AppSpacing.sm,
              children: <Widget>[
                if (demander)
                  ActionPrincipale(
                    key: LigneWhatsappDirection.cleDemander,
                    libelle: r.demander,
                    niveau: NiveauAction.secondaire,
                    pleineLargeur: false,
                    enCours: _demandeEnCours,
                    onPress: () => _demander(candidature),
                  ),
                if (ajouter)
                  ActionPrincipale(
                    key: LigneWhatsappDirection.cleAjouter,
                    libelle: numero == null ? r.ajouter : r.corriger,
                    niveau: NiveauAction.secondaire,
                    pleineLargeur: false,
                    onPress: () =>
                        _ajouter(candidature, corriger: numero != null),
                  ),
              ],
            ),
          ],
          Ecart.vSm,
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// WHATSAPP-LISTES : l'entree « Ecrire sur WhatsApp » d'un menu de ligne
// ---------------------------------------------------------------------------

/// Vrai quand l'entree « Ecrire sur WhatsApp » se propose dans un menu de
/// ligne : la personne a l'une des capacites que le serveur exige pour lire
/// le numero (`eleves.voir_contact` ou `inscriptions.contacter`, la garde de
/// `whatsapp_fiche_direction`), et l'appareil est en ligne. Une capacite, jamais
/// un role. A lire dans un `build` (elle suit capacites et reseau).
bool whatsappDansLesListes(WidgetRef ref) {
  final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
  final CapacitesDirection caps =
      ref.watch(capacitesDirectionProvider).value ?? CapacitesDirection.aucune;
  return !horsLigne &&
      caps.aUneDe(const <CapaciteDirection>[
        CapaciteDirection.elevesVoirContact,
        CapaciteDirection.inscriptionsContacter,
      ]);
}

/// L'entree « Ecrire sur WhatsApp » d'un menu de ligne. Elle se place apres
/// les autres entrees et avant les entrees destructives (DECISION-LISTES,
/// mesure 5 : les destructives en dernier et separees).
EntreeAction entreeEcrireWhatsapp(VoidCallback onChoix) => EntreeAction(
  libelle: t.whatsapp.ecrire,
  icone: AppIcons.discussion,
  onChoix: onChoix,
);

/// Les cibles dont le numero est en cours de lecture : un second toucher
/// pendant la lecture ne relit pas.
final Set<CibleWhatsapp> _lecturesEnCours = <CibleWhatsapp>{};

/// Lit le numero de [cible] **au toucher** (`whatsapp_fiche_direction`, lecture
/// tracee cote serveur ; rien n'est lu a l'affichage de la liste), puis ouvre
/// la conversation par l'ouvreur unique, sans texte. Rien n'est ecrit sur
/// l'objet. Chaque issue sans conversation a sa phrase dans l'avis du haut :
/// hors ligne, aucun numero (et ou le demander), refus du serveur, lecture
/// impossible.
Future<void> ecrireSurWhatsapp(WidgetRef ref, CibleWhatsapp cible) async {
  final AvisEphemereControleur avis = ref.read(avisEphemereProvider.notifier);
  final r = t.whatsapp;
  if (ref.read(horsLigneProvider).value ?? false) {
    avis.echec(t.commun.etats.horsLigne.titre);
    return;
  }
  final PortWhatsappDirection? port = ref.read(portWhatsappDirectionProvider);
  if (port == null) {
    avis.echec(t.commun.etats.branchementServeur);
    return;
  }
  if (!_lecturesEnCours.add(cible)) return;
  try {
    final FicheWhatsapp fiche = await port.lire(cible);
    if (fiche.masque) {
      avis.echec(r.refus);
      return;
    }
    final String? numero = fiche.numero;
    if (numero == null) {
      final RaisonWhatsapp? raison = fiche.raison;
      avis.echec(
        raison == null
            ? r.absentDossier
            : '${r.absent} ${phraseRaisonWhatsapp(raison)}',
      );
      return;
    }
    await ref.read(ouvreurWhatsappProvider)(numero);
  } on PostgrestException catch (e) {
    avis.echec(e.code == '42501' ? r.refus : r.lectureEchec);
  } on Object {
    avis.echec(r.lectureEchec);
  } finally {
    _lecturesEnCours.remove(cible);
  }
}
