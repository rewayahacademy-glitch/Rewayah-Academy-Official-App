// PUSH-1 (07/11/2026) : le pont entre l'application et le Web Push du
// navigateur, lu par lib/core/push/navigateur_push_web.dart. Aucune
// autorisation au demarrage (le worker, lui, s'inscrit apres la premiere
// image : OUVERTURE-HORS-LIGNE, en bas de ce fichier) : elle n'est demandee que par activer(), appelee
// depuis le geste de la personne (« Recevoir les notifications sur cet
// appareil »), et c'est son premier appel, sans attente avant lui (Safari
// exige que la demande suive directement le geste).
//
// Toutes les fonctions rendent une promesse de texte, simple a lire en Dart.
(function () {
  'use strict';

  var PORTEE = './';
  var WORKER = 'push_worker.js';

  // H19-E (18/12/2026, rapport H19 enseignant S1-1) : la sonde de
  // l'historique, lue par lib/core/router/historique_navigateur_web.dart.
  // Une adresse qui arrive dans la page deja ouverte (une alerte touchee,
  // ouverte par le worker ; un lien colle dans la barre) n'a pas la marque que
  // Flutter pose sur ses propres entrees (serialCount) : l'application l'ouvre
  // comme un geste volontaire, au lieu de la prendre pour un retour et de la
  // refuser. Ecoutee en capture, avant Flutter ; un rang par arrivee, pour
  // n'etre lue qu'une fois. Rien n'est garde, rien n'est envoye.
  var rangNavigation = 0;
  window.rewayahNavigation = { externe: false, rang: 0 };
  window.addEventListener('popstate', function (e) {
    var etat = e.state;
    rangNavigation += 1;
    window.rewayahNavigation = {
      externe: !(etat && typeof etat === 'object' && etat.serialCount != null),
      rang: rangNavigation
    };
  }, true);

  function estIos() {
    return /iPad|iPhone|iPod/.test(navigator.userAgent) ||
      (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1);
  }

  function ouverteDepuisEcranAccueil() {
    return (window.matchMedia && window.matchMedia('(display-mode: standalone)').matches) ||
      navigator.standalone === true;
  }

  function prisEnCharge() {
    return 'serviceWorker' in navigator && 'PushManager' in window && 'Notification' in window;
  }

  function octetsDe(base64url) {
    var b = base64url.replace(/-/g, '+').replace(/_/g, '/');
    while (b.length % 4) b += '=';
    var brut = atob(b);
    var o = new Uint8Array(brut.length);
    for (var i = 0; i < brut.length; i++) o[i] = brut.charCodeAt(i);
    return o;
  }

  function memeCle(abonnement, cle) {
    var actuelle = abonnement.options && abonnement.options.applicationServerKey;
    if (!actuelle) return true;
    var a = new Uint8Array(actuelle);
    var b = octetsDe(cle);
    if (a.length !== b.length) return false;
    for (var i = 0; i < a.length; i++) if (a[i] !== b[i]) return false;
    return true;
  }

  function enregistrementActuel() {
    return navigator.serviceWorker.getRegistration(PORTEE).then(function (r) {
      return r && r.active && /push_worker\.js(\?|$)/.test(r.active.scriptURL) ? r : null;
    });
  }

  function abonnementActuel() {
    return enregistrementActuel().then(function (r) {
      return r ? r.pushManager.getSubscription() : null;
    });
  }

  // L'adresse du worker : celle de la version servie, une fois lue
  // (OUVERTURE-HORS-LIGNE, en bas), sinon le nom seul.
  var adresseWorker = null;

  // Garde le worker deja inscrit (sa version) ; sinon l'inscrit.
  function inscrire() {
    return navigator.serviceWorker.getRegistration(PORTEE).then(function (r) {
      var w = r && (r.active || r.waiting || r.installing);
      if (w && /push_worker\.js(\?|$)/.test(w.scriptURL)) return r;
      return navigator.serviceWorker.register(adresseWorker || WORKER, { scope: PORTEE });
    });
  }

  window.rewayahPush = {
    // « non_pris_en_charge », « ios_ecran_accueil », « refuse », « inactif »
    // ou « actif ».
    etat: function () {
      if (!prisEnCharge()) {
        return Promise.resolve(estIos() && !ouverteDepuisEcranAccueil() ? 'ios_ecran_accueil' : 'non_pris_en_charge');
      }
      if (Notification.permission === 'denied') return Promise.resolve('refuse');
      return abonnementActuel().then(function (a) {
        return a && Notification.permission === 'granted' ? 'actif' : 'inactif';
      }, function () { return 'inactif'; });
    },

    // L'adresse de l'abonnement de cet appareil, ou une chaine vide.
    adresse: function () {
      if (!prisEnCharge()) return Promise.resolve('');
      return abonnementActuel().then(function (a) { return a ? a.endpoint : ''; },
        function () { return ''; });
    },

    // Demande l'autorisation (premier appel, dans le geste), inscrit le
    // worker, abonne l'appareil avec la cle publique du serveur. Rend le JSON
    // { endpoint, p256dh, auth } ou { erreur : « refuse » | « ignore » |
    // « non_pris_en_charge » | « echec » }.
    // renouveler (H3, 17/12/2026) : l'abonnement en place est remplace par un
    // neuf, meme avec la bonne cle (le service de push l'a refuse). Une
    // autorisation deja donnee n'est pas redemandee : ce chemin part sans geste.
    activer: function (cle, renouveler) {
      if (!prisEnCharge()) return Promise.resolve(JSON.stringify({ erreur: 'non_pris_en_charge' }));
      // Sans geste, jamais de demande : l'application la posera elle-meme.
      if (renouveler && Notification.permission !== 'granted') {
        return Promise.resolve(JSON.stringify({ erreur: 'ignore' }));
      }
      var autorisation = Notification.permission === 'granted'
        ? Promise.resolve('granted')
        : Notification.requestPermission();
      return autorisation.then(function (permission) {
        if (permission !== 'granted') {
          return JSON.stringify({ erreur: permission === 'denied' ? 'refuse' : 'ignore' });
        }
        return inscrire()
          .then(function () { return navigator.serviceWorker.ready; })
          .then(function (r) {
            return r.pushManager.getSubscription().then(function (a) {
              if (a && !renouveler && memeCle(a, cle)) return a;
              var suite = a ? a.unsubscribe() : Promise.resolve(true);
              return suite.then(function () {
                return r.pushManager.subscribe({ userVisibleOnly: true, applicationServerKey: octetsDe(cle) });
              });
            });
          })
          .then(function (a) {
            var j = a.toJSON();
            return JSON.stringify({ endpoint: j.endpoint, p256dh: j.keys.p256dh, auth: j.keys.auth });
          })
          .catch(function () { return JSON.stringify({ erreur: 'echec' }); });
      });
    },

    // Retire l'abonnement de cet appareil ; rend son adresse (ou vide).
    desactiver: function () {
      if (!prisEnCharge()) return Promise.resolve('');
      return abonnementActuel().then(function (a) {
        if (!a) return '';
        var adresse = a.endpoint;
        return a.unsubscribe().then(function () { return adresse; }, function () { return adresse; });
      }, function () { return ''; });
    },

    // NOTIF-DEFAUT : « oui » quand le navigateur n'ouvre la demande
    // d'autorisation qu'apres un geste (Safari, iOS, Firefox) ; « non » sinon
    // (Chrome, Edge, Opera, Samsung, Brave : la demande part au chargement).
    besoinGeste: function () {
      var ua = navigator.userAgent;
      var chromium = /Chrome|Chromium|CriOS|Edg|OPR|SamsungBrowser/.test(ua) && !/FxiOS/.test(ua);
      return Promise.resolve(estIos() || !chromium ? 'oui' : 'non');
    },

    // Un nom court de l'appareil, sans donnee personnelle.
    appareil: function () {
      var ua = navigator.userAgent;
      if (/iPhone/.test(ua)) return 'iPhone';
      if (/iPad/.test(ua) || (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1)) return 'iPad';
      if (/Android/.test(ua)) return 'Android';
      if (/Windows/.test(ua)) return 'Windows';
      if (/Mac OS X/.test(ua)) return 'Mac';
      if (/Linux/.test(ua)) return 'Linux';
      return 'Navigateur';
    }
  };

  // H14-B (18/12/2026) : installer l'application sur l'ecran d'accueil (pas
  // d'application de magasin, decision du 30/10). Chrome et Edge annoncent
  // qu'ils peuvent installer (beforeinstallprompt) : l'annonce est gardee, et
  // la demande du navigateur ne s'ouvre qu'au geste de la personne
  // (« Installer l'application », page /installer). Safari n'a pas cette
  // annonce : la page montre le chemin du menu Partager.
  var annonceInstallation = null;
  var installeeIci = false;
  window.addEventListener('beforeinstallprompt', function (e) {
    e.preventDefault();
    annonceInstallation = e;
  });
  window.addEventListener('appinstalled', function () {
    installeeIci = true;
    annonceInstallation = null;
  });

  window.rewayahInstall = {
    // « ouverte », « installee », « proposable », « ios_safari »,
    // « ios_autre » ou « autre ».
    etat: function () {
      if (ouverteDepuisEcranAccueil()) return Promise.resolve('ouverte');
      if (installeeIci) return Promise.resolve('installee');
      if (annonceInstallation) return Promise.resolve('proposable');
      if (estIos()) {
        // Chrome, Firefox, Edge, Opera, Google et les applications qui ouvrent
        // les liens chez elles (Gmail, Instagram, Facebook, WhatsApp...) :
        // seul Safari ajoute a coup sur l'application a l'ecran d'accueil.
        var autre = /CriOS|FxiOS|EdgiOS|OPiOS|GSA\/|GmailApp|Instagram|FBAN|FBAV|WhatsApp|Line\//.test(navigator.userAgent);
        return Promise.resolve(autre ? 'ios_autre' : 'ios_safari');
      }
      return Promise.resolve('autre');
    },

    // Ouvre la demande du navigateur (une seule fois par annonce) ; rend
    // « acceptee », « refusee » ou « indisponible ».
    installer: function () {
      var annonce = annonceInstallation;
      if (!annonce) return Promise.resolve('indisponible');
      annonceInstallation = null;
      try {
        annonce.prompt();
      } catch (e) {
        return Promise.resolve('indisponible');
      }
      return annonce.userChoice.then(function (choix) {
        if (choix && choix.outcome === 'accepted') {
          installeeIci = true;
          return 'acceptee';
        }
        return 'refusee';
      }, function () { return 'refusee'; });
    },

    // « oui » pour un telephone ou une tablette (iPhone, iPad, Android).
    mobile: function () {
      return estIos() || /Android/.test(navigator.userAgent) ? 'oui' : 'non';
    }
  };

  // Le toucher d'une notification quand la fenetre ne peut pas naviguer :
  // l'application lit l'adresse et y va.
  if ('serviceWorker' in navigator) {
    navigator.serviceWorker.addEventListener('message', function (e) {
      if (e.data && e.data.type === 'rewayah-push-ouvrir' && typeof e.data.destination === 'string') {
        window.location.hash = '#' + e.data.destination;
      }
    });
  }

  // OUVERTURE-HORS-LIGNE (directeur, 30/11/2026) : le meme worker garde le
  // code de l'application sur l'appareil (docs/current/OUVERTURE-HORS-LIGNE.md).
  // Il s'inscrit APRES la premiere image de Flutter, et un peu plus tard
  // encore : la premiere ouverture ne partage pas son reseau avec lui, et
  // rien ne se recharge. L'inscription ne demande aucune autorisation (seul
  // activer() le fait, pour le push). Son adresse porte la version servie et
  // le moteur de rendu de l'appareil (« push_worker.js?v=...&m=... ») : une
  // nouvelle version l'installe de nouveau, et il la range pendant cette
  // installation. Puis la page lui dit ce qu'elle a deja charge.
  var DELAI_PREPARATION = 5000;

  // La variante du moteur que flutter.js choisit (meme test que web/index.html).
  function moteur() {
    var chromium = typeof Intl.v8BreakIterator !== 'undefined' &&
      typeof Intl.Segmenter !== 'undefined' &&
      typeof ImageDecoder !== 'undefined';
    return chromium ? 'canvaskit/chromium/' : 'canvaskit/';
  }

  function fichiersCharges() {
    try {
      var origine = window.location.origin + '/';
      return performance.getEntriesByType('resource').map(function (e) { return e.name; })
        .filter(function (n) { return n.indexOf(origine) === 0; });
    } catch (e) {
      return [];
    }
  }

  // La version servie : version.json et l'ETag de main.dart.js (meme
  // empreinte que le worker et que lib/core/version/nouvelle_version.dart).
  // Une nouvelle version donne une nouvelle adresse au worker, donc une
  // installation, pendant laquelle il range cette version.
  function versionServie() {
    return Promise.all([
      fetch('version.json', { cache: 'no-store' }).then(function (r) { return r.ok ? r.json() : null; }),
      fetch('main.dart.js', { method: 'HEAD', cache: 'no-store' }).then(function (r) { return r.ok ? r.headers.get('etag') : null; })
    ]).then(function (r) {
      var j = r[0];
      var code = String(r[1] || '').replace(/[^A-Za-z0-9]/g, '').slice(-32);
      if (!j || !code) return null;
      return String(j.version == null ? '' : j.version) + '+' + String(j.build_number == null ? '' : j.build_number) + '-' + code;
    }, function () { return null; });
  }

  // Le worker actif une fois l'installation finie (2 min au plus).
  function actifApres(r) {
    return new Promise(function (resoudre) {
      var w = r.installing || r.waiting;
      if (!w || w.state === 'activated') { resoudre(r.active); return; }
      var fin = setTimeout(function () { resoudre(r.active); }, 120000);
      w.addEventListener('statechange', function () {
        if (w.state === 'activated' || w.state === 'redundant') {
          clearTimeout(fin);
          resoudre(r.active);
        }
      });
    });
  }

  function preparerOuverture() {
    if (!('serviceWorker' in navigator) || !('caches' in window)) return;
    var variante = moteur();
    versionServie().then(function (v) {
      // Hors ligne ou version illisible : le worker deja inscrit reste.
      if (!v) return navigator.serviceWorker.getRegistration(PORTEE);
      adresseWorker = WORKER + '?v=' + encodeURIComponent(v) +
        '&m=' + (variante === 'canvaskit/chromium/' ? 'chromium' : 'complet');
      return navigator.serviceWorker.register(adresseWorker, { scope: PORTEE });
    }).then(function (r) {
      return r ? actifApres(r) : null;
    }).then(function (actif) {
      if (actif) {
        actif.postMessage({ type: 'rewayah-ouverture-preparer', moteur: variante, fichiers: fichiersCharges() });
      }
    }).catch(function () { /* sans worker, l'application s'ouvre comme avant */ });
  }

  window.addEventListener('flutter-first-frame', function () {
    setTimeout(preparerOuverture, DELAI_PREPARATION);
  }, { once: true });
})();
