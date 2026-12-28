import {
  type PointerEvent,
  useCallback,
  useEffect,
  useMemo,
  useRef,
  useState,
} from 'react';
import {
  Box,
  Button,
  ColorBox,
  Dropdown,
  Input,
  Section,
  Stack,
} from 'tgui-core/components';
import { clamp } from 'tgui-core/math';
import type { BooleanLike } from 'tgui-core/react';
import { resolveAsset } from '../assets';
import { useBackend } from '../backend';
import { Window } from '../layouts';
import { Dir } from './common/SpriteEditor/Types/types';
import {
  DETAIL,
  fillArea,
  flipDrawing,
  type Point,
  paintLine,
  SIZE,
} from './TattooStudio/tools';

type SessionData = {
  role: 'artist' | 'client';
  practice?: BooleanLike;
  phase: 'draft' | 'review' | 'applying';
  zone: string;
  targetName: string;
  revision: number;
};

type Stencil = { id: string; name: string };

type EditorMode =
  | { mode?: undefined }
  | {
      mode: 'preferences';
      editing: BooleanLike;
      zoneId: string;
      zones: { id: string; name: string }[];
    };

type StudioData = SessionData &
  EditorMode & {
    canSave?: BooleanLike;
    saveByDefault?: BooleanLike;
    direction: Dir;
    body: string;
    mask: string;
    draft: string;
    palette: string[];
    drawRejected?: number;
    drawRejectedRevision?: number | null;
    occupied?: Dir[];
    allViews?: BooleanLike;
    tattooViews?: { direction: Dir; image: string }[] | null;
    stencils?: Stencil[] | null;
    stencilLimit?: number;
    stencilError?: string | null;
  };

type RemovalData = SessionData & {
  mode: 'removal';
  tattoos: { id: string; side: string; image: string }[];
  selected: string | null;
};

const EMPTY = '0'.repeat(DETAIL * DETAIL);
const PIXEL_DIGITS =
  '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz-_';
const PATCH_PIXELS = 400;
const ACK_TIMEOUT = 2000;

function nextDraftPatch(from: string, to: string, revision: number) {
  if (from === to) return null;
  const expected = from.split('');
  let patch = '';
  for (let i = 0; i < from.length && patch.length < PATCH_PIXELS * 3; i++) {
    if (from[i] === to[i]) continue;
    patch += PIXEL_DIGITS[Math.floor(i / 64)] + PIXEL_DIGITS[i % 64] + to[i];
    expected[i] = to[i];
  }
  return { patch, revision, pixels: expected.join('') };
}

type DrawPatch = NonNullable<ReturnType<typeof nextDraftPatch>>;
const pigments: Record<string, string> = {
  '#262638': 'Графит',
  '#aa264b': 'Кармин',
  '#176b78': 'Бирюза',
  '#dc962d': 'Охра',
  '#8253b2': 'Фиолетовый',
  '#f3f2ed': 'Белый',
  '#9ca5ae': 'Серебристый',
  '#f1d344': 'Жёлтый',
  '#ee7634': 'Оранжевый',
  '#dc3540': 'Алый',
  '#e98aad': 'Розовый',
  '#398c54': 'Зелёный',
  '#304d8c': 'Тёмно-синий',
  '#63b5da': 'Голубой',
  '#835638': 'Коричневый',
};
const directions: [Dir, string][] = [
  [Dir.SOUTH, 'Спереди'],
  [Dir.NORTH, 'Со спины'],
  [Dir.EAST, 'Лицом вправо'],
  [Dir.WEST, 'Лицом влево'],
];
type Tool = 'brush' | 'eraser' | 'fill';
const drawingTools: [Tool, string, string][] = [
  ['brush', 'paint-brush', 'Кисть'],
  ['eraser', 'eraser', 'Ластик'],
  ['fill', 'fill-drip', 'Заливка'],
];
type Surface = {
  body: HTMLImageElement;
  alpha: Uint8ClampedArray;
  x: number;
  y: number;
  width: number;
  height: number;
};

function loadImage(url: string): Promise<HTMLImageElement> {
  return new Promise((resolve, reject) => {
    const image = new Image();
    image.onload = () => resolve(image);
    image.onerror = reject;
    image.src = url;
  });
}

async function loadSurface(bodyUrl: string, maskUrl: string): Promise<Surface> {
  const [body, mask] = await Promise.all([
    loadImage(bodyUrl),
    loadImage(maskUrl),
  ]);
  if (mask.width !== SIZE || mask.height !== SIZE) throw Error('Invalid mask');
  const canvas = document.createElement('canvas');
  canvas.width = canvas.height = SIZE;
  const ctx = canvas.getContext('2d')!;
  ctx.drawImage(mask, 0, 0);
  const alpha = ctx.getImageData(0, 0, SIZE, SIZE).data;
  let left = SIZE,
    top = SIZE,
    right = -1,
    bottom = -1;
  for (let y = 0; y < SIZE; y++) {
    for (let x = 0; x < SIZE; x++) {
      if (!alpha[(y * SIZE + x) * 4 + 3]) continue;
      left = Math.min(left, x);
      top = Math.min(top, y);
      right = Math.max(right, x);
      bottom = Math.max(bottom, y);
    }
  }
  if (right < left) throw Error('Empty mask');
  left = Math.max(0, left - 1);
  top = Math.max(0, top - 1);
  return {
    body,
    alpha,
    x: left * 2,
    y: top * 2,
    width: (Math.min(SIZE, right + 2) - left) * 2,
    height: (Math.min(SIZE, bottom + 2) - top) * 2,
  };
}

function renderTattoo(
  surface: Surface,
  pixels: string,
  palette: string[],
  editor: HTMLCanvasElement,
  preview: HTMLCanvasElement,
) {
  const ctx = editor.getContext('2d')!;
  const world = preview.getContext('2d')!;
  const { x, y, width, height } = surface;
  ctx.clearRect(0, 0, width, height);
  ctx.imageSmoothingEnabled = false;
  ctx.drawImage(
    surface.body,
    x / 2,
    y / 2,
    width / 2,
    height / 2,
    0,
    0,
    width,
    height,
  );
  world.clearRect(0, 0, SIZE, SIZE);
  world.drawImage(surface.body, 0, 0, SIZE, SIZE);
  for (let dy = 0; dy < height; dy += 2) {
    for (let dx = 0; dx < width; dx += 2) {
      const wx = (x + dx) / 2;
      const wy = (y + dy) / 2;
      if (!surface.alpha[(wy * SIZE + wx) * 4 + 3]) {
        ctx.fillStyle = 'rgba(0, 0, 0, 0.65)';
        ctx.fillRect(dx, dy, 2, 2);
        continue;
      }
      const colors: number[] = [];
      for (let i = 0; i < 4; i++) {
        const ix = i % 2,
          iy = Math.floor(i / 2);
        const color = parseInt(
          pixels[(y + dy + iy) * DETAIL + x + dx + ix],
          16,
        );
        if (!palette[color - 1]) continue;
        ctx.fillStyle = palette[color - 1];
        ctx.fillRect(dx + ix, dy + iy, 1, 1);
        colors.push(color);
      }
      // The world sprite uses the most frequent ink, breaking ties in reading order.
      let most = 0;
      for (const ink of colors) {
        const count = colors.filter((other) => ink === other).length;
        if (count <= most) continue;
        most = count;
        world.fillStyle = palette[ink - 1];
      }
      if (most) world.fillRect(wx, wy, 1, 1);
    }
  }
}

export function TattooStudio() {
  const { config, data } = useBackend<StudioData | RemovalData>();
  if (data.mode === 'removal') {
    return <RemovalStudio />;
  }
  const preferences = data.mode === 'preferences';
  return (
    <Window
      width={610}
      height={
        (data.palette.length > 8 ? 590 : 540) +
        (data.role === 'artist' && data.phase === 'draft' ? 28 : 0) +
        (preferences ? 50 : 0) +
        (data.role === 'artist' && data.phase === 'draft' && data.stencils
          ? 90
          : 0)
      }
      title={preferences ? 'Татуировки персонажа' : 'Тату-машинка'}
    >
      <Window.Content scrollable>
        <Studio
          key={JSON.stringify([
            config?.window?.key ?? data.targetName,
            preferences ? data.zoneId : data.zone,
            data.direction,
            data.role,
          ])}
        />
      </Window.Content>
    </Window>
  );
}

function RemovalStudio() {
  const { act, data } = useBackend<RemovalData>();
  const artist = data.role === 'artist';
  const choosing = artist && data.phase === 'draft';
  const [choice, setChoice] = useState<string>();
  const current = choosing
    ? (data.tattoos.find((tattoo) => tattoo.id === choice) ?? data.tattoos[0])
    : data.tattoos.find((tattoo) => tattoo.id === data.selected);

  return (
    <Window width={510} height={450} title="Сведение татуировки">
      <Window.Content scrollable>
        <Section title={`${data.targetName} · ${data.zone}`}>
          {choosing && (
            <Box mb={1}>
              {data.tattoos.map((tattoo) => (
                <Button
                  key={tattoo.id}
                  {...{ role: 'button' }}
                  selected={current?.id === tattoo.id}
                  onClick={() => setChoice(tattoo.id)}
                >
                  {tattoo.side}
                </Button>
              ))}
            </Box>
          )}
          {data.phase === 'draft' && !artist ? (
            <Box>Мастер выбирает татуировку для сведения.</Box>
          ) : current ? (
            <>
              {!choosing && <Box color="label">{current.side}</Box>}
              <img
                src={current.image}
                alt={`Татуировка: ${data.zone}, ${current.side}`}
                style={{
                  width: '100%',
                  height: 230,
                  objectFit: 'contain',
                  imageRendering: 'pixelated',
                }}
              />
            </>
          ) : (
            <Box>На этом участке нет доступной для сведения татуировки.</Box>
          )}
        </Section>
        <Section>
          {choosing && current && (
            <Button
              onClick={() =>
                act('select', { id: current.id, revision: data.revision })
              }
            >
              {data.practice ? 'Проверить выбор' : 'Показать клиенту'}
            </Button>
          )}
          {data.phase === 'review' && (
            <>
              <Box mb={1}>
                {data.practice
                  ? 'После сведения рисунок исчезнет с манекена.'
                  : 'После сведения рисунок исчезнет с тела и из сохранённых татуировок персонажа.'}
              </Box>
              {artist && !data.practice ? (
                <Box mb={1}>Клиент решает, сводить ли татуировку.</Box>
              ) : (
                <Button
                  color="bad"
                  disabled={!current}
                  onClick={() => act('approve', { revision: data.revision })}
                >
                  {data.practice
                    ? 'Свести с манекена'
                    : 'Согласиться на сведение'}
                </Button>
              )}
              <Button
                onClick={() => act('revise', { revision: data.revision })}
              >
                {artist ? 'Выбрать другую' : 'Попросить выбрать другую'}
              </Button>
            </>
          )}
          {data.phase === 'applying' && (
            <Box mb={1}>Идёт сведение татуировки…</Box>
          )}
          <Button onClick={() => act('cancel')}>
            {data.phase === 'review' && !artist
              ? 'Отказаться'
              : 'Прервать сеанс'}
          </Button>
        </Section>
      </Window.Content>
    </Window>
  );
}

function Studio() {
  const { act, data } = useBackend<StudioData>();
  const preferences = data.mode === 'preferences';
  const editing = preferences && !!data.editing;
  const artist = data.role === 'artist';
  const canSave = !artist && !data.practice && !!data.canSave;
  const [saveChoice, setSaveChoice] = useState<{
    revision: number;
    save: boolean;
  }>();
  const save =
    canSave &&
    (saveChoice?.revision === data.revision
      ? saveChoice.save
      : !!data.saveByDefault);
  const choosing = artist && data.phase === 'draft';
  const occupied = data.occupied || [];
  const [pendingRevision, setPendingRevision] = useState<number>();
  const awaitingCanvas = choosing && pendingRevision === data.revision;
  const canDraw = choosing && !occupied.includes(data.direction);
  const editable = canDraw && !awaitingCanvas;
  // Only stroke updates pack runs of transparent pixels. Full snapshots are hex.
  const remote = useMemo(
    () =>
      (data.draft || EMPTY).replace(/z(\d{1,4})z/g, (_, count) =>
        '0'.repeat(Number(count)),
      ),
    [data.draft],
  );
  const server = useRef({
    pixels: remote,
    revision: data.revision,
    rejected: data.drawRejected,
  });
  const [sync, setSync] = useState<'idle' | 'sending' | 'timeout' | 'rejected'>(
    'idle',
  );
  const [painting, setPainting] = useState(false);
  const [cursor, setCursor] = useState<Point | null>(null);
  const [surface, setSurface] = useState<Surface | null>(null);
  const [failed, setFailed] = useState(false);
  const [color, setColor] = useState(1);
  const [tool, setTool] = useState<Tool>('brush');
  const [size, setSize] = useState(1);
  const [pixels, setPixels] = useState(remote);
  const current = useRef(remote);
  const committed = useRef(remote);
  const flight = useRef<DrawPatch | null>(null);
  const sendTimer = useRef<number | undefined>(undefined);
  const strokeTimer = useRef<number | undefined>(undefined);
  const history = useRef<string[]>([]);
  const reviewHistory = useRef<string[] | null>(null);
  const stroke = useRef<{ id: number; before: string; point: Point } | null>(
    null,
  );
  const editor = useRef<HTMLCanvasElement>(null);
  const preview = useRef<HTMLCanvasElement>(null);
  const actual = useRef<HTMLCanvasElement>(null);
  const motor = useRef<HTMLAudioElement | null>(null);
  const motorIdle = useRef<number | undefined>(undefined);
  const stopMotor = useCallback(() => {
    if (motorIdle.current === undefined) return;
    window.clearTimeout(motorIdle.current);
    motorIdle.current = undefined;
    if (motor.current) {
      motor.current.pause();
      motor.current.currentTime = 0;
    }
  }, []);

  useEffect(() => {
    if (!awaitingCanvas) return;
    // A rejected operation (e.g. newly covered skin) may leave the revision unchanged.
    const timer = window.setTimeout(
      () => setPendingRevision(undefined),
      ACK_TIMEOUT,
    );
    return () => window.clearTimeout(timer);
  }, [awaitingCanvas]);

  useEffect(() => {
    if (!editable || preferences) return;
    const audio = new Audio(resolveAsset('tattoo_machine.ogg'));
    audio.loop = true;
    audio.volume = 0.2;
    motor.current = audio;
    return () => {
      stopMotor();
      motor.current = null;
    };
  }, [editable, preferences, stopMotor]);

  useEffect(() => {
    let active = true;
    setSurface(null);
    setFailed(false);
    loadSurface(data.body, data.mask).then(
      (result) => {
        if (active) setSurface(result);
      },
      () => {
        if (active) setFailed(true);
      },
    );
    return () => {
      active = false;
    };
  }, [data.body, data.mask]);

  const sendPatch = useCallback(
    (packet: DrawPatch) => {
      window.clearTimeout(sendTimer.current);
      flight.current = packet;
      setSync('sending');
      let attempts = 0;
      function send() {
        if (flight.current !== packet) return;
        if (attempts === 3) {
          setSync('timeout');
          return;
        }
        attempts++;
        act('draw_patch', { patch: packet.patch, revision: packet.revision });
        sendTimer.current = window.setTimeout(send, ACK_TIMEOUT);
      }
      send();
    },
    [act],
  );

  const flush = useCallback(() => {
    if (flight.current) return;
    const next = nextDraftPatch(
      server.current.pixels,
      committed.current,
      server.current.revision,
    );
    if (next) sendPatch(next);
    else setSync('idle');
  }, [sendPatch]);

  useEffect(
    () => () => {
      window.clearTimeout(sendTimer.current);
      window.clearTimeout(strokeTimer.current);
    },
    [],
  );

  // A status-only update must not rewind the brush or clear unsent edits.
  useEffect(() => {
    const previous = server.current;
    server.current = {
      pixels: remote,
      revision: data.revision,
      rejected: data.drawRejected,
    };
    // A delayed review response always displays exactly what the server approved.
    if (artist && !choosing) {
      window.clearTimeout(sendTimer.current);
      window.clearTimeout(strokeTimer.current);
      strokeTimer.current = undefined;
      stroke.current = null;
      flight.current = null;
      current.current = committed.current = remote;
      if (reviewHistory.current) {
        history.current = reviewHistory.current;
        reviewHistory.current = null;
      }
      setPendingRevision(undefined);
      setSync('idle');
      setPainting(false);
      setCursor(null);
      setPixels(remote);
      return;
    }
    if (
      previous.pixels === remote &&
      previous.revision === data.revision &&
      previous.rejected === data.drawRejected
    )
      return;
    const sent = flight.current;
    if (sent) {
      if (sent.revision !== data.revision && sent.pixels === remote) {
        window.clearTimeout(sendTimer.current);
        flight.current = null;
        flush();
      } else if (
        sent.revision !== data.revision ||
        (previous.rejected !== data.drawRejected &&
          (data.drawRejectedRevision == null ||
            data.drawRejectedRevision === sent.revision))
      ) {
        window.clearTimeout(sendTimer.current);
        setSync('rejected');
      }
      return;
    }
    if (previous.pixels === remote) return;
    if (editable && current.current !== previous.pixels) {
      // A local stroke may have started while a server-side stencil was being applied.
      const combined = remote.split('');
      for (let i = 0; i < remote.length; i++) {
        if (current.current[i] !== previous.pixels[i])
          combined[i] = current.current[i];
      }
      current.current = committed.current = combined.join('');
      setPixels(current.current);
      flush();
      return;
    }
    current.current = committed.current = remote;
    history.current = [];
    stroke.current = null;
    setPainting(false);
    stopMotor();
    setPixels(remote);
  }, [
    remote,
    data.revision,
    data.drawRejected,
    data.drawRejectedRevision,
    artist,
    choosing,
    editable,
    flush,
    stopMotor,
  ]);

  const displayedPixels = choosing ? pixels : remote;
  useEffect(() => {
    if (surface && editor.current && preview.current) {
      renderTattoo(
        surface,
        displayedPixels,
        data.palette,
        editor.current,
        preview.current,
      );
      if (cursor && editable) {
        const detail = editor.current.getContext('2d')!;
        detail.save();
        detail.globalCompositeOperation = 'difference';
        detail.fillStyle = 'white';
        detail.fillRect(cursor[0] - surface.x, cursor[1] - surface.y, 1, 1);
        detail.restore();
      }
      const ctx = actual.current?.getContext('2d');
      ctx?.clearRect(0, 0, SIZE, SIZE);
      ctx?.drawImage(preview.current, 0, 0);
    }
  }, [surface, displayedPixels, data.palette, cursor, editable]);

  function commit(next: string) {
    window.clearTimeout(strokeTimer.current);
    strokeTimer.current = undefined;
    current.current = committed.current = next;
    setPixels(next);
    flush();
  }

  function remember(before: string) {
    history.current.push(before);
    if (history.current.length > 32) history.current.shift();
  }

  function position(event: PointerEvent<HTMLCanvasElement>): Point {
    const r = event.currentTarget.getBoundingClientRect();
    return [
      clamp(
        surface!.x +
          Math.floor(((event.clientX - r.left) / r.width) * surface!.width),
        -1,
        DETAIL,
      ),
      clamp(
        surface!.y +
          Math.floor(((event.clientY - r.top) / r.height) * surface!.height),
        -1,
        DETAIL,
      ),
    ];
  }

  function paint(point: Point) {
    if (!surface || !stroke.current) return;
    const ink = tool === 'eraser' ? '0' : color.toString(16);
    const next =
      tool === 'fill'
        ? fillArea(current.current, surface.alpha, point, ink)
        : paintLine(
            current.current,
            surface.alpha,
            stroke.current.point,
            point,
            ink,
            size,
          );
    stroke.current.point = point;
    if (next === current.current) return;
    current.current = next;
    setPixels(next);
    if (strokeTimer.current === undefined) {
      strokeTimer.current = window.setTimeout(() => {
        strokeTimer.current = undefined;
        committed.current = current.current;
        flush();
      }, 150);
    }
    if (tool !== 'eraser' && motor.current) {
      if (motorIdle.current === undefined) {
        motor.current.play().catch(() => {});
      }
      window.clearTimeout(motorIdle.current);
      motorIdle.current = window.setTimeout(stopMotor, 500);
    }
  }

  function finishStroke() {
    if (!stroke.current) return;
    const { before } = stroke.current;
    stroke.current = null;
    setPainting(false);
    if (before !== current.current) {
      remember(before);
      commit(current.current);
    }
  }

  function finishPointerStroke(event: PointerEvent<HTMLCanvasElement>) {
    if (stroke.current?.id !== event.pointerId) return;
    stopMotor();
    finishStroke();
  }

  const hasInk = pixels !== EMPTY;
  const views = data.phase === 'draft' ? undefined : data.tattooViews;
  const busy =
    awaitingCanvas || sync !== 'idle' || painting || pixels !== remote;
  const flipped = useMemo(
    () =>
      editable && hasInk && surface && !painting
        ? flipDrawing(pixels, surface.alpha)
        : null,
    [editable, hasInk, pixels, surface, painting],
  );
  const scale = surface
    ? Math.min(12, Math.floor(252 / Math.max(surface.width, surface.height)))
    : 1;
  return (
    <>
      <Section
        title={
          preferences && choosing && !editing
            ? data.targetName
            : `${data.targetName} · ${data.zone}`
        }
        buttons={
          preferences &&
          !editing &&
          choosing && (
            <Dropdown
              width={15}
              disabled={hasInk || busy}
              selected={data.zoneId}
              displayText={data.zone}
              options={data.zones.map((zone) => ({
                value: zone.id,
                displayText: zone.name,
              }))}
              onSelected={(id) => {
                setPendingRevision(data.revision);
                act('zone', { zone: id, revision: data.revision });
              }}
            />
          )
        }
      >
        {choosing ? (
          <Box mb={0.5}>
            <Button.Checkbox
              {...{ role: 'checkbox' }}
              aria-checked={!!data.allViews}
              checked={!!data.allViews}
              disabled={busy || (!data.allViews && occupied.length > 0)}
              tooltip={
                !data.allViews && occupied.length > 0
                  ? 'Для нанесения на все стороны нужны четыре свободных ракурса'
                  : undefined
              }
              onClick={() =>
                act('set_all_views', {
                  enabled: data.allViews ? 0 : 1,
                  revision: data.revision,
                })
              }
            >
              Нанести на все стороны
            </Button.Checkbox>
          </Box>
        ) : (
          <Box mb={0.5}>
            {data.allViews
              ? 'Один эскиз для всех ракурсов'
              : `Только выбранная сторона · ${directions.find(([dir]) => dir === data.direction)?.[1] || ''}`}
          </Box>
        )}
        {views?.length ? (
          <Stack>
            {directions.map(([dir, label]) => {
              const view = views.find((entry) => entry.direction === dir);
              if (!view) return null;
              return (
                <Stack.Item
                  key={dir}
                  grow
                  basis={0}
                  minWidth={0}
                  textAlign="center"
                >
                  <img
                    src={view.image}
                    alt={`Татуировка · ${label}`}
                    style={{
                      width: '100%',
                      height: 82,
                      objectFit: 'contain',
                      imageRendering: 'pixelated',
                    }}
                  />
                  <Box color="label">{label}</Box>
                </Stack.Item>
              );
            })}
          </Stack>
        ) : (
          choosing &&
          directions.map(([dir, label]) => (
            <Button
              key={dir}
              selected={dir === data.direction}
              disabled={
                editing ||
                occupied.includes(dir) ||
                hasInk ||
                busy ||
                dir === data.direction
              }
              tooltip={
                occupied.includes(dir)
                  ? 'На этой стороне уже есть татуировка'
                  : undefined
              }
              onClick={() => {
                setPendingRevision(data.revision);
                act('direction', { direction: dir });
              }}
            >
              {label}
            </Button>
          ))
        )}
      </Section>
      <Stack>
        <Stack.Item grow basis={0}>
          <Section title="Эскиз на коже">
            <Box
              textAlign="center"
              height="255px"
              style={{ alignContent: 'center' }}
            >
              {surface ? (
                <canvas
                  ref={editor}
                  width={surface.width}
                  height={surface.height}
                  aria-label="Эскиз на выбранном участке кожи"
                  aria-description={
                    editable
                      ? 'Стрелки перемещают курсор, пробел применяет инструмент.'
                      : undefined
                  }
                  tabIndex={editable ? 0 : undefined}
                  onBlur={() => setCursor(null)}
                  onKeyDown={(event) => {
                    if (!editable || stroke.current) return;
                    const [x, y] = cursor || [
                      surface.x + Math.floor(surface.width / 2),
                      surface.y + Math.floor(surface.height / 2),
                    ];
                    if (event.key === ' ') {
                      stroke.current = {
                        id: -1,
                        before: current.current,
                        point: [x, y],
                      };
                      paint([x, y]);
                      finishStroke();
                      setCursor([x, y]);
                    } else {
                      const delta: Record<string, Point> = {
                        ArrowLeft: [-1, 0],
                        ArrowRight: [1, 0],
                        ArrowUp: [0, -1],
                        ArrowDown: [0, 1],
                      };
                      if (!delta[event.key]) return;
                      setCursor([
                        clamp(
                          x + delta[event.key][0],
                          surface.x,
                          surface.x + surface.width - 1,
                        ),
                        clamp(
                          y + delta[event.key][1],
                          surface.y,
                          surface.y + surface.height - 1,
                        ),
                      ]);
                    }
                    event.preventDefault();
                    event.stopPropagation();
                  }}
                  style={{
                    width: surface.width * scale,
                    height: surface.height * scale,
                    imageRendering: 'pixelated',
                    touchAction: 'none',
                    cursor: editable ? 'crosshair' : 'default',
                  }}
                  onPointerDown={(event) => {
                    if (
                      !editable ||
                      !event.isPrimary ||
                      event.button !== 0 ||
                      stroke.current
                    )
                      return;
                    event.currentTarget.setPointerCapture(event.pointerId);
                    setPainting(true);
                    setCursor(null);
                    const point = position(event);
                    stroke.current = {
                      id: event.pointerId,
                      before: current.current,
                      point,
                    };
                    paint(point);
                    if (tool === 'fill') finishStroke();
                  }}
                  onPointerMove={(event) => {
                    if (stroke.current?.id === event.pointerId)
                      paint(position(event));
                  }}
                  onPointerUp={finishPointerStroke}
                  onPointerCancel={finishPointerStroke}
                  onLostPointerCapture={finishPointerStroke}
                />
              ) : failed ? (
                'Участок недоступен в этом ракурсе.'
              ) : (
                'Загрузка спрайта…'
              )}
            </Box>
          </Section>
        </Stack.Item>
        <Stack.Item width="145px">
          <Section title={data.practice ? 'На манекене' : 'На персонаже'} fill>
            <Box textAlign="center">
              <canvas
                ref={preview}
                width={SIZE}
                height={SIZE}
                aria-label="Игровой спрайт с татуировкой"
                style={{ width: 96, height: 96, imageRendering: 'pixelated' }}
              />
              <Box color="label">Спрайт 32 × 32</Box>
              <canvas
                ref={actual}
                width={SIZE}
                height={SIZE}
                aria-label="Спрайт в исходном размере"
                style={{ imageRendering: 'pixelated' }}
              />
            </Box>
          </Section>
        </Stack.Item>
      </Stack>
      {canDraw && (
        <Section
          title="Чернила"
          buttons={
            <>
              <Button
                icon="rotate-left"
                disabled={!editable || !history.current.length || painting}
                onClick={() => commit(history.current.pop()!)}
              >
                Отменить штрих
              </Button>
              <Button.Confirm
                disabled={!editable || !hasInk || painting}
                confirmContent="Очистить?"
                onClick={() => {
                  remember(current.current);
                  commit(EMPTY);
                }}
              >
                Очистить
              </Button.Confirm>
            </>
          }
        >
          <Stack align="center" mb={0.5}>
            <Stack.Item>
              {drawingTools.map(([id, icon, label]) => (
                <Button
                  key={id}
                  icon={icon}
                  selected={tool === id}
                  onClick={() => setTool(id)}
                >
                  {label}
                </Button>
              ))}
            </Stack.Item>
            <Stack.Item grow textAlign="center">
              <Box inline mr={0.5} color="label">
                Размер
              </Box>
              {[1, 2, 3, 4, 5].map((value) => (
                <Button
                  key={value}
                  aria-label={`Размер кисти ${value}`}
                  selected={size === value && tool !== 'fill'}
                  disabled={tool === 'fill'}
                  onClick={() => setSize(value)}
                >
                  {value}
                </Button>
              ))}
            </Stack.Item>
            <Stack.Item>
              <Button
                icon="arrows-left-right"
                disabled={!flipped || flipped === pixels}
                tooltip={
                  hasInk && !painting && !flipped
                    ? 'После отражения часть рисунка выйдет за границы кожи'
                    : 'Отразить весь рисунок по горизонтали'
                }
                onClick={() => {
                  if (!flipped || flipped === pixels) return;
                  remember(current.current);
                  commit(flipped);
                }}
              >
                Отразить
              </Button>
            </Stack.Item>
          </Stack>
          {data.palette.map((value, index) => (
            <Button
              key={value}
              selected={tool !== 'eraser' && color === index + 1}
              tooltip={value}
              aria-label={`Чернила ${pigments[value.toLowerCase()] || value}`}
              onClick={() => {
                setColor(index + 1);
                if (tool === 'eraser') setTool('brush');
              }}
            >
              <ColorBox color={value} mr={0.5} />
              {pigments[value.toLowerCase()] || value}
            </Button>
          ))}
        </Section>
      )}
      <Section>
        {artist && (sync === 'timeout' || sync === 'rejected') && (
          <Box mb={1}>
            <Box color="bad" mb={0.5}>
              {sync === 'timeout'
                ? 'Нет подтверждения от сервера.'
                : 'Сервер отклонил изменения.'}{' '}
              Ваш эскиз остался на холсте.
            </Box>
            <Button
              onClick={() => {
                if (sync === 'timeout' && flight.current) {
                  sendPatch(flight.current);
                } else {
                  flight.current = null;
                  flush();
                }
              }}
            >
              Повторить отправку
            </Button>
          </Box>
        )}
        {data.phase === 'draft' &&
          (artist ? (
            <Button
              color="good"
              disabled={!surface || !hasInk || busy}
              onClick={() => {
                reviewHistory.current = history.current.slice();
                setPendingRevision(data.revision);
                act('review', { revision: data.revision });
              }}
            >
              {preferences || data.practice
                ? 'Проверить эскиз'
                : 'Показать на согласование'}
            </Button>
          ) : (
            <Box inline mr={1}>
              Мастер рисует эскиз.
              <Button ml={1} onClick={() => act('sync')}>
                Обновить эскиз
              </Button>
            </Box>
          ))}
        {data.phase === 'review' && (
          <>
            {canSave && (
              <Box mb={1}>
                <Button.Checkbox
                  {...{ role: 'checkbox' }}
                  aria-checked={save}
                  checked={save}
                  onClick={() =>
                    setSaveChoice({ revision: data.revision, save: !save })
                  }
                >
                  Сохранить для этого персонажа
                </Button.Checkbox>
                <Box color="label">
                  Рисунок появится и в следующих раундах, если поставить
                  галочку.
                </Box>
              </Box>
            )}
            {preferences && (
              <Box color="label" mb={1}>
                Рисунок будет виден при следующем появлении персонажа.
              </Box>
            )}
            {artist && !data.practice && !preferences ? (
              <Box inline mr={1}>
                Клиент рассматривает эскиз.
              </Box>
            ) : (
              <Button
                color="good"
                disabled={!surface}
                onClick={() =>
                  act('approve', {
                    revision: data.revision,
                    save: preferences || save,
                  })
                }
              >
                {preferences
                  ? 'Сохранить на персонаже'
                  : data.practice
                    ? 'Нанести на манекен'
                    : 'Одобрить нанесение'}
              </Button>
            )}
            <Button onClick={() => act('revise', { revision: data.revision })}>
              {artist ? 'Изменить эскиз' : 'Попросить правки'}
            </Button>
          </>
        )}
        {data.phase === 'applying' && (
          <Box inline mr={1}>
            Идёт нанесение татуировки…
          </Box>
        )}
        <Button color="bad" onClick={() => act('cancel')}>
          {preferences ? 'Отмена' : 'Прервать сеанс'}
        </Button>
      </Section>
      {choosing && data.stencils && (
        <StencilLibrary
          stencils={data.stencils}
          busy={busy}
          hasInk={hasInk}
          editable={editable}
          onApply={(id) => {
            setPendingRevision(data.revision);
            act('apply_stencil', { id, revision: data.revision });
          }}
        />
      )}
      {choosing && !data.stencils && data.stencilError && (
        <Box color="bad">{data.stencilError}</Box>
      )}
    </>
  );
}

function StencilLibrary({
  stencils,
  busy,
  hasInk,
  editable,
  onApply,
}: {
  stencils: Stencil[];
  busy: boolean;
  hasInk: boolean;
  editable: boolean;
  onApply: (id: string) => void;
}) {
  const { act, data } = useBackend<StudioData>();
  const [name, setName] = useState('');
  const [selectedId, setSelectedId] = useState<string>();
  const selected =
    stencils.find((stencil) => stencil.id === selectedId) ?? stencils[0];
  const limit = data.stencilLimit ?? 12;
  const trimmedName = name.trim();
  return (
    <Section title={`Мои трафареты · ${stencils.length}/${limit}`}>
      {selected && (
        <Stack align="center" mb={0.5}>
          <Stack.Item grow minWidth={0}>
            <Dropdown
              fluid
              selected={selected.id}
              displayText={selected.name}
              options={stencils.map((stencil) => ({
                value: stencil.id,
                displayText: stencil.name,
              }))}
              onSelected={setSelectedId}
            />
          </Stack.Item>
          <Stack.Item>
            <Button
              disabled={busy || !editable || hasInk}
              tooltip={hasInk ? 'Для трафарета нужен чистый холст' : undefined}
              onClick={() => onApply(selected.id)}
            >
              На холст
            </Button>
            <Button.Confirm
              key={selected.id}
              disabled={busy}
              confirmContent="Удалить трафарет?"
              onClick={() =>
                act('delete_stencil', {
                  id: selected.id,
                  revision: data.revision,
                })
              }
            >
              Удалить
            </Button.Confirm>
          </Stack.Item>
        </Stack>
      )}
      <Stack align="center">
        <Stack.Item grow minWidth={0}>
          <Input
            fluid
            maxLength={32}
            placeholder="Название нового трафарета"
            aria-label="Название нового трафарета"
            value={name}
            onChange={setName}
          />
        </Stack.Item>
        <Stack.Item>
          <Button
            disabled={
              busy || !hasInk || !trimmedName || stencils.length >= limit
            }
            tooltip={
              stencils.length >= limit
                ? 'Чтобы сохранить новый трафарет, удалите один из старых'
                : undefined
            }
            onClick={() =>
              act('save_stencil', {
                name: trimmedName,
                revision: data.revision,
              })
            }
          >
            Сохранить эскиз
          </Button>
        </Stack.Item>
      </Stack>
      {data.stencilError && (
        <Box mt={0.5} color="bad">
          {data.stencilError}
        </Box>
      )}
    </Section>
  );
}
