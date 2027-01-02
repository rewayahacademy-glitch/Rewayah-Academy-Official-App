// LOT 7 (plan maitre du 13/12/2026, inventaire 59 a 62) : la page dediee a la
// fiche d'un eleve (`/admin/eleves/:eleveId/fiche`), ouverte depuis son
// page « Documents », avec sa carte et son certificat (CARTE-CONSEQUENCES §15 :
// « impression par le navigateur depuis une page de fiche dediee »).
//
// Deux formats, une seule verite : la feuille A4 (imprimer, enregistrer
// l'image) et la story (partager, enregistrer l'image). Tout vient des deux
// lectures du dossier (`fiche_eleve_direction`, `dossier_eleve`) ; la page
// n'ecrit rien, ne compte rien et ne previent personne (CONTRAT-COMPORTEMENT
// §1 : regarder n'ecrit jamais). Chaque geste est un bouton qui porte son
// verbe ; son retour est dit par l'avis en haut de l'ecran (§2).
//
// Etats : chargement, contenu, erreur, hors ligne, et trois refus (eleve
// parti, prenom masque, situation illisible) dits par une phrase vraie.
//
// WHATSAPP-FICHE (plan WHATSAPP-LIENS §6.3, 15/12/2026) : « Envoyer par
// WhatsApp » apres les gestes de la feuille A4, sans les deplacer, pour qui a
// `eleves.voir_contact`. Le numero du titulaire n'est lu qu'au toucher
// (`whatsapp_fiche_direction`, lecture journalisee au serveur) et n'est jamais
// affiche. Ordinateur : la feuille (peinte des l'ouverture) est copiee dans le
// presse-papiers dans le geste, puis WhatsApp Web s'ouvre sur la conversation
// avec le message ; l'avis dit de coller (Ctrl+V). Telephone : le menu de
// partage avec l'image et le message (le contact se choisit a la main, l'avis
// le nomme d'abord), et « Ouvrir la conversation (texte seul) ». Rien n'est
// ecrit par la page.
library;

import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/admin/fiche_eleve_direction.dart';
import '../../core/admin/whatsapp_direction.dart';
import '../../core/documents/ecrivain_pdf.dart';
import '../../core/documents/format_page.dart';
import '../../core/documents/rendu_hors_ecran.dart';
import '../../core/fiche_partage/fiche_partage.dart';
import '../../core/fiche_partage/impression_fiche.dart';
import '../../core/fichiers/ouvrir_onglet.dart';
import '../../core/fraicheur/avis_ephemere.dart';
import '../../core/gestion_eleves/capacites_direction.dart';
import '../../core/gestion_eleves/modeles_eleves_familles.dart';
import '../../core/gestion_eleves/modeles_personnes.dart';
import '../../core/i18n/elision.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/partage_offre/lien_offre.dart';
import '../../core/partage_offre/port_partage_offre.dart';
import '../../core/photos/photo_personne.dart';
import '../../core/reseau/etat_sans_donnees.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/router/retour_bureau.dart';
import '../../core/router/routes_gestion_eleves.dart';
import '../../core/tc_telechargement/port_enregistrement_fichier.dart';
import '../../core/theme/app_gabarit.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/bloc_asynchrone.dart';
import '../../core/widgets/etat_systeme.dart';
import '../../core/widgets/filter_pill.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/rangee_filtres.dart';
import '../../core/widgets/skeleton.dart';
import '../admin_personnes/dossier/fournisseurs_dossier.dart';
import '../partage_offre/rendu_carte.dart';
import 'feuille_fiche.dart';
import 'story_fiche.dart';

/// Le format de la fiche.
enum FormatFiche {
  /// La feuille A4, a imprimer.
  a4,

  /// La story 9:16, a partager.
  story,
}

/// La personne a qui la fiche s'envoie par WhatsApp : le titulaire du foyer
/// (le tuteur, ou l'eleve adulte titulaire), son prenom, et la langue de
/// communication que la fiche connait (`null` : le francais).
typedef DestinataireFiche = ({String profilId, String prenom, String? langue});

/// Le destinataire de la fiche [f], ou `null` sans titulaire lisible (prenom
/// masque, aucun tuteur) : alors aucun bouton WhatsApp.
DestinataireFiche? destinataireFiche(FicheEleveDirection f) {
  final TuteurFiche? tuteur = f.tuteur;
  if (tuteur != null) {
    final String? prenom = tuteur.prenom;
    return prenom == null || prenom.isEmpty
        ? null
        : (profilId: tuteur.id, prenom: prenom, langue: f.langueCommunication);
  }
  final String? prenom = f.prenom;
  return f.titulaire && prenom != null && prenom.isNotEmpty
      ? (profilId: f.id, prenom: prenom, langue: f.langueCommunication)
      : null;
}

/// L'heure de la fiche (« Situation au ... ») ; remplacable par les tests.
final Provider<DateTime Function()> horlogeFicheProvider =
    Provider<DateTime Function()>((Ref _) => DateTime.now);

/// La page de la fiche d'un eleve.
class FichePartagePage extends ConsumerWidget {
  /// Cree la page.
  const FichePartagePage({required this.eleveId, super.key});

  /// L'eleve demande par le chemin : une demande, jamais une autorisation.
  final String eleveId;

  /// La cle de la page.
  static const Key clePage = ValueKey<String>('fiche-partage-page');

  /// La cle d'un refus.
  static const Key cleRefus = ValueKey<String>('fiche-partage-refus');

  // Le retour commun (la page fermee ne se rouvre pas).
  void _retour(BuildContext context) => retourBureau(
    context,
    repli: RoutesGestionEleves.carteMembrePour(eleveId),
  );

  void _relire(WidgetRef ref) {
    ref
      ..invalidate(ficheEleveDirectionProvider(eleveId))
      ..invalidate(dossierEleveProvider(eleveId));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = t.fichePartage;
    final AsyncValue<FicheEleveDirection?> lecture = ref.watch(
      ficheEleveDirectionProvider(eleveId),
    );
    final AsyncValue<DossierEleve?> dossier = ref.watch(
      dossierEleveProvider(eleveId),
    );
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    final String? prenom = lecture.value?.prenom;

    final Widget corps = sansDonneesHorsLigne(lecture, horsLigne: horsLigne)
        ? EtatSansDonnees(quoi: k.sansDonnees, onAction: () => _relire(ref))
        : BlocAsynchrone<FicheEleveDirection?>(
            valeur: lecture,
            squelette: const Skeleton.texte(lignes: 8),
            onReessayer: () => _relire(ref),
            construire: (FicheEleveDirection? f) {
              if (f == null) {
                return EtatSysteme(
                  nature: NatureEtat.introuvable,
                  portee: PorteeEtat.page,
                  titre: t.admin.ficheEleve.introuvable.titre,
                  phrase: t.admin.ficheEleve.introuvable.phrase,
                  libelleAction: t.admin.ficheEleve.introuvable.retour,
                  onAction: () => context.go(RoutesGestionEleves.eleves),
                );
              }
              if (dossier.isLoading && !dossier.hasValue) {
                return const Skeleton.texte(lignes: 8);
              }
              // Le dossier illisible : la situation n'est pas connue, et une
              // fiche ne la devine jamais.
              final PhaseEleve phase =
                  dossier.value?.phase ?? PhaseEleve.inconnue;
              final RefusFiche? refus = FichePartage.refus(
                fiche: f,
                phase: phase,
              );
              final FichePartage? fiche = FichePartage.depuis(
                fiche: f,
                phase: phase,
                anneeNaissance: dossier.value?.anneeNaissance,
                maintenant: ref.watch(horlogeFicheProvider)(),
              );
              if (refus != null || fiche == null) {
                return _Refus(
                  refus: refus ?? RefusFiche.situationInconnue,
                  prenom: f.prenom ?? '',
                  onRetour: () => _retour(context),
                  onRelire: () => _relire(ref),
                );
              }
              return _Fiche(fiche: fiche, destinataire: destinataireFiche(f));
            },
          );

    return PageShell(
      key: clePage,
      titre: prenom == null || prenom.isEmpty
          ? k.titre
          : t.fichePartage.feuille.entete,
      sousTitre: prenom,
      onRetour: () => _retour(context),
      child: corps,
    );
  }
}

class _Refus extends StatelessWidget {
  const _Refus({
    required this.refus,
    required this.prenom,
    required this.onRetour,
    required this.onRelire,
  });

  final RefusFiche refus;
  final String prenom;
  final VoidCallback onRetour;
  final VoidCallback onRelire;

  @override
  Widget build(BuildContext context) {
    final k = t.fichePartage.refus;
    final (String titre, String phrase) = switch (refus) {
      RefusFiche.parti => (k.partiTitre, k.parti(prenom: prenom)),
      RefusFiche.prenomMasque => (k.masqueTitre, k.masque),
      RefusFiche.situationInconnue => (k.inconnueTitre, k.inconnue),
    };
    final bool relire = refus == RefusFiche.situationInconnue;
    return KeyedSubtree(
      key: FichePartagePage.cleRefus,
      child: EtatSysteme(
        nature: relire ? NatureEtat.echecServeur : NatureEtat.introuvable,
        portee: PorteeEtat.page,
        titre: titre,
        phrase: phrase,
        libelleAction: relire ? null : k.retour,
        onAction: relire ? onRelire : onRetour,
      ),
    );
  }
}

class _Fiche extends ConsumerStatefulWidget {
  const _Fiche({required this.fiche, this.destinataire});

  final FichePartage fiche;

  /// A qui la fiche s'envoie par WhatsApp ; `null` : aucun bouton.
  final DestinataireFiche? destinataire;

  /// La cle de l'apercu.
  static const Key cleApercu = ValueKey<String>('fiche-partage-apercu');

  /// La cle du bouton « Imprimer ».
  static const Key cleImprimer = ValueKey<String>('fiche-partage-imprimer');

  /// La cle du bouton « Telecharger le PDF ».
  static const Key clePdf = ValueKey<String>('fiche-partage-pdf');

  /// La cle du bouton « Enregistrer l'image ».
  static const Key cleEnregistrer = ValueKey<String>(
    'fiche-partage-enregistrer',
  );

  /// La cle du bouton « Partager ».
  static const Key clePartager = ValueKey<String>('fiche-partage-partager');

  /// La cle du bouton « Envoyer par WhatsApp ».
  static const Key cleWhatsapp = ValueKey<String>('fiche-partage-whatsapp');

  /// La cle du bouton « Ouvrir la conversation (texte seul) ».
  static const Key cleWhatsappTexte = ValueKey<String>(
    'fiche-partage-whatsapp-texte',
  );

  /// La cle de la phrase d'un telephone qui ne partage pas d'image.
  static const Key cleWhatsappSansFichier = ValueKey<String>(
    'fiche-partage-whatsapp-sans-fichier',
  );

  @override
  ConsumerState<_Fiche> createState() => _FicheState();
}

/// Les cles publiques de la page, pour les tests.
abstract final class ClesFichePartage {
  /// L'apercu.
  static const Key apercu = _Fiche.cleApercu;

  /// « Imprimer ».
  static const Key imprimer = _Fiche.cleImprimer;

  /// « Telecharger le PDF ».
  static const Key pdf = _Fiche.clePdf;

  /// « Enregistrer l'image ».
  static const Key enregistrer = _Fiche.cleEnregistrer;

  /// « Partager ».
  static const Key partager = _Fiche.clePartager;

  /// « Envoyer par WhatsApp ».
  static const Key whatsapp = _Fiche.cleWhatsapp;

  /// « Ouvrir la conversation (texte seul) ».
  static const Key whatsappTexte = _Fiche.cleWhatsappTexte;

  /// La phrase d'un telephone qui ne partage pas d'image.
  static const Key whatsappSansFichier = _Fiche.cleWhatsappSansFichier;

  /// Une puce de format.
  static Key format(FormatFiche f) =>
      ValueKey<String>('fiche-format-${f.name}');
}

class _FicheState extends ConsumerState<_Fiche> {
  final GlobalKey _cle = GlobalKey(debugLabel: 'fiche-partage');
  FormatFiche _format = FormatFiche.a4;

  /// Les images rendues, par format.
  final Map<FormatFiche, Uint8List> _png = <FormatFiche, Uint8List>{};

  bool _preparation = true;

  /// La photo de l'eleve, chargee avant le premier rendu de l'image ; `null`
  /// sans photo (ses initiales dans l'arc).
  ImageProvider? _photo;

  bool _photoLue = false;
  bool _enCours = false;
  int _ticket = 0;

  /// Le message WhatsApp, dans la langue du destinataire, prepare avant le
  /// toucher (le geste ne doit attendre aucun calcul) ; `null` tant qu'il ne
  /// l'est pas.
  String? _message;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      unawaited(_preparer());
      unawaited(_preparerMessage());
    });
  }

  /// Le message, dans la langue de communication du destinataire si la fiche
  /// la connait, sinon en francais. Une autre langue que celle de l'ecran est
  /// chargee a part, pour cette seule phrase.
  Future<void> _preparerMessage() async {
    final DestinataireFiche? d = widget.destinataire;
    if (d == null) return;
    AppLocale langue = switch (d.langue) {
      'en' => AppLocale.en,
      'ar' => AppLocale.ar,
      'es' => AppLocale.es,
      'pt' => AppLocale.pt,
      _ => AppLocale.fr,
    };
    Traductions textes;
    try {
      textes = langue == LocaleSettings.currentLocale
          ? t
          : await langue.build();
    } on Object {
      // Sa langue n'est pas arrivee : le message s'ecrit dans celle de l'ecran.
      langue = LocaleSettings.currentLocale;
      textes = t;
    }
    if (!mounted) return;
    // « de » s'elide selon la langue du message, pas celle de l'ecran.
    final String prenom = widget.fiche.prenom;
    setState(
      () => _message = textes.fichePartage.whatsapp.message(
        prenomTuteur: d.prenom,
        dePrenom: langue != AppLocale.fr
            ? prenom
            : commenceParVoyelle(prenom)
            ? "d'$prenom"
            : 'de $prenom',
      ),
    );
  }

  @override
  void didUpdateWidget(_Fiche ancien) {
    super.didUpdateWidget(ancien);
    if (ancien.destinataire != widget.destinataire ||
        ancien.fiche.prenom != widget.fiche.prenom) {
      _message = null;
      WidgetsBinding.instance.addPostFrameCallback((Duration _) {
        unawaited(_preparerMessage());
      });
    }
    if (ancien.fiche != widget.fiche) {
      _png.clear();
      _photo = null;
      _photoLue = false;
      _preparation = true;
      WidgetsBinding.instance.addPostFrameCallback((Duration _) {
        unawaited(_preparer());
      });
    }
  }

  void _choisir(FormatFiche f) {
    if (f == _format) return;
    setState(() {
      _format = f;
      _preparation = !_png.containsKey(f);
    });
    if (_preparation) {
      WidgetsBinding.instance.addPostFrameCallback((Duration _) {
        unawaited(_preparer());
      });
    }
  }

  /// Lit la photo de l'eleve, une fois, par le fournisseur unique des photos
  /// (regle de qui voit quoi au serveur), et la charge avant que l'image de la
  /// fiche soit rendue. Sans photo ou en echec : ses initiales.
  Future<void> _lirePhoto() async {
    if (_photoLue) return;
    _photoLue = true;
    final String? id = widget.fiche.personneId;
    if (id == null) return;
    try {
      final String? url = await ref.read(photoPersonneProvider(id).future);
      if (url == null || !mounted) return;
      final ImageProvider image = NetworkImage(url);
      bool chargee = true;
      await precacheImage(
        image,
        context,
        onError: (Object _, StackTrace? _) => chargee = false,
      );
      if (!chargee || !mounted) return;
      setState(() => _photo = image);
      await WidgetsBinding.instance.endOfFrame;
    } on Object {
      // Sans photo lisible, les initiales.
    }
  }

  /// Rend l'image du format affiche : la peinture de la fiche, rien d'autre
  /// (aucune ecriture, aucun compteur).
  Future<void> _preparer() async {
    if (!mounted) return;
    await _lirePhoto();
    if (!mounted) return;
    final FormatFiche format = _format;
    if (_png.containsKey(format)) {
      setState(() => _preparation = false);
      return;
    }
    final int ticket = ++_ticket;
    setState(() => _preparation = true);
    try {
      final Uint8List png = await ref.read(renduCarteProvider)(
        _cle,
        echelle: format == FormatFiche.a4
            ? FeuilleFiche.echelleExport
            : StoryFiche.echelleExport,
      );
      if (!mounted || ticket != _ticket) return;
      setState(() {
        _png[format] = png;
        _preparation = false;
      });
    } on Object {
      if (!mounted || ticket != _ticket) return;
      setState(() => _preparation = false);
      _dire(t.fichePartage.echec.rendu);
    }
  }

  void _dire(String phrase) =>
      ref.read(avisEphemereProvider.notifier).dire(phrase);

  String get _nomFichier => switch (_format) {
    FormatFiche.a4 => 'rewayah-fiche-a4.png',
    FormatFiche.story => 'rewayah-fiche-story.png',
  };

  Future<void> _geste(
    Future<String?> Function(Uint8List png) faire,
    String echec,
  ) async {
    final Uint8List? png = _png[_format];
    if (png == null || _enCours) return;
    setState(() => _enCours = true);
    String? phrase;
    try {
      phrase = await faire(png);
    } on Object {
      phrase = echec;
    }
    if (!mounted) return;
    setState(() => _enCours = false);
    if (phrase != null) _dire(phrase);
  }

  Future<void> _imprimer(ImprimerFiche imprimer) =>
      _geste((Uint8List png) async {
        await imprimer(png, t.fichePartage.feuille.entete);
        return t.fichePartage.fait.impression;
      }, t.fichePartage.echec.impression);

  Future<void> _enregistrer() => _geste((Uint8List png) async {
    final String? destination = await ref
        .read(portEnregistrementFichierProvider)
        .enregistrerCopie(
          octets: png,
          nomFichierPropose: _nomFichier,
          typeMime: 'image/png',
        );
    // Hors du web, `null` est la fermeture de la boite : aucun message.
    return destination != null || kIsWeb
        ? t.fichePartage.fait.enregistrement
        : null;
  }, t.fichePartage.echec.enregistrement);

  /// La feuille A4 en PDF, a sa taille de papier.
  Future<void> _telechargerPdf() => _geste((Uint8List png) async {
    final ui.Codec codec = await ui.instantiateImageCodec(png);
    final PagePeinte page = PagePeinte((await codec.getNextFrame()).image);
    codec.dispose();
    final Uint8List pdf;
    try {
      pdf = await ecrirePdf(
        pages: <PagePdf>[
          PagePdf(
            largeurMm: FormatPage.a4.largeurMm,
            hauteurMm: FormatPage.a4.hauteurMm,
            largeur: page.largeur,
            hauteur: page.hauteur,
            rvb: await page.enRvb(),
          ),
        ],
        titre: t.fichePartage.feuille.entete,
        langue: LocaleSettings.currentLocale.languageCode,
        creeLe: widget.fiche.emiseLe,
      );
    } finally {
      page.fermer();
    }
    final String? destination = await ref
        .read(portEnregistrementFichierProvider)
        .enregistrerCopie(
          octets: pdf,
          nomFichierPropose: 'rewayah-fiche.pdf',
          typeMime: 'application/pdf',
        );
    return destination != null || kIsWeb ? t.fichePartage.fait.pdf : null;
  }, t.fichePartage.echec.enregistrement);

  Future<void> _partager(Uri lien) => _geste((Uint8List png) async {
    final IssuePartage issue = await ref
        .read(portPartageOffreProvider)
        .partager(
          png: png,
          nomFichier: _nomFichier,
          titre: t.fichePartage.feuille.billet.titre,
          texte: t.fichePartage.feuille.billet.phrase,
          lien: lien,
        );
    return issue == IssuePartage.partage ? t.fichePartage.fait.partage : null;
  }, t.fichePartage.echec.partage);

  /// Le numero du destinataire, lu au toucher seulement ; `null` (l'avis dit
  /// pourquoi) sans source, sans numero, sous masquage ou en echec.
  Future<String?> _lireNumero(DestinataireFiche d) async {
    final k = t.fichePartage.whatsapp;
    final PortWhatsappDirection? port = ref.read(portWhatsappDirectionProvider);
    FicheWhatsapp? lu;
    try {
      if (port != null) {
        lu = await port.lire((candidatureId: null, profilId: d.profilId));
      }
    } on Object {
      lu = null;
    }
    if (!mounted) return null;
    if (lu == null) {
      _dire(k.lecture);
      return null;
    }
    final String? numero = lu.numero;
    if (lu.masque || numero == null) {
      _dire(k.sansNumero(prenomTuteur: d.prenom));
      return null;
    }
    return numero;
  }

  /// Ordinateur : la feuille A4 copiee dans le presse-papiers, puis WhatsApp
  /// Web sur la conversation, avec le message.
  Future<void> _envoyerOrdinateur(DestinataireFiche d) async {
    final Uint8List? png = _png[FormatFiche.a4];
    final String? message = _message;
    if (png == null || message == null || _enCours) return;
    final CopierImageFiche? copier = ref.read(copierImageFicheProvider);
    // Dans le geste de la personne : la copie part avant tout `await`.
    final Future<bool> copie = copier == null
        ? Future<bool>.value(false)
        : copier(png);
    setState(() => _enCours = true);
    try {
      final String? numero = await _lireNumero(d);
      final bool copiee = await copie.catchError((Object _) => false);
      if (numero == null || !mounted) return;
      // WhatsApp Web dans un nouvel onglet. Pas l'ouvreur unique ici : s'il
      // echoue, il copie le lien en texte, ce qui effacerait l'image du
      // presse-papiers ; on dit plutot la verite.
      final SystemeAppareil systeme = ref.read(systemeAppareilProvider);
      final bool ouvert = await ref.read(ouvreurOngletProvider)(
        lienOuvertureWhatsapp(numero, systeme, texte: message),
      );
      if (!mounted) return;
      final k = t.fichePartage.whatsapp;
      if (!ouvert) {
        _dire(k.ongletBloque);
        return;
      }
      _dire(copiee ? k.copiee : k.copieEchouee);
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
  }

  /// Telephone : le menu de partage avec la feuille et le message ; l'avis
  /// nomme d'abord le contact a choisir.
  Future<void> _envoyerTelephone(DestinataireFiche d) async {
    final Uint8List? png = _png[FormatFiche.a4];
    final String? message = _message;
    if (png == null || message == null || _enCours) return;
    _dire(t.fichePartage.whatsapp.choisir(prenomTuteur: d.prenom));
    setState(() => _enCours = true);
    try {
      // Aucun `await` avant l'appel : le menu s'ouvre dans le geste.
      await ref
          .read(portPartageOffreProvider)
          .partager(
            png: png,
            nomFichier: 'rewayah-fiche-a4.png',
            titre: t.fichePartage.feuille.entete,
            texte: message,
            lien: null,
          );
    } on Object {
      if (mounted) _dire(t.fichePartage.whatsapp.partage);
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
  }

  /// Telephone : la conversation avec le message seul (sans l'image), par
  /// l'ouvreur unique (le lien est copie si rien ne s'ouvre).
  Future<void> _ouvrirTexteSeul(DestinataireFiche d) async {
    final String? message = _message;
    if (message == null || _enCours) return;
    setState(() => _enCours = true);
    try {
      final String? numero = await _lireNumero(d);
      if (numero == null || !mounted) return;
      await ref.read(ouvreurWhatsappProvider)(numero, texte: message);
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = t.fichePartage;
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final bool large = AppGabarit.de(context) != Gabarit.mobile;
    final Uri origine =
        ref.watch(lienOffreProvider) ?? Uri.parse(sitePublicParDefaut);
    final Uri lien = lienOffreDepuis(
      origine,
      LocaleSettings.currentLocale.languageCode,
    );
    final ImprimerFiche? imprimer = ref.watch(imprimerFicheProvider);
    final NiveauPartage niveau = ref.watch(portPartageOffreProvider).niveau;
    final bool pret = !_preparation && _png.containsKey(_format);
    // « Envoyer par WhatsApp » : pour qui peut lire le contact d'une famille,
    // en ligne, avec un titulaire et une source du numero.
    final DestinataireFiche? destinataire = widget.destinataire;
    final bool whatsapp =
        destinataire != null &&
        !(ref.watch(horsLigneProvider).value ?? false) &&
        ref.watch(portWhatsappDirectionProvider) != null &&
        (ref.watch(capacitesDirectionProvider).value ??
                CapacitesDirection.aucune)
            .a(CapaciteDirection.elevesVoirContact);
    final bool telephone =
        ref.watch(systemeAppareilProvider) != SystemeAppareil.autre;
    final bool whatsappPret = pret && _message != null;

    Widget bouton(Key cle, String libelle, VoidCallback onPress, bool plein) =>
        ActionPrincipale(
          key: cle,
          libelle: libelle,
          niveau: plein ? NiveauAction.principale : NiveauAction.secondaire,
          affirmee: plein,
          enCours: !pret || _enCours,
          onPress: onPress,
        );

    final List<Widget> gestes = switch (_format) {
      FormatFiche.a4 => <Widget>[
        if (imprimer != null)
          bouton(
            _Fiche.cleImprimer,
            k.actions.imprimer,
            () => unawaited(_imprimer(imprimer)),
            true,
          ),
        bouton(
          _Fiche.clePdf,
          k.actions.pdf,
          () => unawaited(_telechargerPdf()),
          imprimer == null,
        ),
        bouton(
          _Fiche.cleEnregistrer,
          k.actions.enregistrer,
          () => unawaited(_enregistrer()),
          false,
        ),
        if (whatsapp && (!telephone || niveau == NiveauPartage.image))
          ActionPrincipale(
            key: _Fiche.cleWhatsapp,
            libelle: k.actions.whatsapp,
            niveau: NiveauAction.secondaire,
            enCours: !whatsappPret || _enCours,
            onPress: () => unawaited(
              telephone
                  ? _envoyerTelephone(destinataire)
                  : _envoyerOrdinateur(destinataire),
            ),
          ),
        if (whatsapp && telephone)
          ActionPrincipale(
            key: _Fiche.cleWhatsappTexte,
            libelle: k.actions.whatsappTexte,
            niveau: NiveauAction.tertiaire,
            enCours: !whatsappPret || _enCours,
            onPress: () => unawaited(_ouvrirTexteSeul(destinataire)),
          ),
      ],
      FormatFiche.story => <Widget>[
        if (niveau == NiveauPartage.image)
          bouton(
            _Fiche.clePartager,
            k.actions.partager,
            () => unawaited(_partager(lien)),
            true,
          ),
        bouton(
          _Fiche.cleEnregistrer,
          k.actions.enregistrer,
          () => unawaited(_enregistrer()),
          niveau != NiveauPartage.image,
        ),
      ],
    };

    // Un choix ferme (deux formats) : chaque valeur reste visible, sans
    // « Plus » (`replier: false`).
    final Widget formats = RangeeFiltres(
      replier: false,
      filtres: <Widget>[
        for (final FormatFiche f in FormatFiche.values)
          FilterPill(
            key: ClesFichePartage.format(f),
            libelle: switch (f) {
              FormatFiche.a4 => k.formats.a4,
              FormatFiche.story => k.formats.story,
            },
            retenue: f == _format,
            onPress: () => _choisir(f),
          ),
      ],
    );

    final Widget colonne = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        formats,
        Ecart.vLg,
        Text(k.contenu, style: textes.bodyMedium),
        if (_format == FormatFiche.story) ...<Widget>[
          Ecart.vSm,
          Text(
            k.contenuStory,
            style: palette.inkMuted.applyTo(
              textes.bodyMedium ?? const TextStyle(),
            ),
          ),
        ],
        Ecart.vXl,
        Wrap(
          spacing: AppSpacing.lg,
          runSpacing: AppSpacing.md,
          children: gestes,
        ),
        if (_format == FormatFiche.a4 &&
            whatsapp &&
            telephone &&
            niveau != NiveauPartage.image) ...<Widget>[
          Ecart.vSm,
          Text(
            k.whatsapp.sansFichier,
            key: _Fiche.cleWhatsappSansFichier,
            style: palette.inkMuted.applyTo(
              textes.bodyMedium ?? const TextStyle(),
            ),
          ),
        ],
      ],
    );

    final Widget apercu = _Apercu(
      cle: _cle,
      format: _format,
      largeurMax: large ? 440 : 340,
      libelle: k.apercu(dePrenom: deDevant(widget.fiche.prenom)),
      child: switch (_format) {
        FormatFiche.a4 => FeuilleFiche(
          fiche: widget.fiche,
          lien: lien,
          photo: _photo,
        ),
        FormatFiche.story => StoryFiche(
          fiche: widget.fiche,
          lien: lien,
          photo: _photo,
        ),
      },
    );

    return Align(
      alignment: AlignmentDirectional.topStart,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppPage.largeurLecture),
        child: large
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(child: colonne),
                  Ecart.hXxl,
                  apercu,
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  colonne,
                  Ecart.vXl,
                  Center(child: apercu),
                ],
              ),
      ),
    );
  }
}

/// L'apercu : la fiche a sa taille d'export, reduite pour l'ecran. La
/// `RepaintBoundary` est a l'interieur de la reduction : l'image exportee a la
/// taille de la fiche, jamais celle de l'apercu.
class _Apercu extends StatelessWidget {
  const _Apercu({
    required this.cle,
    required this.format,
    required this.largeurMax,
    required this.libelle,
    required this.child,
  });

  final GlobalKey cle;
  final FormatFiche format;
  final double largeurMax;
  final String libelle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final (double l, double h) = switch (format) {
      FormatFiche.a4 => (FeuilleFiche.largeur, FeuilleFiche.hauteur),
      FormatFiche.story => (StoryFiche.largeur, StoryFiche.hauteur),
    };
    final double largeur = format == FormatFiche.a4
        ? largeurMax
        : largeurMax * 0.66;
    return Semantics(
      image: true,
      label: libelle,
      child: ExcludeSemantics(
        child: DecoratedBox(
          key: _Fiche.cleApercu,
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            borderRadius: AppRadius.arrondiXs,
            border: Border.fromBorderSide(palette.borderResting.asBorderSide()),
          ),
          child: ClipRRect(
            borderRadius: AppRadius.arrondiXs,
            child: SizedBox(
              width: largeur,
              height: largeur * h / l,
              child: FittedBox(
                child: SizedBox(
                  width: l,
                  height: h,
                  child: RepaintBoundary(key: cle, child: child),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
