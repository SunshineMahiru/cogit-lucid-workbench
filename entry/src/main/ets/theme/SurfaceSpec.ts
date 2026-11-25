/**
 * The four record faces of the token plan. A face states what kind of knowledge an object is:
 * open is concluded or a plain record, held has support but no conclusion, sealed is kept by
 * time and shows no body, reading is a number to be checked and needs no container at all.
 * This pure module decides keys and measures; the theme resolves them against the live palette.
 */
export type SurfaceForm = 'open' | 'held' | 'sealed' | 'reading';

/** Which palette entry paints the face; an empty key paints nothing, so the page shows through. */
export type SurfaceBackgroundKey = '' | 'surface' | 'page';

/** The largest type role a face may carry; sealed has no body text at all. */
export type SurfaceFontKey = '' | 'title' | 'subtitle' | 'reading';

export interface SurfaceStyle {
  backgroundKey: SurfaceBackgroundKey;
  /** Corner radius in vp. */
  radius: number;
  /** Border width in vp; zero means no border. */
  borderWidth: number;
  maxFontKey: SurfaceFontKey;
}

const OPEN: SurfaceStyle = { backgroundKey: 'surface', radius: 16, borderWidth: 0, maxFontKey: 'title' };
const HELD: SurfaceStyle = { backgroundKey: 'surface', radius: 16, borderWidth: 0, maxFontKey: 'subtitle' };
const SEALED: SurfaceStyle = { backgroundKey: 'page', radius: 8, borderWidth: 0.5, maxFontKey: '' };
const READING: SurfaceStyle = { backgroundKey: '', radius: 0, borderWidth: 0, maxFontKey: 'reading' };

/**
 * Style of one face. Open and held deliberately share background, radius and border: they
 * differ by type role, ink and node set, never by container colour.
 */
export function surfaceStyle(form: SurfaceForm): SurfaceStyle {
  if (form === 'held') {
    return HELD;
  }
  if (form === 'sealed') {
    return SEALED;
  }
  if (form === 'reading') {
    return READING;
  }
  return OPEN;
}

/**
 * Line heights of the roles the token plan adds beside the type scale. They live apart from
 * LINE_HEIGHT on purpose: feeling breathes at 30, fact is set tight at 20, the year inside a
 * ring takes 44, and a label sits at 16 so a row of labels stays compact.
 */
export const ROLE_LINE_HEIGHT = {
  feeling: 30,
  fact: 20,
  ringYear: 44,
  label: 16
};

/** Every text role the token plan names; no role beyond these twelve exists. */
export type LineHeightRole =
  'ringYear' | 'stepQuestion' | 'claimSettled' | 'claimHeld' | 'claimLead' |
  'feeling' | 'fact' | 'reading' | 'body' | 'label' | 'note' | 'count';

/**
 * Absolute line height in vp for one text role. Roles that also appear in LINE_HEIGHT keep the
 * same value; label is the fourth role added beside the type scale.
 */
export function roleLineHeight(role: LineHeightRole): number {
  if (role === 'ringYear') {
    return ROLE_LINE_HEIGHT.ringYear;
  }
  if (role === 'stepQuestion') {
    return 34;
  }
  if (role === 'claimSettled') {
    return 30;
  }
  if (role === 'claimHeld') {
    return 28;
  }
  if (role === 'claimLead') {
    return 22;
  }
  if (role === 'feeling') {
    return ROLE_LINE_HEIGHT.feeling;
  }
  if (role === 'fact') {
    return ROLE_LINE_HEIGHT.fact;
  }
  if (role === 'reading') {
    return 20;
  }
  if (role === 'body') {
    return 22;
  }
  if (role === 'label') {
    return ROLE_LINE_HEIGHT.label;
  }
  if (role === 'note') {
    return 18;
  }
  // count keeps the reading height.
  return 20;
}

/** The kinds of clickable target a screen sizes; a label row wraps one or more compact labels. */
export type TouchTargetKind = 'button' | 'chip' | 'labelRow';

export interface TouchTargetSpec {
  /** Minimum side in vp for the clickable area. */
  min: number;
  /** Preferred side in vp. */
  recommended: number;
  /** True when only the row is clickable and its labels stay tight. */
  compactContent?: boolean;
}

/** Touch target measures per kind; label rows keep compact text inside a full-height row. */
export function touchTargetSpec(kind: TouchTargetKind): TouchTargetSpec {
  if (kind === 'labelRow') {
    return { min: 40, recommended: 48, compactContent: true };
  }
  return { min: 40, recommended: 48 };
}
