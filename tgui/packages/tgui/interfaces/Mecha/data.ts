import type { BooleanLike } from 'tgui-core/react';

import type { Region } from '../common/AccessConfig';

export type AccessData = {
  name: string;
  number: number;
};

export type MainData = {
  isoperator: BooleanLike;
  ui_theme: string;
  name: string;
  integrity: number;
  integrity_max: number;
  power_failed: BooleanLike;
  power_level: number;
  power_max: number;
  mecha_flags: number;
  cabin_breach: BooleanLike;
  power_short: BooleanLike;
  power_fire: BooleanLike;
  steering_lost: BooleanLike;
  parts: {
    zone: 'chest' | 'head' | 'groin' | 'l_arm' | 'r_arm' | 'l_leg' | 'r_leg';
    name: string;
    integrity: number;
    hp: number;
    max_hp: number;
    severity: 0 | 1 | 2;
  }[];
  mechflag_keys: Record<string, number>;

  can_use_overclock: BooleanLike;
  overclock_safety_available: BooleanLike;
  overclock_safety: BooleanLike;
  overclock_mode: BooleanLike;
  overclock_temp_percentage: number;

  one_access: BooleanLike;
  regions: Region[];
  accesses: string[];

  servo_rating: number;
  scanmod_rating: number;
  capacitor_rating: number;

  cabin_pressure_warning_min: number;
  cabin_pressure_hazard_min: number;
  cabin_pressure_warning_max: number;
  cabin_pressure_hazard_max: number;
  cabin_temp_warning_min: number;
  cabin_temp_hazard_min: number;
  cabin_temp_warning_max: number;
  cabin_temp_hazard_max: number;

  one_atmosphere: number;
  cabin_pressure: number;
  cabin_temp: number;
  enclosed: BooleanLike;
  cabin_sealed: BooleanLike;
  dna_lock: string | null;
  weapons_safety: BooleanLike;
  mech_view: string;
  chassis_model: string;
  chassis_sprite: string;
  modules: MechModule[];
  selected_module_index: number;
  sheet_material_amount: number;
  diagnostic_status: BooleanLike;
};

export type MechModule = {
  selected: BooleanLike;
  slot: string;
  icon: string;
  name: string;
  detachable: BooleanLike;
  integrity: number | null;
  broken: BooleanLike;
  mount_disabled: BooleanLike;
  can_be_toggled: BooleanLike;
  can_be_triggered: BooleanLike;
  active: BooleanLike;
  active_label: string;
  equip_cooldown: string;
  energy_per_use: number;
  snowflake: Snowflake;
  ref: string;
};

export type Snowflake = {
  snowflake_id: string;
  integrity: number;
};
