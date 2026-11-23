/** Optional identity shown at the top of the mine page. */
export interface Profile {
  /** How the app addresses the author; empty means it uses no name at all. */
  nickname: string;
  signature: string;
  title: string;
  avatarPath: string;
}

/** Every field may stay empty; the app never names the author on their behalf. */
export const DEFAULT_PROFILE: Profile = {
  nickname: '',
  signature: '把判断留下来，过一段时间再看',
  title: '未命名',
  avatarPath: ''
};

/** Trims each field and keeps the header from overflowing. */
export function sanitizeProfile(input: Profile): Profile {
  const nickname = input.nickname.trim().slice(0, 12);
  const signature = input.signature.trim().slice(0, 24);
  const title = input.title.trim().slice(0, 8);
  return {
    nickname: nickname,
    signature: signature,
    title: title.length > 0 ? title : DEFAULT_PROFILE.title,
    avatarPath: input.avatarPath
  };
}