import type { MainData } from './data';

export type Zone = MainData['parts'][number]['zone'] | 'chest' | 'modules';

// Label row and side, in viewBox units. A SOUTH frame faces the viewer.
export const labels: Record<Zone, [y: number, side: number]> = {
  head: [24, -1],
  chest: [24, 1],
  r_arm: [77, -1],
  l_arm: [77, 1],
  groin: [130, -1],
  modules: [130, 1],
  r_leg: [183, -1],
  l_leg: [183, 1],
};

// Boundaries in source pixels, measured from the centre line and the top of the DMI frame.
// The frame's alpha supplies the outline, including open cabs and gaps between limbs.
type Profile = {
  visor: [halfWidth: number, bottom: number];
  arm: [shoulderStart: number, elbowStart: number, bottom: number];
  // Some open-cab frames lower the hands alongside the legs.
  hand?: [start: number, bottom: number];
  waist: [top: number, bottom: number, powerHalfWidth: number];
};

const heavy: Profile = { visor: [4, 7], arm: [9, 10, 24], waist: [13, 20, 3] };
const ripley: Profile = { visor: [4, 9], arm: [6, 9, 27], waist: [13, 17, 3] };
const gygax: Profile = {
  visor: [5, 6],
  arm: [8, 9, 22],
  hand: [11, 27],
  waist: [13, 21, 3],
};
const honker: Profile = { visor: [5, 7], arm: [9, 10, 22], waist: [15, 22, 4] };
const profiles: Record<string, Profile> = {
  marauder: heavy,
  mauler: heavy,
  seraph: heavy,
  gygax,
  darkgygax: gygax,
  honker,
  darkhonker: honker,
  ripley,
  ripleymkii: ripley,
  paddy: ripley,
  hauler: ripley,
  deathripley: ripley,
  durand: {
    visor: [4, 6],
    arm: [9, 10, 22],
    hand: [11, 27],
    waist: [13, 19, 3],
  },
  reticence: { visor: [6, 9], arm: [9, 8, 27], waist: [14, 20, 3] },
  phazon: {
    visor: [5, 9],
    arm: [7, 10, 22],
    hand: [11, 27],
    waist: [13, 20, 3],
  },
  odysseus: { visor: [5, 10], arm: [8, 8, 22], waist: [14, 21, 3] },
  clarke: { visor: [5, 13], arm: [10, 11, 24], waist: [18, 24, 3] },
  vim: { visor: [5, 18], arm: [0, 0, 0], waist: [21, 24, 2] },
  savannah_ivanov: { visor: [7, 17], arm: [7, 8, 36], waist: [25, 29, 3] },
  golden: { visor: [7, 14], arm: [8, 10, 31], waist: [19, 25, 3] },
  gardren: { visor: [7, 13], arm: [8, 8, 30], waist: [19, 26, 3] },
  golden_gardren: { visor: [10, 23], arm: [15, 17, 47], waist: [31, 43, 6] },
};

function zoneAt(profile: Profile, x: number, y: number): Zone {
  const { visor, arm, hand, waist } = profile;
  const distance = Math.abs(x);
  if (y < visor[1] && distance < visor[0]) return 'head';
  if (
    (y < arm[2] && distance >= (y < waist[0] ? arm[0] : arm[1])) ||
    (hand && y >= arm[2] && y < hand[1] && distance >= hand[0])
  ) {
    return x < 0 ? 'r_arm' : 'l_arm';
  }
  if (y < waist[0]) return 'chest';
  if (y < waist[1] && distance < waist[2]) return 'groin';
  if (y < Math.min(waist[0] + 4, waist[1]) && distance < waist[2] + 4)
    return 'modules';
  return x < 0 ? 'r_leg' : 'l_leg';
}

type Mask = { path: string; x: number; y: number };
type Sprite = {
  transform: string;
  masks: Partial<Record<Zone, Mask>>;
  width: number;
  height: number;
};

// Trace each horizontal run once per frame. Colour updates reuse these same hit areas.
export function traceChassis(
  image: HTMLImageElement,
  model: string,
  hasLeft: boolean,
  hasRight: boolean,
): Sprite | null {
  const { width, height } = image;
  const canvas = document.createElement('canvas');
  canvas.width = width;
  canvas.height = height;
  const ctx = canvas.getContext('2d');
  if (!ctx) return null;
  ctx.drawImage(image, 0, 0);
  const pixels = ctx.getImageData(0, 0, width, height).data;
  const profile = profiles[model] ?? heavy;
  const masks: Sprite['masks'] = {};
  let left = width,
    top = height,
    right = 0,
    bottom = 0;
  for (let y = 0; y < height; y++) {
    let run: Zone | null = null;
    let start = 0;
    for (let x = 0; x <= width; x++) {
      let zone =
        x < width && pixels[(y * width + x) * 4 + 3]
          ? zoneAt(profile, x + 0.5 - width / 2, y)
          : null;
      if ((zone === 'l_arm' && !hasLeft) || (zone === 'r_arm' && !hasRight))
        zone = 'chest';
      if (zone === run) continue;
      if (run) {
        left = Math.min(left, start);
        right = Math.max(right, x);
        top = Math.min(top, y);
        bottom = y + 1;
        const mask = masks[run] ?? { path: '', x: start, y };
        masks[run] = mask;
        mask.path += `M${start} ${y}H${x}v1H${start}Z`;
        const [row, side] = labels[run];
        const end = side < 0 ? start : x - 1;
        const score = (col: number, line: number) =>
          side * col - Math.abs(line - (row * height) / 212);
        if (score(end, y) >= score(mask.x, mask.y)) {
          mask.x = end;
          mask.y = y;
        }
      }
      run = zone;
      start = x;
    }
  }
  if (right <= left) return null;
  const scale = Math.min(164 / (right - left), 186 / (bottom - top));
  const dx = (-scale * (left + right)) / 2;
  const dy = 106 - (scale * (top + bottom)) / 2;
  for (const mask of Object.values(masks)) {
    mask.x = dx + scale * (mask.x + 0.5);
    mask.y = dy + scale * (mask.y + 0.5);
  }
  return {
    masks,
    width,
    height,
    transform: `translate(${dx},${dy}) scale(${scale})`,
  };
}
