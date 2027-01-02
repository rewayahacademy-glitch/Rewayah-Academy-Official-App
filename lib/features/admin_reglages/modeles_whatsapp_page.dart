// Les modeles de messages WhatsApp : le texte de chacun, dans les trois langues,
// et « Modifier ». Atteinte depuis les reglages, rubrique Messages et
// notifications.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/admin/whatsapp_direction.dart';
import '../../core/fraicheur/avis_ephemere.dart';
import '../../core/gestion_eleves/reponse_geste.dart';
import '../../core/i18n/dates_appareil.dart';
import '../../core/i18n/isolat_bidi.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/carte_lignes.dart';
import '../../core/widgets/champ_etiquete.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/skeleton.dart';
import '../admin_admissions/ligne_whatsapp_direction.dart'
    show nomModeleWhatsapp;
import '../admin_personnes/dossier/feuille_confirmation.dart'
    show messageDeRefus;

/// La page des modeles WhatsApp.
class ModelesWhatsappPage extends StatelessWidget {
  /// Cree la page.
  const ModelesWhatsappPage({required this.onRetour, super.key});

  /// La fleche.
  final VoidCallback onRetour;

  @override
  Widget build(BuildContext context) => PageShell(
    titre: t.whatsapp.modeles.reglagesSection,
    onRetour: onRetour,
    mentionHorsLigne: true,
    child: const SectionModelesWhatsapp(),
  );
}

/// Chaque modele, ses champs, son texte dans les trois langues et « Modifier ».
/// Montree seulement quand le serveur rend les modeles (capacite
/// `reglages.generaux`).
class SectionModelesWhatsapp extends ConsumerWidget {
  /// Cree la section.
  const SectionModelesWhatsapp({super.key});

  /// La section (tests).
  static const Key cleSection = ValueKey<String>('regles-whatsapp');

  /// « Modifier » d'un modele dans une langue (tests).
  static Key cleModifier(String code, String langue) =>
      ValueKey<String>('regles-whatsapp-$code-$langue');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final m = t.whatsapp.modeles;
    final TextTheme textes = Theme.of(context).textTheme;
    final AsyncValue<List<ModeleReglage>> lecture = ref.watch(
      modelesWhatsappReglagesProvider,
    );
    final List<ModeleReglage>? modeles = lecture.value;
    if (lecture.hasError && modeles == null) {
      return EmptyState(
        message: t.admin.reglages.erreur,
        icone: AppIcons.avertissement,
        libelleAction: t.commun.reessayer,
        onAction: () => ref.invalidate(modelesWhatsappReglagesProvider),
      );
    }
    if (modeles == null) return const Skeleton.liste(lignes: 4);
    if (modeles.isEmpty) return const SizedBox.shrink();
    return Column(
      key: cleSection,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(m.reglagesIntro, style: textes.bodyMedium),
        Ecart.vMd,
        CarteLignes(
          lignes: <Widget>[
            for (final ModeleReglage x in modeles) _LigneModele(modele: x),
          ],
        ),
      ],
    );
  }
}

class _LigneModele extends ConsumerWidget {
  const _LigneModele({required this.modele});

  final ModeleReglage modele;

  String _libelleLangue(String l) => switch (l) {
    'en' => t.whatsapp.modeles.langues.en,
    'ar' => t.whatsapp.modeles.langues.ar,
    _ => t.whatsapp.modeles.langues.fr,
  };

  Future<void> _modifier(
    BuildContext context,
    WidgetRef ref,
    String langue,
  ) async {
    final ProviderContainer conteneur = ProviderScope.containerOf(
      context,
      listen: false,
    );
    await AppBottomSheet.ouvrir<void>(
      context,
      titre: isolerSens(nomModeleWhatsapp(modele.code)),
      constructeur: (BuildContext _) => UncontrolledProviderScope(
        container: conteneur,
        child: _FeuilleModele(
          modele: modele,
          langue: langue,
          libelleLangue: _libelleLangue(langue),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final m = t.whatsapp.modeles;
    final TextTheme textes = Theme.of(context).textTheme;
    final FaitWhatsapp? f = modele.modifie;
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(nomModeleWhatsapp(modele.code), style: textes.titleSmall),
          if (modele.variables.isNotEmpty)
            Text(
              m.champs(
                liste: modele.variables.map((String v) => '{$v}').join(', '),
              ),
              style: textes.bodySmall,
            ),
          if (f != null && f.le != null)
            Text(
              m.modifiePar(par: isolerSens(f.par), le: dateHeureDuGeste(f.le!)),
              style: textes.bodySmall,
            ),
          for (final String l in const <String>['fr', 'en', 'ar'])
            if (modele.textes[l] != null) ...<Widget>[
              Ecart.vSm,
              Text(_libelleLangue(l), style: textes.labelMedium),
              Directionality(
                textDirection: l == 'ar'
                    ? TextDirection.rtl
                    : TextDirection.ltr,
                child: Text(modele.textes[l]!, style: textes.bodyMedium),
              ),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: LienFleche(
                  key: SectionModelesWhatsapp.cleModifier(modele.code, l),
                  libelle: m.modifier,
                  fleche: false,
                  onPress: () => _modifier(context, ref, l),
                ),
              ),
            ],
        ],
      ),
    );
  }
}

class _FeuilleModele extends ConsumerStatefulWidget {
  const _FeuilleModele({
    required this.modele,
    required this.langue,
    required this.libelleLangue,
  });

  final ModeleReglage modele;
  final String langue;
  final String libelleLangue;

  @override
  ConsumerState<_FeuilleModele> createState() => _EtatFeuilleModele();
}

class _EtatFeuilleModele extends ConsumerState<_FeuilleModele> {
  late final TextEditingController _texte = TextEditingController(
    text: widget.modele.textes[widget.langue] ?? '',
  );
  // Gardee apres un echec (le renvoi ne fait pas deux ecritures).
  String _cle = const Uuid().v4();
  bool _enCours = false;
  String? _erreur;

  @override
  void dispose() {
    _texte.dispose();
    super.dispose();
  }

  Future<void> _enregistrer() async {
    final PortModelesWhatsapp? port = ref.read(portModelesWhatsappProvider);
    if (port == null || _enCours) return;
    final m = t.whatsapp.modeles;
    setState(() {
      _enCours = true;
      _erreur = null;
    });
    try {
      await port.modifier(
        widget.modele.code,
        widget.langue,
        _texte.text,
        cle: _cle,
      );
      _cle = const Uuid().v4();
      ref.read(avisEphemereProvider.notifier).reussite(m.enregistre);
      ref.invalidate(modelesWhatsappReglagesProvider);
      ref.invalidate(modelesWhatsappEleveProvider);
      if (mounted) Navigator.of(context).pop();
    } on GesteRefuse catch (e) {
      _cle = const Uuid().v4();
      final Object? inconnus = e.params['inconnus'];
      setState(() {
        _enCours = false;
        _erreur = inconnus is List && inconnus.isNotEmpty
            ? m.champsInconnus(
                liste: inconnus.map((Object? v) => '{$v}').join(', '),
              )
            : e.params['champ'] == 'crochets'
            ? m.crochets
            : messageDeRefus(e);
      });
    } on Object catch (e) {
      setState(() {
        _enCours = false;
        _erreur = messageDeRefus(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = t.whatsapp.modeles;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (widget.modele.variables.isNotEmpty)
          Text(
            m.champs(
              liste: widget.modele.variables
                  .map((String v) => '{$v}')
                  .join(', '),
            ),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        Ecart.vSm,
        ChampEtiquete(
          libelle: '${m.champTexte} (${widget.libelleLangue})',
          controller: _texte,
          maxLines: 10,
          erreur: _erreur,
          directionTexte: widget.langue == 'ar'
              ? TextDirection.rtl
              : TextDirection.ltr,
        ),
        Ecart.vMd,
        ActionPrincipale(
          libelle: m.enregistrer,
          pleineLargeur: false,
          enCours: _enCours,
          onPress: _enregistrer,
        ),
      ],
    );
  }
}
