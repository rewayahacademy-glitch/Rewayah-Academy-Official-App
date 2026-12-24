/**
 * Redessine une page depuis sa description (`decrire.js`), dans une toile du navigateur : le même travail que l'application (`lib/features/supports_classe/peintre_page.dart`).
 * Sert à prouver que la description suffit : `livres-application.js --verifier` compare le résultat à la page d'origine.
 */
window.__redessiner = (D, version, i) => {
  const c = document.createElement("canvas"); c.width = D.l; c.height = D.h; c.style.cssText = `width:${D.l}px;height:${D.h}px;display:block`; const x = c.getContext("2d"), C = (k) => D.couleurs[k];
  const eau = document.createElement("canvas"); eau.width = D.l; eau.height = D.h;
  const arrondi = (t, [a, b, l, h], r) => { t.beginPath(); t.roundRect(a, b, l, h, r); };
  const peindre = (t, O) => {
    for (const o of O) {
      if (o[0] === "f") { t.save(); t.translate(o[2], o[3]); t.scale(o[4], o[4]); peindre(t, D.formes[o[1]]); t.restore(); }
      else if (o[0] === "t") { const [taille, police, graisse, c] = D.styles[o[4]]; t.font = `${graisse} ${taille}px "${D.polices[police]}"`; t.textAlign = "center"; t.textBaseline = "alphabetic"; t.direction = police < 2 ? "rtl" : "ltr"; t.fillStyle = C(c); let m = "", i = 0; for (const [j, n] of o[5] ?? []) { m += o[1].slice(i, j) + "\u0640".repeat(n); i = j; } t.fillText(m + o[1].slice(i), o[2], o[3]); }
      else if (o[0] === "r") { arrondi(t, o.slice(1, 5), o[5]); if (o[6] >= 0) { t.fillStyle = C(o[6]); t.fill(); } if (o[7] >= 0) { t.setLineDash([]); t.lineWidth = o[8]; t.strokeStyle = C(o[7]); t.stroke(); } }
      else if (o[0] === "c") { t.beginPath(); t.arc(o[1], o[2], o[3], 0, 7); if (o[4] >= 0) { t.fillStyle = C(o[4]); t.fill(); } if (o[5] >= 0) { t.setLineDash([]); t.lineWidth = o[6]; t.strokeStyle = C(o[5]); t.stroke(); } }
      else if (o[0] === "p") { const p = new Path2D(D.traces[o[1]]), q = o[5] ?? {}; if (o[2] >= 0) { t.fillStyle = C(o[2]); t.fill(p, q.pair ? "evenodd" : "nonzero"); } if (o[3] >= 0) { t.lineWidth = o[4]; t.strokeStyle = C(o[3]); t.lineCap = ["butt", "round", "square"][q.bout ?? 0]; t.lineJoin = ["miter", "round", "bevel"][q.joint ?? 0]; t.setLineDash(q.tirets ?? []); t.lineDashOffset = q.decalage ?? 0; t.stroke(p); t.setLineDash([]); } }
      else if (o[0] === "g") {
        const { m, o: op, k } = o[1]; t.save(); if (m) t.transform(...m); if (k) t.clip(new Path2D(D.traces[k[0]]), k[1] ? "evenodd" : "nonzero");
        if (op !== undefined) { const b = document.createElement("canvas"); b.width = D.l; b.height = D.h; const y = b.getContext("2d"); y.setTransform(t.getTransform()); peindre(y, o[2]); t.globalAlpha *= op; const s = t.getTransform(); t.setTransform(1, 0, 0, 1, 0, 0); t.drawImage(b, 0, 0); t.setTransform(s); t.globalAlpha = 1; } else peindre(t, o[2]); t.restore();
      } else if (o[0] === "e") {
        const T = t.getTransform(), neuve = () => { const b = document.createElement("canvas"); b.width = D.l; b.height = D.h; const y = b.getContext("2d"); y.setTransform(T); return [b, y]; }, plat = (y, f) => { y.save(); y.setTransform(1, 0, 0, 1, 0, 0); f(y); y.restore(); };
        const [M, my] = neuve(); peindre(my, o[1]); my.globalCompositeOperation = "destination-out"; peindre(my, o[2]); // la peau, sans ce qui la couvre
        const [F, fy] = neuve(); peindre(fy, o[3]); fy.globalCompositeOperation = "destination-in"; plat(fy, (y) => y.drawImage(M, 0, 0)); plat(t, (y) => y.drawImage(F, 0, 0));
        const [B, by] = neuve(), r = o[5] * T.a; plat(by, (y) => { y.drawImage(M, 0, 0); y.globalCompositeOperation = "source-in"; y.fillStyle = C(o[4]); y.fillRect(0, 0, D.l, D.h); y.globalCompositeOperation = "destination-out"; const s = [M, neuve()[0]]; const d = s[1].getContext("2d"); d.setTransform(1, 0, 0, 1, 0, 0); d.drawImage(M, 0, 0); d.globalCompositeOperation = "destination-in"; for (let k = 0; k < 16; k++) for (const e of [r, r * 0.5]) d.drawImage(M, Math.sign(Math.cos((k * Math.PI) / 8)) * Math.min(e, Math.abs(Math.cos((k * Math.PI) / 8)) * e * 1.42), Math.sign(Math.sin((k * Math.PI) / 8)) * Math.min(e, Math.abs(Math.sin((k * Math.PI) / 8)) * e * 1.42)); y.drawImage(s[1], 0, 0); }); plat(t, (y) => y.drawImage(B, 0, 0));
      } else throw new Error("ordre inconnu : " + o[0]);
    }
  };
  x.fillStyle = "#fff"; x.fillRect(0, 0, D.l, D.h); peindre(x, D.versions[version].pages[i].o); return c;
};
