/**
 * Mini-série animée : les outils de calcul du dessin et du mouvement.
 * Tout est déterministe : la même image donne toujours le même dessin.
 */
export type Pt = { x: number; y: number };
export const pt = (x: number, y: number): Pt => ({ x, y });
export const mix = (a: number, b: number, k: number) => a + (b - a) * k;
export const entre = (a: Pt, b: Pt, k: number): Pt => ({ x: mix(a.x, b.x, k), y: mix(a.y, b.y, k) });
export const borne = (v: number, a = 0, b = 1) => (v < a ? a : v > b ? b : v);
export const lisse = (v: number) => { const t = borne(v); return t * t * (3 - 2 * t); };
export const n1 = (v: number) => Math.round(v * 10) / 10;
export const RAD = Math.PI / 180;
export const tourne = (p: Pt, a: number, o: Pt = { x: 0, y: 0 }): Pt => {
  const c = Math.cos(a * RAD), s = Math.sin(a * RAD), x = p.x - o.x, y = p.y - o.y;
  return { x: o.x + x * c - y * s, y: o.y + x * s + y * c };
};
export const plus = (a: Pt, b: Pt): Pt => ({ x: a.x + b.x, y: a.y + b.y });
export const dist = (a: Pt, b: Pt) => Math.hypot(b.x - a.x, b.y - a.y);

/** Une courbe lisse par des points (Catmull-Rom). `suite` : sans le « M » du début. `t` : la souplesse (1 normale). */
export const courbe = (p: Pt[], ferme = false, suite = false, t = 1): string => {
  const n = p.length, k = t / 6;
  const a = (i: number) => (ferme ? p[(i + n * 2) % n] : p[Math.max(0, Math.min(n - 1, i))]);
  let d = suite ? "" : `M${n1(p[0].x)} ${n1(p[0].y)}`;
  for (let i = 0; i < (ferme ? n : n - 1); i++) {
    const p0 = a(i - 1), p1 = a(i), p2 = a(i + 1), p3 = a(i + 2);
    d += ` C${n1(p1.x + (p2.x - p0.x) * k)} ${n1(p1.y + (p2.y - p0.y) * k)} ${n1(p2.x - (p3.x - p1.x) * k)} ${n1(p2.y - (p3.y - p1.y) * k)} ${n1(p2.x)} ${n1(p2.y)}`;
  }
  return ferme ? d + "Z" : d;
};
/** Une forme fermée entre deux bords qui se rejoignent aux deux bouts (lèvre, œil, sourcil). */
export const lentille = (haut: Pt[], bas: Pt[]) => `${courbe(haut)} L${n1(bas[bas.length - 1].x)} ${n1(bas[bas.length - 1].y)}${courbe([...bas].reverse(), false, true)}Z`;

/** Une valeur lue dans une table, lissée entre les nœuds. */
export const table = (noeuds: [number, number][]) => (y: number): number => {
  const n = noeuds.length;
  if (y <= noeuds[0][0]) return noeuds[0][1];
  if (y >= noeuds[n - 1][0]) return noeuds[n - 1][1];
  let i = 0;
  while (noeuds[i + 1][0] < y) i++;
  const [x1, v1] = noeuds[i], [x2, v2] = noeuds[i + 1];
  const [x0, v0] = noeuds[Math.max(0, i - 1)], [x3, v3] = noeuds[Math.min(n - 1, i + 2)];
  const m1 = i === 0 ? (v2 - v1) / (x2 - x1) : (v2 - v0) / (x2 - x0);
  const m2 = i + 2 > n - 1 ? (v2 - v1) / (x2 - x1) : (v3 - v1) / (x3 - x1);
  const h = x2 - x1, s = (y - x1) / h, s2 = s * s, s3 = s2 * s;
  return (2 * s3 - 3 * s2 + 1) * v1 + (s3 - 2 * s2 + s) * h * m1 + (-2 * s3 + 3 * s2) * v2 + (s3 - s2) * h * m2;
};

/** Un nombre entre 0 et 1, toujours le même pour le même rang et la même graine. */
export const hasard = (n: number, graine: number) => {
  const v = Math.sin(n * 127.1 + graine * 311.7) * 43758.5453;
  return v - Math.floor(v);
};

/**
 * Un ressort du second ordre : on lui donne une cible (même en escalier), il rend un mouvement vivant.
 * f : la vivacité (Hz). z : l'amorti (1 sans rebond, 0,5 rebondit). r : l'élan (négatif : il recule avant de partir ; 1 : il part fort).
 */
export type Dyn = { f: number; z: number; r: number };
export const suivre = (cible: (t: number) => number, images: number, ips: number, d: Dyn, pre = 0.6): Float32Array => {
  const sous = 8, dt = 1 / (ips * sous), k1 = d.z / (Math.PI * d.f), k2 = 1 / (2 * Math.PI * d.f) ** 2, k3 = (d.r * d.z) / (2 * Math.PI * d.f);
  const k2s = Math.max(k2, dt * dt / 2 + dt * k1 / 2, dt * k1);
  const sortie = new Float32Array(images);
  let y = cible(-pre), v = 0, xp = y;
  const debut = -Math.round(pre * ips) * sous;
  for (let i = debut; i <= (images - 1) * sous; i++) {
    const x = cible(i * dt), xd = (x - xp) / dt;
    xp = x;
    y += dt * v;
    v += (dt * (x + k3 * xd - y - k1 * v)) / k2s;
    if (i >= 0 && i % sous === 0) sortie[i / sous] = y;
  }
  return sortie;
};

/** Le coude ou le genou : deux os de longueur l1 et l2 entre a et b ; `sens` choisit de quel côté il plie. */
export const plie = (a: Pt, b: Pt, l1: number, l2: number, sens: number): { m: Pt; b: Pt } => {
  const dx = b.x - a.x, dy = b.y - a.y, d0 = Math.max(0.001, Math.hypot(dx, dy)), d = Math.min(l1 + l2 - 0.5, Math.max(Math.abs(l1 - l2) + 0.5, d0));
  const ux = dx / d0, uy = dy / d0, x = (l1 * l1 - l2 * l2 + d * d) / (2 * d), h = Math.sqrt(Math.max(0, l1 * l1 - x * x)) * sens;
  return { m: { x: a.x + ux * x - uy * h, y: a.y + uy * x + ux * h }, b: { x: a.x + ux * d, y: a.y + uy * d } };
};

/** Un membre : deux bouts ronds, plus large d'un côté que de l'autre. */
export const os = (a: Pt, b: Pt, l1: number, l2: number) => {
  const d = Math.max(0.01, dist(a, b)), nx = (b.y - a.y) / d, ny = -(b.x - a.x) / d, r1 = l1 / 2, r2 = l2 / 2;
  return `M${n1(a.x + nx * r1)} ${n1(a.y + ny * r1)}L${n1(b.x + nx * r2)} ${n1(b.y + ny * r2)}A${n1(r2)} ${n1(r2)} 0 0 1 ${n1(b.x - nx * r2)} ${n1(b.y - ny * r2)}L${n1(a.x - nx * r1)} ${n1(a.y - ny * r1)}A${n1(r1)} ${n1(r1)} 0 0 1 ${n1(a.x + nx * r1)} ${n1(a.y + ny * r1)}Z`;
};
/** Un membre dont le bout est coupé net : rond au coude, droit au poignet. */
export const bout = (a: Pt, b: Pt, l1: number, l2: number) => {
  const d = Math.max(0.01, dist(a, b)), nx = (b.y - a.y) / d, ny = -(b.x - a.x) / d, r = l1 / 2, s = l2 / 2;
  return `M${n1(a.x + nx * r)} ${n1(a.y + ny * r)}L${n1(b.x + nx * s)} ${n1(b.y + ny * s)}L${n1(b.x - nx * s)} ${n1(b.y - ny * s)}L${n1(a.x - nx * r)} ${n1(a.y - ny * r)}A${n1(r)} ${n1(r)} 0 0 1 ${n1(a.x + nx * r)} ${n1(a.y + ny * r)}Z`;
};
/** Une manche : l'épaule, le coude, le poignet, d'un seul tenant et souple (largeurs l1, l2, l3). */
export const manche = (a: Pt, m: Pt, b: Pt, l1: number, l2: number, l3: number) => {
  const u1 = { x: m.x - a.x, y: m.y - a.y }, u2 = { x: b.x - m.x, y: b.y - m.y }, d1 = Math.max(1, Math.hypot(u1.x, u1.y)), d2 = Math.max(1, Math.hypot(u2.x, u2.y));
  const na = { x: -u1.y / d1, y: u1.x / d1 }, nb = { x: -u2.y / d2, y: u2.x / d2 };
  // Un coude très plié : deux os qui se recouvrent, sans pointe.
  if ((u1.x * u2.x + u1.y * u2.y) / (d1 * d2) < 0.35) return os(a, m, l1, l2) + bout(m, b, l2, l3);
  let nm = { x: na.x + nb.x, y: na.y + nb.y };
  const dm = Math.hypot(nm.x, nm.y);
  nm = dm < 0.3 ? na : { x: nm.x / dm, y: nm.y / dm };
  const g = [plus(a, { x: (na.x * l1) / 2, y: (na.y * l1) / 2 }), plus(entre(a, m, 0.55), { x: (na.x * mix(l1, l2, 0.55)) / 2, y: (na.y * mix(l1, l2, 0.55)) / 2 }), plus(m, { x: (nm.x * l2) / 2, y: (nm.y * l2) / 2 }), plus(entre(m, b, 0.45), { x: (nb.x * mix(l2, l3, 0.45)) / 2, y: (nb.y * mix(l2, l3, 0.45)) / 2 }), plus(b, { x: (nb.x * l3) / 2, y: (nb.y * l3) / 2 })];
  const c = [plus(b, { x: (-nb.x * l3) / 2, y: (-nb.y * l3) / 2 }), plus(entre(m, b, 0.45), { x: (-nb.x * mix(l2, l3, 0.45)) / 2, y: (-nb.y * mix(l2, l3, 0.45)) / 2 }), plus(m, { x: (-nm.x * l2) / 2, y: (-nm.y * l2) / 2 }), plus(entre(a, m, 0.55), { x: (-na.x * mix(l1, l2, 0.55)) / 2, y: (-na.y * mix(l1, l2, 0.55)) / 2 }), plus(a, { x: (-na.x * l1) / 2, y: (-na.y * l1) / 2 })];
  const r = l1 / 2;
  return `${courbe(g)} L${n1(c[0].x)} ${n1(c[0].y)}${courbe(c, false, true)} A${n1(r)} ${n1(r)} 0 0 0 ${n1(g[0].x)} ${n1(g[0].y)}Z`;
};

const hex = (c: string) => [1, 3, 5].map((i) => parseInt(c.slice(i, i + 2), 16));
export const melange = (a: string, b: string, t: number) => {
  const x = hex(a), y = hex(b), k = borne(t);
  return "#" + x.map((v, i) => Math.round(v + (y[i] - v) * k).toString(16).padStart(2, "0")).join("");
};
export const rgba = (c: string, alpha: number) => { const [r, g, b] = hex(c); return `rgba(${r},${g},${b},${Math.round(borne(alpha) * 1000) / 1000})`; };
