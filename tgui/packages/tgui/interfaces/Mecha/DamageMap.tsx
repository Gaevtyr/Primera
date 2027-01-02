import { useEffect, useState } from 'react';
import { Icon } from 'tgui-core/components';
import { useBackend, useSharedState } from '../../backend';
import { labels, traceChassis, type Zone } from './chassis';
import type { MainData } from './data';

const framePrefix = 'data:image/png;base64,';

const effects: Record<string, [string, string]> = {
  chest: ['Корпус повреждён', 'Удары ранят пилота'],
  head: ['Цикл модулей +25%', 'Сбой прицела, цикл +50%'],
  groin: ['Замыкание, расход энергии на шаг +50%', 'Нужна сварка снаружи'],
  arm: ['Задержка +50%', 'Рука отключена'],
  leg: ['Время шага +25%', 'Время шага +50%'],
};

// HSL keeps the middle of the scale bright instead of mixing red and green into brown.
export function integrityColor(percent: number | null) {
  if (percent === null) return '#8294a6';
  const value = Math.max(0, Math.min(percent, 100));
  const hue = value <= 50 ? value : 50 + (value - 50) * 1.8;
  return `hsl(${hue}, 91%, 63%)`;
}

const scale = [0, 25, 50, 75, 100].map(integrityColor).join(', ');

export function percentText(value: number | null) {
  if (value === null) return '—';
  if (value > 0 && value < 1) return '<1%';
  if (value > 99 && value < 100) return '>99%';
  return `${Math.round(value)}%`;
}

type Readout = {
  zone: Zone;
  name: string;
  health: number | null;
  points?: string;
  detail: string;
  failed: boolean;
  action?: () => void;
};

export function DamageMap() {
  const { act, data } = useBackend<MainData>();
  const [, setShowModuleList] = useSharedState('showModuleList', true);
  const [highlight, setHighlight] = useState<Zone | null>(null);
  const { chassis_model: model, chassis_sprite: frame } = data;
  const src = framePrefix + frame;
  const hasLeft = data.parts.some((part) => part.zone === 'l_arm');
  const hasRight = data.parts.some((part) => part.zone === 'r_arm');
  const [sprite, setSprite] = useState<ReturnType<typeof traceChassis>>(null);
  useEffect(() => {
    setSprite(null);
    const image = new Image();
    image.onload = () =>
      setSprite(traceChassis(image, model, hasLeft, hasRight));
    image.src = src;
    return () => {
      image.onload = null;
    };
  }, [src, model, hasLeft, hasRight]);

  const readouts: Readout[] = data.parts.map(
    ({ zone, name, integrity, severity, hp, max_hp }) => {
      let effect = effects[zone.replace(/^[lr]_/, '')]?.[severity - 1];
      if (zone === 'chest' && severity === 2 && data.cabin_breach) {
        effect = data.cabin_sealed
          ? 'Пилот уязвим, утечка воздуха'
          : 'Пилот уязвим, пробоина';
      }
      if (zone === 'chest' && data.enclosed && severity === 1) {
        effect = data.cabin_breach
          ? 'Пробоина, нет охлаждения'
          : 'Нет терморегуляции';
      }
      if (zone === 'groin' && data.power_fire) {
        effect = 'Пожар в кабине';
      }
      if (zone.endsWith('_leg') && data.steering_lost) {
        effect = 'Случайное направление';
      }
      return {
        zone,
        name,
        health: integrity,
        points: `${hp}/${max_hp} HP`,
        detail: effect || 'Штатный режим',
        failed: severity === 2,
      };
    },
  );

  // The rack shows the weakest installed module. Empty slots and weapons have no integrity value.
  let weakest = -1;
  for (const [index, module] of data.modules.entries()) {
    if (module.integrity == null || !module.ref) continue;
    if (
      weakest < 0 ||
      module.integrity < (data.modules[weakest].integrity ?? 1)
    ) {
      weakest = index;
    }
  }
  const module = data.modules[weakest];
  readouts.push({
    zone: 'modules',
    name: 'Модули',
    health: module?.integrity == null ? null : 100 * module.integrity,
    failed: !!module?.broken,
    detail: module ? module.name : 'Нет модулей с прочностью',
    action: module
      ? () => {
          setShowModuleList(true);
          act('select_module', { index: weakest });
        }
      : undefined,
  });

  const active = readouts.find((item) => item.zone === highlight);
  return (
    <div className="MechaMap">
      <div className="MechaMap__body">
        <svg
          viewBox="-168 0 336 212"
          aria-hidden="true"
          className="MechaMap__model"
        >
          <g className="MechaMap__guides">
            <path d="M0 0V212M-86 106H86" strokeDasharray="3 6" />
            <circle cy="105" r="83" strokeDasharray="2 5" />
            <path d="M-76 10h12m-12 0v12M76 10H64m12 0v12M-76 202h12m-12 0v-12M76 202H64m12 0v-12" />
          </g>
          {sprite && (
            <>
              <g className="MechaMap__sprite">
                {readouts.map(({ zone, health, action }) => (
                  <path
                    key={zone}
                    className="MechaMap__zone"
                    data-zone={zone}
                    data-lit={highlight === zone}
                    transform={sprite.transform}
                    d={sprite.masks[zone]?.path}
                    style={{
                      color: integrityColor(health),
                      cursor: action ? 'pointer' : 'default',
                    }}
                    onMouseEnter={() => setHighlight(zone)}
                    onMouseLeave={() => setHighlight(null)}
                    onClick={action}
                  />
                ))}
                <image
                  href={src}
                  transform={sprite.transform}
                  width={sprite.width}
                  height={sprite.height}
                />
              </g>
              <g className="MechaMap__lead">
                {readouts.map(({ zone, health }) => {
                  const mask = sprite.masks[zone];
                  if (!mask) return null;
                  const [row, side] = labels[zone];
                  const elbow =
                    side *
                    Math.min(85, Math.abs(mask.x) + Math.abs(row - mask.y));
                  return (
                    <g key={zone} style={{ color: integrityColor(health) }}>
                      <path
                        d={`M${side * 88} ${row}H${elbow}L${mask.x} ${mask.y}`}
                      />
                      <circle cx={mask.x} cy={mask.y} r="2" />
                    </g>
                  );
                })}
              </g>
            </>
          )}
        </svg>
        {readouts.map(({ zone, name, health, failed, action }) => {
          const [y, side] = labels[zone];
          const value = percentText(health);
          const label = failed ? 'Отказ' : value;
          return (
            <button
              type="button"
              key={zone}
              className="MechaMap__label"
              style={{
                [side < 0 ? 'left' : 'right']: '1%',
                top: `${(100 * y) / 212}%`,
                color: integrityColor(health),
              }}
              aria-label={`${name}, ${value}${failed ? ', отказ' : ''}${action ? ', Открыть' : ''}`}
              aria-disabled={!action}
              data-lit={highlight === zone}
              onClick={action}
              onMouseEnter={() => setHighlight(zone)}
              onMouseLeave={() => setHighlight(null)}
              onFocus={() => setHighlight(zone)}
              onBlur={() => setHighlight(null)}
            >
              <span>{name}</span>
              <strong>
                {label}
                {action && <Icon name="arrow-right" />}
              </strong>
            </button>
          );
        })}
      </div>
      <div className="MechaMap__legend">
        {active ? (
          <>
            <strong style={{ color: integrityColor(active.health) }}>
              {active.name} {active.points ?? percentText(active.health)}
            </strong>
            <span>{active.detail}</span>
          </>
        ) : (
          <>
            <span>Отказ</span>
            <div
              className="MechaMap__scale"
              style={{ background: `linear-gradient(90deg, ${scale})` }}
            />
            <span>Исправно</span>
          </>
        )}
      </div>
    </div>
  );
}
