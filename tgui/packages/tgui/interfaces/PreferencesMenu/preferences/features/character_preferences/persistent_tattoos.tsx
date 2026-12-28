import { useState } from 'react';
import { useBackend } from 'tgui/backend';
import { Button, Dropdown, Stack } from 'tgui-core/components';

import type { PreferencesMenuData } from '../../../types';
import type { FeatureToggle } from '../base';

type TattooPreferences = PreferencesMenuData & {
  tattoo_count: number | null;
  tattoo_revision: number;
  saved_tattoos: { id: string; label: string }[];
};

function SavedTattoos() {
  const { act, data } = useBackend<TattooPreferences>();
  const [selectedId, setSelectedId] = useState<string>();
  const {
    saved_tattoos: tattoos,
    active_slot: slot,
    tattoo_revision: revision,
  } = data;
  const selected =
    tattoos.find((entry) => entry.id === selectedId) ?? tattoos[0];
  if (!selected) return null;

  const target = { slot, id: selected.id, revision };
  return (
    <>
      <Stack.Item>
        <Dropdown
          fluid
          maxItems={7}
          selected={selected.id}
          displayText={selected.label}
          options={tattoos.map(({ id, label }) => ({
            value: id,
            displayText: label,
          }))}
          onSelected={setSelectedId}
        />
      </Stack.Item>
      <Stack>
        <Button
          icon="pen"
          aria-label={`Изменить татуировку — ${selected.label}`}
          onClick={() => act('open_tattoo_editor', target)}
        >
          Изменить
        </Button>
        <Button.Confirm
          key={selected.id}
          color="bad"
          icon="trash"
          aria-label={`Удалить татуировку — ${selected.label}`}
          confirmContent="Удалить?"
          onClick={() => act('delete_tattoo', target)}
        >
          Удалить
        </Button.Confirm>
      </Stack>
    </>
  );
}

export const persistent_tattoos: FeatureToggle = {
  name: 'Татуировки',
  description:
    'Рисуйте, изменяйте и удаляйте татуировки без мастера. Изменения применятся при следующем появлении персонажа.',
  component: ({ value, handleSetValue }) => {
    const { act, data } = useBackend<TattooPreferences>();
    const {
      active_slot: slot,
      tattoo_count: count,
      tattoo_revision: revision,
    } = data;
    return (
      <Stack vertical key={`${slot}-${revision}`}>
        <Stack>
          <Button
            disabled={count == null}
            onClick={() => act('open_tattoo_editor', { slot })}
          >
            Нарисовать
          </Button>
          <Button.Confirm
            color="bad"
            disabled={!count}
            confirmContent="Удалить все?"
            onClick={() => act('clear_tattoos', { slot, revision })}
          >
            Удалить все ({count ?? 0})
          </Button.Confirm>
        </Stack>
        {!!count && <SavedTattoos />}
        <Button.Checkbox
          checked={!!value}
          tooltip="При согласовании эскиза с мастером сохранение будет включено по умолчанию. Для каждого рисунка выбор можно изменить."
          onClick={() => handleSetValue(!value)}
        >
          Сохранять татуировки мастера
        </Button.Checkbox>
      </Stack>
    );
  },
};
