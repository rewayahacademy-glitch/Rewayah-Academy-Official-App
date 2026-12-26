/**
 * L'entrée d'une page vivante, lue avant tout le reste : la couleur du haut, « Retour » qui marche dès la première seconde, et les deux mots que la page
 * dit à l'application : {"quoi":"arrivee"} (elle est là : on lui donne la place), {"quoi":"retour"}. Dans un cadre du site, par un message ; dans la vue
 * web du téléphone, par le canal « Rewayah » ; seule dans un navigateur, « Retour » revient en arrière.
 */
window.dire = function (quoi) {
  var m = JSON.stringify({ quoi: quoi }), canal = window.Rewayah;
  if (canal && canal.postMessage) { canal.postMessage(m); return; }
  if (window.parent !== window) { window.parent.postMessage(m, location.origin); return; }
  if (quoi === "retour") { if (history.length > 1) history.back(); else location.href = "/"; }
};
(function () {
  var q = new URLSearchParams(location.search), ton = q.get("ton");
  document.body.dataset.ton = ton === "enfant" || ton === "adolescent" ? ton : "adulte";
  if (q.get("sombre") === "1") document.body.dataset.sombre = "";
  document.getElementById("retour").addEventListener("click", function () { window.dire("retour"); });
  window.dire("arrivee");
})();
