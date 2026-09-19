export function slugify(name: string): string {
  return (
    name
      .toLowerCase()
      .normalize('NFKD')
      .replace(new RegExp('[\\u0300-\\u036f]', 'g'), '')
      .replace(/[^a-z0-9]+/g, '-')
      .replace(/^-+|-+$/g, '') || 'item'
  );
}

/** Appends `-2`, `-3`, … until `exists` says the candidate is free. */
export async function uniqueSlug(base: string, exists: (id: string) => Promise<boolean>): Promise<string> {
  let id = base;
  let n = 2;
  while (await exists(id)) {
    id = `${base}-${n}`;
    n += 1;
  }
  return id;
}
