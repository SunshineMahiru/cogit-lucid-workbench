import { ROUTES } from './Routes';

/**
 * Where each former drawer entry lives now that the drawer is gone. A destination is either one
 * of the three root positions (plus `mine`, reached from the trace screen) or an existing route.
 */
export interface EntryPlacement {
  id: string;
  title: string;
  destination: string;
  /** `placed` once the author has decided where it goes; `pending` keeps its old route reachable. */
  status: 'placed' | 'pending';
}

/** All 23 former drawer entries and their ruled destinations, per the 2026-11-23 ruling. */
export const ENTRY_PLACEMENTS: EntryPlacement[] = [
  { id: 'drawer_plan', title: '计划', destination: ROUTES.PLAN, status: 'placed' },
  { id: 'drawer_relation', title: '旧关系', destination: ROUTES.RELATION, status: 'placed' },
  { id: 'drawer_anchor', title: '价值锚点', destination: ROUTES.ANCHOR, status: 'placed' },
  { id: 'drawer_model', title: '模型', destination: ROUTES.MODEL, status: 'placed' },
  { id: 'drawer_tension', title: '矛盾', destination: ROUTES.TENSION, status: 'placed' },
  { id: 'drawer_cost', title: '代价', destination: 'limit', status: 'placed' },
  { id: 'drawer_vow', title: '承诺', destination: 'limit', status: 'placed' },
  { id: 'drawer_gate', title: '门与刻字', destination: 'limit', status: 'placed' },
  { id: 'drawer_other', title: '他者', destination: 'limit', status: 'placed' },
  { id: 'drawer_act', title: '行动与表达', destination: ROUTES.ACT, status: 'placed' },
  { id: 'drawer_rule', title: '规则', destination: ROUTES.RULE, status: 'placed' },
  { id: 'drawer_status', title: '状态', destination: 'limit', status: 'placed' },
  { id: 'drawer_review', title: '复盘', destination: 'run', status: 'placed' },
  { id: 'drawer_free_write', title: '随便想想', destination: 'trace', status: 'placed' },
  { id: 'drawer_year_rings', title: '年轮', destination: 'trace', status: 'placed' },
  { id: 'drawer_encounter', title: '偶然相遇', destination: ROUTES.ENCOUNTER, status: 'placed' },
  { id: 'drawer_review_history', title: '复盘历史', destination: 'trace', status: 'placed' },
  { id: 'drawer_let_go', title: '已放下', destination: 'trace', status: 'placed' },
  { id: 'drawer_weekly', title: '周结算', destination: 'trace', status: 'placed' },
  { id: 'drawer_lexicon', title: '我的词典', destination: ROUTES.LEXICON, status: 'placed' },
  { id: 'drawer_run_template', title: '我的走法', destination: 'run', status: 'placed' },
  { id: 'drawer_settings', title: '设置', destination: ROUTES.SETTINGS, status: 'placed' },
  { id: 'drawer_background', title: '页面背景', destination: ROUTES.BACKGROUND_APPLY, status: 'placed' }
];