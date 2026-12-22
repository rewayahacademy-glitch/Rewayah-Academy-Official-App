import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Le budget de mouvement de l'application.
///
/// Source : `docs/archive/2026-09-pre-remise-a-plat/design/04-systeme-mouvement.md`, valeurs resumees dans
/// `docs/archive/2026-09-pre-remise-a-plat/produit/design-tokens.md` section 11.
///
/// **C'est le seul fichier du depot autorise a poser une duree d'animation
/// litterale ou a nommer une [Curve]** : `tool/verifier_jetons.dart` echoue sur
/// tout `Duration(milliseconds: ...)` et tout `Curves.` ailleurs dans `lib/`.
/// Les durees metier, elles, restent libres : une pause de priere en minutes ou
/// un cache de vingt-quatre heures ne sont pas du mouvement.
///
/// Le mouvement a une fonction : expliquer un changement, donner un retour,
/// maintenir la continuite dans l'espace. Un mouvement qui ne fait aucun des
/// trois se retire.
abstract final class AppMouvement {
  /// La pression d'un element. Tenu par `Pressable`.
  static const Duration retourTactile = Duration(milliseconds: 100);

  /// S0.2c (pilote, 24/10/2026) : les surimpressions de la salle plein ecran
  /// se masquent apres ce temps sans geste. SALLE-UN-SEUL-CORPS (directeur,
  /// 11/12/2026 : « l'ile, la barre et le mushaf appartiennent a un seul
  /// corps ») : deux secondes, l'ile et les commandes ensemble.
  static const Duration masquageSalle = Duration(seconds: 2);

  /// Bascule, case cochee, pastille qui change d'etat, survol.
  static const Duration micro = Duration(milliseconds: 120);

  /// Une ligne qui entre ou sort d'une liste, un bandeau, un retour local.
  static const Duration apparition = Duration(milliseconds: 180);

  /// Passage d'une page a l'autre.
  static const Duration navigation = Duration(milliseconds: 220);

  /// MUSHAF-FLUIDE (10/12/2026) : apres un tour de page du mushaf, le temps
  /// laisse a l'animation du feuilletage (environ 700 ms, ressort de
  /// `PageScrollPhysics`) avant de mesurer les pages voisines : la mesure ne
  /// tombe jamais dans une image du tour.
  static const Duration preparationPagesVoisines = Duration(milliseconds: 800);

  /// MUSHAF-FLUIDE : entre deux pages voisines mesurees, une image libre : la
  /// preparation ne bloque jamais l'ecran plus d'une page a la fois.
  static const Duration preparationEntrePages = Duration(milliseconds: 50);

  /// Combien de temps un retour du navigateur colore la transition qui le
  /// suit : plus que la plus longue sortie de page (2/3 de 280 ms).
  static const Duration fenetreRetourNavigateur = Duration(milliseconds: 600);

  /// TRANSITIONS (11/11/2026) : descente vers un detail sur telephone (axe
  /// partage, 250 a 300 ms) ; sur ordinateur, [navigation]. Sortie environ
  /// 2/3 (`AppTransitions.sortieDe`).
  static const Duration descente = Duration(milliseconds: 280);

  /// Ouverture d'une feuille de bas d'ecran.
  static const Duration feuilleOuverture = Duration(milliseconds: 180);

  /// Fermeture d'une feuille. **La sortie est toujours plus courte que
  /// l'entree**, d'environ un tiers.
  static const Duration feuilleFermeture = Duration(milliseconds: 120);

  /// Decalage entre deux elements d'une liste echelonnee (A-13, 17/10/2026).
  static const Duration echelon = Duration(milliseconds: 35);

  /// Attente entre la derniere frappe d'un champ de recherche et la requete
  /// (HORLOGE-ET-LIEU, choix de la ville) : le temps de finir un mot.
  static const Duration delaiFrappe = Duration(milliseconds: 300);

  /// Un doigt pose dans ce temps apres un defilement l'arrete, sans amorcer
  /// une selection de texte (`SelectionRacine`).
  static const Duration reposApresDefilement = Duration(milliseconds: 250);

  /// Attente entre la derniere lettre et la recherche des listes de la gestion
  /// des eleves (directeur, 29/11/2026 : la recherche partait en cours de
  /// frappe). La touche « Rechercher » du clavier part tout de suite.
  static const Duration delaiRecherche = Duration(milliseconds: 500);

  /// C3 PHOTOS DU CHAT (03/12/2026) : les miniatures d'un fil dont l'adresse
  /// ne se lit pas dans le navigateur se demandent au serveur ensemble ; une
  /// bulle en echec attend au plus ce delai les autres bulles du meme fil
  /// (consigne 29 : une demande groupee, jamais une par image). Deux images
  /// a 60 Hz : invisible a l'oeil.
  static const Duration regroupementSecoursImages = Duration(milliseconds: 32);

  /// Plafond absolu. Une animation plus longue que ca n'explique plus, elle
  /// fait attendre.
  static const Duration plafond = Duration(milliseconds: 400);

  /// La disparition d'un element : l'opacite part avant la hauteur.
  static const Duration disparitionOpacite = Duration(milliseconds: 120);

  /// Periode d'un battement complet de la pulsation d'`ELV-02`.
  ///
  /// **Hors du budget de transition, et c'est voulu** : le plafond de 400 ms
  /// borne ce qui explique un changement, pas ce qui signale une imminence en
  /// continu. Un battement de 400 ms serait une alarme.
  ///
  /// **Un seul element peut pulser a l'ecran**, et c'est celui-la : le bloc
  /// "cours dans moins de 5 minutes". Deux pulsations simultanees annulent le
  /// sens des deux (`04-systeme-mouvement.md` section 4).
  static const Duration pulsation = Duration(milliseconds: 1200);

  /// Periode d'un battement complet du point de la pastille « En direct »
  /// (ON-AIR-1, demande du directeur du 01/10/2026 : cycle d'environ 1,5 s).
  ///
  /// **Hors du budget de transition**, comme [pulsation] : elle signale un
  /// etat qui dure, elle n'explique pas un changement. Plus lente que
  /// [pulsation] (1,2 s, imminence) pour que les deux ne se confondent pas.
  static const Duration pulsationDirect = Duration(milliseconds: 1500);

  /// Periode d'un passage du reflet lent sur un squelette de chargement
  /// (FLUIDITE-1, `docs/current/DECISION-FLUIDITE-2026-11-07.md` §2 : « un
  /// reflet lumineux lent qui traverse les blocs »).
  ///
  /// **Hors du budget de transition** : une boucle d'attente, qui dure tant
  /// que l'attente dure (la decision leve le plafond de 400 ms pour elle).
  /// Plus lente que [pulsationDirect] : le reflet accompagne, il n'alerte pas.
  /// Aucune boucle sous mouvement reduit.
  static const Duration refletSquelette = Duration(milliseconds: 1800);

  /// Periode d'un tour des ondes de la scene d'attente de la salle
  /// (`SceneAttente`, directeur, 11/11/2026 : « des effets et animations
  /// hypnotisants pour faciliter l'attente »).
  ///
  /// **Hors du budget de transition**, comme [refletSquelette] : une boucle
  /// d'attente, qui dure tant que l'attente dure. Tres lente (une onde met
  /// huit secondes a traverser la scene) : elle apaise, elle n'alerte pas ;
  /// aucun clignotement. Aucune boucle sous mouvement reduit : les ondes
  /// restent posees.
  static const Duration ondeAttente = Duration(milliseconds: 8000);

  /// La coche de reussite d'`ActionPrincipale` (FLUIDITE-1, decision §2 :
  /// « une reussite se voit ») : le temps ou elle reste lisible, entre son
  /// entree ([apparition]) et sa sortie ([disparitionOpacite]). Jouee une
  /// seule fois, apres la confirmation du serveur ; total sous la seconde.
  static const Duration reussiteMaintien = Duration(milliseconds: 600);

  /// L'entree de l'illustration « la porte et la lumiere » sur la surface de
  /// marque (parcours d'entree, decision du directeur du 25/10/2026,
  /// `docs/current/PARCOURS-ENTREE-2026-10-25.md` §3) : le symbole se dessine,
  /// la porte s'ouvre, la lumiere sort et s'etire au sol, les pas et la
  /// lanterne apparaissent. **Une fois, 1,5 s au plus, jamais en boucle**,
  /// puis la scene reste immobile. **Hors du budget de transition**, comme
  /// [pulsation] : elle raconte l'arrivee, elle n'explique pas un changement.
  /// En mouvement reduit, la meme duree en fondus seuls, meme image finale.
  static const Duration entreeIllustration = Duration(milliseconds: 1500);

  // TRANSITIONS-SALLE (directeur, 11/11/2026, avis du pilote retenu par le
  // garde-cap ; `docs/current/UX_REVIEW_TRANSITIONS-SALLE.md`). Les jetons
  // des transitions de la salle, nommes par leur role : ce qui SE DEPLACE
  // (panneau, feuille, ile, annonce) suit [ressortDeplacement], un ressort
  // sans rebond ; ce qui APPARAIT seulement suit [courbeFondu]. La sortie
  // dure environ les deux tiers de l'entree ; l'ordinateur, plus court.

  /// Le moment de l'arche : l'ecran s'assombrit et la porte s'ouvre. Il ne
  /// habille plus l'entree en salle (SALLE-1C : l'attente est l'avant-salle,
  /// avec l'image et le micro) ; la duree reste celle des scenes de Praxis qui
  /// l'emploient. Une fois, puis la scene reste immobile. Hors du budget de transition, comme
  /// [entreeIllustration] : elle raconte l'arrivee.
  static const Duration entreeArche = Duration(milliseconds: 700);

  /// PRAXIS-PANCARTE (directeur, 11/12/2026 : « praxis devra faire des
  /// mouvements avec et ne pas rester fige ») : Praxis leve sa pancarte a son
  /// apparition. Une fois, sur [ressortDeplacement] (aucun rebond dans la
  /// salle) ; la meme duree que [entreeArche], celle des scenes de Praxis.
  static const Duration leveePancarte = entreeArche;

  /// PRAXIS-PANCARTE : il la baisse quand il disparait, sur [sortie]. Les
  /// deux tiers de la levee, comme toute sortie de la salle.
  static const Duration baissePancarte = Duration(milliseconds: 460);

  /// PRAXIS-PANCARTE : la phrase change, il retourne la pancarte sur son
  /// manche (un demi-tour, la phrase change au milieu), sur
  /// [courbeRetournementPancarte].
  static const Duration retournementPancarte = Duration(milliseconds: 480);

  /// PRAXIS-PANCARTE : la courbe du retournement, douce aux deux bouts : le
  /// panneau passe de profil au milieu du tour, la ou la phrase change.
  static const Curve courbeRetournementPancarte = Curves.easeInOut;

  /// PRAXIS-PANCARTE : un aller et retour du balancement de la pancarte,
  /// deux respirations de Praxis (il respire une fois toutes les trois
  /// secondes, `praxis_reference.dart`). Une boucle d'attente, hors du
  /// budget de transition, comme [ondeAttente] ; aucune sous mouvement
  /// reduit.
  static const Duration balancementPancarte = Duration(milliseconds: 6000);

  /// La passation de l'arche a la salle prete : un voile qui s'efface. La
  /// salle est deja la, entiere et utilisable, sous le voile.
  static const Duration passageArche = Duration(milliseconds: 150);

  /// La sortie de la salle (volontaire ou subie) : un fondu court, rien
  /// d'autre. Jamais une porte qui se referme.
  static const Duration sortieSalle = Duration(milliseconds: 150);

  /// Un deplacement qui entre (feuille du telephone, ile, annonce, salle qui
  /// se redeplie depuis l'ile).
  static const Duration deplacementEntree = Duration(milliseconds: 280);

  /// Un deplacement qui sort : les deux tiers de [deplacementEntree].
  static const Duration deplacementSortie = Duration(milliseconds: 190);

  /// Un panneau de l'ordinateur qui s'ouvre (plus court qu'au telephone).
  static const Duration deplacementEntreeOrdinateur = Duration(
    milliseconds: 240,
  );

  /// Un panneau de l'ordinateur qui se ferme.
  static const Duration deplacementSortieOrdinateur = Duration(
    milliseconds: 160,
  );

  /// Un fondu qui entre (un support remplace un autre, le contenu d'un
  /// panneau qui s'ouvre).
  static const Duration fonduEntree = Duration(milliseconds: 200);

  /// Un fondu qui sort.
  static const Duration fonduSortie = Duration(milliseconds: 130);

  /// SCENE-CLASSE (11/11/2026) : le temps qu'un visage parti garde sa place
  /// dans la grille, attenue, avant de partir pour de bon. Une reconnexion
  /// plus courte (reseau qui saute, onglet recharge) ne fait pas danser la
  /// grille. Ce n'est pas un mouvement : « Reduire les animations » le garde.
  static const Duration graceDepartVisage = Duration(seconds: 3);

  /// Le leger retrecissement de la salle vers l'ile (et son retour) : la
  /// salle part a cette echelle, en haut de l'ecran, ou vit l'ile.
  static const double echelleVersIle = 0.94;

  /// La part de leur hauteur dont une annonce de tete descend en entrant.
  static const double glisseAnnonce = 0.4;

  /// Nombre de battements du point « En direct » avant qu'il reste fixe :
  /// trois fois [pulsationDirect], soit 4,5 s, **sous les cinq secondes** au
  /// dela desquelles WCAG 2.2.2 exige une commande d'arret. Le mot « En
  /// direct » reste, le point reste, seul le battement s'arrete.
  static const int battementsDirect = 3;

  /// Rayon maximal du halo du point « En direct », en multiple du diametre du
  /// point (ON-AIR-1). Le halo grossit de 1 a 1 + cette valeur en s'effacant.
  static const double ampleurHaloDirect = 1.2;

  /// Opacite de depart du halo du point « En direct », avant qu'il s'efface.
  /// Posee sur le halo seul, jamais sur le texte.
  static const double opaciteHaloDirect = 0.45;

  /// NAV-REFONTE (09/11/2026), halo du cercle Compte : un tour de lumiere
  /// d'une alerte urgente (rapide). **Hors du budget de transition**, comme
  /// [pulsationDirect] : il signale un etat. [toursHaloUrgent] tours, 4,8 s,
  /// sous les cinq secondes de WCAG 2.2.2, puis une lueur fixe.
  static const Duration tourHaloUrgent = Duration(milliseconds: 1200);

  /// Nombre de tours de la lumiere d'une alerte urgente.
  static const int toursHaloUrgent = 4;

  /// Halo d'une nouveaute a lire : un seul tour, qui ralentit, puis une lueur
  /// fixe.
  static const Duration tourHaloNouveau = Duration(milliseconds: 2000);

  /// Halo de la salle ouverte (etape 2b, 10/11/2026) : une respiration
  /// lente de la lumiere, [respirationsHalo] fois (4,8 s, sous les cinq
  /// secondes de WCAG 2.2.2), puis une lueur fixe. Hors du budget de
  /// transition : il signale un etat.
  static const Duration respirationHalo = Duration(milliseconds: 2400);

  /// Nombre de respirations de la salle ouverte.
  static const int respirationsHalo = 2;

  /// Halo « a preparer » (2a-bis, 11/11/2026) : [toursHaloAPreparer] tours
  /// qui ralentissent, plus lents que l'urgence (3,2 s, sous les cinq
  /// secondes de WCAG 2.2.2), puis une lueur fixe.
  static const Duration tourHaloAPreparer = Duration(milliseconds: 1600);

  /// Nombre de tours de la lumiere « a preparer ».
  static const int toursHaloAPreparer = 2;

  /// LUMIERE-DOUCE (directeur, 11/11/2026) : la lumiere autour d'une carte
  /// (`LumiereAutour`, `HaloLumiere` en rectangle) tourne deux fois plus
  /// lentement que le cercle Compte en urgence ([tourHaloUrgent]), quelle que
  /// soit sa nature, puis reste en lueur fixe tres legere. Le cercle Compte
  /// garde ses propres durees.
  static const Duration tourHaloCarte = Duration(milliseconds: 2400);

  /// VISAGES (directeur, 12/11/2026, point 9) : une vague de la lumiere de
  /// l'orateur, du bord du cadre vers son centre (`HaloLumiere.voix`).
  /// **Hors du budget de transition** : elle dure tant que la personne parle
  /// (le signal « parle » de la visio), jamais quand elle se tait ; lente,
  /// sans clignotement (WCAG 2.3.1). Mouvement reduit : aucune vague, une
  /// bordure `borderStrong` fixe.
  static const Duration vagueParole = Duration(milliseconds: 1800);

  /// Nombre de tours de la lumiere d'une carte : moins que le cercle Compte
  /// ([toursHaloUrgent]) ; 4,8 s en tout, sous les cinq secondes de WCAG
  /// 2.2.2.
  static const int toursHaloCarte = 2;

  /// Le retournement unique de la photo vers l'icone d'etat, puis retour
  /// (decision du directeur du 09/11/2026). Aucun retournement sous mouvement
  /// reduit : la pastille seule.
  static const Duration retournementHalo = Duration(milliseconds: 1000);

  /// Temps d'affichage d'un retour local, avant sa disparition.
  static const Duration retourLocalMaintien = Duration(seconds: 3);

  /// LOT 4 (CONTRAT-COMPORTEMENT-2026-12-13 §2) : le temps d'un avis de
  /// reussite en haut de l'ecran. Six secondes, la plus courte de la fourchette
  /// 4 a 10 s qui laisse lire une phrase de dix mots ; le compte s'arrete tant
  /// que le pointeur ou le focus est sur l'avis, et tant que l'onglet est cache.
  static const Duration avisMaintien = Duration(seconds: 6);

  /// Rappel discret recu (30/10/2026) : « Le professeur vous appelle » reste
  /// lisible ce temps, puis s'efface.
  static const Duration rappelRecuMaintien = Duration(seconds: 5);

  /// CLOCHE-C (directeur, 21/11/2026, decision ANNONCES-NOTIFS regle 9) : une
  /// annonce fermee laisse « Annuler » ce temps, puis sa ligne s'efface.
  static const Duration annulationFermeture = Duration(seconds: 5);

  /// ILE-SALLE (directeur, 11/11/2026 ; D-007, approuvee) : une ile (dans la
  /// salle ou hors de la salle) qui se deplie d'elle-meme pour dire une phrase
  /// (un mot d'etat qui change, une situation de reseau, les cinq dernieres
  /// minutes, la fin prevue atteinte) se replie seule apres ce temps. Un appui
  /// la redeplie pour le meme temps. Ce qui empeche d'entendre (lien perdu,
  /// reconnexion) reste deplie tant que ca dure.
  static const Duration ilePassage = Duration(seconds: 6);

  /// ILE-SALLE : la mention « Visite de controle possible. » reste depliee ce
  /// temps a l'entree dans la salle, puis se reduit a son point neutre
  /// permanent (la phrase revient a l'appui et reste lue en entier par le
  /// lecteur d'ecran).
  static const Duration ileMention = Duration(seconds: 10);

  /// DYNAMIQUE-CHRONO-1 (directeur, 12/11/2026 : « un toucher la deplie ;
  /// rien ne cache durablement l'essentiel ») : la Dynamique chrono depliee
  /// d'un toucher se replie seule apres ce temps (ou au second toucher).
  static const Duration dynamiqueChronoDepliee = Duration(seconds: 5);

  /// DYNAMIQUE-CHRONO-1 : le temps d'une alerte passagere de la Dynamique
  /// chrono quand son emetteur n'en donne pas (appel recu, recitation, debut
  /// de la pause). Elle part seule et laisse sa trace en marque.
  static const Duration alerteChrono = Duration(seconds: 8);

  /// DYNAMIQUE-CHRONO-2 (directeur, 12/11/2026 : « une alerte disparait en
  /// quelques secondes ») : une alerte breve (fin de la pause, fin de la
  /// recitation, appel envoye).
  static const Duration alerteChronoBreve = Duration(seconds: 4);

  /// SALLE-ELEVE (directeur, 12/12/2026) : l'impulsion unique d'un signal a
  /// l'arrivee (« C'est a vous de reciter ») : environ une seconde, une fois,
  /// puis rien. Aucune sous mouvement reduit ([duree]).
  static const Duration impulsionSignal = Duration(seconds: 1);

  /// DYNAMIQUE-CHRONO-2 : une arrivee (« +1 ») reste ce temps ; une autre
  /// arrivee pendant ce temps fait rouler le nombre (« +2 ») et le temps
  /// repart. SALLE-UN-SEUL-CORPS (directeur, 11/12/2026) : deux secondes,
  /// comme l'effacement des commandes.
  static const Duration alerteArrivees = Duration(seconds: 2);

  /// DYNAMIQUE-CHRONO-2 : aucune arrivee n'est annoncee pendant ce temps
  /// apres sa propre entree (ceux deja la, que la visio annonce un a un).
  static const Duration calmeEntree = Duration(seconds: 5);

  /// DYNAMIQUE-CHRONO-2 : la marque laissee par une arrivee s'efface apres ce
  /// temps.
  static const Duration marqueArrivee = Duration(seconds: 30);

  /// DYNAMIQUE-CHRONO-2 : la marque « Appel envoye a Yasmine » de
  /// l'enseignant s'efface apres ce temps.
  static const Duration marqueAppelEnvoye = Duration(seconds: 20);

  /// DYNAMIQUE-CHRONO-2, point 14 : la pause proposee (Oui / Non) reste
  /// depliee ce temps, puis se replie en marque « Pause proposee ».
  static const Duration propositionPause = Duration(seconds: 30);

  /// DYNAMIQUE-CHRONO-2 : le battement de la Dynamique chrono (repli des
  /// alertes, effacement des marques, heure de la pause relue).
  static const Duration battementDynamique = Duration(seconds: 1);

  /// DYNAMIQUE-CHRONO-2, point 6 (directeur, 12/11/2026 : « la sonnerie est
  /// trop courte ») : l'appel recu rejoue son motif apres cet ecart, trois
  /// fois en tout, tant que l'eleve ne touche pas l'ecran.
  static const Duration sonnerieAppelEspace = Duration(milliseconds: 1500);

  /// Rappel discret recu : la vibration courte, quand l'appareil la permet.
  static const Duration vibrationRappel = Duration(milliseconds: 200);

  /// Rappel discret recu : le son doux, court, quand l'appareil le permet.
  static const Duration sonRappel = Duration(milliseconds: 250);

  /// GESTES-POINTEUR (directeur, 11/11/2026, cahier de la salle §8) : le
  /// pointeur de l'enseignant part au rythme des images, au plus une position
  /// toutes les 33 ms (30 par seconde). La derniere position d'un geste part
  /// toujours, meme si elle tombe dans cet intervalle.
  static const Duration pointeurCadence = Duration(milliseconds: 33);

  /// GESTES-POINTEUR : tant que l'enseignant montre un point sans bouger, sa
  /// position est redite a ce rythme. Le canal du pointeur ne retransmet
  /// rien : c'est ce battement qui rattrape un paquet perdu et qui dit a la
  /// classe que le pointeur est toujours pose.
  static const Duration pointeurBattement = Duration(milliseconds: 250);

  /// GESTES-POINTEUR : sans nouvelle de l'enseignant pendant ce temps (quatre
  /// battements manques), le pointeur s'efface seul chez l'eleve. Il ne reste
  /// jamais fige a l'ecran.
  static const Duration pointeurPerime = Duration(milliseconds: 1000);

  /// GESTES-POINTEUR : le sillage du pointeur s'efface presque aussitot.
  static const Duration pointeurSillage = Duration(milliseconds: 350);

  /// GESTES-POINTEUR : le temps que met le point affiche a rejoindre la
  /// derniere position recue (deux images environ). Il comble l'intervalle
  /// entre deux positions sans ajouter de retard visible.
  static const Duration pointeurLissage = Duration(milliseconds: 45);

  /// GESTES-POINTEUR : a la souris, sans appuyer, le pointeur suit le curseur
  /// et s'efface seul apres ce temps d'immobilite.
  static const Duration pointeurRepos = Duration(milliseconds: 2000);

  /// GESTES-POINTEUR : ce qu'un geste de la salle dit a la personne (« Votre
  /// enseignant vous appelle », « Yasmine recite », le retour a l'enseignant)
  /// reste lisible ce temps en tete de la salle, puis s'efface seul.
  static const Duration annonceGesteMaintien = Duration(seconds: 6);

  /// VT-STOCK-E (directeur, 01/12/2026) : la recherche des places tourne
  /// tant que le serveur repond, et au moins ce temps, pour qu'on la voie.
  static const Duration vitrineRechercheMin = Duration(milliseconds: 1500);

  /// VT-STOCK-E : au-dela de ce temps sans reponse, la recherche le dit et
  /// propose « Reessayer ».
  static const Duration vitrineRechercheTrop = Duration(seconds: 10);

  /// VT-STOCK-E : l'ecart entre deux coches de la recherche.
  static const Duration vitrineEtape = Duration(milliseconds: 350);

  /// VT-STOCK-E : un passage du balayage sur la semaine, en boucle tant que
  /// le serveur cherche.
  static const Duration vitrineBalayage = Duration(milliseconds: 1200);

  /// VT-F : une carte monte (opacite et 28 points), 400 ms.
  static const Duration vitrineMontee = Duration(milliseconds: 400);

  /// VT-F : l'ecart entre l'arrivee de deux cartes ; la conseillee arrive en
  /// derniere, avec une lumiere douce ([vitrineLueur]).
  static const Duration vitrineEchelonCarte = Duration(milliseconds: 110);

  /// VT-F : la lumiere douce de la carte conseillee.
  static const Duration vitrineLueur = Duration(milliseconds: 1200);

  /// VT-F : le fondu court quand le mouvement est reduit.
  static const Duration vitrineFondu = Duration(milliseconds: 180);

  /// VT-F : la montee d'une carte, en points.
  static const double vitrineMonteeDistance = 28;

  /// Delai avant qu'un squelette de chargement apparaisse.
  ///
  /// **Sous ce delai, on n'affiche rien du tout** : un squelette qui clignote
  /// coute plus cher qu'il ne rassure (`02-regles-ux.md` section 6). Porte par
  /// `Skeleton` lui-meme, pour qu'aucun ecran n'ait a s'en souvenir.
  static const Duration delaiSquelette = apparition;

  /// C7-BUGS 2 (directeur, 01/12/2026 : « une ligne tres rapide [...] coupait
  /// l'ecran en moins de 0,3 s ») : delai avant la barre fine « la page
  /// demandee se lit » de la salle (`PageCoranSalle`). Une lecture de page
  /// ordinaire dure moins que cela : la barre ne s'allume que pour une vraie
  /// attente, au lieu de traverser la page en un eclair a chaque tour.
  static const Duration delaiBarrePreparation = Duration(milliseconds: 400);

  /// Tout ce qui entre. Rapide au depart, s'installe doucement.
  static const Curve selection = Curves.easeOut;
  static const Curve entree = Curves.easeOutCubic;

  /// Courbe du battement du point « En direct » : douce aux deux bouts, sans
  /// rebond (voir [pulsationDirect]).
  static const Curve pulsationCourbe = Curves.easeInOut;

  /// Courbe « emphasized » de Material 3, pour les transitions de page
  /// (A-13, 17/10/2026).
  static const Curve accentuee = Curves.easeInOutCubicEmphasized;

  /// Tout ce qui sort.
  static const Curve sortie = Curves.easeInCubic;

  /// TRANSITIONS-SALLE : la courbe d'un fondu, simple, sans ressort.
  static const Curve courbeFondu = Curves.easeOut;

  /// TRANSITIONS-SALLE : la courbe de tout ce qui se deplace dans la salle
  /// (panneau, feuille, ile, annonce). Un ressort a **amortissement
  /// critique** (decision du directeur du 10/11/2026 : aucun rebond),
  /// ramene a la duree du jeton qui l'accompagne : il part vite, ne depasse
  /// jamais sa place, et s'y pose sans a-coup. Interruptible : repris a mi-
  /// course, le controleur repart de la ou il est.
  static const Curve ressortDeplacement = _CourbeRessortCritique(7);

  /// Reserve aux rotations continues et aux barres de progression
  /// indeterminees. Interdit partout ailleurs.
  static const Curve progressionIndeterminee = Curves.linear;

  /// L'avis qui tombe du haut de l'ecran (maquette du bureau validee par le
  /// directeur le 20/11/2026 : « un petit message qui surgit du haut pour
  /// quelques secondes »). Un ressort **sous-amorti** : l'avis depasse sa
  /// place de quelques points puis s'y pose. C'est la seule courbe a rebond
  /// de la maison ; la salle garde [ressortDeplacement], sans rebond
  /// (decision du 10/11/2026).
  static const Curve ressortAvis = _CourbeRessortRebond(
    amortissement: 0.55,
    pulsation: 9,
  );

  /// La duree de la chute de l'avis, rebond compris.
  static const Duration avisEntree = Duration(milliseconds: 520);

  /// Laisse une transition appliquer elle-meme ses courbes (une par
  /// propriete : le glissement rebondit, le fondu non). A ne donner qu'a un
  /// `AnimatedSwitcher` dont le `transitionBuilder` pose ses propres courbes.
  static const Curve sansCourbe = Curves.linear;

  /// Ressort des feuilles et du conteneur partage.
  ///
  /// Amortissement critique : aucun rebond visible, seulement une arrivee qui
  /// n'est pas mecanique. `bounceOut` et `elasticOut` n'existent pas dans ce
  /// produit, y compris en mode enfant.
  static final SpringDescription ressort = SpringDescription.withDampingRatio(
    mass: 1,
    stiffness: 220,
    ratio: 1,
  );

  /// L'effet liquide de la navigation (decisions du directeur du 10/11/2026) :
  /// le bord de devant de la goutte, raide, qui part le premier. Amortissement
  /// critique, comme [ressort] : aucun rebond. Il sert aussi a l'ile de la
  /// salle (`IleLiquide`) et au pouls du chrono (`ChronoVivant`) depuis le
  /// 11/11/2026 : le ressort a rebond du chrono est retire.
  static final SpringDescription ressortGoutteTete =
      SpringDescription.withDampingRatio(mass: 1, stiffness: 520, ratio: 1);

  /// Le bord de derriere de la goutte, plus souple, qui suit : l'ecart entre
  /// les deux etire la goutte dans le sens du mouvement, puis elle se reforme.
  static final SpringDescription ressortGoutteQueue =
      SpringDescription.withDampingRatio(mass: 1, stiffness: 170, ratio: 1);

  /// LIQUIDE-MATIERE (corrections du directeur du 11/11/2026) : le cercle
  /// Compte s'approche de la pilule jusqu'a s'y fondre (une seule forme).
  /// Amortissement critique : l'approche n'a pas de rebond.
  static final SpringDescription ressortApproche =
      SpringDescription.withDampingRatio(mass: 1, stiffness: 600, ratio: 1);

  /// Puis il est TIRE hors de la pilule : le cou s'etire, s'amincit et se
  /// rompt, et le cercle depasse un peu sa place avant d'y revenir. Second
  /// ressort sous-amorti du produit, sur decision expresse du directeur
  /// (« les deux bords reprennent leur forme avec un petit rebond »).
  static final SpringDescription ressortDetachement =
      SpringDescription.withDampingRatio(mass: 1, stiffness: 260, ratio: 0.4);

  /// Le cercle qui « recoit » la goutte : le seul ressort sous-amorti du
  /// produit, sur decision expresse du directeur (11/11/2026, « un leger
  /// rebond »). Il ne sert qu'a cette reception, sur le cercle Compte de la
  /// barre, d'une amplitude de [amplitudeReception].
  static final SpringDescription ressortReception =
      SpringDescription.withDampingRatio(mass: 1, stiffness: 400, ratio: 0.4);

  /// L'elan donne au cercle quand la goutte l'atteint (vitesse initiale du
  /// [ressortReception], en fraction d'echelle par seconde).
  static const double elanReception = 1;

  /// L'amplitude du rebond du cercle : 1 + cette part de sa taille au plus.
  static const double amplitudeReception = 0.06;

  /// L'amplitude du rebond du bout de la pilule, en points, au plus.
  static const double amplitudeBordPilule = 3;

  /// Lot VIGNETTE-TELEPHONE (directeur, 11/11/2026) : la vitesse, en points
  /// par seconde, au-dela de laquelle un lancer vers le bord range la
  /// vignette video (ou tire sa languette vers l'interieur), meme si elle
  /// n'a pas encore passe la moitie du bord. Un glissement lent et court ne
  /// range rien.
  static const double elanRangement = 700;

  /// PROFILS-EFFET (directeur, 12/11/2026 : « On abandonne la goutte entre
  /// profils, on ajoute un simple effet pour le contenu du profil et un autre
  /// qui montre le profil selectionne ») : quand on change de profil, le
  /// contenu change par un fondu court, avec un leger glissement ; la duree
  /// tient largement sous [plafond]. Reduction du mouvement : instantane.
  static const Duration fonduContenuProfil = Duration(milliseconds: 180);

  /// La courbe du fondu et du glissement du contenu d'un profil.
  static const Curve courbeContenuProfil = Curves.easeOut;

  /// Translation verticale d'un element qui entre dans une liste.
  static const double translationAjout = 8;

  /// Translation verticale d'un retour local.
  static const double translationRetourLocal = 12;

  /// Translation horizontale d'une transition de page. **Le sens s'inverse en
  /// RTL** : une page qui entre par la droite en francais entre par la gauche
  /// en arabe.
  static const double translationNavigation = 16;

  /// TRANSITIONS (11/11/2026) : course de l'axe partage horizontal sur
  /// telephone, et sur ecran large (24 a 32). Le sens s'inverse en RTL.
  static const double courseAxePartage = 30;

  /// Course de l'axe partage sur ecran large (classe etendue ou plus).
  static const double courseAxePartageLarge = 24;

  /// Opacite du voile sous une feuille de bas d'ecran.
  static const double opaciteVoile = 0.32;

  /// La duree effective d'une animation, preference systeme comprise.
  ///
  /// Quand le systeme signale la reduction du mouvement, tout retombe a
  /// [disparitionOpacite] : il reste un fondu, jamais un glissement.
  static Duration duree(BuildContext context, Duration voulue) =>
      mouvementReduit(context) ? Duration.zero : voulue;

  /// La translation effective d'un motif, preference systeme comprise.
  ///
  /// Sous reduction du mouvement, une translation vaut zero : il ne reste que
  /// l'opacite.
  static double translation(BuildContext context, double voulue) =>
      mouvementReduit(context) ? 0 : voulue;

  /// Vrai quand le systeme demande de reduire le mouvement.
  ///
  /// Ce n'est pas une case a cocher : supprimer une animation qui portait du
  /// sens supprime le sens avec elle. La pulsation d'`ELV-02` se remplace alors
  /// par une bordure fixe `borderStrong`, jamais par rien
  /// (`04-systeme-mouvement.md` section 5).
  static bool mouvementReduit(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context);
}

/// Un ressort sous-amorti, vu comme une courbe sur [0, 1] :
/// `x(t) = 1 - e^(-z w t) (cos(wd t) + (z w / wd) sin(wd t))`, normalise pour
/// finir exactement a 1. Il depasse 1 puis y revient : [amortissement] (z,
/// entre 0 et 1) regle l'ampleur du depassement, [pulsation] (w, en temps
/// normalise) la vitesse.
class _CourbeRessortRebond extends Curve {
  const _CourbeRessortRebond({
    required this.amortissement,
    required this.pulsation,
  });

  final double amortissement;
  final double pulsation;

  double _x(double t) {
    final double amortie =
        pulsation * math.sqrt(1 - amortissement * amortissement);
    final double enveloppe = math.exp(-amortissement * pulsation * t);
    return 1 -
        enveloppe *
            (math.cos(amortie * t) +
                (amortissement * pulsation / amortie) * math.sin(amortie * t));
  }

  @override
  double transformInternal(double t) => _x(t) / _x(1);
}

/// Un ressort a amortissement critique, vu comme une courbe sur [0, 1] :
/// `x(t) = 1 - (1 + w t) e^(-w t)`, normalise pour finir exactement a 1.
/// Aucun depassement, par construction (la derivee ne change jamais de
/// signe). [_raideur] (w, en temps normalise) regle la vitesse de depart :
/// 7 pose 99 % du chemin a la fin de la duree.
class _CourbeRessortCritique extends Curve {
  const _CourbeRessortCritique(this._raideur);

  final double _raideur;

  double _x(double t) {
    final double wt = _raideur * t;
    return 1 - (1 + wt) * math.exp(-wt);
  }

  @override
  double transformInternal(double t) => _x(t) / _x(1);
}
