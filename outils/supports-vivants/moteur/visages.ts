/** Les visages et l'état d'un personnage. COPIE des vidéos (`outils/video/studio/src/composants/Ustadh.tsx`, `pubs/serie2/types.ts`), avec en plus ce que demandent les ablutions. */
export type Qui = "b" | "k";
export type Bouche = { ouvre: number; large: number; ferme: number };
export type NomGeste = "presente" | "salut" | "menton" | "haussement" | "index" | "ouvertes" | "coeur" | "livre";
export type Etat = {
  qui: Qui; x: number; y: number; taille: number; t: number; lacet: number; tangage: number; roulis: number; regard: { x: number; y: number };
  visage: Visage; bouche: Bouche; force: number; ecoute: number; geste?: { nom: NomGeste; k: number; cible?: { x: number; y: number } }; penche?: number; opacite?: number;
  /** 0 … 1 : le bout de la langue sort entre les dents (la lettre ث). */
  langue?: number;
  /** Pour les ablutions : il retire ses lunettes, puis sa calotte ; l'eau dans la bouche gonfle les joues (-1 à gauche … 1 à droite, et la force). */
  lunettes?: boolean; calotte?: boolean; joues?: { cote: number; k: number };
};

/** Le réglage d'un visage : chaque valeur se mélange avec une autre, pour passer d'une expression à l'autre. */
export type Visage = {
  sourcils: number; // -1 froncés … 0 … 1 très levés
  arriere: number; // écart du sourcil lointain : > 0 plus haut, < 0 plus bas (un sourcil levé = interrogatif)
  inquiet: number; // les bouts intérieurs des sourcils montent
  yeux: number; // ouverture : 0.5 plissés … 1 … 1.35 écarquillés
  rieurs: number; // 0 à 1 : les joues remontent sous les yeux
  clin: number; // 0 à 1 : l'œil de devant se ferme (clin d'œil complice)
  ouvre: number; // 0 à 1 : la bouche s'ouvre
  large: number; // 0.4 (un « o ») … 1 … 1.2 (grand sourire)
  courbe: number; // -1 (moue) … 1 (sourire)
  dents: number; // 0 à 1
  tete: number; // degrés d'inclinaison ajoutés
  rire: number; // 0 à 1 : secousse du rire
};

export const EXPRESSIONS: Record<string, Visage> = {
  neutre: { sourcils: 0, arriere: 0, inquiet: 0, yeux: 1, rieurs: 0, clin: 0, ouvre: 0, large: 1, courbe: 0.25, dents: 0, tete: 0, rire: 0 },
  sourire: { sourcils: 0.15, arriere: 0, inquiet: 0, yeux: 0.95, rieurs: 0.6, clin: 0, ouvre: 0.12, large: 1.1, courbe: 0.9, dents: 1, tete: -2, rire: 0 },
  rire: { sourcils: 0.35, arriere: 0, inquiet: 0.2, yeux: 0.55, rieurs: 1, clin: 0, ouvre: 0.85, large: 1.15, courbe: 1, dents: 1, tete: -6, rire: 1 },
  etonne: { sourcils: 1, arriere: 0, inquiet: 0.3, yeux: 1.3, rieurs: 0, clin: 0, ouvre: 0.75, large: 0.45, courbe: 0, dents: 0, tete: 3, rire: 0 },
  interroge: { sourcils: 0.3, arriere: -0.9, inquiet: 0, yeux: 1.05, rieurs: 0, clin: 0, ouvre: 0, large: 0.8, courbe: -0.1, dents: 0, tete: 6, rire: 0 },
  reflexion: { sourcils: -0.35, arriere: 0.5, inquiet: 0, yeux: 0.8, rieurs: 0, clin: 0, ouvre: 0, large: 0.75, courbe: -0.25, dents: 0, tete: 5, rire: 0 },
  complice: { sourcils: 0.1, arriere: 0.4, inquiet: 0, yeux: 0.95, rieurs: 0.7, clin: 1, ouvre: 0.05, large: 1.05, courbe: 0.85, dents: 0.6, tete: -5, rire: 0 },
  surpris: { sourcils: 1.15, arriere: 0.1, inquiet: 0, yeux: 1.38, rieurs: 0, clin: 0, ouvre: 0.4, large: 0.75, courbe: -0.2, dents: 0.4, tete: -4, rire: 0 },
  enthousiaste: { sourcils: 0.6, arriere: 0, inquiet: 0, yeux: 1.12, rieurs: 0.5, clin: 0, ouvre: 0.5, large: 1.2, courbe: 1, dents: 1, tete: -3, rire: 0 },
  /** Une parole religieuse ou un sujet sérieux : visage calme, aucun sourire, même quand il parle. */
  grave: { sourcils: 0.05, arriere: 0, inquiet: 0.22, yeux: 0.94, rieurs: 0, clin: 0, ouvre: 0, large: 0.94, courbe: -0.08, dents: 0, tete: 0, rire: 0 },
  /** Pendant une récitation : paisible, attentif, les yeux sur la page. */
  serein: { sourcils: 0.08, arriere: 0, inquiet: 0.12, yeux: 0.92, rieurs: 0.18, clin: 0, ouvre: 0, large: 1, courbe: 0.36, dents: 0, tete: 0, rire: 0 },
  /** Pour le dialogue (directeur, 22/12/2026 : « plus chaleureux entre les deux ») : un sourire doux, bouche fermée, tête un peu penchée. */
  tendre: { sourcils: 0.14, arriere: 0, inquiet: 0.22, yeux: 0.9, rieurs: 0.55, clin: 0, ouvre: 0, large: 1.06, courbe: 0.78, dents: 0, tete: -3, rire: 0 },
  /** Il pose la question en souriant : on a envie de répondre. */
  invite: { sourcils: 0.5, arriere: 0, inquiet: 0.12, yeux: 1.04, rieurs: 0.4, clin: 0, ouvre: 0.04, large: 1.06, courbe: 0.68, dents: 0.5, tete: 3, rire: 0 },
  /** Prêt à rire : le sourire est grand, les yeux plissés, les épaules bougent à peine. */
  amuse: { sourcils: 0.42, arriere: 0, inquiet: 0.1, yeux: 0.8, rieurs: 0.9, clin: 0, ouvre: 0.2, large: 1.16, courbe: 1, dents: 1, tete: 3, rire: 0.35 },
  /** Ce qu'il vient d'entendre le touche. */
  touche: { sourcils: 0.3, arriere: 0, inquiet: 0.62, yeux: 1, rieurs: 0.12, clin: 0, ouvre: 0.04, large: 0.96, courbe: 0.16, dents: 0, tete: 4, rire: 0 },
  gene: { sourcils: 0.4, arriere: 0, inquiet: 1, yeux: 0.95, rieurs: 0.2, clin: 0, ouvre: 0.1, large: 1, courbe: -0.35, dents: 0.7, tete: 7, rire: 0 },
};
export type NomExpression = keyof typeof EXPRESSIONS;
