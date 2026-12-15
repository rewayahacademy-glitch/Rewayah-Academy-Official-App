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
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/controle_segmente.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/ligne_cle_valeur.dart';
import '../../core/widgets/menu_actions.dart';
import '../../core/widgets/pressable.dart';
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
    this.eleveId,
    super.key,
  });

  /// WHATSAPP-MODELES (15/12/2026) : l'eleve dont parle la ligne, quand
  /// l'ecran le connait (dossier, fiche) ; avec lui, « Ecrire avec un
  /// modele » et la phrase du dernier contact note.
  final String? eleveId;

  /// « Ecrire avec un modele » (tests).
  static const Key cleModele = ValueKey<String>('whatsapp-direction-modele');

  /// La phrase du dernier contact WhatsApp note (tests).
  static const Key cleContact = ValueKey<String>('whatsapp-direction-contact');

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

  Future<void> _ecrire(String eleve, String numero) async {
    // La feuille vit sur le Navigator du routeur : elle garde le conteneur de
    // la page (ports et faux des tests).
    final ProviderContainer conteneur = ProviderScope.containerOf(
      context,
      listen: false,
    );
    await AppBottomSheet.ouvrir<void>(
      context,
      titre: t.whatsapp.modeles.titre,
      constructeur: (BuildContext _) => UncontrolledProviderScope(
        container: conteneur,
        child: FeuilleModelesWhatsapp(eleveId: eleve, numero: numero),
      ),
    );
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
    final String? eleve = widget.eleveId;
    final bool modeles = ref.watch(portModelesWhatsappProvider) != null;
    final ContactWhatsapp? dernier = eleve == null || !modeles
        ? null
        : ref
              .watch(
                modelesWhatsappEleveProvider((eleveId: eleve, langue: null)),
              )
              .value
              ?.dernierContact;
    final String? contact = dernier == null
        ? null
        : phraseContactWhatsapp(dernier);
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
          if (numero != null && eleve != null && !horsLigne && modeles)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: LienFleche(
                key: LigneWhatsappDirection.cleModele,
                libelle: r.modeles.ecrire,
                onPress: () => _ecrire(eleve, numero),
              ),
            ),
          if (contact != null) ...<Widget>[
            Ecart.vXs,
            Text(contact, key: LigneWhatsappDirection.cleContact, style: muet),
          ],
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

/// Le nom d'un modele, dans la langue de l'interface.
String nomModeleWhatsapp(String code) {
  final n = t.whatsapp.modeles.noms;
  return switch (code) {
    'bienvenue' => n.bienvenue,
    'manque_dossier' => n.manqueDossier,
    'classe_attribuee' => n.classeAttribuee,
    'premier_cours' => n.premierCours,
    'absence' => n.absence,
    'paiement_attendu' => n.paiementAttendu,
    'paiement_suspendu' => n.paiementSuspendu,
    'seance_reportee' => n.seanceReportee,
    'changement_horaire' => n.changementHoraire,
    'lien_groupe' => n.lienGroupe,
    'en_attente' => n.enAttente,
    'confirmer_numero' => n.confirmerNumero,
    'candidature_manque' => n.candidatureManque,
    'faisons_connaissance' => n.faisonsConnaissance,
    'bienvenue_equipe' => n.bienvenueEquipe,
    'point_fin_seance' => n.pointFinSeance,
    'coordonnees_versement' => n.coordonneesVersement,
    'libre' => n.libre,
    _ => code,
  };
}

/// La phrase qui dit pourquoi un modele n'est pas propose aujourd'hui.
String raisonModeleWhatsapp(String? raison) {
  final r = t.whatsapp.modeles.raisons;
  return switch (raison) {
    'sans_classe' => r.sansClasse,
    'plusieurs_horaires' => r.plusieursHoraires,
    'deja_commence' => r.dejaCommence,
    'sans_premiere_seance' => r.sansPremiereSeance,
    'sans_absence' => r.sansAbsence,
    'paiement_a_jour' => r.paiementAJour,
    'deja_suspendu' => r.dejaSuspendu,
    'paiement_en_attente' => r.paiementEnAttente,
    'sans_jour_suspension' => r.sansJourSuspension,
    'suspension_passee' => r.suspensionPassee,
    'pas_suspendu' => r.pasSuspendu,
    'rien_ne_manque' => r.rienNeManque,
    'hors_dossier' => r.horsDossier,
    'registre_groupes_absent' => r.registreGroupesAbsent,
    'deja_en_classe' => r.dejaEnClasse,
    _ => r.champInconnu,
  };
}

/// La phrase du dernier contact note, la meme partout : « Contacte par
/// WhatsApp par Salma B., le 15 dec. a 10:20 (Absence). »
String phraseContactWhatsapp(ContactWhatsapp c) {
  final m = t.whatsapp.modeles;
  final String le = c.le == null ? '' : dateHeureDuGeste(c.le!);
  final String? modele = c.modele;
  return modele == null
      ? m.contacteParSansModele(par: isolerSens(c.par), le: le)
      : m.contactePar(
          par: isolerSens(c.par),
          le: le,
          modele: nomModeleWhatsapp(modele),
        );
}

/// La feuille « Ecrire sur WhatsApp » : les modeles remplis par le serveur,
/// la langue du message, « Ouvrir dans WhatsApp », puis « Le message est-il
/// parti ? » avec « Oui, noter le contact » et « Non ». Ouvrir n'ecrit rien ;
/// seul « Oui, noter le contact » ecrit (WHATSAPP-LIENS, Q1 du 15/12/2026).
class FeuilleModelesWhatsapp extends ConsumerStatefulWidget {
  /// Cree la feuille.
  const FeuilleModelesWhatsapp({
    required this.eleveId,
    required this.numero,
    super.key,
  });

  /// L'eleve.
  final String eleveId;

  /// Le numero de la famille, deja lu par la ligne.
  final String numero;

  /// Un modele de la liste (tests) : `whatsapp-modele-<code>`.
  static Key cleModele(String code) =>
      ValueKey<String>('whatsapp-modele-$code');

  /// Le texte du modele choisi (tests).
  static const Key cleTexte = ValueKey<String>('whatsapp-modele-texte');

  /// « Ouvrir dans WhatsApp » (tests).
  static const Key cleOuvrir = ValueKey<String>('whatsapp-modele-ouvrir');

  /// « Oui, noter le contact » (tests).
  static const Key cleOui = ValueKey<String>('whatsapp-modele-oui');

  /// « Non » (tests).
  static const Key cleNon = ValueKey<String>('whatsapp-modele-non');

  @override
  ConsumerState<FeuilleModelesWhatsapp> createState() => _EtatFeuille();
}

class _EtatFeuille extends ConsumerState<FeuilleModelesWhatsapp> {
  String? _langue;
  String? _choisi;
  // Le texte ouvert dans WhatsApp : la question ne vient qu'apres l'ouverture.
  ({String code, String texte})? _ouvert;
  bool _noteEnCours = false;
  String _cle = const Uuid().v4();
  DateTime? _le;

  CibleModelesWhatsapp get _cible => (eleveId: widget.eleveId, langue: _langue);

  Future<void> _ouvrir(ModeleWhatsapp m) async {
    final String texte = m.texte!;
    setState(() {
      _ouvert = (code: m.code, texte: texte);
      _cle = const Uuid().v4();
      _le = null;
    });
    await ref.read(ouvreurWhatsappProvider)(widget.numero, texte: texte);
  }

  Future<void> _noter() async {
    final ({String code, String texte})? o = _ouvert;
    final PortModelesWhatsapp? port = ref.read(portModelesWhatsappProvider);
    if (o == null || port == null || _noteEnCours) return;
    final AvisEphemereControleur avis = ref.read(avisEphemereProvider.notifier);
    // Le moment est fixe avec la cle : un second toucher rejoue le meme geste.
    final DateTime le = _le ??= DateTime.now();
    setState(() => _noteEnCours = true);
    try {
      await port.noterContact(
        widget.eleveId,
        modele: o.code,
        texte: o.texte,
        le: le,
        cle: _cle,
      );
      avis.reussite(t.ge.eleves.dossier.notes.contactNote);
      ref.invalidate(modelesWhatsappEleveProvider);
      if (mounted) Navigator.of(context).pop();
    } on Object catch (e) {
      avis.echec(messageDeRefus(e));
      if (mounted) setState(() => _noteEnCours = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = t.whatsapp.modeles;
    final TextTheme textes = Theme.of(context).textTheme;
    final TextStyle muet = AppPalette.of(context).inkMuted
        .applyTo(textes.bodySmall ?? const TextStyle());
    final AsyncValue<ModelesWhatsappEleve> lecture = ref.watch(
      modelesWhatsappEleveProvider(_cible),
    );
    final ModelesWhatsappEleve? l = lecture.value;
    if (l == null) {
      if (lecture.hasError) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(m.erreur, style: textes.bodyMedium),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: LienFleche(
                libelle: t.commun.reessayer,
                fleche: false,
                onPress: () =>
                    ref.invalidate(modelesWhatsappEleveProvider(_cible)),
              ),
            ),
          ],
        );
      }
      return Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Text(t.commun.chargement, style: muet),
      );
    }
    final List<ModeleWhatsapp> possibles = <ModeleWhatsapp>[
      for (final ModeleWhatsapp x in l.modeles)
        if (x.possible) x,
    ];
    final String? code =
        _choisi ??
        l.propose ??
        (possibles.isEmpty ? null : possibles.first.code);
    ModeleWhatsapp? choisi;
    for (final ModeleWhatsapp x in possibles) {
      if (x.code == code) choisi = x;
    }
    final ({String code, String texte})? ouvert = _ouvert;
    final NiveauAction niveauOuvrir = ouvert == null || !l.peutNoter
        ? NiveauAction.principale
        : NiveauAction.secondaire;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(m.langue, style: textes.labelLarge),
        Ecart.vSm,
        ControleSegmente<String>(
          segments: <Segment<String>>[
            Segment<String>(valeur: 'fr', libelle: m.langues.fr),
            Segment<String>(valeur: 'en', libelle: m.langues.en),
            Segment<String>(valeur: 'ar', libelle: m.langues.ar),
          ],
          valeur: l.langue,
          onChange: (String v) => setState(() {
            _langue = v;
            _ouvert = null;
          }),
        ),
        Ecart.vMd,
        if (possibles.isEmpty) Text(m.vide, style: textes.bodyMedium),
        for (final ModeleWhatsapp x in l.modeles)
          if (x.possible)
            Pressable(
              key: FeuilleModelesWhatsapp.cleModele(x.code),
              selectionne: x.code == code,
              onPress: () => setState(() {
                _choisi = x.code;
                _ouvert = null;
              }),
              child: _ligneModele(x, x.code == code, textes, muet),
            )
          else
            KeyedSubtree(
              key: FeuilleModelesWhatsapp.cleModele(x.code),
              child: _ligneModele(x, false, textes, muet),
            ),
        if (choisi != null) ...<Widget>[
          Ecart.vMd,
          Directionality(
            textDirection: l.langue == 'ar'
                ? TextDirection.rtl
                : TextDirection.ltr,
            child: SelectableText(
              choisi.texte!,
              key: FeuilleModelesWhatsapp.cleTexte,
              style: textes.bodyMedium,
            ),
          ),
          Ecart.vSm,
          Text(m.relire, style: muet),
          Ecart.vMd,
          ActionPrincipale(
            key: FeuilleModelesWhatsapp.cleOuvrir,
            libelle: m.ouvrirDans,
            // Un seul bouton plein a l'ecran : une fois WhatsApp ouvert, le
            // bouton plein est « Oui, noter le contact ».
            niveau: niveauOuvrir,
            pleineLargeur: false,
            onPress: () => _ouvrir(choisi!),
          ),
        ],
        if (ouvert != null) ...<Widget>[
          Ecart.vLg,
          Text(m.question, style: textes.titleSmall),
          Ecart.vSm,
          if (!l.peutNoter)
            Text(m.nePeutPasNoter, style: muet)
          else
            Wrap(
              spacing: AppSpacing.md,
              runSpacing: AppSpacing.sm,
              children: <Widget>[
                ActionPrincipale(
                  key: FeuilleModelesWhatsapp.cleOui,
                  libelle: m.oui,
                  pleineLargeur: false,
                  enCours: _noteEnCours,
                  onPress: _noter,
                ),
                ActionPrincipale(
                  key: FeuilleModelesWhatsapp.cleNon,
                  libelle: m.non,
                  niveau: NiveauAction.secondaire,
                  pleineLargeur: false,
                  onPress: () => Navigator.of(context).pop(),
                ),
              ],
            ),
        ],
      ],
    );
  }

  /// Une ligne de modele : son nom et, s'il n'est pas propose aujourd'hui,
  /// la phrase qui dit pourquoi (jamais un bouton grise).
  Widget _ligneModele(
    ModeleWhatsapp x,
    bool selectionne,
    TextTheme textes,
    TextStyle muet,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            nomModeleWhatsapp(x.code),
            style: selectionne
                ? textes.titleSmall
                : x.possible
                ? textes.bodyLarge
                : muet.copyWith(fontSize: textes.bodyLarge?.fontSize),
          ),
          if (!x.possible) Text(raisonModeleWhatsapp(x.raison), style: muet),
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
