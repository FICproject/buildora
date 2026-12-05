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
