/**
 * Story — fil conducteur entre les niveaux.
 */

export interface StoryBeat {
  act: number;
  level: number;
  title: string;
  text: string;
}

export const STORY: StoryBeat[] = [
  {
    act: 1,
    level: 0,
    title: 'Le Dernier Saloon',
    text: 'Red Mesa. Le Syndicat Dust s\'en empare. Vesper, gunslinger cyber, tombe sur la ville assiégée.',
  },
  {
    act: 1,
    level: 1,
    title: 'La Ligne des Neons',
    text: 'Le Syndicat progresse vers la ville. Vesper doit tenir la ligne.',
  },
  {
    act: 2,
    level: 2,
    title: 'Le Neon Canyon',
    text: 'Les robots du Syndicat chassent. Vesper doit les arrêter.',
  },
  {
    act: 2,
    level: 3,
    title: 'La Citadelle',
    text: 'Le Syndicat s\'installe dans la citadelle. Vesper doit les expulser.',
  },
  {
    act: 3,
    level: 4,
    title: 'Le Neon Baron',
    text: 'Le Baron Neon se dresse. Vesper doit le vaincre.',
  },
  {
    act: 3,
    level: 5,
    title: 'Le Baron Neon',
    text: 'Le boss final. Le Baron Neon. Vesper doit le vaincre pour sauver Red Mesa.',
  },
];

export function getStoryBeat(level: number): StoryBeat {
  const beat = STORY.find((b) => b.level === level);
  if (!beat) {
    throw new Error(`No story beat for level ${level}`);
  }
  return beat;
}

export function getAct(level: number): number {
  return getStoryBeat(level).act;
}
