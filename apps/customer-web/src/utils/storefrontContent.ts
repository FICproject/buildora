export interface StorefrontCmsItem {
  id: string;
  contentType: string;
  title: string;
  subtitle?: string;
  badge?: string;
  ctaLabel?: string;
  ctaUrl?: string;
  imageUrl?: string;
  desktopImageUrl?: string;
  mobileImageUrl?: string;
  approvalStatus?: string;
  position?: number;
  status?: string;
  isActive?: boolean;
  startDate?: string;
  endDate?: string;
  publishedPayload?: Record<string, any>;
}

/**
 * Filters and sorts Admin Website Content blocks using exact publishing,
 * schedule window, and position rules without inventing defaults.
 */
export function filterPublishedCmsItems(
  rawList: unknown,
  expectedType?: string
): StorefrontCmsItem[] {
  if (!Array.isArray(rawList)) return [];
  const now = Date.now();
  const seen = new Set<string>();
  const valid: StorefrontCmsItem[] = [];

  for (const entry of rawList) {
    if (!entry || typeof entry !== 'object') continue;
    const item = entry as Record<string, any>;
    if (item.isActive === false) continue;

    const status = String(item.status || 'PUBLISHED').toUpperCase();
    if (status !== 'PUBLISHED') continue;

    if (item.approvalStatus !== undefined && String(item.approvalStatus).toUpperCase() !== 'APPROVED') {
      continue;
    }

    const itemType = String(item.contentType || expectedType || '').toUpperCase();
    if (expectedType && itemType && itemType !== expectedType.toUpperCase()) {
      continue;
    }

    const parseBoundaryMs = (raw: unknown, endOfDay: boolean) => {
      const clean = String(raw || '').trim();
      if (!clean) return Number.NaN;
      if (/^\d{4}-\d{2}-\d{2}$/.test(clean)) {
        return new Date(`${clean}${endOfDay ? 'T23:59:59.999' : 'T00:00:00.000'}`).getTime();
      }
      return new Date(clean).getTime();
    };

    if (item.startDate) {
      const startMs = parseBoundaryMs(item.startDate, false);
      if (!Number.isNaN(startMs) && now < startMs) continue;
    }
    if (item.endDate) {
      const endMs = parseBoundaryMs(item.endDate, true);
      if (!Number.isNaN(endMs) && now > endMs) continue;
    }

    const title = String(item.title || item.publishedPayload?.headline || '').trim();
    const id = String(item.id || `${itemType}-${title}`).trim();
    if (!title || !id || seen.has(id)) continue;
    seen.add(id);

    valid.push({
      id,
      contentType: itemType || 'CUSTOM',
      title,
      subtitle: String(item.subtitle || item.publishedPayload?.subheadline || '').trim(),
      badge: String(item.badge || item.publishedPayload?.badge || '').trim(),
      ctaLabel: String(item.ctaLabel || item.publishedPayload?.ctaLabel || '').trim(),
      ctaUrl: String(item.ctaUrl || item.publishedPayload?.ctaUrl || '').trim(),
      imageUrl: String(item.desktopImageUrl || item.imageUrl || item.publishedPayload?.desktopImageUrl || item.publishedPayload?.imageUrl || '').trim(),
      desktopImageUrl: String(item.desktopImageUrl || item.imageUrl || item.publishedPayload?.desktopImageUrl || item.publishedPayload?.imageUrl || '').trim(),
      mobileImageUrl: String(item.mobileImageUrl || item.publishedPayload?.mobileImageUrl || item.desktopImageUrl || item.imageUrl || '').trim(),
      approvalStatus: item.approvalStatus ? String(item.approvalStatus).toUpperCase() : undefined,
      position: typeof item.position === 'number' ? item.position : Number(item.position ?? 999),
      status,
      isActive: item.isActive !== false,
      startDate: item.startDate,
      endDate: item.endDate,
      publishedPayload:
        item.publishedPayload && typeof item.publishedPayload === 'object'
          ? item.publishedPayload
          : undefined,
    });
  }

  return valid.sort((a, b) => (a.position ?? 999) - (b.position ?? 999));
}

export function resolveSafeCmsHref(
  rawUrl?: string
): { href: string; isExternal: boolean } | null {
  const trimmed = (rawUrl || '').trim();
  if (!trimmed) return null;
  if (trimmed.startsWith('/')) {
    return { href: trimmed, isExternal: false };
  }
  try {
    const parsed = new URL(trimmed);
    if (parsed.protocol === 'http:' || parsed.protocol === 'https:') {
      return { href: trimmed, isExternal: true };
    }
  } catch {
    return null;
  }
  return null;
}
