import React, { useMemo } from 'react';
import { Link } from 'react-router-dom';
import { ArrowRight, Megaphone } from 'lucide-react';
import { useStoreConfigStore } from '../../store/useStoreConfigStore';
import {
  StorefrontCmsItem,
  filterPublishedCmsItems,
  resolveSafeCmsHref,
} from '../../utils/storefrontContent';

function renderTickerItem(
  item: StorefrontCmsItem,
  keyPrefix: string,
  extraCopy: boolean
) {
  const ctaLabel = (item.ctaLabel || '').trim();
  const ctaHref = ctaLabel ? resolveSafeCmsHref(item.ctaUrl) : null;
  const badge = (item.badge || '').trim();
  const subtitle = (item.subtitle || '').trim();

  return (
    <div
      key={`${keyPrefix}-${item.id}`}
      aria-hidden={extraCopy ? 'true' : undefined}
      className={`inline-flex items-center shrink-0 text-xs sm:text-[13px] ${
        extraCopy ? 'announcement-ticker-extra-copy' : ''
      }`}
    >
      <div className="inline-flex items-center gap-2.5 whitespace-nowrap">
        {badge && (
          <span className="inline-flex items-center px-2 py-0.5 rounded-full bg-brand-orange-500 text-white text-[10px] font-black uppercase tracking-wider shrink-0">
            {badge}
          </span>
        )}
        <span className="font-bold text-white tracking-tight">{item.title}</span>
        {subtitle && (
          <span className="text-slate-300 font-medium">— {subtitle}</span>
        )}
        {ctaHref && ctaLabel && (
          ctaHref.isExternal ? (
            <a
              href={ctaHref.href}
              target="_blank"
              rel="noopener noreferrer"
              tabIndex={extraCopy ? -1 : undefined}
              className="inline-flex items-center gap-1 font-black text-amber-300 hover:text-white underline underline-offset-2 transition-colors shrink-0"
            >
              <span>{ctaLabel}</span>
              <ArrowRight className="w-3 h-3" />
            </a>
          ) : (
            <Link
              to={ctaHref.href}
              tabIndex={extraCopy ? -1 : undefined}
              className="inline-flex items-center gap-1 font-black text-amber-300 hover:text-white underline underline-offset-2 transition-colors shrink-0"
            >
              <span>{ctaLabel}</span>
              <ArrowRight className="w-3 h-3" />
            </Link>
          )
        )}
      </div>
      <span
        aria-hidden="true"
        className="mx-6 inline-block w-1.5 h-1.5 rounded-full bg-brand-orange-400 shrink-0"
      />
    </div>
  );
}

export const AnnouncementTicker: React.FC = () => {
  const storeAnnouncementsRaw = useStoreConfigStore(
    (s) => s.config?.content?.announcements
  );

  const announcements = useMemo(
    () => filterPublishedCmsItems(storeAnnouncementsRaw, 'ANNOUNCEMENT'),
    [storeAnnouncementsRaw]
  );

  if (announcements.length === 0) {
    return null;
  }

  const repeatPerTrack =
    announcements.length === 1 ? 4 : announcements.length === 2 ? 3 : 2;
  const baseChars = announcements.reduce(
    (sum, item) =>
      sum +
      item.title.length +
      (item.subtitle?.length || 0) +
      (item.badge?.length || 0) +
      (item.ctaLabel?.length || 0) +
      16,
    0
  );
  const durationSeconds = Math.max(
    22,
    Math.min(72, Math.round(baseChars * repeatPerTrack * 0.22))
  );

  const renderTrackHalf = (trackKey: string, isDuplicateTrack: boolean) => (
    <div
      aria-hidden={isDuplicateTrack ? 'true' : undefined}
      className={`flex items-center shrink-0 ${
        isDuplicateTrack ? 'announcement-ticker-duplicate' : ''
      }`}
    >
      {Array.from({ length: repeatPerTrack }).map((_, copyIdx) =>
        announcements.map((item) =>
          renderTickerItem(
            item,
            `${trackKey}-c${copyIdx}`,
            isDuplicateTrack || copyIdx > 0
          )
        )
      )}
    </div>
  );

  return (
    <section
      data-testid="homepage-announcement-ticker"
      role="region"
      aria-label="Store Announcements"
      className="w-full bg-brand-blue-950 text-white border-y border-brand-blue-800/80 shadow-xs overflow-hidden"
    >
      <div className="announcement-ticker-group w-full max-w-[1680px] mx-auto px-4 sm:px-6 lg:px-8 py-2.5 flex items-center gap-3 overflow-hidden">
        <span
          aria-hidden="true"
          className="inline-flex items-center justify-center w-6 h-6 rounded-full bg-brand-orange-500/20 border border-brand-orange-400/40 text-brand-orange-400 shrink-0"
        >
          <Megaphone className="w-3.5 h-3.5" />
        </span>

        <div className="relative flex-1 min-w-0 overflow-hidden">
          <div
            className="announcement-ticker-track items-center"
            style={{ '--ticker-duration': `${durationSeconds}s` } as React.CSSProperties}
          >
            {renderTrackHalf('a', false)}
            {renderTrackHalf('b', true)}
          </div>
        </div>
      </div>
    </section>
  );
};
