import React, { useEffect, useRef, useState } from 'react';
import { ChevronDown, ChevronRight, FolderTree } from 'lucide-react';

export interface OrderMaterialsTaxonomyChild {
  id: string;
  name: string;
  slug: string;
  description?: string;
  image?: string;
  imageUrl?: string;
  mainCategoryId?: string;
  mainCategorySlug?: string;
  mainCategoryName?: string;
  productCount?: number;
  isActive?: boolean;
}

export interface OrderMaterialsTaxonomyMain {
  id: string;
  name: string;
  slug: string;
  description?: string;
  image?: string;
  imageUrl?: string;
  childCount?: number;
  productCount?: number;
  isActive?: boolean;
  showInNavigation?: boolean;
  childCategories: OrderMaterialsTaxonomyChild[];
}

interface HierarchicalCategoryFilterProps {
  mainCategory: OrderMaterialsTaxonomyMain;
  selectedChildSlugs: string[];
  onChangeSelectedChildren: (nextChildSlugs: string[]) => void;
}

/**
 * Renders the selected Main Category as an expandable parent node with only its active
 * Child Categories nested underneath (Main and Child levels are never mixed flat).
 */
export const HierarchicalCategoryFilter: React.FC<HierarchicalCategoryFilterProps> = ({
  mainCategory,
  selectedChildSlugs,
  onChangeSelectedChildren,
}) => {
  const [expanded, setExpanded] = useState(true);
  const parentCheckboxRef = useRef<HTMLInputElement>(null);

  const activeChildren = mainCategory.childCategories.filter((c) => c.isActive !== false);
  const activeChildSlugs = activeChildren.map((c) => c.slug);
  const uniqueSelected = Array.from(new Set(selectedChildSlugs)).filter((slug) =>
    activeChildSlugs.includes(slug)
  );

  const allChildrenSelected =
    activeChildSlugs.length > 0 && activeChildSlugs.every((slug) => uniqueSelected.includes(slug));
  const someChildrenSelected =
    uniqueSelected.length > 0 && !allChildrenSelected;

  useEffect(() => {
    if (parentCheckboxRef.current) {
      parentCheckboxRef.current.indeterminate = someChildrenSelected;
    }
  }, [someChildrenSelected]);

  if (activeChildren.length === 0) return null;

  const handleToggleMainDescendants = () => {
    if (allChildrenSelected) {
      onChangeSelectedChildren([activeChildSlugs[0]]);
      return;
    }
    onChangeSelectedChildren(Array.from(new Set(activeChildSlugs)));
  };

  const handleToggleChild = (childSlug: string) => {
    const exists = uniqueSelected.includes(childSlug);
    const next = exists
      ? uniqueSelected.filter((s) => s !== childSlug)
      : [...uniqueSelected, childSlug];
    onChangeSelectedChildren(Array.from(new Set(next)));
  };

  return (
    <div
      data-testid="order-materials-hierarchical-category-filter"
      className="bg-white p-4 rounded-2xl border border-slate-200/90 shadow-2xs space-y-2.5 text-xs"
    >
      <div className="flex items-center justify-between pb-2 border-b border-slate-100">
        <div className="flex items-center gap-1.5 font-black text-slate-900">
          <FolderTree className="w-4 h-4 text-brand-blue-900" />
          <span>Category Hierarchy</span>
        </div>
        {uniqueSelected.length > 0 && (
          <span className="px-1.5 py-0.5 rounded-md bg-brand-blue-50 text-brand-blue-900 text-[10px] font-bold">
            {uniqueSelected.length} selected
          </span>
        )}
      </div>

      {/* Main Category Parent Row */}
      <div className="rounded-xl border border-slate-200/80 bg-slate-50/70 overflow-hidden">
        <div className="flex items-center justify-between px-2.5 py-2 gap-2">
          <label className="flex items-center gap-2 min-w-0 flex-1 cursor-pointer select-none">
            <input
              ref={parentCheckboxRef}
              type="checkbox"
              checked={allChildrenSelected}
              onChange={handleToggleMainDescendants}
              aria-label={`Select all child categories in ${mainCategory.name}`}
              className="w-3.5 h-3.5 rounded text-brand-blue-900 focus:ring-brand-blue-700 border-slate-300 cursor-pointer shrink-0"
            />
            <span className="font-black text-slate-900 truncate">{mainCategory.name}</span>
          </label>
          <button
            type="button"
            onClick={() => setExpanded((prev) => !prev)}
            aria-expanded={expanded}
            aria-label={expanded ? `Collapse ${mainCategory.name}` : `Expand ${mainCategory.name}`}
            className="p-1 rounded-lg hover:bg-slate-200/70 text-slate-500 transition-colors cursor-pointer shrink-0"
          >
            {expanded ? <ChevronDown className="w-3.5 h-3.5" /> : <ChevronRight className="w-3.5 h-3.5" />}
          </button>
        </div>

        {/* Nested Child Categories */}
        {expanded && (
          <div className="bg-white border-t border-slate-100 pl-5 pr-2 py-2 space-y-1">
            {activeChildren.map((child) => {
              const isChecked = uniqueSelected.includes(child.slug);
              return (
                <label
                  key={child.id}
                  className={`flex items-center justify-between gap-2 px-2 py-1.5 rounded-lg cursor-pointer select-none transition-colors ${
                    isChecked
                      ? 'bg-brand-blue-50/90 text-brand-blue-900 font-bold'
                      : 'hover:bg-slate-50 text-slate-700 font-medium'
                  }`}
                >
                  <div className="flex items-center gap-2 min-w-0 flex-1">
                    <input
                      type="checkbox"
                      checked={isChecked}
                      onChange={() => handleToggleChild(child.slug)}
                      className="w-3.5 h-3.5 rounded text-brand-blue-900 focus:ring-brand-blue-700 border-slate-300 cursor-pointer shrink-0"
                    />
                    <span className="truncate">{child.name}</span>
                  </div>
                  <span className="text-[10px] text-slate-400 font-semibold shrink-0">
                    ({child.productCount ?? 0})
                  </span>
                </label>
              );
            })}
          </div>
        )}
      </div>
    </div>
  );
};
