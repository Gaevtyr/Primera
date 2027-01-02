import {
  Box,
  Button,
  Dimmer,
  Icon,
  Section,
  Stack,
} from 'tgui-core/components';

import { useBackend } from '../../backend';
import type { MainData } from './data';

function hullStatus(data: MainData, hull: number) {
  if (hull === 2) return 'Пилот уязвим';
  if (!data.enclosed) return hull ? 'Повреждён' : 'Открытая кабина';
  if (data.cabin_breach) {
    return data.cabin_sealed ? 'Утечка воздуха' : 'Пробоина';
  }
  return hull ? 'Терморегулятор отключён' : 'Исправен';
}

function getStatus(data: MainData) {
  const severity = (zone: MainData['parts'][number]['zone']) =>
    data.parts.find((part) => part.zone === zone)?.severity ?? 0;
  const hull = severity('chest');
  const head = severity('head');
  const arms = [severity('l_arm'), severity('r_arm')];
  const legs = [severity('l_leg'), severity('r_leg')];
  const rows: [string, number, string][] = [
    [
      'Корпус',
      data.cabin_breach ? 2 : hull,
      hullStatus(data, hull),
    ],
    [
      'Питание',
      data.power_failed || data.power_fire ? 2 : data.power_short ? 1 : 0,
      data.power_failed
        ? 'Мех обесточен'
        : data.power_fire
          ? 'Замыкание и пожар'
          : data.power_short
            ? 'Короткое замыкание'
            : 'В норме',
    ],
    ['Наведение', head, ['В норме', 'Цикл модулей +25%', 'Сбой прицела'][head]],
  ];
  if (data.parts.some(({ zone }) => zone.endsWith('_arm'))) {
    const failed = arms.filter((value) => value === 2).length;
    rows.push([
      'Руки',
      Math.max(...arms),
      failed === 2
        ? 'Обе отключены'
        : failed
          ? arms[0] === 2
            ? 'Левая отключена'
            : 'Правая отключена'
          : arms.some(Boolean)
            ? 'Задержка действий'
            : 'В норме',
    ]);
  }
  const penalty = (legs[0] + legs[1]) * 25;
  rows.push([
    'Ходовая',
    Math.max(...legs),
    data.steering_lost
      ? 'Потеря управления'
      : penalty
        ? `Время шага +${penalty}%`
        : 'В норме',
  ]);
  return rows;
}

export const AlertPane = (props) => {
  const { act, data } = useBackend<MainData>();
  const {
    scanmod_rating,
    can_use_overclock,
    overclock_safety_available,
    overclock_safety,
    overclock_mode,
    overclock_temp_percentage,
  } = data;
  return (
    <Section
      title="Состояние"
      buttons={
        (!!overclock_mode || !!can_use_overclock) && (
          <>
            <Button
              icon="forward"
              disabled={!!data.power_failed}
              onClick={() => !!can_use_overclock && act('toggle_overclock')}
              color={
                overclock_mode &&
                (overclock_temp_percentage > 1
                  ? 'bad'
                  : overclock_temp_percentage > 0.5
                    ? 'average'
                    : 'good')
              }
            >
              {overclock_mode ? 'Overclocking ' : 'Overclock '}(
              {Math.round(Math.max(overclock_temp_percentage * 100, 0))}%)
            </Button>
            {!!overclock_safety_available && (
              <Button
                icon={
                  overclock_safety
                    ? 'temperature-arrow-down'
                    : 'temperature-arrow-up'
                }
                onClick={() => act('toggle_overclock_safety')}
                color={overclock_safety ? 'good' : 'bad'}
                tooltip={
                  overclock_safety
                    ? 'OC safety prevents overheat.'
                    : 'OC safety disabled.'
                }
              />
            )}
          </>
        )
      }
    >
      <Stack vertical>
        {!scanmod_rating ? (
          <Box height={8}>
            <Dimmer>Нет сканирующего модуля.</Dimmer>
          </Box>
        ) : (
          getStatus(data).map(([name, level, status]) => (
            <Stack.Item key={name}>
              <Stack justify="space-between">
                <Stack.Item>
                  <Icon
                    mr={1}
                    color={['good', 'average', 'bad'][level]}
                    name={level ? 'triangle-exclamation' : 'check'}
                  />
                  {name}
                </Stack.Item>
                <Stack.Item color={['good', 'average', 'bad'][level]}>
                  {status}
                </Stack.Item>
              </Stack>
            </Stack.Item>
          ))
        )}
      </Stack>
    </Section>
  );
};
