import { bresenhamLine } from '../common/SpriteEditor/helpers';

export const SIZE = 32;
export const DETAIL = SIZE * 2;
export type Point = [number, number];

/** Each opaque pixel in the 32×32 limb mask allows four detail samples. */
function onSkin(alpha: Uint8ClampedArray, x: number, y: number) {
  if (x < 0 || y < 0 || x >= DETAIL || y >= DETAIL) return false;
  const cell = Math.floor(y / 2) * SIZE + Math.floor(x / 2);
  return !!alpha[cell * 4 + 3];
}

export function paintLine(
  pixels: string,
  alpha: Uint8ClampedArray,
  from: Point,
  to: Point,
  ink: string,
  size: number,
) {
  const result = pixels.split('');
  const offset = Math.floor((size - 1) / 2);
  const plot = (x: number, y: number) => {
    for (let py = y - offset; py < y - offset + size; py++) {
      for (let px = x - offset; px < x - offset + size; px++) {
        if (onSkin(alpha, px, py)) result[py * DETAIL + px] = ink;
      }
    }
  };
  bresenhamLine(...from, ...to, plot);
  plot(...to);
  return result.join('');
}

/** Four-way fill. Mark samples when queued so each one is visited once. */
export function fillArea(
  pixels: string,
  alpha: Uint8ClampedArray,
  [x, y]: Point,
  ink: string,
) {
  const target = pixels[y * DETAIL + x];
  if (!onSkin(alpha, x, y) || target === ink) return pixels;
  const result = pixels.split('');
  const queue: number[] = [];
  const visit = (px: number, py: number) => {
    const index = py * DETAIL + px;
    if (result[index] !== target || !onSkin(alpha, px, py)) return;
    result[index] = ink;
    queue.push(index);
  };
  visit(x, y);
  while (queue.length) {
    const index = queue.pop()!;
    const px = index % DETAIL;
    const py = Math.floor(index / DETAIL);
    visit(px - 1, py);
    visit(px + 1, py);
    visit(px, py - 1);
    visit(px, py + 1);
  }
  return result.join('');
}

/** Reflect in place around the drawing's bounds. Never crop ink to fit an asymmetric limb. */
export function flipDrawing(pixels: string, alpha: Uint8ClampedArray) {
  let left = DETAIL;
  let right = -1;
  for (let i = 0; i < pixels.length; i++) {
    if (pixels[i] === '0') continue;
    left = Math.min(left, i % DETAIL);
    right = Math.max(right, i % DETAIL);
  }
  const result = pixels.split('');
  for (let y = 0; y < DETAIL; y++) {
    for (let x = left; x <= right; x++) {
      const ink = pixels[y * DETAIL + left + right - x];
      if (ink !== '0' && !onSkin(alpha, x, y)) return null;
      result[y * DETAIL + x] = ink;
    }
  }
  return result.join('');
}
