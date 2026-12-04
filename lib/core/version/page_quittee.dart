// C6-CHARGEMENT (03/12/2026) : savoir si la page part vraiment apres un
// rechargement demande. Le navigateur peut le refuser (question
// `beforeunload` d'un appel en cours, a laquelle la personne repond
// « Rester ») : sans `pagehide`, l'ecran de mise a jour reste et propose
// « Recharger » (`ecran_mise_a_jour.dart`). Hors web, la page ne part jamais.
export 'page_quittee_memoire.dart'
    if (dart.library.js_interop) 'page_quittee_web.dart';
