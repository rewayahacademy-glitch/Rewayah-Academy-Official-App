// C6-CHARGEMENT, reprise du pilote (04/12/2026) : la zone sure du bas telle
// que la page HTML la mesure (`env(safe-area-inset-bottom)`, posee par
// `web/index.html` sur `window.rewayahZoneSureBas`, en points CSS). Flutter
// web ne la recoit pas toujours ; la scene pleine prend la plus grande des
// deux, pour garder le pied hors de la zone du geste de retour a l'accueil.
// Hors web : 0, seule la vue compte.
export 'zone_sure_bas_memoire.dart'
    if (dart.library.js_interop) 'zone_sure_bas_web.dart';
