import { EvidenceClass } from '../../model/EvidenceClass';
import { MaterialForm } from '../../model/ExperienceMaterial';

export interface FormEvidence {
  /** The class this genre belongs to; it picks the matrix row. */
  evidenceClass: EvidenceClass;
  /**
   * Cap on claims about scene facts, when the genre is stricter than its class row.
   * Null leaves the matrix in charge.
   */
  sceneCap: number | null;
  /** One line saying what this genre can support, shown beside the material. */
  supports: string;
}

/**
 * Writing something vividly does not make it universally true. The key row is the third
 * person: writing oneself as "he" produces no objectivity, so it stays a self-model.
 * An unmarked genre overrides nothing, and a layered supplement follows the entry it
 * supplements, so both return null and the caller keeps the declared class.
 */
export function formEvidence(form: MaterialForm): FormEvidence | null {
  if (form === 'scene_account') {
    return {
      evidenceClass: 'scene',
      sceneCap: null,
      supports: '事后选择与组织过的叙述，仍是最直接的现场'
    };
  }
  if (form === 'declaration') {
    return {
      evidenceClass: 'self_model',
      sceneCap: 1,
      supports: '属于立场与自我确证，只作线索'
    };
  }
  if (form === 'first_person') {
    return {
      evidenceClass: 'self_model',
      sceneCap: 1,
      supports: '未区分宣言与场景，按较低的一侧计'
    };
  }
  if (form === 'dialogue') {
    return {
      evidenceClass: 'self_model',
      sceneCap: 1,
      supports: '语气不等于稳定结论'
    };
  }
  if (form === 'third_person') {
    return {
      evidenceClass: 'self_model',
      sceneCap: 1,
      supports: '接近自我模型，不是旁观者记录'
    };
  }
  if (form === 'poem') {
    return {
      evidenceClass: 'felt',
      sceneCap: 0,
      supports: '多义，不能按字面机制解释现场'
    };
  }
  if (form === 'reading_note') {
    return {
      evidenceClass: 'book',
      sceneCap: 0,
      supports: '能证明接触，不能证明接受'
    };
  }
  if (form === 'public_claim') {
    return {
      evidenceClass: 'book',
      sceneCap: 0,
      supports: '必须另附超出私人经验的资料'
    };
  }
  return null;
}

/** True when the genre takes its class and cap from the entry it supplements. */
export function followsOriginal(form: MaterialForm): boolean {
  return form === 'layered';
}

/** Display line for any genre, including the two that override nothing. */
export function formSupportsText(form: MaterialForm): string {
  if (form === 'layered') {
    return '随原条目的类别与上限，显示版本与时间差';
  }
  const evidence = formEvidence(form);
  return evidence === null ? '未标注文体，按记录本身的来源计' : evidence.supports;
}