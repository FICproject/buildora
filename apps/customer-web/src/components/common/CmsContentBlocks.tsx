import React, { useState } from 'react';
import { Link } from 'react-router-dom';
import { ArrowRight, Layers, Sparkles, Tag } from 'lucide-react';
import { StorefrontCmsItem, resolveSafeCmsHref } from '../../utils/storefrontContent';

interface CmsCtaActionProps {
  ctaLabel?: string;
  ctaUrl?: string;
  className?: string;
}

const CmsCtaAction: React.FC<CmsCtaActionProps> = ({ ctaLabel, ctaUrl, className }) => {
  const resolved = resolveSafeCmsHref(ctaUrl);
  const label = (ctaLabel || '').trim() || (resolved ? 'Explore' : '');
  if (!resolved || !label) return null;

  if (resolved.isExternal) {
    return (
      <a
        href={resolved.href}
        target="_blank"
        rel="noopener noreferrer"
        className={className}
      >
        <span>{label}</span>
        <ArrowRight className="w-3.5 h-3.5" />
      </a>
    );
  }

  return (
    <Link to={resolved.href} className={className}>
      <span>{label}</span>
      <ArrowRight className="w-3.5 h-3.5" />
    </Link>
  );
};

interface CmsSafeImageProps {
  src?: string;
  alt: string;
  className?: string;
  fallbackIcon: React.ReactNode;
}

const CmsSafeImage: React.FC<CmsSafeImageProps> = ({
  src,
  alt,
  className = 'w-full h-36 object-cover',
  fallbackIcon,
}) => {
  const [failed, setFailed] = useState(false);
  const cleanSrc = (src || '').trim();

  if (!cleanSrc || failed) {
    return (
      <div className="w-full h-32 bg-gradient-to-br from-brand-blue-900 to-slate-800 flex items-center justify-center text-brand-orange-400">
        {fallbackIcon}
      </div>
    );
  }

  return (
    <img
      src={cleanSrc}
      alt={alt}
      className={className}
      loading="lazy"
      onError={() => setFailed(true)}
    />
  );
};

export const FeaturedDealBlocksSection: React.FC<{ deals: StorefrontCmsItem[] }> = ({
  deals,
}) => {
  if (deals.length === 0) return null;

  return (
    <div
      data-testid="cms-featured-deal-blocks"
      className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4 mb-6"
    >
      {deals.map((deal) => (
        <article
          key={deal.id}
          className="bg-white rounded-2xl border border-brand-orange-200/80 shadow-sm overflow-hidden flex flex-col justify-between"
        >
          {(deal.imageUrl || '').trim().length > 0 && (
            <CmsSafeImage
              src={deal.imageUrl}
              alt={deal.title}
              className="w-full h-36 object-cover"
              fallbackIcon={<Tag className="w-7 h-7" />}
            />
          )}
          <div className="p-4 flex-1 flex flex-col justify-between gap-3">
            <div className="space-y-1.5">
              {deal.badge && (
                <span className="inline-flex items-center gap-1 bg-brand-orange-50 text-brand-orange-700 border border-brand-orange-200 text-[10px] font-black px-2 py-0.5 rounded-full uppercase tracking-wider">
                  <Tag className="w-3 h-3" /> {deal.badge}
                </span>
              )}
              <h3 className="text-sm sm:text-base font-black text-slate-900 leading-snug">
                {deal.title}
              </h3>
              {deal.subtitle && (
                <p className="text-xs text-slate-600 line-clamp-2">{deal.subtitle}</p>
              )}
            </div>
            <CmsCtaAction
              ctaLabel={deal.ctaLabel}
              ctaUrl={deal.ctaUrl}
              className="inline-flex items-center gap-1.5 text-xs font-bold text-brand-orange-600 hover:text-brand-orange-700"
            />
          </div>
        </article>
      ))}
    </div>
  );
};

export const NewLaunchHighlightsSection: React.FC<{
  highlights: StorefrontCmsItem[];
}> = ({ highlights }) => {
  if (highlights.length === 0) return null;

  return (
    <div
      data-testid="cms-new-launch-highlights"
      className="grid grid-cols-1 md:grid-cols-2 gap-4"
    >
      {highlights.map((item) => (
        <article
          key={item.id}
          className="bg-gradient-to-r from-brand-blue-950 via-brand-blue-900 to-slate-900 text-white rounded-2xl border border-brand-blue-800/40 overflow-hidden shadow-md flex flex-col sm:flex-row"
        >
          {(item.imageUrl || '').trim().length > 0 && (
            <div className="sm:w-44 h-36 sm:h-auto shrink-0">
              <CmsSafeImage
                src={item.imageUrl}
                alt={item.title}
                className="w-full h-full object-cover"
                fallbackIcon={<Sparkles className="w-7 h-7" />}
              />
            </div>
          )}
          <div className="p-5 flex-1 flex flex-col justify-between gap-3">
            <div className="space-y-1.5">
              {item.badge && (
                <span className="inline-flex items-center gap-1 bg-brand-orange-500 text-white text-[10px] font-black px-2.5 py-0.5 rounded-full uppercase tracking-wider">
                  <Sparkles className="w-3 h-3" /> {item.badge}
                </span>
              )}
              <h3 className="text-base sm:text-lg font-black leading-snug">{item.title}</h3>
              {item.subtitle && (
                <p className="text-xs text-slate-300 line-clamp-2">{item.subtitle}</p>
              )}
            </div>
            <CmsCtaAction
              ctaLabel={item.ctaLabel}
              ctaUrl={item.ctaUrl}
              className="inline-flex items-center gap-1.5 text-xs font-bold text-amber-300 hover:text-white"
            />
          </div>
        </article>
      ))}
    </div>
  );
};

export const CustomHomepageSections: React.FC<{ sections: StorefrontCmsItem[] }> = ({
  sections,
}) => {
  if (sections.length === 0) return null;

  return (
    <section
      data-testid="cms-custom-homepage-sections"
      className="w-full max-w-[1680px] mx-auto px-4 sm:px-6 lg:px-8 xl:px-10 space-y-6"
    >
      {sections.map((section) => {
        const highlights = Array.isArray(section.publishedPayload?.highlights)
          ? section.publishedPayload!.highlights.map((h: any) => String(h)).filter(Boolean)
          : [];

        return (
          <div
            key={section.id}
            className="bg-white rounded-3xl border border-slate-200/90 shadow-sm overflow-hidden"
          >
            <div className="grid grid-cols-1 lg:grid-cols-12 items-center">
              {(section.imageUrl || '').trim().length > 0 && (
                <div className="lg:col-span-4 h-48 lg:h-full bg-slate-100">
                  <CmsSafeImage
                    src={section.imageUrl}
                    alt={section.title}
                    className="w-full h-full object-cover"
                    fallbackIcon={<Layers className="w-8 h-8" />}
                  />
                </div>
              )}
              <div
                className={`${
                  (section.imageUrl || '').trim().length > 0
                    ? 'lg:col-span-8'
                    : 'lg:col-span-12'
                } p-6 sm:p-8 space-y-3`}
              >
                {section.badge && (
                  <span className="inline-flex items-center gap-1 bg-brand-blue-50 text-brand-blue-800 border border-brand-blue-200 text-[10px] font-black px-2.5 py-0.5 rounded-full uppercase tracking-wider">
                    {section.badge}
                  </span>
                )}
                <h2 className="text-lg sm:text-2xl font-black text-slate-900">
                  {section.title}
                </h2>
                {section.subtitle && (
                  <p className="text-xs sm:text-sm text-slate-600 max-w-3xl leading-relaxed">
                    {section.subtitle}
                  </p>
                )}
                {highlights.length > 0 && (
                  <div className="flex flex-wrap gap-2 pt-1">
                    {highlights.slice(0, 6).map((hl, i) => (
                      <span
                        key={i}
                        className="text-[11px] font-semibold bg-slate-100 text-slate-700 px-2.5 py-1 rounded-lg"
                      >
                        {hl}
                      </span>
                    ))}
                  </div>
                )}
                <div className="pt-1">
                  <CmsCtaAction
                    ctaLabel={section.ctaLabel}
                    ctaUrl={section.ctaUrl}
                    className="inline-flex items-center gap-1.5 text-xs font-bold bg-brand-blue-900 hover:bg-brand-orange-500 text-white px-4 py-2 rounded-xl transition-colors"
                  />
                </div>
              </div>
            </div>
          </div>
        );
      })}
    </section>
  );
};
