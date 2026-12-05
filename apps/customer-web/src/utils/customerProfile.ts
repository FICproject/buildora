import { CustomerProfile } from '@buildora/types';

export function isCustomerSeedDemo(user?: Partial<CustomerProfile> | null): boolean {
  const id = String(user?.id || '').trim();
  const cleanPhone = String(user?.phone || '').replace(/\D/g, '').slice(-10);
  return id === 'cust-9876543210' || id === 'cust-demo-1' || cleanPhone === '9876543210';
}

export function cleanCustomerName(rawName: unknown, isSeedDemo = false): string {
  const trimmed = String(rawName || '').trim().replace(/\s+/g, ' ');
  if (!trimmed) return '';
  if (!isSeedDemo) {
    const lower = trimmed.toLowerCase();
    if (lower === 'buildora customer' || lower === 'arjun verma') {
      return '';
    }
  }
  return trimmed;
}

export function cleanCustomerEmail(rawEmail: unknown, isSeedDemo = false): string {
  const trimmed = String(rawEmail || '').trim();
  if (!trimmed) return '';
  if (!isSeedDemo) {
    const lower = trimmed.toLowerCase();
    if (/^customer(?:\.\d+)?@buildora\.com$/i.test(lower) || lower === 'arjun.verma@buildora.com') {
      return '';
    }
  }
  return trimmed;
}

export function extractCustomerProfileFields(user?: Partial<CustomerProfile> | null): {
  firstName: string;
  lastName: string;
  fullName: string;
  email: string;
  businessName: string;
  gstin: string;
  phone: string;
} {
  const isSeedDemo = isCustomerSeedDemo(user);
  const rawFirst = String(user?.firstName || '').trim().replace(/\s+/g, ' ');
  const rawLast = String(user?.lastName || '').trim().replace(/\s+/g, ' ');
  const explicitCombined = [rawFirst, rawLast].filter(Boolean).join(' ').trim();

  let firstName = '';
  let lastName = '';
  let fullName = '';

  if ((rawFirst || rawLast) && cleanCustomerName(explicitCombined, isSeedDemo)) {
    firstName = rawFirst;
    lastName = rawLast;
    fullName = explicitCombined;
  } else {
    fullName = cleanCustomerName(user?.name, isSeedDemo);
    if (fullName) {
      const parts = fullName.split(' ');
      firstName = parts[0] || '';
      lastName = parts.slice(1).join(' ');
    }
  }

  return {
    firstName,
    lastName,
    fullName,
    email: cleanCustomerEmail(user?.email, isSeedDemo),
    businessName: String(user?.businessName || '').trim(),
    gstin: String(user?.gstin || '').trim(),
    phone: String(user?.phone || '').trim(),
  };
}
