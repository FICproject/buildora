export interface ParsedPackagingInfo {
  availableQuantity: number;
  unit: string;
  packSizeLabel: string;
  unitMeasureLabel: string | null;
  totalMeasureLabel: string | null;
  measureKind: 'WEIGHT' | 'VOLUME' | null;
  formattedQuantityUnit: string;
}

const GENERIC_PACK_LABELS = new Set(['standard', 'default', 'n/a', 'na', 'none', '-']);

function cleanUnitName(rawUnit?: string): string {
  const trimmed = String(rawUnit || '').trim();
  if (!trimmed) return 'Unit';
  // Extract core unit if rawUnit itself has weight prefix like "50 Kg Bag"
  const tokens = trimmed.split(/\s+/);
  return tokens.length >= 3 && /^\d+(\.\d+)?$/.test(tokens[0])
    ? tokens.slice(2).join(' ')
    : trimmed;
}

/**
 * Formats stock quantity, unit, and optional unit weight/volume dynamically
 * from actual product unit and packaging attributes without assuming weights.
 */
export function parseProductPackaging(
  quantityInput: number | string | undefined,
  rawUnit?: string,
  rawPackSize?: string
): ParsedPackagingInfo {
  const availableQuantity = Math.max(0, Number(quantityInput || 0));
  const unitTrimmed = String(rawUnit || '').trim() || 'Unit';
  const packTrimmed = String(rawPackSize || '').trim();
  const baseUnit = cleanUnitName(unitTrimmed);

  const hasMeaningfulPack =
    Boolean(packTrimmed) &&
    !GENERIC_PACK_LABELS.has(packTrimmed.toLowerCase()) &&
    packTrimmed.toLowerCase() !== unitTrimmed.toLowerCase();

  let displayUnitDescriptor = unitTrimmed;
  if (hasMeaningfulPack) {
    const packLower = packTrimmed.toLowerCase();
    const baseLower = baseUnit.toLowerCase();
    const primaryUnitToken = baseLower.split(/[\s(]/)[0];
    displayUnitDescriptor =
      packLower.includes(baseLower) ||
      (primaryUnitToken.length >= 2 && packLower.includes(primaryUnitToken))
        ? packTrimmed
        : `${packTrimmed} ${baseUnit}`;
  }

  const measureSource = `${packTrimmed} ${unitTrimmed}`.trim();
  const weightMatch = /(\d+(?:\.\d+)?)\s*(kg|kgs|kilogram|kilograms|g|gm|gms|gram|grams|ton|tons|tonne|tonnes|mt)\b/i.exec(
    measureSource
  );
  const volumeMatch = /(\d+(?:\.\d+)?)\s*(l|ltr|litre|litres|liter|liters|ml)\b/i.exec(
    measureSource
  );

  let unitMeasureLabel: string | null = null;
  let totalMeasureLabel: string | null = null;
  let measureKind: 'WEIGHT' | 'VOLUME' | null = null;

  if (weightMatch) {
    const num = Number(weightMatch[1]);
    const rawU = weightMatch[2].toLowerCase();
    const normalizedU = rawU.startsWith('kg') || rawU.startsWith('kilo')
      ? 'Kg'
      : rawU.startsWith('g')
        ? 'g'
        : 'Ton';
    if (Number.isFinite(num) && num > 0) {
      measureKind = 'WEIGHT';
      unitMeasureLabel = `${num.toLocaleString('en-IN')} ${normalizedU}`;
      totalMeasureLabel = `${(availableQuantity * num).toLocaleString('en-IN')} ${normalizedU}`;
    }
  } else if (volumeMatch) {
    const num = Number(volumeMatch[1]);
    const rawU = volumeMatch[2].toLowerCase();
    const normalizedU = rawU === 'ml' ? 'ml' : 'Litre';
    if (Number.isFinite(num) && num > 0) {
      measureKind = 'VOLUME';
      unitMeasureLabel = `${num.toLocaleString('en-IN')} ${normalizedU}`;
      totalMeasureLabel = `${(availableQuantity * num).toLocaleString('en-IN')} ${normalizedU}`;
    }
  }

  return {
    availableQuantity,
    unit: baseUnit,
    packSizeLabel: hasMeaningfulPack ? packTrimmed : unitTrimmed,
    unitMeasureLabel,
    totalMeasureLabel,
    measureKind,
    formattedQuantityUnit: `${availableQuantity.toLocaleString('en-IN')} × ${displayUnitDescriptor}`,
  };
}

export function getMovementTypeLabel(type?: string, reason?: string): string {
  const upper = String(type || 'ADJUSTMENT').toUpperCase();
  const rLower = String(reason || '').toLowerCase();
  if (rLower.includes('reserved')) return 'Order Reservation';
  if (rLower.includes('released') || rLower.includes('cancel') || upper === 'RETURN') {
    return 'Cancellation Release';
  }
  if (rLower.includes('committed') || rLower.includes('fulfil') || rLower.includes('confirmed order')) {
    return 'Order Fulfillment Deduction';
  }
  if (upper === 'INWARD') return 'Stock Added';
  if (upper === 'OUTWARD' || upper === 'DISPATCH' || upper === 'DAMAGED') return 'Stock Reduced';
  return 'Stock Adjustment';
}
