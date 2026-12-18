// H19-E (S1-1, 18/12/2026) : une adresse qui arrive dans la page deja
// ouverte vient-elle d'ailleurs (une alerte du telephone touchee, un lien
// colle dans la barre d'adresse), ou d'un retour dans l'historique de
// l'application ? Le navigateur donne les deux par le meme evenement
// (`popstate`) ; seule l'entree qu'il quitte le dit : Flutter marque chacune
// des siennes (`serialCount`), une adresse venue d'ailleurs n'en a pas. La
// sonde est dans `web/push_client.js` (`window.rewayahNavigation`), lue ici.
// Hors du web, rien n'arrive d'ailleurs par ce chemin. Meme motif que
// `historique_navigateur.dart`.
export 'navigation_externe_memoire.dart'
    if (dart.library.js_interop) 'navigation_externe_web.dart';
