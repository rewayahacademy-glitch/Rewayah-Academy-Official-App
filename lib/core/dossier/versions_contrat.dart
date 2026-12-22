import '../domain/enums.dart';

/// La version des textes que l'on fait signer.
///
/// Une acceptation est enregistree avec sa version, et l'unicite en base porte
/// sur le triplet profil, sorte, version. Une nouvelle version est donc une
/// nouvelle ligne a signer ; une version deja signee n'est jamais reecrite.
///
/// **Attention** : `etat_dossier()` ne filtre pas la version du contrat ni
/// celle de l'accuse. Changer l'une de ces versions ne redemande donc la
/// signature qu'aux dossiers qui passent par `/attente` ; les comptes deja
/// actifs sont invites par `/tuteur/compte/consentements`, qui lit leurs
/// acceptations.
///
/// **Exception, le code de conduite** : depuis la migration
/// `20261021210400_pe_code_conduite_avant_activation.sql`, `etat_dossier()`
/// filtre sa version, et seulement la sienne. Sa cle `code_conduite_signe`
/// n'est vraie pour un enseignant que si son acceptation porte la version posee
/// dans `contract_required_versions` (`teacher_conduct_code`), celle que la
/// garde d'activation exige aussi. Lire [codeConduite] avant de changer cette
/// version.
///
/// Ne faire bouger une version qu'en meme temps que le contenu de `t.contrat`,
/// `t.accuse` ou `t.consentement.texte`, jamais separement.
abstract final class VersionsContrat {
  /// Ses textes (`t.contrat.pointEnregistrement`, `t.contrat.pointControle`,
  /// `t.accuse`) sont donc gardes tels quels, comme trace de ce qui a ete
  /// signe. Le contrat enseignant ne les affiche que si
  /// [politiqueControlePubliee] repasse a faux ; ils ne sont plus affiches
  /// ailleurs.
  static const String courante = '2026-09';

  /// Nouvelle version, parce que l'ancienne ([courante]) a pu etre vue par un
  /// compte reel.
  static const String textesJuridiques = '2026-10-jur';

  /// Cette version n'a jamais ete deployee en production (`main` porte
  /// seulement [courante]) : aucun compte reel ne l'a vue, et la regle des
  /// corrections A0/A3 autorise d'y faire entrer le texte A3 valide.
  static const String avecObservation = '2026-09-obs';

  /// Le code de conduite de l'enseignant, version definitive : texte valide
  /// par le directeur le 19/10/2026 (`t.codeConduite`). Il remplace la
  /// version provisoire `2026-10-cond` du 18/10 ; un enseignant qui avait
  /// accepte celle-ci doit accepter la nouvelle. La version requise est aussi
  /// posee en base (`contract_required_versions`, migration
  /// `20261019100000_pe_code_conduite_v2.sql`) ; la changer ici sans la
  /// changer la-bas fait refuser l'acceptation par le serveur.
  ///
  /// L'autre sens bloque davantage. Depuis
  /// `20261021210400_pe_code_conduite_avant_activation.sql`, la garde
  /// d'activation et `etat_dossier()` lisent la version de
  /// `contract_required_versions`. Monter cette version en base rouvre donc
  /// la section du code (`code_conduite_signe` faux) pour **chaque enseignant
  /// en attente** et bloque son activation
  /// (`contract_not_signed_current:teacher_conduct_code`). Et le client
  /// envoie toujours cette constante, que la policy refuse des qu'elle
  /// differe de la version requise : aucun enseignant en attente ne peut
  /// plus accepter, donc plus etre active, tant qu'une version de
  /// l'application portant la nouvelle constante n'est pas publiee. Les
  /// comptes deja actifs ne sont pas re-controles par la garde. Le test
  /// `test/core/dossier/versions_contrat_test.dart` compare cette constante
  /// a la derniere version posee par les migrations.
  static const String codeConduite = '2026-10-19';

  /// La duree de conservation des enregistrements dite par le texte signe. Elle
  /// fait partie du texte de la version : la changer demande une nouvelle
  /// version, jamais une lecture de la configuration au moment d'afficher.
  static const int dureeEnregistrementJours = 30;

  /// Garde-fou du contrat enseignant [textesJuridiques] : vrai depuis que la
  /// politique de controle des enseignants est publiee dans l'application.
  ///
  /// La clause des visites de controle de cette version fait « confirmer avoir
  /// recue » la politique. Elle est portee mot pour mot, avec les quatre
  /// valeurs de sa section 10, liee depuis la clause du contrat et rangee dans
  /// le profil de l'enseignant (`politique_controle.dart`). Un vrai enseignant
  /// signe donc [textesJuridiques].
  ///
  /// A remettre a faux si la politique cesse d'etre publiee : un vrai
  /// enseignant signerait alors de nouveau la version [courante] (ses textes
  /// d'origine, sans la clause).
  static const bool politiqueControlePubliee = true;

  /// La version a signer pour une sorte de texte.
  ///
  /// [demonstration] : le service du dossier est celui de la demonstration
  /// (`ServiceDossier.demonstration`), aucune signature reelle.
  /// [politiquePubliee] n'est injectable que pour les tests.
  static String pour(
    SorteContrat sorte, {
    bool demonstration = false,
    bool politiquePubliee = politiqueControlePubliee,
  }) => switch (sorte) {
    SorteContrat.conditionsTuteur => avecObservation,
    SorteContrat.contratEnseignant =>
      politiquePubliee || demonstration ? textesJuridiques : courante,
    SorteContrat.accuseEnregistrementControle => textesJuridiques,
    SorteContrat.codeConduiteEnseignant => codeConduite,
    // CADRE-ECRAN (07/11/2026) : aucune constante. La version du cadre est
    // celle que le serveur publie (`cadre_religieux_version_requise()`) et
    // que l'ecran lit avec le texte ; une constante cliente serait un second
    // chemin que la policy refuserait des la prochaine version.
    SorteContrat.cadreReligieuxEnseignant => throw UnsupportedError(
      'la version du cadre religieux se lit sur le serveur',
    ),
  };
}
