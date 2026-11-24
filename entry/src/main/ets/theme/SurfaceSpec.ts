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
 * LINE_HEIGHT on purpose: feeling breathes at 30, fact is set tight at 20, and the year inside
 * a ring takes 44.
 */
export const ROLE_LINE_HEIGHT = {
  feeling: 30,
  fact: 20,
  ringYear: 44
};
