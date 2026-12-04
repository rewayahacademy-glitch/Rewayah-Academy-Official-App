// C6-CHARGEMENT, revue finale (04/12/2026) : « Mettre a jour » pose une
// marque dans `sessionStorage` (`rewayah.ouverture.miseAJour`) juste avant
// le rechargement. L'ouverture HTML qui suit la lit des sa premiere ligne
// et dit « Mise a jour de l'application » jusqu'a la premiere image (au lieu
// de « Ouverture », puis « Mise a jour », puis « Ouverture ») ; l'ecran de
// demarrage Flutter la lit aussi, pour garder la meme phrase au passage. La
// page l'efface a la premiere image. Hors web : rien.
export 'marque_mise_a_jour_memoire.dart'
    if (dart.library.js_interop) 'marque_mise_a_jour_web.dart';
