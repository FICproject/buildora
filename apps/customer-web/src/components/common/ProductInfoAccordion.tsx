import React, { useEffect, useState } from 'react';
import { Link } from 'react-router-dom';
import { AnimatePresence, motion } from 'framer-motion';
import {
  ChevronDown,
  ChevronUp,
  RotateCcw,
  CheckCircle2,
  AlertCircle,
  ShieldCheck,
  PackageCheck,
  Sparkles,
  FileText,
  Sliders,
  HelpCircle,
} from 'lucide-react';
import { Product } from '@buildora/types';
import { normalizeProductPackaging } from '@buildora/utils';

const ALLOWED_TAGS = new Set(['p', 'br', 'b', 'strong', 'i', 'em', 'u', 'h2', 'h3', 'h4', 'ul', 'ol', 'li']);
const DEFAULT_MANDATORY_PROTECTION_NOTE =
  'Mandatory BUILDORA Platform Protection: Transit-damaged, defective, expired, or incorrect items delivered are eligible for return/replacement within 48 hours of delivery regardless of seller preference.';

function sanitizeRichTextClient(rawHtml: string): string {
  const input = String(rawHtml || '').trim();
  if (!input) return '';
  let cleaned = input
    .replace(/<(script|style|iframe|object|embed|svg|math|form|input|button|textarea|select|meta|link)\b[^>]*>[\s\S]*?<\/\1>/gi, '')
    .replace(/<(script|style|iframe|object|embed|svg|math|form|input|button|textarea|select|meta|link)\b[^>]*\/?>/gi, '');
  cleaned = cleaned.replace(/<\/?([a-zA-Z0-9]+)(?:\s+[^>]*)?>/g, (match, tagName) => {
    const tag = String(tagName || '').toLowerCase();
    if (!ALLOWED_TAGS.has(tag)) return '';
    if (tag === 'br') return '<br />';
    return match.startsWith('</') ? `</${tag}>` : `<${tag}>`;
  });
  return cleaned.replace(/javascript\s*:/gi, '').trim();
}

export interface ProductInfoAccordionProps {
  product: Product;
}

type AccordionSectionId = 'highlights' | 'description' | 'specifications' | 'faqs' | 'returnPolicy';

const POLICY_LABELS: Record<string, string> = {
  RETURN_AND_EXCHANGE: 'Return and Exchange Available',
  RETURN_ONLY: 'Return Only',
  EXCHANGE_ONLY: 'Exchange Only',
  NO_RETURN_NO_EXCHANGE: 'No Return / No Exchange',
};

interface AccordionSectionCardProps {
  id: AccordionSectionId;
  testId: string;
  title: string;
  icon: React.ReactNode;
  badge?: React.ReactNode;
  isOpen: boolean;
  onToggle: (id: AccordionSectionId) => void;
  noBodyPadding?: boolean;
  children: React.ReactNode;
}

const AccordionSectionCard: React.FC<AccordionSectionCardProps> = ({
  id,
  testId,
  title,
  icon,
  badge,
  isOpen,
  onToggle,
  noBodyPadding = false,
  children,
}) => {
  const panelId = `pdp-accordion-panel-${id}`;
  const headingId = `pdp-accordion-heading-${id}`;

  return (
    <section
      data-testid={testId}
      className="rounded-2xl border border-slate-200/90 bg-white shadow-xs overflow-hidden transition-colors"
    >
      <button
        type="button"
        id={headingId}
        data-testid={`pdp-accordion-toggle-${id}`}
        aria-expanded={isOpen}
        aria-controls={panelId}
        onClick={() => onToggle(id)}
        className="w-full px-4 py-3.5 sm:px-5 sm:py-4 flex items-center justify-between gap-3 text-left hover:bg-slate-50/80 transition-colors cursor-pointer select-none"
      >
        <div className="flex items-center gap-2 min-w-0 flex-wrap">
          <span className="shrink-0 text-brand-blue-700">{icon}</span>
          <span className="text-sm sm:text-[15px] font-bold text-slate-900">{title}</span>
          {badge}
        </div>
        {isOpen ? (
          <ChevronUp
            data-testid={`pdp-chevron-up-${id}`}
            className="w-4 h-4 text-brand-blue-700 shrink-0 transition-transform duration-200"
            aria-hidden="true"
          />
        ) : (
          <ChevronDown
            data-testid={`pdp-chevron-down-${id}`}
            className="w-4 h-4 text-slate-500 shrink-0 transition-transform duration-200"
            aria-hidden="true"
          />
        )}
      </button>

      <AnimatePresence initial={false}>
        {isOpen && (
          <motion.div
            id={panelId}
            role="region"
            aria-labelledby={headingId}
            data-testid={`pdp-accordion-content-${id}`}
            initial={{ height: 0, opacity: 0 }}
            animate={{ height: 'auto', opacity: 1 }}
            exit={{ height: 0, opacity: 0 }}
            transition={{ duration: 0.22, ease: 'easeInOut' }}
            className="overflow-hidden border-t border-slate-100"
          >
            <div className={noBodyPadding ? '' : 'p-4 sm:p-5'}>{children}</div>
          </motion.div>
        )}
      </AnimatePresence>
    </section>
  );
};

export const ProductInfoAccordion: React.FC<ProductInfoAccordionProps> = ({ product }) => {
  // All five sections start collapsed by default; multiple can stay open simultaneously.
  const [openSections, setOpenSections] = useState<Set<AccordionSectionId>>(() => new Set());
  const [openFaqIndex, setOpenFaqIndex] = useState<number | null>(0);

  useEffect(() => {
    setOpenSections(new Set());
    setOpenFaqIndex(0);
  }, [product.id]);

  const toggleSection = (id: AccordionSectionId) => {
    setOpenSections((prev) => {
      const next = new Set(prev);
      if (next.has(id)) {
        next.delete(id);
      } else {
        next.add(id);
      }
      return next;
    });
  };

  // 1. Vendor Product Highlights (clean bullet list; zero auto-invented claims)
  const bulletHighlights: string[] = Array.isArray(product.highlights)
    ? product.highlights.map((h) => String(h || '').trim()).filter(Boolean)
    : [];

  const normalizedProduct = normalizeProductPackaging(product);

  // 2. Technical Specifications (Category attributes, brand, SKU, specs)
  const specs: { label: string; value: string }[] = [];
  if (normalizedProduct.brand) specs.push({ label: 'Brand', value: normalizedProduct.brand });
  if (normalizedProduct.subcategory || normalizedProduct.category) {
    specs.push({
      label: 'Product Type',
      value: normalizedProduct.subcategory
        ? `${normalizedProduct.category} • ${normalizedProduct.subcategory}`
        : normalizedProduct.category,
    });
  }
  if (normalizedProduct.packSize || normalizedProduct.unit) {
    specs.push({
      label: 'Size / Pack Size',
      value: normalizedProduct.packSize || normalizedProduct.unit,
    });
  }
  if (normalizedProduct.sku) specs.push({ label: 'SKU / Item Code', value: normalizedProduct.sku });
  if (normalizedProduct.warranty) specs.push({ label: 'Warranty', value: normalizedProduct.warranty });
  if (normalizedProduct.certifications && normalizedProduct.certifications.length > 0) {
    specs.push({
      label: 'Certifications & Standards',
      value: normalizedProduct.certifications.join(', '),
    });
  }

  if (normalizedProduct.specifications && typeof normalizedProduct.specifications === 'object') {
    Object.entries(normalizedProduct.specifications).forEach(([key, val]) => {
      if (val !== undefined && val !== null && String(val).trim() !== '') {
        const strVal = String(val).trim();
        if (!specs.some((s) => s.label.toLowerCase() === key.toLowerCase())) {
          specs.push({ label: key, value: strVal });
        }
      }
    });
  }

  if (normalizedProduct.categoryAttributes && typeof normalizedProduct.categoryAttributes === 'object') {
    Object.entries(normalizedProduct.categoryAttributes).forEach(([key, val]) => {
      if (val === undefined || val === null) return;
      let displayVal = '';
      if (Array.isArray(val)) displayVal = val.filter(Boolean).join(', ');
      else if (typeof val === 'boolean') displayVal = val ? 'Yes' : '';
      else displayVal = String(val).trim();
      if (!displayVal) return;

      const formattedKey = key
        .replace(/([A-Z])/g, ' $1')
        .replace(/^./, (str) => str.toUpperCase())
        .trim();
      const dup = specs.some(
        (s) =>
          s.label.toLowerCase() === formattedKey.toLowerCase() ||
          s.label.toLowerCase().replace(/[^a-z0-9]/g, '') === key.toLowerCase().replace(/[^a-z0-9]/g, '')
      );
      if (!dup) specs.push({ label: formattedKey, value: displayVal });
    });
  }

  // 3. Rich Text Sanitized Product Description
  const safeDescriptionHtml = product.descriptionHtml
    ? sanitizeRichTextClient(product.descriptionHtml)
    : '';

  // 4. Genuine Vendor Product FAQs (never fabricate generic defaults)
  const productFaqs = Array.isArray(product.faqs)
    ? product.faqs.filter((f) => String(f?.question || '').trim() && String(f?.answer || '').trim())
    : [];

  // 5. Return & Exchange Policy
  const policy = product.returnExchangePolicy;

  return (
    <div className="space-y-3" data-testid="pdp-accordions-container">
      {/* 1. PRODUCT HIGHLIGHTS */}
      <AccordionSectionCard
        id="highlights"
        testId="pdp-highlights-section"
        title="Product Highlights"
        icon={<Sparkles className="w-4 h-4" />}
        isOpen={openSections.has('highlights')}
        onToggle={toggleSection}
      >
        {bulletHighlights.length > 0 ? (
          <ul className="space-y-1.5 text-xs sm:text-sm text-slate-700 pl-1">
            {bulletHighlights.map((item, idx) => (
              <li key={idx} className="flex items-start gap-2">
                <CheckCircle2 className="w-4 h-4 text-emerald-600 shrink-0 mt-0.5" />
                <span>{item}</span>
              </li>
            ))}
          </ul>
        ) : (
          <p className="text-xs text-slate-500">
            Refer to Product Specifications below for key product details.
          </p>
        )}
      </AccordionSectionCard>

      {/* 2. PRODUCT DESCRIPTION */}
      <AccordionSectionCard
        id="description"
        testId="pdp-description-section"
        title="Product Description"
        icon={<FileText className="w-4 h-4" />}
        isOpen={openSections.has('description')}
        onToggle={toggleSection}
      >
        <div className="space-y-3">
          {product.shortDescription && (
            <p className="text-xs sm:text-sm font-semibold text-slate-800 leading-relaxed">
              {product.shortDescription}
            </p>
          )}

          {safeDescriptionHtml ? (
            <div
              data-testid="pdp-description-html"
              className="text-xs sm:text-sm text-slate-600 leading-relaxed space-y-2 [&_h2]:text-sm [&_h2]:sm:text-base [&_h2]:font-bold [&_h2]:text-slate-900 [&_h2]:pt-1 [&_h3]:text-xs [&_h3]:sm:text-sm [&_h3]:font-bold [&_h3]:text-slate-900 [&_ul]:list-disc [&_ul]:pl-5 [&_ul]:space-y-1 [&_ol]:list-decimal [&_ol]:pl-5 [&_ol]:space-y-1"
              dangerouslySetInnerHTML={{ __html: safeDescriptionHtml }}
            />
          ) : product.description ? (
            <p className="text-xs sm:text-sm text-slate-600 leading-relaxed whitespace-pre-line">
              {product.description}
            </p>
          ) : (
            <p className="text-xs text-slate-500">
              No detailed description provided by the seller.
            </p>
          )}

          {product.applications && product.applications.length > 0 && (
            <div className="space-y-1.5 pt-2 border-t border-slate-100">
              <h4 className="text-xs font-bold text-slate-900 uppercase tracking-wider">
                Applications &amp; Site Usage
              </h4>
              <ul className="grid grid-cols-1 sm:grid-cols-2 gap-1.5 text-xs">
                {product.applications.map((app, i) => (
                  <li key={i} className="flex items-center gap-1.5 text-slate-700">
                    <CheckCircle2 className="w-3.5 h-3.5 text-emerald-600 flex-shrink-0" />
                    <span>{app}</span>
                  </li>
                ))}
              </ul>
            </div>
          )}

          {product.installationTips && product.installationTips.length > 0 && (
            <div className="space-y-1.5 pt-2 border-t border-slate-100">
              <h4 className="text-xs font-bold text-slate-900 uppercase tracking-wider">
                Installation &amp; Handling Guidelines
              </h4>
              <ul className="space-y-1 text-xs text-slate-600">
                {product.installationTips.map((tip, i) => (
                  <li key={i} className="flex items-start gap-1.5">
                    <span className="text-brand-blue-700 font-bold">&bull;</span>
                    <span>{tip}</span>
                  </li>
                ))}
              </ul>
            </div>
          )}

          {product.safetyInstructions && product.safetyInstructions.length > 0 && (
            <div className="p-3 rounded-xl bg-amber-50/70 border border-amber-200/80 space-y-1 text-xs text-amber-900">
              <div className="font-bold flex items-center gap-1.5 text-amber-800">
                <AlertCircle className="w-3.5 h-3.5 text-amber-600 flex-shrink-0" />
                <span>Important Product Notes &amp; Safety</span>
              </div>
              <ul className="space-y-0.5 text-amber-900/90 pl-5 list-disc">
                {product.safetyInstructions.map((note, i) => (
                  <li key={i}>{note}</li>
                ))}
              </ul>
            </div>
          )}
        </div>
      </AccordionSectionCard>

      {/* 3. PRODUCT SPECIFICATIONS */}
      <AccordionSectionCard
        id="specifications"
        testId="pdp-specifications-section"
        title="Product Specifications"
        icon={<Sliders className="w-4 h-4" />}
        isOpen={openSections.has('specifications')}
        onToggle={toggleSection}
      >
        {specs.length > 0 ? (
          <div className="grid grid-cols-1 sm:grid-cols-2 gap-2.5">
            {specs.map((item, idx) => (
              <div
                key={idx}
                className="flex flex-col p-2.5 rounded-xl bg-slate-50 border border-slate-100"
              >
                <span className="text-[10px] font-bold text-slate-400 uppercase tracking-wider">
                  {item.label}
                </span>
                <span className="text-xs font-bold text-slate-800 mt-0.5">
                  {item.value}
                </span>
              </div>
            ))}
          </div>
        ) : (
          <p className="text-xs text-slate-500">Specifications not provided.</p>
        )}
      </AccordionSectionCard>

      {/* 4. FREQUENTLY ASKED QUESTIONS */}
      <AccordionSectionCard
        id="faqs"
        testId="pdp-faqs-section"
        title="Frequently Asked Questions"
        icon={<HelpCircle className="w-4 h-4" />}
        isOpen={openSections.has('faqs')}
        onToggle={toggleSection}
        noBodyPadding
      >
        {productFaqs.length > 0 ? (
          <div className="divide-y divide-slate-100">
            {productFaqs.map((faq, idx) => {
              const isFaqOpen = openFaqIndex === idx;
              return (
                <div key={faq.id || idx}>
                  <button
                    type="button"
                    aria-expanded={isFaqOpen}
                    onClick={() => setOpenFaqIndex(isFaqOpen ? null : idx)}
                    className="w-full py-3.5 px-4 sm:px-5 flex items-center justify-between text-left text-xs sm:text-sm font-bold text-slate-900 hover:bg-slate-50/70 transition cursor-pointer"
                  >
                    <span className="pr-3">{faq.question}</span>
                    {isFaqOpen ? (
                      <ChevronUp className="w-4 h-4 text-brand-blue-700 shrink-0" />
                    ) : (
                      <ChevronDown className="w-4 h-4 text-slate-400 shrink-0" />
                    )}
                  </button>
                  <AnimatePresence initial={false}>
                    {isFaqOpen && (
                      <motion.div
                        initial={{ height: 0, opacity: 0 }}
                        animate={{ height: 'auto', opacity: 1 }}
                        exit={{ height: 0, opacity: 0 }}
                        transition={{ duration: 0.2 }}
                        className="overflow-hidden"
                      >
                        <div className="px-4 sm:px-5 pb-4 text-xs sm:text-sm text-slate-600 leading-relaxed">
                          {faq.answer}
                        </div>
                      </motion.div>
                    )}
                  </AnimatePresence>
                </div>
              );
            })}
          </div>
        ) : (
          <div className="p-4 sm:px-5 text-xs text-slate-500">
            No product-specific FAQs added by the seller yet.
          </div>
        )}
      </AccordionSectionCard>

      {/* 5. RETURN & EXCHANGE POLICY */}
      <AccordionSectionCard
        id="returnPolicy"
        testId="pdp-return-policy-section"
        title="Return & Exchange Policy"
        icon={<RotateCcw className="w-4 h-4" />}
        badge={
          policy?.policyType ? (
            <span className="px-2.5 py-0.5 rounded-full text-[11px] font-bold bg-slate-100 text-slate-800 border border-slate-200">
              {POLICY_LABELS[policy.policyType] || policy.policyType}
            </span>
          ) : undefined
        }
        isOpen={openSections.has('returnPolicy')}
        onToggle={toggleSection}
      >
        <div className="space-y-3 text-xs">
          {policy ? (
            <div className="space-y-3">
              <div className="grid grid-cols-1 sm:grid-cols-2 gap-2.5">
                {(policy.policyType === 'RETURN_AND_EXCHANGE' || policy.policyType === 'RETURN_ONLY') && (
                  <div className="p-3 rounded-xl bg-slate-50 border border-slate-100 space-y-1">
                    <div className="font-bold text-slate-900 flex items-center gap-1.5">
                      <RotateCcw className="w-3.5 h-3.5 text-brand-blue-700" />
                      <span>Return Window: {policy.returnWindowDays} Days</span>
                    </div>
                    {policy.returnEligibilityConditions && (
                      <p className="text-slate-600 leading-relaxed">
                        {policy.returnEligibilityConditions}
                      </p>
                    )}
                  </div>
                )}

                {(policy.policyType === 'RETURN_AND_EXCHANGE' || policy.policyType === 'EXCHANGE_ONLY') && (
                  <div className="p-3 rounded-xl bg-slate-50 border border-slate-100 space-y-1">
                    <div className="font-bold text-slate-900 flex items-center gap-1.5">
                      <PackageCheck className="w-3.5 h-3.5 text-emerald-600" />
                      <span>Exchange Window: {policy.exchangeWindowDays} Days</span>
                    </div>
                    {policy.exchangeEligibilityConditions && (
                      <p className="text-slate-600 leading-relaxed">
                        {policy.exchangeEligibilityConditions}
                      </p>
                    )}
                  </div>
                )}
              </div>

              {Array.isArray(policy.acceptedReasons) && policy.acceptedReasons.length > 0 && (
                <div>
                  <p className="font-bold text-slate-800 mb-1">Accepted Reasons</p>
                  <div className="flex flex-wrap gap-1.5">
                    {policy.acceptedReasons.map((reason, i) => (
                      <span
                        key={i}
                        className="px-2.5 py-1 rounded-full bg-slate-100 text-slate-700 text-[11px] font-medium"
                      >
                        {reason}
                      </span>
                    ))}
                  </div>
                </div>
              )}

              {(policy.productConditionRequirements || policy.packagingRequirements) && (
                <div className="grid grid-cols-1 sm:grid-cols-2 gap-2.5">
                  {policy.productConditionRequirements && (
                    <div className="p-2.5 rounded-xl bg-slate-50 border border-slate-100">
                      <span className="text-[10px] font-bold uppercase text-slate-400">
                        Product Condition
                      </span>
                      <p className="text-slate-700 font-medium mt-0.5">
                        {policy.productConditionRequirements}
                      </p>
                    </div>
                  )}
                  {policy.packagingRequirements && (
                    <div className="p-2.5 rounded-xl bg-slate-50 border border-slate-100">
                      <span className="text-[10px] font-bold uppercase text-slate-400">
                        Packaging Requirements
                      </span>
                      <p className="text-slate-700 font-medium mt-0.5">
                        {policy.packagingRequirements}
                      </p>
                    </div>
                  )}
                </div>
              )}

              {policy.additionalInstructions && (
                <p className="text-slate-600">
                  <strong className="text-slate-800">Additional Notes:</strong>{' '}
                  {policy.additionalInstructions}
                </p>
              )}
            </div>
          ) : product.returnPolicy ? (
            <p className="text-slate-600 leading-relaxed">{product.returnPolicy}</p>
          ) : (
            <p className="text-slate-600">
              Standard BUILDORA platform return &amp; inspection policy applies at delivery.
            </p>
          )}

          <div className="p-3 rounded-xl bg-blue-50/60 border border-blue-100 text-xs text-blue-950 flex flex-col sm:flex-row items-start sm:items-center justify-between gap-2.5">
            <div className="flex items-start gap-2">
              <ShieldCheck className="w-4 h-4 text-brand-blue-700 shrink-0 mt-0.5" />
              <p className="text-[11px] text-blue-900/90 leading-relaxed">
                {policy?.platformMandatoryNote || DEFAULT_MANDATORY_PROTECTION_NOTE}
              </p>
            </div>
            <Link
              to="/account/orders"
              className="text-xs font-bold text-brand-blue-800 hover:underline flex-shrink-0"
            >
              Go to My Orders &rarr;
            </Link>
          </div>
        </div>
      </AccordionSectionCard>
    </div>
  );
};
