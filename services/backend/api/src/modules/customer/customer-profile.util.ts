/**
 * Helpers for normalizing customer profile fields so generated placeholder
 * defaults from mobile OTP sign-up never appear as real customer details.
 */

export function isCustomerSeedDemo(customerId?: string | null, phone?: string | null): boolean {
  const cleanId = String(customerId || '').trim();
  const cleanPhone = String(phone || '').replace(/\D/g, '').slice(-10);
  return cleanId === 'cust-9876543210' || cleanId === 'cust-demo-1' || cleanPhone === '9876543210';
}

export function isSyntheticCustomerName(rawName: any, isSeedDemo = false): boolean {
  if (isSeedDemo) return false;
  const normalized = String(rawName || '').trim().toLowerCase().replace(/\s+/g, ' ');
  return normalized === 'buildora customer' || normalized === 'arjun verma';
}

export function isSyntheticCustomerEmail(rawEmail: any, isSeedDemo = false): boolean {
  if (isSeedDemo) return false;
  const normalized = String(rawEmail || '').trim().toLowerCase();
  if (!normalized) return false;
  return (
    /^customer(?:\.\d+)?@buildora\.com$/i.test(normalized) ||
    normalized === 'arjun.verma@buildora.com'
  );
}

export function sanitizeCustomerName(rawName: any, isSeedDemo = false): string {
  const trimmed = String(rawName || '').trim().replace(/\s+/g, ' ');
  if (!trimmed || isSyntheticCustomerName(trimmed, isSeedDemo)) {
    return '';
  }
  return trimmed;
}

export function validateCustomerFullName(rawName: any): {
  valid: boolean;
  name: string;
  error?: string;
} {
  const trimmed = String(rawName ?? '').trim().replace(/\s+/g, ' ');
  if (!trimmed) {
    return { valid: false, name: '', error: 'Full name is required.' };
  }
  if (trimmed.length < 2) {
    return { valid: false, name: '', error: 'Full name must be at least 2 characters.' };
  }
  if (isSyntheticCustomerName(trimmed, false)) {
    return { valid: false, name: '', error: 'Please enter your actual full name.' };
  }
  // Must contain at least one Unicode letter (supports Indian regional languages, spaces, dots, hyphens, apostrophes)
  if (!/\p{L}/u.test(trimmed)) {
    return {
      valid: false,
      name: '',
      error: 'Full name cannot contain only numbers or special characters.',
    };
  }
  if (/[^\p{L}\p{M}\s.'-]/u.test(trimmed)) {
    return {
      valid: false,
      name: '',
      error: 'Full name may only contain letters, spaces, dots, apostrophes, and hyphens.',
    };
  }
  return { valid: true, name: trimmed };
}

export function sanitizeCustomerEmail(rawEmail: any, isSeedDemo = false): string {
  const normalized = String(rawEmail || '').trim().toLowerCase();
  if (!normalized || isSyntheticCustomerEmail(normalized, isSeedDemo)) {
    return '';
  }
  return normalized;
}

export function resolveCustomerNameParts(
  source: { name?: any; firstName?: any; lastName?: any },
  isSeedDemo = false
): { name: string; firstName: string; lastName: string } {
  const rawFirst = String(source?.firstName || '').trim().replace(/\s+/g, ' ');
  const rawLast = String(source?.lastName || '').trim().replace(/\s+/g, ' ');
  const explicitCombined = [rawFirst, rawLast].filter(Boolean).join(' ').trim();

  if ((rawFirst || rawLast) && !isSyntheticCustomerName(explicitCombined, isSeedDemo)) {
    return {
      name: explicitCombined,
      firstName: rawFirst,
      lastName: rawLast,
    };
  }

  const cleanFullName = sanitizeCustomerName(source?.name, isSeedDemo);
  if (!cleanFullName) {
    return { name: '', firstName: '', lastName: '' };
  }

  const parts = cleanFullName.split(' ');
  return {
    name: cleanFullName,
    firstName: parts[0] || '',
    lastName: parts.slice(1).join(' '),
  };
}

export function buildCustomerProfilePayload(
  customer: any,
  membershipSummary: any,
  isSeedDemo: boolean,
  fallbackRewardPoints = 0
) {
  const { name, firstName, lastName } = resolveCustomerNameParts(
    {
      name: customer?.name,
      firstName: customer?.firstName,
      lastName: customer?.lastName,
    },
    isSeedDemo
  );
  const email = sanitizeCustomerEmail(customer?.email, isSeedDemo);

  return {
    id: customer?.id || '',
    name,
    firstName,
    lastName,
    phone: customer?.phone || '',
    email,
    avatarUrl: customer?.avatarUrl || '',
    isPhoneVerified: true,
    isEmailVerified: Boolean(email),
    gstin: customer?.gstin || '',
    businessName: customer?.businessName || '',
    walletBalance: Number(customer?.walletBalance ?? 0),
    rewardPoints: isSeedDemo ? fallbackRewardPoints : Number(customer?.rewardPoints ?? 0),
    status: customer?.status || 'ACTIVE',
    createdAt: customer?.createdAt || new Date().toISOString(),
    membership: membershipSummary,
  };
}
