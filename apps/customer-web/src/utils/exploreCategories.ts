export const MAX_EXPLORE_CATEGORY_CARDS = 24;

function sortByOrderAndName<T extends { sortOrder?: number; name?: string }>(items: T[]): T[] {
  return [...items].sort((a, b) => {
    const orderDiff = Number(a.sortOrder ?? 9999) - Number(b.sortOrder ?? 9999);
    if (orderDiff !== 0) return orderDiff;
    return String(a.name || '').localeCompare(String(b.name || ''));
  });
}

function isValidActiveChild(child: any): boolean {
  if (!child || child.isActive === false) return false;
  const id = String(child.id || '').trim();
  const name = String(child.name || '').trim();
  const slug = String(child.slug || '').trim();
  return Boolean(id && name && slug);
}

/**
 * Deterministically picks at most one active Child Category per active Main Category,
 * respecting backend display order (`sortOrder`), skipping empty/inactive categories,
 * deduplicating across IDs/slugs, and capping at `maxCards` (24 by default).
 */
export function selectExploreCategoriesFromTaxonomy(
  taxonomy: {
    mainCategories?: any[];
    allMainCategories?: any[];
    childCategories?: any[];
    exploreCategories?: any[];
    productTypes?: any[];
  } | null | undefined,
  maxCards = MAX_EXPLORE_CATEGORY_CARDS
): any[] {
  if (!taxonomy || typeof taxonomy !== 'object') return [];

  const seenIds = new Set<string>();
  const seenSlugs = new Set<string>();
  const seenMainIds = new Set<string>();

  if (Array.isArray(taxonomy.exploreCategories)) {
    const cleaned: any[] = [];
    for (const child of taxonomy.exploreCategories) {
      if (!isValidActiveChild(child)) continue;
      const cid = String(child.id).trim();
      const cslug = String(child.slug).trim().toLowerCase();
      const mid = String(child.mainCategoryId || '').trim();
      if (seenIds.has(cid) || seenSlugs.has(cslug)) continue;
      if (mid && seenMainIds.has(mid)) continue;
      seenIds.add(cid);
      seenSlugs.add(cslug);
      if (mid) seenMainIds.add(mid);
      cleaned.push(child);
      if (cleaned.length >= maxCards) break;
    }
    return cleaned;
  }

  const mainPool = Array.isArray(taxonomy.allMainCategories) && taxonomy.allMainCategories.length > 0
    ? taxonomy.allMainCategories
    : Array.isArray(taxonomy.mainCategories)
      ? taxonomy.mainCategories
      : [];

  const flatChildren = Array.isArray(taxonomy.childCategories) ? taxonomy.childCategories : [];
  const productTypes = Array.isArray(taxonomy.productTypes) ? taxonomy.productTypes : [];

  const selected: any[] = [];
  for (const main of sortByOrderAndName<any>(mainPool)) {
    if (!main || main.isActive === false || !String(main.id || '').trim()) continue;

    const rawCandidates =
      Array.isArray(main.childCategories) && main.childCategories.length > 0
        ? main.childCategories
        : flatChildren.filter((c) => c.mainCategoryId === main.id);

    const eligible = sortByOrderAndName<any>(rawCandidates).find((child) => {
      if (!isValidActiveChild(child)) return false;
      const cid = String(child.id).trim();
      const cslug = String(child.slug).trim().toLowerCase();
      return !seenIds.has(cid) && !seenSlugs.has(cslug);
    });

    if (!eligible) continue;

    seenIds.add(String(eligible.id).trim());
    seenSlugs.add(String(eligible.slug).trim().toLowerCase());

    const activeTypes = productTypes.filter(
      (pt) => pt.childCategoryId === eligible.id && pt.isActive !== false
    );

    selected.push({
      ...eligible,
      subcategories:
        Array.isArray(eligible.subcategories) && eligible.subcategories.length > 0
          ? eligible.subcategories
          : activeTypes,
    });

    if (selected.length >= maxCards) break;
  }

  return selected;
}
