/**
 * Builds a `{ $set, $unset }` update from the fields a patch touched, leaving
 * out an empty operator — Mongo refuses `$set: {}`.
 */
export function setUnset(set: Record<string, unknown>, unset: Record<string, unknown> = {}): Record<string, unknown> {
  const update: Record<string, unknown> = {};
  if (Object.keys(set).length) update.$set = set;
  if (Object.keys(unset).length) update.$unset = unset;
  return update;
}
