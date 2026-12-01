import React, { useEffect, useState } from 'react';
import { Link } from 'react-router-dom';
import { Category } from '@buildora/types';
import { ChevronRight } from 'lucide-react';

export interface CategoryCardProps {
  category: Category & {
    productCount?: number;
    itemCount?: number;
    childCount?: number;
    subcategories?: any[];
    productTypes?: any[];
  };
}

const APPROVED_FALLBACK_CATEGORY_IMAGE =
  'https://images.unsplash.com/photo-1504307651254-35680f356dfd?auto=format&fit=crop&w=600&q=80';

const SVG_DATA_FALLBACK_IMAGE =
  "data:image/svg+xml;utf8,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 400 300'%3E%3Cdefs%3E%3ClinearGradient id='g' x1='0' y1='0' x2='1' y2='1'%3E%3Cstop offset='0%25' stop-color='%231e3a8a'/%3E%3Cstop offset='100%25' stop-color='%230f172a'/%3E%3C/linearGradient%3E%3C/defs%3E%3Crect width='400' height='300' fill='url(%23g)'/%3E%3C/svg%3E";

export const CategoryCard: React.FC<CategoryCardProps> = ({ category }) => {
  const rawImage = typeof category.image === 'string' ? category.image.trim() : '';
  const [fallbackStep, setFallbackStep] = useState<0 | 1 | 2>(rawImage ? 0 : 1);

  useEffect(() => {
    setFallbackStep(rawImage ? 0 : 1);
  }, [rawImage, category.id]);

  const resolvedSrc =
    fallbackStep === 0 && rawImage
      ? rawImage
      : fallbackStep === 1
        ? APPROVED_FALLBACK_CATEGORY_IMAGE
        : SVG_DATA_FALLBACK_IMAGE;

  const activeSubcategoriesCount = Array.isArray(category.subcategories || category.productTypes)
    ? (category.subcategories || category.productTypes || []).filter(
        (sub: any) => sub?.isActive !== false
      ).length
    : 0;

  const rawProductCount =
    typeof category.productCount === 'number'
      ? category.productCount
      : typeof category.itemCount === 'number'
        ? category.itemCount
        : 0;

  const countLabel =
    rawProductCount > 0
      ? `${rawProductCount} ${rawProductCount === 1 ? 'product' : 'products'}`
      : activeSubcategoriesCount > 0
        ? `${activeSubcategoriesCount} ${activeSubcategoriesCount === 1 ? 'subcategory' : 'subcategories'}`
        : null;

  const targetSlug = encodeURIComponent(String(category.slug || category.id));

  return (
    <Link
      to={`/categories/${targetSlug}`}
      data-testid={`explore-category-card-${category.id}`}
      className="group relative h-full flex flex-col bg-white rounded-2xl border border-slate-200/80 hover:border-brand-blue-300 shadow-card hover:shadow-card-hover transition-all duration-200 overflow-hidden"
    >
      <div className="relative aspect-[4/3] w-full bg-slate-100 overflow-hidden">
        <img
          src={resolvedSrc}
          alt={category.name}
          onError={() => {
            setFallbackStep((prev) => (prev === 0 ? 1 : 2));
          }}
          className="w-full h-full object-cover group-hover:scale-105 transition-transform duration-300"
          loading="lazy"
        />
        <div className="absolute inset-0 bg-gradient-to-t from-slate-950/85 via-slate-950/35 to-transparent" />
        <div className="absolute bottom-2.5 left-3 right-3 text-white">
          <h4 className="font-bold text-xs sm:text-sm leading-snug drop-shadow-sm group-hover:text-brand-orange-300 transition-colors line-clamp-2">
            {category.name}
          </h4>
          {countLabel && (
            <span className="mt-0.5 block text-[10px] sm:text-[11px] text-slate-200">
              {countLabel}
            </span>
          )}
        </div>
      </div>
      <div className="mt-auto p-2.5 sm:px-3 sm:py-2.5 bg-white flex items-center justify-between text-[11px] sm:text-xs text-brand-blue-900 font-bold group-hover:bg-brand-blue-50/50 transition-colors">
        <span>Explore Materials</span>
        <ChevronRight className="w-3.5 h-3.5 shrink-0 group-hover:translate-x-0.5 transition-transform text-brand-orange-500" />
      </div>
    </Link>
  );
};
