import { StatusOverview } from './StatusListItem';

/**
 * Returns the latest day's observation hint texts in the order the rules produced them.
 * An absent day or an empty flag list yields nothing, so the caller can omit its node.
 */
export function bodyAlertMessages(overview: StatusOverview): string[] {
  const latest = overview.latest;
  if (latest === null || latest.flags.length === 0) {
    return [];
  }
  const messages: string[] = [];
  for (const flag of latest.flags) {
    messages.push(flag.message);
  }
  return messages;
}