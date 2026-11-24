import { AppSettings } from './AppSettings';

/** Which decorative entries may enter the control tree; data keeps accumulating either way. */
export interface DecorationVisibility {
  rings: boolean;
  encounter: boolean;
  freeThink: boolean;
  quietRoom: boolean;
  shape: boolean;
}

/** Trace page tabs; turning the rings off removes the third tab rather than emptying it. */
export function tracePageTabs(ringsEnabled: boolean): string[] {
  return ringsEnabled ? ['时间线', '年历', '年轮'] : ['时间线', '年历'];
}

/** One key per switch; a missing value reads as on, and turning one off never hides another. */
export function decorationVisibility(settings: AppSettings): DecorationVisibility {
  return {
    rings: settings.ringsEnabled !== false,
    encounter: settings.encounterEnabled !== false,
    freeThink: settings.freeThinkEnabled !== false,
    quietRoom: settings.quietRoomEnabled !== false,
    shape: settings.shapeEnabled !== false
  };
}
