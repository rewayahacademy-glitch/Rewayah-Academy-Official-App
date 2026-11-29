import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/accessibilite/texte_sans_coupure.dart';
import '../../../core/candidature/nom_latin.dart';
import '../../../core/i18n/strings.g.dart';
import '../../../core/identite/nom_a_verifier.dart';
import '../../../core/identite/nom_propre.dart';
import '../../../core/identite/question_nom.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/champ_etiquete.dart';
import '../brouillon_inscription.dart';
import '../inscription_page.dart';

/// `/inscription/identite` : prenom et nom, erreurs sous les champs.
///
/// Une question de plus, seulement pour le candidat enseignant dont le nom
/// saisi n'est pas en alphabet latin : « Votre nom en lettres latines », avec
/// une proposition de translitteration que la personne corrige ou confirme
/// (decision du directeur du 23/10/2026). La proposition n'est jamais envoyee
/// d'elle-meme : seul le texte qui reste dans ce champ, a « Continuer », part
/// au serveur apres l'inscription.
class IdentiteEtape extends ConsumerStatefulWidget {
  /// Cree l'etape.
  const IdentiteEtape({super.key});

  @override
  ConsumerState<IdentiteEtape> createState() => _IdentiteEtapeState();
}

class _IdentiteEtapeState extends ConsumerState<IdentiteEtape> {
  static const String _route = Routes.inscriptionIdentite;

  late final TextEditingController _prenom;
  late final TextEditingController _nom;
  late final TextEditingController _nomLatin;

  /// Les erreurs ne s'affichent qu'apres une premiere tentative.
  bool _tente = false;

  /// La personne a ecrit dans le champ latin : la proposition ne le remplace
  /// plus.
  bool _latinModifie = false;

  /// V1-NOMS-DOUBLES (directeur, 29/11/2026) : la question en attente (un nom
  /// ecrit deux fois, le nom dans le prenom), la reponse en cours et les motifs
  /// auxquels la personne a repondu « c'est voulu ». Jamais de correction sans
  /// reponse.
  ConstatNom? _constat;
  ReponseNom? _reponseNom;
  bool _reponseDemandee = false;
  Set<MotifNom> _acceptes = <MotifNom>{};

  @override
  void initState() {
    super.initState();
    final BrouillonInscription brouillon = ref.read(
      brouillonInscriptionProvider,
    );
    _prenom = TextEditingController(text: brouillon.prenom);
    _nom = TextEditingController(text: brouillon.nom);
    _nomLatin = TextEditingController(text: brouillon.nomLatin);
    // Un nom latin deja confirme (retour depuis le recapitulatif) est garde.
    _latinModifie = brouillon.nomLatin.isNotEmpty;
  }

  /// L'attente qui suit la derniere frappe : le brouillon n'est ecrit qu'une
  /// fois la saisie posee. Ce n'est pas un mouvement (aucune animation), donc
  /// pas un jeton d'`AppMouvement`.
  Timer? _attenteBrouillon;

  static const Duration _delaiBrouillon = Duration(
    microseconds: 400 * Duration.microsecondsPerMillisecond,
  );

  /// Defaut 1.8 : le prenom et le nom saisis sont gardes dans le brouillon
  /// pendant la saisie, pas seulement a « Continuer ». Un rechargement avant
  /// « Continuer » ne les perd plus. Le nom en lettres latines, qui n'est
  /// qu'une proposition tant que la personne n'a pas confirme, n'est pas
  /// touche ici.
  void _garderBrouillon() {
    _attenteBrouillon?.cancel();
    _attenteBrouillon = Timer(_delaiBrouillon, () {
      if (!mounted) return;
      final BrouillonInscription b = ref.read(brouillonInscriptionProvider);
      ref
          .read(brouillonInscriptionProvider.notifier)
          .saisirIdentite(
            prenom: _prenom.text,
            nom: _nom.text,
            nomLatin: b.nomLatin,
          );
    });
  }

  @override
  void dispose() {
    _attenteBrouillon?.cancel();
    _prenom.dispose();
    _nom.dispose();
    _nomLatin.dispose();
    super.dispose();
  }

  bool get _enseignant =>
      ref.read(brouillonInscriptionProvider).usage ==
      UsageInscription.enseignant;

  /// La question de plus est posee : candidat enseignant, nom d'une autre
  /// ecriture.
  bool get _demande =>
      _enseignant && nomDemandeEcritureLatine('${_prenom.text} ${_nom.text}');

  /// Le nom change : tant que la personne n'a pas ecrit dans le champ latin, il
  /// suit la proposition.
  void _surNom() {
    if (_enseignant && !_latinModifie) {
      _nomLatin.text = proposerNomLatin('${_prenom.text} ${_nom.text}');
    }
    _garderBrouillon();
    setState(() {
      _constat = null;
      _reponseNom = null;
      _reponseDemandee = false;
    });
  }

  /// NOM-PROPRE (INCIDENT-CANDIDATS, 14/11/2026) : vide, la reponse est
  /// demandee ; sinon, des lettres, sans chiffres ni signes (la regle du
  /// serveur, `private.nom_propre_valide`).
  String? _erreur(TextEditingController champ, String enLettres) {
    if (!_tente) return null;
    if (champ.text.trim().isEmpty) return t.inscription.champRequis;
    return nomPropreValide(champ.text) ? null : enLettres;
  }

  String? get _erreurLatin => _tente && !nomEstLatin(_nomLatin.text)
      ? t.inscription.nomLatin.erreur
      : null;

  void _continuer() {
    _attenteBrouillon?.cancel();
    if (!nomPropreValide(_prenom.text) || !nomPropreValide(_nom.text)) {
      setState(() => _tente = true);
      return;
    }
    // V1-NOMS-DOUBLES : une question avant d'envoyer, jamais une correction
    // seule. La reponse a la question en attente est appliquee ici.
    final VerificationNom verif = verifierNom(
      _prenom.text,
      _nom.text,
      acceptes: _acceptes,
      reponse: _reponseNom,
    );
    final bool sansReponse = _constat != null && _reponseNom == null;
    _acceptes = verif.acceptes;
    _reponseNom = null;
    if (verif.prenom != _prenom.text.trim() || verif.nom != _nom.text.trim()) {
      _prenom.text = verif.prenom;
      _nom.text = verif.nom;
      if (_enseignant && !_latinModifie) {
        _nomLatin.text = proposerNomLatin('${verif.prenom} ${verif.nom}');
      }
    }
    if (!verif.termine) {
      setState(() {
        _constat = verif.constat;
        _reponseDemandee = sansReponse;
      });
      return;
    }
    if (_constat != null) {
      setState(() => _constat = null);
    }
    if (_demande && !nomEstLatin(_nomLatin.text)) {
      setState(() => _tente = true);
      return;
    }
    ref
        .read(brouillonInscriptionProvider.notifier)
        .saisirIdentite(
          prenom: _prenom.text,
          nom: _nom.text,
          nomLatin: _demande ? _nomLatin.text : '',
        );
    avancerDepuis(context, ref.read(brouillonInscriptionProvider), _route);
  }

  @override
  Widget build(BuildContext context) {
    exigerEtapesPrecedentes(
      context,
      ref.watch(brouillonInscriptionProvider),
      _route,
    );
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final UsageInscription? usage = ref
        .watch(brouillonInscriptionProvider)
        .usage;
    return CoquilleEtape(
      route: _route,
      // UX-024 (FOYER-UX, 06/11/2026) : le parent tapait le nom de l'enfant.
      question: usage == UsageInscription.famille
          ? t.inscription.identiteQuestionFamille
          : t.inscription.identiteQuestion,
      // K-47 : seul l'enseignant depose une piece ; le tuteur n'en entend pas
      // parler. CAND-04 : l'enseignant est un candidat (avec ou sans code), la
      // phrase d'accueil precede la raison. UX-024 : le parent lit que ce nom
      // est le sien, pas celui de l'enfant.
      explication: switch (usage) {
        UsageInscription.enseignant =>
          // CANDIDATURE-UX (directeur, 14/11/2026) : dire des l'accueil que
          // candidater est gratuit.
          '${t.inscription.candidat.accueil} '
              '${t.inscription.candidat.gratuit} '
              '${t.inscription.identiteRaison}',
        UsageInscription.famille => t.inscription.identiteAideFamille,
        _ => null,
      },
      libelleAction: t.commun.continuer,
      onAction: _continuer,
      onRetour: reculerDepuis(
        context,
        ref.watch(brouillonInscriptionProvider),
        _route,
      ),
      enfant: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            ChampEtiquete(
              libelle: t.inscription.prenom,
              obligatoire: true,
              cleChamp: const Key('inscription-prenom'),
              controller: _prenom,
              onChanged: (String _) => _surNom(),
              textCapitalization: TextCapitalization.words,
              actionClavier: TextInputAction.next,
              remplissage: const <String>[AutofillHints.givenName],
              erreur: _erreur(_prenom, t.inscription.nomEnLettresPrenom),
            ),
            Ecart.vLg,
            ChampEtiquete(
              libelle: t.inscription.nom,
              obligatoire: true,
              cleChamp: const Key('inscription-nom'),
              controller: _nom,
              onChanged: (String _) => _surNom(),
              onSubmitted: (String _) {
                if (!_demande) {
                  _continuer();
                }
              },
              textCapitalization: TextCapitalization.words,
              actionClavier: _demande
                  ? TextInputAction.next
                  : TextInputAction.done,
              remplissage: const <String>[AutofillHints.familyName],
              erreur: _erreur(_nom, t.inscription.nomEnLettresNom),
              // NOM-PROPRE : le candidat enseignant enverra une piece
              // d'identite ; la famille n'en entend pas parler (K-47).
              aide: _enseignant ? t.inscription.commeSurLaPiece : null,
            ),
            if (_constat != null) ...<Widget>[
              Ecart.vXl,
              QuestionNom(
                key: ValueKey<MotifNom>(_constat!.motif),
                constat: _constat!,
                sujet: SujetNom.soi,
                reponseManquante: _reponseDemandee,
                onReponse: (ReponseNom? r) => _reponseNom = r,
              ),
            ],
            if (_demande) ...<Widget>[
              Ecart.vXl,
              // Pourquoi on le demande, avant le champ (K-58).
              TexteSansCoupure(
                t.inscription.nomLatin.raison,
                key: const Key('inscription-nom-latin-raison'),
                style: palette.inkMuted.applyTo(
                  textes.bodyMedium ?? const TextStyle(),
                ),
              ),
              Ecart.vSm,
              ChampEtiquete(
                libelle: t.inscription.nomLatin.libelle,
                obligatoire: true,
                cleChamp: const Key('inscription-nom-latin'),
                controller: _nomLatin,
                onChanged: (String _) {
                  _latinModifie = true;
                  setState(() {});
                },
                onSubmitted: (String _) => _continuer(),
                // Un nom latin se lit de gauche a droite, quelle que soit la
                // langue de l'ecran.
                directionTexte: TextDirection.ltr,
                textCapitalization: TextCapitalization.words,
                actionClavier: TextInputAction.done,
                aide: t.inscription.nomLatin.aide,
                erreur: _erreurLatin,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
