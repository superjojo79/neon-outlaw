import { getLevel } from './levels';

export interface StoryBeat {
  act: number;
  level: number;
  title: string;
  text: string;
}

const scenes = [
  'Le piano du saloon joue encore, mais toute la ville est dans le noir. Vesper repère les câbles du Syndicat Dust. Ils pompent le courant de Red Mesa.',
  'Les rails rougeoient sous les bottes de Vesper. Un train blindé emporte les batteries de la ville. Il faut dégager la voie.',
  'Au fond du canyon, les drones suivent la chaleur du convoi. Vesper glisse son étoile de shérif dans la poussière. Les leurres sont prêts.',
  'Derrière les portes de la citadelle, une voix grésille à la radio. « Ici Red Mesa. Les pompes à eau tiendront encore dix minutes. »',
  'Le dernier relais alimente le bouclier du Baron. Vesper arme ses revolvers. Une seule ligne de défense sépare encore la ville de ses batteries.',
  'Sur le toit, le Baron Neon branche son armure au réseau. Ses canons virent au rouge. Détruis son armure pour rallumer Red Mesa.',
];

export const STORY: StoryBeat[] = scenes.map((text, level) => {
  const { act, title } = getLevel(level);
  return { act, level, title, text };
});

export function getStoryBeat(level: number): StoryBeat {
  const beat = STORY[level];
  if (!beat) throw new Error(`No story beat for level ${level}`);
  return beat;
}

export function getAct(level: number): number {
  return getStoryBeat(level).act;
}
