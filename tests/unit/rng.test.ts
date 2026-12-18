import { describe, it, expect } from 'vitest';
import { Rng } from '../../src/core/rng';

describe('Rng', () => {
  describe('déterminisme', () => {
    it('deux Rng avec le même seed produisent la même séquence de next()', () => {
      const a = new Rng(12345);
      const b = new Rng(12345);
      const seqA = Array.from({ length: 100 }, () => a.next());
      const seqB = Array.from({ length: 100 }, () => b.next());
      expect(seqA).toEqual(seqB);
    });

    it('le seed par défaut est déterministe', () => {
      const a = new Rng();
      const b = new Rng(1);
      const seqA = Array.from({ length: 20 }, () => a.next());
      const seqB = Array.from({ length: 20 }, () => b.next());
      expect(seqA).toEqual(seqB);
    });

    it('deux seeds différents produisent des séquences différentes', () => {
      const rA = new Rng(1);
      const rB = new Rng(2);
      const seqA = Array.from({ length: 50 }, () => rA.next());
      const seqB = Array.from({ length: 50 }, () => rB.next());
      expect(seqA).not.toEqual(seqB);
    });
  });

  describe('next()', () => {
    it('retourne toujours un nombre dans [0, 1)', () => {
      const rng = new Rng(42);
      for (let i = 0; i < 10000; i++) {
        const v = rng.next();
        expect(v).toBeGreaterThanOrEqual(0);
        expect(v).toBeLessThan(1);
        expect(Number.isFinite(v)).toBe(true);
      }
    });
  });

  describe('int(min, max)', () => {
    it('reste dans les bornes incluses [min, max] et couvre plusieurs valeurs', () => {
      const rng = new Rng(7);
      const seen = new Set<number>();
      for (let i = 0; i < 2000; i++) {
        const v = rng.int(1, 6);
        expect(Number.isInteger(v)).toBe(true);
        expect(v).toBeGreaterThanOrEqual(1);
        expect(v).toBeLessThanOrEqual(6);
        seen.add(v);
      }
      // Chaque valeur de 1 à 6 doit être atteinte.
      expect(seen.size).toBe(6);
    });

    it('gère les bornes négatives', () => {
      const rng = new Rng(99);
      for (let i = 0; i < 1000; i++) {
        const v = rng.int(-5, 5);
        expect(Number.isInteger(v)).toBe(true);
        expect(v).toBeGreaterThanOrEqual(-5);
        expect(v).toBeLessThanOrEqual(5);
      }
    });

    it('retourne min quand min === max', () => {
      const rng = new Rng(3);
      for (let i = 0; i < 50; i++) {
        expect(rng.int(4, 4)).toBe(4);
      }
    });
  });

  describe('float(min, max)', () => {
    it('retourne toujours un nombre dans [min, max)', () => {
      const rng = new Rng(123);
      for (let i = 0; i < 10000; i++) {
        const v = rng.float(-2.5, 3.5);
        expect(v).toBeGreaterThanOrEqual(-2.5);
        expect(v).toBeLessThan(3.5);
        expect(Number.isFinite(v)).toBe(true);
      }
    });
  });

  describe('pick(array)', () => {
    it('retourne toujours un élément du tableau, jamais undefined pour un tableau non vide', () => {
      const rng = new Rng(2024);
      const arr = ['a', 'b', 'c', 'd'] as const;
      for (let i = 0; i < 1000; i++) {
        const v = rng.pick(arr);
        expect(v).toBeDefined();
        expect(arr).toContain(v);
      }
    });

    it('retourne l’unique élément d’un tableau de taille 1', () => {
      const rng = new Rng(11);
      for (let i = 0; i < 20; i++) {
        expect(rng.pick([42])).toBe(42);
      }
    });

    it('couvre plusieurs éléments avec un grand échantillon', () => {
      const rng = new Rng(55);
      const arr = [10, 20, 30, 40];
      const seen = new Set<number>();
      for (let i = 0; i < 1000; i++) {
        seen.add(rng.pick(arr));
      }
      expect(seen.size).toBe(arr.length);
    });
  });

  describe('chance(p)', () => {
    it('chance(0) retourne toujours false', () => {
      const rng = new Rng(5);
      for (let i = 0; i < 1000; i++) {
        expect(rng.chance(0)).toBe(false);
      }
    });

    it('chance(1) retourne toujours true', () => {
      const rng = new Rng(5);
      for (let i = 0; i < 1000; i++) {
        expect(rng.chance(1)).toBe(true);
      }
    });

    it('chance(0.5) retourne statistiquement ~50% de true', () => {
      for (let seed = 1; seed <= 5; seed++) {
        const rng = new Rng(seed);
        let trues = 0;
        const draws = 1000;
        for (let i = 0; i < draws; i++) {
          if (rng.chance(0.5)) trues++;
        }
        expect(trues).toBeGreaterThanOrEqual(400);
        expect(trues).toBeLessThanOrEqual(600);
      }
    });
  });
});
