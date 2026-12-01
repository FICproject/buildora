import React, { useEffect, useRef } from 'react';
import {
  ArrowDown,
  ArrowUp,
  Bold,
  Eraser,
  Heading2,
  Heading3,
  HelpCircle,
  Italic,
  List,
  ListOrdered,
  Plus,
  Sparkles,
  Trash2,
  Underline,
} from 'lucide-react';
import { ProductFaq } from '@buildora/types';
import {
  MAX_FAQ_ANSWER_LENGTH,
  MAX_FAQ_QUESTION_LENGTH,
  MAX_HIGHLIGHT_LENGTH,
  MAX_PRODUCT_DESCRIPTION_CHARS,
  MAX_PRODUCT_FAQS,
  MAX_PRODUCT_HIGHLIGHTS,
  sanitizeRichTextHtml,
  stripHtmlToText,
} from '@buildora/validation';
import { Button } from '../common';

export interface ProductRichContentSectionProps {
  highlights: string[];
  onHighlightsChange: (next: string[]) => void;
  highlightsError?: string;

  descriptionHtml: string;
  onDescriptionChange: (nextHtml: string, nextPlainText: string) => void;
  descriptionError?: string;

  faqs: ProductFaq[];
  onFaqsChange: (next: ProductFaq[]) => void;
  faqsError?: string;
}

export const ProductRichContentSection: React.FC<ProductRichContentSectionProps> = ({
  highlights,
  onHighlightsChange,
  highlightsError,
  descriptionHtml,
  onDescriptionChange,
  descriptionError,
  faqs,
  onFaqsChange,
  faqsError,
}) => {
  const editorRef = useRef<HTMLDivElement | null>(null);
  const lastExternalHtmlRef = useRef<string>('');

  useEffect(() => {
    const el = editorRef.current;
    if (!el) return;
    if (descriptionHtml !== lastExternalHtmlRef.current && el.innerHTML !== descriptionHtml) {
      el.innerHTML = descriptionHtml || '';
      lastExternalHtmlRef.current = descriptionHtml;
    }
  }, [descriptionHtml]);

  const syncFromEditor = () => {
    const el = editorRef.current;
    if (!el) return;
    const raw = el.innerHTML;
    lastExternalHtmlRef.current = raw;
    const cleaned = sanitizeRichTextHtml(raw);
    onDescriptionChange(cleaned, stripHtmlToText(cleaned));
  };

  const applyFormat = (command: string, value?: string) => {
    const el = editorRef.current;
    if (!el) return;
    el.focus();
    document.execCommand(command, false, value);
    syncFromEditor();
  };

  const plainDescLen = stripHtmlToText(descriptionHtml).length;

  const moveHighlight = (idx: number, dir: -1 | 1) => {
    const target = idx + dir;
    if (target < 0 || target >= highlights.length) return;
    const next = [...highlights];
    const [item] = next.splice(idx, 1);
    next.splice(target, 0, item);
    onHighlightsChange(next);
  };

  const moveFaq = (idx: number, dir: -1 | 1) => {
    const target = idx + dir;
    if (target < 0 || target >= faqs.length) return;
    const next = [...faqs];
    const [item] = next.splice(idx, 1);
    next.splice(target, 0, item);
    onFaqsChange(next.map((f, i) => ({ ...f, sortOrder: i })));
  };

  return (
    <div className="space-y-6">
      {/* 7. PRODUCT HIGHLIGHTS */}
      <div className="p-4 rounded-xl border border-[#E7E5E4] bg-[#F8F7F5]/80 space-y-3">
        <div className="flex flex-wrap items-center justify-between gap-2">
          <div>
            <h4 className="text-xs font-bold uppercase tracking-wider text-[#943D24] flex items-center gap-1.5">
              <Sparkles className="w-4 h-4" />
              <span>7. Product Highlights</span>
            </h4>
            <p className="text-[11px] text-[#78716C]">
              Add concise, verified bullet highlights ({highlights.length}/{MAX_PRODUCT_HIGHLIGHTS}). Max {MAX_HIGHLIGHT_LENGTH} chars each.
            </p>
          </div>
          <Button
            type="button"
            size="sm"
            variant="secondary"
            data-testid="add-highlight-btn"
            disabled={highlights.length >= MAX_PRODUCT_HIGHLIGHTS}
            onClick={() => onHighlightsChange([...highlights, ''])}
            leftIcon={<Plus className="w-3.5 h-3.5" />}
          >
            Add Highlight
          </Button>
        </div>

        {highlightsError && (
          <p className="text-xs font-medium text-[#DC4545]">{highlightsError}</p>
        )}

        {highlights.length === 0 ? (
          <div className="p-4 rounded-lg bg-white border border-dashed border-[#E7E5E4] text-xs text-[#78716C] text-center">
            No highlights added yet. Click &quot;Add Highlight&quot; to add factual product highlights.
          </div>
        ) : (
          <div className="space-y-2">
            {highlights.map((item, idx) => (
              <div
                key={idx}
                className="flex flex-wrap sm:flex-nowrap items-center gap-2 bg-white p-2 rounded-lg border border-[#E7E5E4]"
              >
                <span className="text-[11px] font-bold text-[#78716C] w-5 text-center shrink-0">
                  {idx + 1}.
                </span>
                <input
                  type="text"
                  maxLength={MAX_HIGHLIGHT_LENGTH}
                  data-testid={`highlight-input-${idx}`}
                  value={item}
                  onChange={(e) =>
                    onHighlightsChange(
                      highlights.map((h, i) => (i === idx ? e.target.value : h))
                    )
                  }
                  placeholder="Enter a concise factual highlight..."
                  className="flex-1 min-w-[200px] px-2.5 py-1.5 text-xs border border-[#E7E5E4] rounded focus:outline-none focus:border-[#943D24]"
                />
                <span className="text-[10px] font-mono text-[#78716C] shrink-0">
                  {item.length}/{MAX_HIGHLIGHT_LENGTH}
                </span>
                <div className="flex items-center gap-1 shrink-0">
                  <button
                    type="button"
                    disabled={idx === 0}
                    onClick={() => moveHighlight(idx, -1)}
                    className="p-1 rounded border border-[#E7E5E4] text-[#57534E] disabled:opacity-35 cursor-pointer"
                    title="Move Up"
                  >
                    <ArrowUp className="w-3.5 h-3.5" />
                  </button>
                  <button
                    type="button"
                    disabled={idx === highlights.length - 1}
                    onClick={() => moveHighlight(idx, 1)}
                    className="p-1 rounded border border-[#E7E5E4] text-[#57534E] disabled:opacity-35 cursor-pointer"
                    title="Move Down"
                  >
                    <ArrowDown className="w-3.5 h-3.5" />
                  </button>
                  <button
                    type="button"
                    onClick={() =>
                      onHighlightsChange(highlights.filter((_, i) => i !== idx))
                    }
                    className="p-1 rounded border border-[#E7E5E4] text-[#DC4545] hover:bg-rose-50 cursor-pointer"
                    title="Remove Highlight"
                  >
                    <Trash2 className="w-3.5 h-3.5" />
                  </button>
                </div>
              </div>
            ))}
          </div>
        )}
      </div>

      {/* 8. PRODUCT DESCRIPTION */}
      <div className="p-4 rounded-xl border border-[#E7E5E4] bg-[#F8F7F5]/80 space-y-3">
        <div className="flex flex-wrap items-center justify-between gap-2">
          <div>
            <h4 className="text-xs font-bold uppercase tracking-wider text-[#943D24]">
              8. Product Description *
            </h4>
            <p className="text-[11px] text-[#78716C]">
              Supports headings, formatted paragraphs, bullet lists, and numbered lists. HTML is sanitized server-side.
            </p>
          </div>
          <span
            className={`text-[11px] font-mono font-semibold ${
              plainDescLen > MAX_PRODUCT_DESCRIPTION_CHARS ? 'text-[#DC4545]' : 'text-[#57534E]'
            }`}
          >
            {plainDescLen} / {MAX_PRODUCT_DESCRIPTION_CHARS} chars
          </span>
        </div>

        <div className="rounded-xl border border-[#E7E5E4] bg-white overflow-hidden">
          <div className="flex flex-wrap items-center gap-1 p-2 bg-[#F8F7F5] border-b border-[#E7E5E4]">
            <button
              type="button"
              onClick={() => applyFormat('bold')}
              className="p-1.5 rounded hover:bg-white border border-transparent hover:border-[#E7E5E4] text-[#292524] cursor-pointer"
              title="Bold"
            >
              <Bold className="w-3.5 h-3.5" />
            </button>
            <button
              type="button"
              onClick={() => applyFormat('italic')}
              className="p-1.5 rounded hover:bg-white border border-transparent hover:border-[#E7E5E4] text-[#292524] cursor-pointer"
              title="Italic"
            >
              <Italic className="w-3.5 h-3.5" />
            </button>
            <button
              type="button"
              onClick={() => applyFormat('underline')}
              className="p-1.5 rounded hover:bg-white border border-transparent hover:border-[#E7E5E4] text-[#292524] cursor-pointer"
              title="Underline"
            >
              <Underline className="w-3.5 h-3.5" />
            </button>
            <span className="w-px h-4 bg-[#E7E5E4] mx-1" />
            <button
              type="button"
              onClick={() => applyFormat('formatBlock', 'H2')}
              className="p-1.5 rounded hover:bg-white border border-transparent hover:border-[#E7E5E4] text-[#292524] cursor-pointer"
              title="Heading"
            >
              <Heading2 className="w-3.5 h-3.5" />
            </button>
            <button
              type="button"
              onClick={() => applyFormat('formatBlock', 'H3')}
              className="p-1.5 rounded hover:bg-white border border-transparent hover:border-[#E7E5E4] text-[#292524] cursor-pointer"
              title="Subheading"
            >
              <Heading3 className="w-3.5 h-3.5" />
            </button>
            <button
              type="button"
              onClick={() => applyFormat('insertUnorderedList')}
              className="p-1.5 rounded hover:bg-white border border-transparent hover:border-[#E7E5E4] text-[#292524] cursor-pointer"
              title="Bullet List"
            >
              <List className="w-3.5 h-3.5" />
            </button>
            <button
              type="button"
              onClick={() => applyFormat('insertOrderedList')}
              className="p-1.5 rounded hover:bg-white border border-transparent hover:border-[#E7E5E4] text-[#292524] cursor-pointer"
              title="Numbered List"
            >
              <ListOrdered className="w-3.5 h-3.5" />
            </button>
            <button
              type="button"
              onClick={() => applyFormat('removeFormat')}
              className="p-1.5 rounded hover:bg-white border border-transparent hover:border-[#E7E5E4] text-[#78716C] cursor-pointer ml-auto"
              title="Clear Formatting"
            >
              <Eraser className="w-3.5 h-3.5" />
            </button>
          </div>

          <div
            ref={editorRef}
            contentEditable
            data-testid="product-description-editor"
            onInput={syncFromEditor}
            onBlur={syncFromEditor}
            className="min-h-[140px] max-h-[280px] overflow-y-auto p-3 text-xs text-[#292524] leading-relaxed focus:outline-none [&_h2]:text-sm [&_h2]:font-bold [&_h2]:my-1 [&_h3]:text-xs [&_h3]:font-bold [&_h3]:my-1 [&_ul]:list-disc [&_ul]:pl-5 [&_ol]:list-decimal [&_ol]:pl-5 [&_p]:mb-1.5"
          />
        </div>
        {descriptionError && (
          <p className="text-xs font-medium text-[#DC4545]">{descriptionError}</p>
        )}
      </div>

      {/* 9. PRODUCT FAQS */}
      <div className="p-4 rounded-xl border border-[#E7E5E4] bg-[#F8F7F5]/80 space-y-3">
        <div className="flex flex-wrap items-center justify-between gap-2">
          <div>
            <h4 className="text-xs font-bold uppercase tracking-wider text-[#943D24] flex items-center gap-1.5">
              <HelpCircle className="w-4 h-4" />
              <span>9. Product FAQs</span>
            </h4>
            <p className="text-[11px] text-[#78716C]">
              Add accurate customer Q&amp;As ({faqs.length}/{MAX_PRODUCT_FAQS}). No generic/fabricated answers.
            </p>
          </div>
          <Button
            type="button"
            size="sm"
            variant="secondary"
            data-testid="add-faq-btn"
            disabled={faqs.length >= MAX_PRODUCT_FAQS}
            onClick={() =>
              onFaqsChange([
                ...faqs,
                { id: `faq-${Date.now()}-${faqs.length}`, question: '', answer: '', sortOrder: faqs.length },
              ])
            }
            leftIcon={<Plus className="w-3.5 h-3.5" />}
          >
            Add FAQ
          </Button>
        </div>

        {faqsError && <p className="text-xs font-medium text-[#DC4545]">{faqsError}</p>}

        {faqs.length === 0 ? (
          <div className="p-4 rounded-lg bg-white border border-dashed border-[#E7E5E4] text-xs text-[#78716C] text-center">
            No FAQs added yet. Click &quot;Add FAQ&quot; to add product questions and answers.
          </div>
        ) : (
          <div className="space-y-3">
            {faqs.map((faq, idx) => (
              <div
                key={faq.id || idx}
                className="p-3 rounded-xl bg-white border border-[#E7E5E4] space-y-2.5"
              >
                <div className="flex items-center justify-between gap-2">
                  <span className="text-xs font-bold text-[#943D24]">FAQ #{idx + 1}</span>
                  <div className="flex items-center gap-1">
                    <button
                      type="button"
                      disabled={idx === 0}
                      onClick={() => moveFaq(idx, -1)}
                      className="p-1 rounded border border-[#E7E5E4] text-[#57534E] disabled:opacity-35 cursor-pointer"
                      title="Move Up"
                    >
                      <ArrowUp className="w-3.5 h-3.5" />
                    </button>
                    <button
                      type="button"
                      disabled={idx === faqs.length - 1}
                      onClick={() => moveFaq(idx, 1)}
                      className="p-1 rounded border border-[#E7E5E4] text-[#57534E] disabled:opacity-35 cursor-pointer"
                      title="Move Down"
                    >
                      <ArrowDown className="w-3.5 h-3.5" />
                    </button>
                    <button
                      type="button"
                      onClick={() => onFaqsChange(faqs.filter((_, i) => i !== idx))}
                      className="p-1 rounded border border-[#E7E5E4] text-[#DC4545] hover:bg-rose-50 cursor-pointer"
                      title="Delete FAQ"
                    >
                      <Trash2 className="w-3.5 h-3.5" />
                    </button>
                  </div>
                </div>

                <div>
                  <div className="flex justify-between text-[11px] mb-1">
                    <label className="font-semibold text-[#292524]">Question *</label>
                    <span className="font-mono text-[#78716C]">
                      {faq.question.length}/{MAX_FAQ_QUESTION_LENGTH}
                    </span>
                  </div>
                  <input
                    type="text"
                    maxLength={MAX_FAQ_QUESTION_LENGTH}
                    data-testid={`faq-question-${idx}`}
                    value={faq.question}
                    onChange={(e) =>
                      onFaqsChange(
                        faqs.map((f, i) => (i === idx ? { ...f, question: e.target.value } : f))
                      )
                    }
                    placeholder="e.g. What is the product's main application?"
                    className="portal-input text-xs py-1.5"
                  />
                </div>

                <div>
                  <div className="flex justify-between text-[11px] mb-1">
                    <label className="font-semibold text-[#292524]">Answer *</label>
                    <span className="font-mono text-[#78716C]">
                      {faq.answer.length}/{MAX_FAQ_ANSWER_LENGTH}
                    </span>
                  </div>
                  <textarea
                    rows={2}
                    maxLength={MAX_FAQ_ANSWER_LENGTH}
                    data-testid={`faq-answer-${idx}`}
                    value={faq.answer}
                    onChange={(e) =>
                      onFaqsChange(
                        faqs.map((f, i) => (i === idx ? { ...f, answer: e.target.value } : f))
                      )
                    }
                    placeholder="Enter a factual, manufacturer-verified answer..."
                    className="portal-input text-xs py-1.5"
                  />
                </div>
              </div>
            ))}
          </div>
        )}
      </div>
    </div>
  );
};
