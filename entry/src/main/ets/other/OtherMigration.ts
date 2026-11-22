import { relationalStore } from '@kit.ArkData';
import { RelationDao } from '../db/dao/RelationDao';
import { OtherDao } from '../db/dao/OtherDao';
import { Relation } from '../model/Relation';
import { INFERENCE_ZONES, MyInference, Other, OtherVoice, createInference, createOther, createVoice } from '../model/Other';

/**
 * Projects old relation rows onto the separated tables. Entries the other person said
 * become their own words; every other entry stays the author's account with its zone
 * unmarked, so nothing is guessed about what the old text meant. Ids are derived from
 * the source row, which makes a second run a no-op.
 */
export async function migrateRelationsToOthers(store: relationalStore.RdbStore): Promise<number> {
  const relations: Relation[] = await new RelationDao(store).queryAll();
  const dao = new OtherDao(store);
  let migrated = 0;
  for (const relation of relations) {
    const otherId = `other_${relation.id}`;
    if (await dao.exists(otherId)) {
      continue;
    }
    const other: Other = createOther(relation.name, 0);
    other.id = otherId;
    other.disclosure = relation.trustLevel;
    other.noInferenceZones = relation.forbidAnalysis ? INFERENCE_ZONES.slice() : [];
    other.level = relation.level;
    await dao.insert(other);

    for (let index = 0; index < relation.interactionLog.length; index += 1) {
      const entry = relation.interactionLog[index];
      const level = entry.level ?? relation.level;
      if (entry.source === 'stated') {
        const voice: OtherVoice = createVoice(otherId, entry.content, entry.timestamp);
        voice.id = `voice_${relation.id}_${index}`;
        voice.quoteScope = entry.citation ?? 'hidden';
        // A statement that stays on the device never also enters a model request.
        voice.allowContext = entry.allowContext === true && voice.quoteScope !== 'hidden';
        voice.level = level;
        await dao.insertVoice(voice);
      } else {
        const inference: MyInference = createInference(otherId, entry.content, '', entry.timestamp);
        inference.id = `inf_${relation.id}_${index}`;
        inference.origin = entry.source ?? 'observation';
        inference.level = level;
        await dao.insertInference(inference);
      }
    }

    const correction = relation.correction ?? '';
    if (correction.trim().length > 0) {
      const voice: OtherVoice = createVoice(otherId, correction, relation.correctionAt ?? 0);
      voice.id = `voice_${relation.id}_correction`;
      voice.level = relation.level;
      await dao.insertVoice(voice);
    }
    migrated += 1;
  }
  return migrated;
}