/**
 * Which branches the customer app may see and order from: not archived and
 * not switched inactive by the owner. A branch saved before `active` existed
 * has no such field and counts as active. See docs/menu-active-and-branches.md.
 */
export const APP_VISIBLE_BRANCH = { archived: { $ne: true }, active: { $ne: false } } as const;
