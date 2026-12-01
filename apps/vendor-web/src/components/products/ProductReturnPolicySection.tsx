import React from 'react';
import { AlertCircle, CheckCircle2, RotateCcw, ShieldCheck } from 'lucide-react';
import { ProductReturnExchangePolicy, ReturnExchangePolicyType } from '@buildora/types';
import {
  PLATFORM_MANDATORY_PROTECTION_NOTE,
  PLATFORM_MAX_RETURN_WINDOW_DAYS,
  PLATFORM_MIN_RETURN_WINDOW_DAYS,
  validateAndEnforceReturnPolicy,
} from '@buildora/validation';

const POLICY_OPTIONS: Array<{
  id: ReturnExchangePolicyType;
  label: string;
  desc: string;
}> = [
  {
    id: 'RETURN_AND_EXCHANGE',
    label: 'Return and Exchange Available',
    desc: 'Customers can request refund or replacement within the specified window.',
  },
  {
    id: 'RETURN_ONLY',
    label: 'Return Only',
    desc: 'Eligible items can be returned for refund within window.',
  },
  {
    id: 'EXCHANGE_ONLY',
    label: 'Exchange Only',
    desc: 'Eligible items can be exchanged for size, grade, or replacement.',
  },
  {
    id: 'NO_RETURN_NO_EXCHANGE',
    label: 'No Return / No Exchange',
    desc: 'Final-sale materials (mandatory transit-damage/wrong-item consumer law still applies).',
  },
];

const STANDARD_RETURN_REASONS = [
  'Transit Damage / Breakage',
  'Wrong Item or Grade Delivered',
  'Expired / Quality Defect',
  'Surplus Unopened Units',
  'Packaging Torn Upon Arrival',
];

export interface ProductReturnPolicySectionProps {
  policy: ProductReturnExchangePolicy;
  error?: string;
  onChange: (next: ProductReturnExchangePolicy) => void;
}

export const ProductReturnPolicySection: React.FC<ProductReturnPolicySectionProps> = ({
  policy,
  error,
  onChange,
}) => {
  const allowReturn =
    policy.policyType === 'RETURN_AND_EXCHANGE' || policy.policyType === 'RETURN_ONLY';
  const allowExchange =
    policy.policyType === 'RETURN_AND_EXCHANGE' || policy.policyType === 'EXCHANGE_ONLY';

  const validation = validateAndEnforceReturnPolicy(policy, { requireComplete: false });
  const acceptedReasons = Array.isArray(policy.acceptedReasons) ? policy.acceptedReasons : [];

  const handleTypeSelect = (nextType: ReturnExchangePolicyType) => {
    const nextAllowRet = nextType === 'RETURN_AND_EXCHANGE' || nextType === 'RETURN_ONLY';
    const nextAllowExch = nextType === 'RETURN_AND_EXCHANGE' || nextType === 'EXCHANGE_ONLY';
    onChange({
      ...policy,
      policyType: nextType,
      returnWindowDays: nextAllowRet
        ? Math.max(PLATFORM_MIN_RETURN_WINDOW_DAYS, Number(policy.returnWindowDays || 7))
        : undefined,
      exchangeWindowDays: nextAllowExch
        ? Math.max(PLATFORM_MIN_RETURN_WINDOW_DAYS, Number(policy.exchangeWindowDays || 7))
        : undefined,
      returnEligibilityConditions: nextAllowRet ? policy.returnEligibilityConditions || '' : undefined,
      exchangeEligibilityConditions: nextAllowExch
        ? policy.exchangeEligibilityConditions || ''
        : undefined,
      acceptedReasons: nextAllowRet || nextAllowExch ? acceptedReasons : [],
    });
  };

  const toggleReason = (reason: string) => {
    const exists = acceptedReasons.includes(reason);
    onChange({
      ...policy,
      acceptedReasons: exists
        ? acceptedReasons.filter((r) => r !== reason)
        : [...acceptedReasons, reason],
    });
  };

  return (
    <div className="p-4 rounded-xl border border-[#E7E5E4] bg-[#F8F7F5]/80 space-y-4">
      <div>
        <h4 className="text-xs font-bold uppercase tracking-wider text-[#943D24] flex items-center gap-1.5">
          <RotateCcw className="w-4 h-4" />
          <span>10. Return &amp; Exchange Policy *</span>
        </h4>
        <p className="text-[11px] text-[#78716C] mt-0.5">
          Configure product return and exchange rules. Must comply with BUILDORA&apos;s platform-level buyer protection floor.
        </p>
      </div>

      {/* Platform Mandatory Policy Notice */}
      <div className="p-3 rounded-lg bg-[#FBF3F0] border border-[#943D24]/25 flex items-start gap-2 text-xs text-[#292524]">
        <ShieldCheck className="w-4 h-4 text-[#943D24] shrink-0 mt-0.5" />
        <div>
          <p className="font-bold text-[#943D24]">BUILDORA Platform Protection Rule</p>
          <p className="text-[11px] text-[#57534E] mt-0.5">{PLATFORM_MANDATORY_PROTECTION_NOTE}</p>
        </div>
      </div>

      {/* Policy Type Selection */}
      <div className="grid grid-cols-1 sm:grid-cols-2 gap-2.5">
        {POLICY_OPTIONS.map((opt) => {
          const selected = policy.policyType === opt.id;
          return (
            <button
              key={opt.id}
              type="button"
              data-testid={`policy-option-${opt.id}`}
              onClick={() => handleTypeSelect(opt.id)}
              className={`p-3 rounded-xl border text-left transition cursor-pointer ${
                selected
                  ? 'border-[#943D24] bg-white ring-2 ring-[#943D24]/15 shadow-xs'
                  : 'border-[#E7E5E4] bg-white hover:border-[#943D24]/40'
              }`}
            >
              <div className="flex items-center justify-between gap-2">
                <span className="text-xs font-bold text-[#292524]">{opt.label}</span>
                {selected && <CheckCircle2 className="w-4 h-4 text-[#943D24] shrink-0" />}
              </div>
              <p className="text-[11px] text-[#78716C] mt-1">{opt.desc}</p>
            </button>
          );
        })}
      </div>

      {(error || !validation.isValid) && (
        <div
          role="alert"
          className="p-3 rounded-lg bg-[#DC4545]/10 border border-[#DC4545]/25 text-[#DC4545] text-xs font-medium flex items-start gap-2"
        >
          <AlertCircle className="w-4 h-4 shrink-0 mt-0.5" />
          <span>{error || validation.error}</span>
        </div>
      )}

      {/* Conditional Policy Fields */}
      {(allowReturn || allowExchange) && (
        <div className="bg-white rounded-xl border border-[#E7E5E4] p-4 space-y-3.5 text-xs">
          <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
            {allowReturn && (
              <div>
                <label className="portal-label">
                  Return Window (Days) * (Min {PLATFORM_MIN_RETURN_WINDOW_DAYS} – Max {PLATFORM_MAX_RETURN_WINDOW_DAYS})
                </label>
                <input
                  type="number"
                  data-testid="policy-return-window"
                  min={PLATFORM_MIN_RETURN_WINDOW_DAYS}
                  max={PLATFORM_MAX_RETURN_WINDOW_DAYS}
                  value={policy.returnWindowDays ?? ''}
                  onChange={(e) =>
                    onChange({
                      ...policy,
                      returnWindowDays: e.target.value === '' ? undefined : Number(e.target.value),
                    })
                  }
                  className="portal-input py-1.5"
                />
              </div>
            )}

            {allowExchange && (
              <div>
                <label className="portal-label">
                  Exchange Window (Days) * (Min {PLATFORM_MIN_RETURN_WINDOW_DAYS} – Max {PLATFORM_MAX_RETURN_WINDOW_DAYS})
                </label>
                <input
                  type="number"
                  data-testid="policy-exchange-window"
                  min={PLATFORM_MIN_RETURN_WINDOW_DAYS}
                  max={PLATFORM_MAX_RETURN_WINDOW_DAYS}
                  value={policy.exchangeWindowDays ?? ''}
                  onChange={(e) =>
                    onChange({
                      ...policy,
                      exchangeWindowDays: e.target.value === '' ? undefined : Number(e.target.value),
                    })
                  }
                  className="portal-input py-1.5"
                />
              </div>
            )}
          </div>

          {allowReturn && (
            <div>
              <label className="portal-label">Return Eligibility Conditions *</label>
              <textarea
                rows={2}
                data-testid="policy-return-conditions"
                value={policy.returnEligibilityConditions || ''}
                onChange={(e) =>
                  onChange({ ...policy, returnEligibilityConditions: e.target.value })
                }
                placeholder="e.g. Unused factory-sealed units eligible for return within window."
                className="portal-input py-1.5"
              />
            </div>
          )}

          {allowExchange && (
            <div>
              <label className="portal-label">Exchange Eligibility Conditions *</label>
              <textarea
                rows={2}
                data-testid="policy-exchange-conditions"
                value={policy.exchangeEligibilityConditions || ''}
                onChange={(e) =>
                  onChange({ ...policy, exchangeEligibilityConditions: e.target.value })
                }
                placeholder="e.g. Direct replacement for damaged batch or size mismatch."
                className="portal-input py-1.5"
              />
            </div>
          )}

          <div>
            <label className="portal-label">Accepted Reasons for Return / Exchange *</label>
            <div className="flex flex-wrap gap-1.5 pt-1">
              {STANDARD_RETURN_REASONS.map((reason) => {
                const active = acceptedReasons.includes(reason);
                return (
                  <button
                    key={reason}
                    type="button"
                    onClick={() => toggleReason(reason)}
                    className={`px-2.5 py-1 rounded-full text-[11px] font-semibold border cursor-pointer transition ${
                      active
                        ? 'bg-[#943D24] text-white border-[#943D24]'
                        : 'bg-[#F8F7F5] text-[#292524] border-[#E7E5E4] hover:border-[#943D24]/50'
                    }`}
                  >
                    {reason}
                  </button>
                );
              })}
            </div>
          </div>

          <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
            <div>
              <label className="portal-label">Product Condition Requirements *</label>
              <input
                type="text"
                data-testid="policy-condition-req"
                value={policy.productConditionRequirements || ''}
                onChange={(e) =>
                  onChange({ ...policy, productConditionRequirements: e.target.value })
                }
                placeholder="e.g. Unused, unmixed, free from moisture damage"
                className="portal-input py-1.5"
              />
            </div>
            <div>
              <label className="portal-label">Packaging Requirements *</label>
              <input
                type="text"
                data-testid="policy-packaging-req"
                value={policy.packagingRequirements || ''}
                onChange={(e) => onChange({ ...policy, packagingRequirements: e.target.value })}
                placeholder="e.g. Original factory seal, label, and batch tag intact"
                className="portal-input py-1.5"
              />
            </div>
          </div>
        </div>
      )}

      <div className="bg-white rounded-xl border border-[#E7E5E4] p-3.5 text-xs">
        <label className="portal-label">Additional Policy Instructions (Optional)</label>
        <input
          type="text"
          value={policy.additionalInstructions || ''}
          onChange={(e) => onChange({ ...policy, additionalInstructions: e.target.value })}
          placeholder="e.g. Delivery executive inspects seal before pickup"
          className="portal-input py-1.5"
        />
      </div>

      {/* Live Policy Preview */}
      <div className="p-3.5 rounded-xl bg-white border border-[#E7E5E4] space-y-1.5 text-xs">
        <p className="text-[11px] font-bold uppercase tracking-wider text-[#943D24]">
          Customer Policy Preview
        </p>
        <p className="font-semibold text-[#292524]">
          {POLICY_OPTIONS.find((o) => o.id === policy.policyType)?.label}
          {allowReturn && policy.returnWindowDays ? ` • Return Window: ${policy.returnWindowDays} days` : ''}
          {allowExchange && policy.exchangeWindowDays ? ` • Exchange Window: ${policy.exchangeWindowDays} days` : ''}
        </p>
        {acceptedReasons.length > 0 && (
          <p className="text-[11px] text-[#57534E]">
            Accepted reasons: {acceptedReasons.join(', ')}
          </p>
        )}
        <p className="text-[11px] text-[#78716C]">{PLATFORM_MANDATORY_PROTECTION_NOTE}</p>
      </div>
    </div>
  );
};
