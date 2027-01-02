// « Envoyer par WhatsApp » de la fiche d'un eleve (WHATSAPP-FICHE, plan
// WHATSAPP-LIENS §6.3), dans la feuille « Exporter » : pour qui a
// `eleves.voir_contact`, en ligne, avec un titulaire du foyer. Le numero n'est
// lu qu'au toucher (`whatsapp_fiche_direction`, lecture journalisee au
// serveur) et n'est jamais affiche. Ordinateur : la feuille (peinte d'avance)
// est copiee dans le presse-papiers dans le geste, puis WhatsApp Web s'ouvre
// sur la conversation. Telephone : le menu de partage avec l'image et le
// message, ou la conversation avec le texte seul. Rien ne part tout seul et
// rien n'est ecrit.
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/admin/fiche_eleve_direction.dart';
import '../../core/admin/whatsapp_direction.dart';
import '../../core/fiche_partage/impression_fiche.dart';
import '../../core/fichiers/ouvrir_onglet.dart';
import '../../core/fraicheur/avis_ephemere.dart';
import '../../core/gestion_eleves/capacites_direction.dart';
import '../../core/i18n/elision.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/partage_offre/port_partage_offre.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';

/// La personne a qui la fiche s'envoie : le titulaire du foyer (le tuteur, ou
/// l'eleve adulte titulaire), son prenom, et la langue de communication que la
/// fiche connait (`null` : inconnue).
typedef DestinataireFiche = ({String profilId, String prenom, String? langue});

/// Le destinataire de la fiche [f], ou `null` sans titulaire lisible (prenom
/// masque, aucun tuteur) : alors aucun bouton.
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

/// La langue de l'application pour le code [langue] de la fiche ; `null`
/// quand elle n'est pas connue.
AppLocale? langueDuDestinataire(String? langue) => switch (langue) {
  'fr' => AppLocale.fr,
  'en' => AppLocale.en,
  'ar' => AppLocale.ar,
  _ => null,
};

/// Les boutons d'envoi de la fiche de [eleveId].
class EnvoiWhatsappPapier extends ConsumerStatefulWidget {
  /// Cree les boutons ; [image] peint la feuille de la fiche en PNG.
  const EnvoiWhatsappPapier({
    required this.eleveId,
    required this.image,
    super.key,
  });

  /// L'eleve.
  final String eleveId;

  /// La feuille peinte.
  final Future<Uint8List> Function() image;

  /// « Envoyer par WhatsApp ».
  static const Key cle = ValueKey<String>('exporter-whatsapp');

  /// « Ouvrir la conversation (texte seul) ».
  static const Key cleTexte = ValueKey<String>('exporter-whatsapp-texte');

  /// La phrase d'un telephone qui ne partage pas d'image.
  static const Key cleSansFichier = ValueKey<String>(
    'exporter-whatsapp-sans-fichier',
  );

  @override
  ConsumerState<EnvoiWhatsappPapier> createState() => _EtatEnvoi();
}

class _EtatEnvoi extends ConsumerState<EnvoiWhatsappPapier> {
  Uint8List? _png;
  String? _message;
  bool _demande = false;
  bool _echec = false;
  bool _enCours = false;

  /// La feuille et le message, prepares avant le toucher : le geste ne doit
  /// attendre aucun calcul (le presse-papiers et le menu de partage le
  /// refusent).
  Future<void> _preparer(DestinataireFiche d, String prenom) async {
    final AppLocale langue = langueDuDestinataire(d.langue) ?? AppLocale.fr;
    Traductions textes;
    try {
      textes = langue == LocaleSettings.currentLocale
          ? t
          : await langue.build();
    } on Object {
      textes = AppLocale.fr.buildSync();
    }
    if (!mounted) return;
    // « de » s'elide selon la langue du message, pas celle de l'ecran.
    final String message = textes.fichePartage.whatsapp.message(
      prenomTuteur: d.prenom,
      dePrenom: langue != AppLocale.fr
          ? prenom
          : commenceParVoyelle(prenom)
          ? "d'$prenom"
          : 'de $prenom',
    );
    try {
      final Uint8List png = await widget.image();
      if (!mounted) return;
      setState(() {
        _message = message;
        _png = png;
      });
    } on Object {
      // La fiche ne se fait pas (eleve parti, situation illisible) : la
      // feuille le dit au geste ; ici, aucun bouton qui ne peut pas aboutir.
      if (mounted) setState(() => _echec = true);
    }
  }

  void _dire(String phrase) =>
      ref.read(avisEphemereProvider.notifier).dire(phrase);

  /// Le numero du destinataire, lu au toucher seulement ; `null` (l'avis dit
  /// pourquoi) sans numero, sous masquage ou en echec.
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

  /// Ordinateur : la feuille copiee dans le presse-papiers, puis WhatsApp Web
  /// sur la conversation, avec le message.
  Future<void> _ordinateur(DestinataireFiche d) async {
    final Uint8List? png = _png;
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
      // Pas l'ouvreur unique ici : s'il echoue, il copie le lien en texte, ce
      // qui effacerait l'image du presse-papiers ; on dit plutot la verite.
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
  Future<void> _telephone(DestinataireFiche d) async {
    final Uint8List? png = _png;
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
            nomFichier: 'rewayah-fiche.png',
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

  /// Telephone : la conversation avec le message seul, par l'ouvreur unique.
  Future<void> _texteSeul(DestinataireFiche d) async {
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
    final FicheEleveDirection? fiche = ref
        .watch(ficheEleveDirectionProvider(widget.eleveId))
        .value;
    final DestinataireFiche? d = fiche == null
        ? null
        : destinataireFiche(fiche);
    final String? prenom = fiche?.prenom;
    final bool eligible =
        !_echec &&
        d != null &&
        prenom != null &&
        !(ref.watch(horsLigneProvider).value ?? false) &&
        ref.watch(portWhatsappDirectionProvider) != null &&
        (ref.watch(capacitesDirectionProvider).value ??
                CapacitesDirection.aucune)
            .a(CapaciteDirection.elevesVoirContact);
    if (!eligible) return const SizedBox.shrink();
    if (!_demande) {
      _demande = true;
      WidgetsBinding.instance.addPostFrameCallback((Duration _) {
        unawaited(_preparer(d, prenom));
      });
    }
    final bool telephone =
        ref.watch(systemeAppareilProvider) != SystemeAppareil.autre;
    final bool image =
        ref.watch(portPartageOffreProvider).niveau == NiveauPartage.image;
    final bool pret = _png != null && _message != null;
    final k = t.fichePartage;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.sm,
            children: <Widget>[
              if (!telephone || image)
                ActionPrincipale(
                  key: EnvoiWhatsappPapier.cle,
                  libelle: k.actions.whatsapp,
                  niveau: NiveauAction.secondaire,
                  pleineLargeur: false,
                  enCours: !pret || _enCours,
                  onPress: () =>
                      unawaited(telephone ? _telephone(d) : _ordinateur(d)),
                ),
              if (telephone)
                ActionPrincipale(
                  key: EnvoiWhatsappPapier.cleTexte,
                  libelle: k.actions.whatsappTexte,
                  niveau: NiveauAction.tertiaire,
                  pleineLargeur: false,
                  enCours: !pret || _enCours,
                  onPress: () => unawaited(_texteSeul(d)),
                ),
            ],
          ),
          if (telephone && !image) ...<Widget>[
            Ecart.vSm,
            Text(
              k.whatsapp.sansFichier,
              key: EnvoiWhatsappPapier.cleSansFichier,
              style: AppPalette.of(context).inkMuted.applyTo(
                Theme.of(context).textTheme.bodyMedium ?? const TextStyle(),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
