// Les deux seules fonctions de react-dom dont `moteur.tsx` se sert (le paquet de types n'est pas installé ici).
declare module "react-dom" { export const flushSync: <T>(f: () => T) => T }
declare module "react-dom/client" { export const createRoot: (e: Element) => { render: (n: import("react").ReactNode) => void } }
