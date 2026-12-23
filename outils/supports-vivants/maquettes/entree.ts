import { page } from "./pages";
(window as unknown as { __maquette: typeof page }).__maquette = page;
