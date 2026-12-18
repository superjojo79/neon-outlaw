import { describe, it, expect } from 'vitest';
import { distance, circleCollision, clamp } from '../../src/core/collision';

describe('distance', () => {
  it('retourne 0 pour des points identiques', () => {
    expect(distance({ x: 4, y: 7 }, { x: 4, y: 7 })).toBe(0);
  });

  it('calcule une distance horizontale', () => {
    expect(distance({ x: 0, y: 0 }, { x: 5, y: 0 })).toBe(5);
  });

  it('calcule une distance verticale', () => {
    expect(distance({ x: 0, y: 0 }, { x: 0, y: 7 })).toBe(7);
  });

  it('calcule une distance diagonale (3-4-5)', () => {
    expect(distance({ x: 0, y: 0 }, { x: 3, y: 4 })).toBe(5);
  });

  it('est symétrique', () => {
    const a = { x: -2, y: 5 };
    const b = { x: 6, y: -1 };
    expect(distance(a, b)).toBe(distance(b, a));
    expect(distance(a, b)).toBe(10);
  });
});

describe('circleCollision', () => {
  const circle = (x: number, y: number, radius: number) => ({
    pos: { x, y },
    radius,
  });

  it('retourne true pour deux cercles qui se chevauchent', () => {
    expect(circleCollision(circle(0, 0, 5), circle(4, 0, 5))).toBe(true);
  });

  it('retourne false pour deux cercles séparés', () => {
    expect(circleCollision(circle(0, 0, 5), circle(11, 0, 5))).toBe(false);
  });

  it('retourne true pour deux cercles exactement en contact (distance === r1 + r2)', () => {
    // Le code utilise <= (dx² + dy² <= r²) : le contact exact compte comme une collision.
    expect(circleCollision(circle(0, 0, 5), circle(10, 0, 5))).toBe(true);
    // Contact diagonal : distance 5 === 3 + 2.
    expect(circleCollision(circle(0, 0, 3), circle(3, 4, 2))).toBe(true);
  });

  it('retourne false juste au-delà du contact', () => {
    expect(circleCollision(circle(0, 0, 5), circle(10.001, 0, 5))).toBe(false);
  });

  it('retourne true quand un cercle est contenu dans un autre', () => {
    expect(circleCollision(circle(0, 0, 10), circle(1, 1, 2))).toBe(true);
  });
});

describe('clamp', () => {
  it('laisse inchangée une valeur dans l’intervalle', () => {
    expect(clamp(5, 0, 10)).toBe(5);
  });

  it('retourne min pour une valeur sous min', () => {
    expect(clamp(-3, 0, 10)).toBe(0);
  });

  it('retourne max pour une valeur au-dessus de max', () => {
    expect(clamp(42, 0, 10)).toBe(10);
  });

  it('gère les bornes exactes', () => {
    expect(clamp(0, 0, 10)).toBe(0);
    expect(clamp(10, 0, 10)).toBe(10);
  });

  it('gère min === max', () => {
    expect(clamp(5, 3, 3)).toBe(3);
    expect(clamp(-1, 3, 3)).toBe(3);
    expect(clamp(10, 3, 3)).toBe(3);
  });

  it('fonctionne avec des bornes négatives', () => {
    expect(clamp(-5, -10, -2)).toBe(-5);
    expect(clamp(-20, -10, -2)).toBe(-10);
    expect(clamp(0, -10, -2)).toBe(-2);
  });
});
