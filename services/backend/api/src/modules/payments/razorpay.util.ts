import { BadRequestException } from '@nestjs/common';
import * as crypto from 'crypto';

export const processedWebhookEvents = new Set<string>();

const methodsCapabilityCache = new Map<
  string,
  {
    fetchedAt: number;
    enabledMethods: {
      upi: boolean;
      upiIntent: boolean;
      card: boolean;
      netbanking: boolean;
      wallet: boolean;
      paylater: boolean;
    };
  }
>();

export function getRazorpayApiBaseUrl(): string {
  return (process.env.RAZORPAY_API_BASE_URL || 'https://api.razorpay.com').replace(/\/+$/, '');
}

export function timingSafeHexEqual(a: string, b: string): boolean {
  const cleanA = String(a || '').trim().toLowerCase();
  const cleanB = String(b || '').trim().toLowerCase();
  if (!cleanA || !cleanB || cleanA.length !== cleanB.length) return false;
  try {
    return crypto.timingSafeEqual(Buffer.from(cleanA, 'utf8'), Buffer.from(cleanB, 'utf8'));
  } catch {
    return false;
  }
}

export function getRazorpayCredentials() {
  const keyId = process.env.RAZORPAY_KEY_ID?.trim() || '';
  const keySecret = process.env.RAZORPAY_KEY_SECRET?.trim() || '';
  const webhookSecret = process.env.RAZORPAY_WEBHOOK_SECRET?.trim() || '';
  const allowLive = process.env.RAZORPAY_ALLOW_LIVE === 'true';
  const isValidKeyFormat = keyId.startsWith('rzp_test_') || (allowLive && keyId.startsWith('rzp_live_'));
  const configured = Boolean(keyId && keySecret && isValidKeyFormat);
  const mode: 'LIVE' | 'TEST' | 'UNCONFIGURED' = keyId.startsWith('rzp_live_')
    ? 'LIVE'
    : keyId.startsWith('rzp_test_')
      ? 'TEST'
      : 'UNCONFIGURED';
  return { keyId, keySecret, webhookSecret, configured, mode, allowLive };
}

export function maskVpa(vpa?: string): string {
  const clean = String(vpa || '').trim();
  const atIdx = clean.indexOf('@');
  if (atIdx <= 1) return clean;
  const local = clean.slice(0, atIdx);
  const domain = clean.slice(atIdx);
  const visible = local.slice(0, 2);
  return `${visible}${'•'.repeat(Math.max(2, Math.min(4, local.length - 2)))}${domain}`;
}

export function formatChannelDetails(entity: any): string | undefined {
  if (!entity || !entity.method) return undefined;
  const m = String(entity.method).toLowerCase();
  if (m === 'upi') {
    return entity.vpa ? `UPI (${maskVpa(entity.vpa)})` : 'UPI';
  }
  if (m === 'card') {
    const net = entity.card?.network || '';
    const last4 = entity.card?.last4 ? `•••• ${entity.card.last4}` : '';
    return [net, entity.card?.type || 'Card', last4].filter(Boolean).join(' ').trim();
  }
  if (m === 'netbanking') {
    return entity.bank ? `Netbanking (${entity.bank})` : 'Netbanking';
  }
  if (m === 'wallet') {
    return entity.wallet ? `Wallet (${entity.wallet})` : 'Wallet';
  }
  if (m === 'paylater') {
    return entity.wallet ? `Pay Later (${entity.wallet})` : 'Pay Later';
  }
  return String(entity.method).toUpperCase();
}

export async function fetchRazorpayEnabledMethods(keyId: string) {
  const cached = methodsCapabilityCache.get(keyId);
  if (cached && Date.now() - cached.fetchedAt < 60_000) {
    return cached.enabledMethods;
  }

  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), 5000);
  try {
    const res = await fetch(
      `${getRazorpayApiBaseUrl()}/v1/methods?key_id=${encodeURIComponent(keyId)}`,
      { signal: controller.signal }
    );
    if (!res.ok) return null;
    const j = (await res.json()) as any;
    const enabledMethods = {
      upi: Boolean(j.upi),
      upiIntent: Boolean(j.upi_intent),
      card: Boolean(j.card),
      netbanking: Boolean(j.netbanking),
      wallet: Boolean(j.wallet),
      paylater: Boolean(j.paylater),
    };
    methodsCapabilityCache.set(keyId, { fetchedAt: Date.now(), enabledMethods });
    return enabledMethods;
  } catch {
    return null;
  } finally {
    clearTimeout(timer);
  }
}

export async function fetchUpstreamRazorpayPayment(params: {
  keyId: string;
  keySecret: string;
  paymentId: string;
}): Promise<{ ok: boolean; statusCode?: number; entity?: any; error?: string }> {
  const authHeader = 'Basic ' + Buffer.from(`${params.keyId}:${params.keySecret}`).toString('base64');
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), 8000);
  try {
    const res = await fetch(
      `${getRazorpayApiBaseUrl()}/v1/payments/${encodeURIComponent(params.paymentId)}`,
      {
        headers: { Authorization: authHeader },
        signal: controller.signal,
      }
    );
    if (!res.ok) {
      return { ok: false, statusCode: res.status, error: `Razorpay payment lookup returned HTTP ${res.status}` };
    }
    const entity = (await res.json()) as any;
    return { ok: true, statusCode: res.status, entity };
  } catch (err: any) {
    return { ok: false, error: err?.message || 'Razorpay payment lookup unreachable' };
  } finally {
    clearTimeout(timer);
  }
}

export async function fetchUpstreamRazorpayOrderPayments(params: {
  keyId: string;
  keySecret: string;
  razorpayOrderId: string;
}): Promise<{ ok: boolean; items: any[]; statusCode?: number; error?: string }> {
  const authHeader = 'Basic ' + Buffer.from(`${params.keyId}:${params.keySecret}`).toString('base64');
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), 8000);
  try {
    const res = await fetch(
      `${getRazorpayApiBaseUrl()}/v1/orders/${encodeURIComponent(params.razorpayOrderId)}/payments`,
      {
        headers: { Authorization: authHeader },
        signal: controller.signal,
      }
    );
    if (!res.ok) {
      return { ok: false, items: [], statusCode: res.status, error: `Razorpay HTTP ${res.status}` };
    }
    const json = (await res.json()) as { items?: any[] };
    return { ok: true, items: Array.isArray(json?.items) ? json.items : [], statusCode: res.status };
  } catch (err: any) {
    return { ok: false, items: [], error: err?.message || 'Razorpay order payments unreachable' };
  } finally {
    clearTimeout(timer);
  }
}

export async function createUpstreamRazorpayOrder(params: {
  keyId: string;
  keySecret: string;
  amountInPaise: number;
  currency: string;
  receipt: string;
  notes?: Record<string, string>;
}) {
  const authHeader = 'Basic ' + Buffer.from(`${params.keyId}:${params.keySecret}`).toString('base64');
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), 15000);

  let rzpRes: Response;
  try {
    rzpRes = await fetch(`${getRazorpayApiBaseUrl()}/v1/orders`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: authHeader,
      },
      body: JSON.stringify({
        amount: params.amountInPaise,
        currency: params.currency,
        receipt: params.receipt,
        notes: params.notes || {},
      }),
      signal: controller.signal,
    });
  } catch (err: any) {
    throw new BadRequestException({
      code: 'RAZORPAY_UNREACHABLE',
      message:
        err?.name === 'AbortError'
          ? 'Razorpay gateway timed out while creating payment order. Please try again.'
          : 'Unable to reach Razorpay payment gateway. Check internet connectivity and retry.',
    });
  } finally {
    clearTimeout(timer);
  }

  if (!rzpRes.ok) {
    let errDescription = 'Failed to create Razorpay order.';
    try {
      const errJson = (await rzpRes.json()) as { error?: { description?: string; code?: string } };
      if (errJson?.error?.description) {
        errDescription = errJson.error.description;
      }
    } catch {
      // ignore non-json upstream body
    }

    if (rzpRes.status === 401) {
      throw new BadRequestException({
        code: 'RAZORPAY_AUTH_FAILED',
        message:
          'Razorpay Test Mode credentials rejected (Authentication failed). Update RAZORPAY_KEY_ID and RAZORPAY_KEY_SECRET in services/backend/api/.env with active Test Mode keys and restart the backend.',
      });
    }

    throw new BadRequestException({
      code: 'RAZORPAY_ORDER_FAILED',
      message: `Razorpay error: ${errDescription}`,
    });
  }

  return (await rzpRes.json()) as {
    id: string;
    amount: number;
    currency: string;
    receipt?: string;
    status: string;
  };
}

export async function createUpstreamRazorpayRefund(params: {
  keyId: string;
  keySecret: string;
  paymentId: string;
  amountInPaise?: number;
  notes?: Record<string, string>;
}): Promise<{ ok: boolean; refund?: any; statusCode?: number; error?: string }> {
  const authHeader = 'Basic ' + Buffer.from(`${params.keyId}:${params.keySecret}`).toString('base64');
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), 10000);
  try {
    const body: Record<string, any> = {
      notes: params.notes || {},
    };
    if (typeof params.amountInPaise === 'number' && params.amountInPaise > 0) {
      body.amount = params.amountInPaise;
    }
    const res = await fetch(
      `${getRazorpayApiBaseUrl()}/v1/payments/${encodeURIComponent(params.paymentId)}/refund`,
      {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          Authorization: authHeader,
        },
        body: JSON.stringify(body),
        signal: controller.signal,
      }
    );
    if (!res.ok) {
      let errMsg = `Razorpay refund returned HTTP ${res.status}`;
      try {
        const j = (await res.json()) as any;
        if (j?.error?.description) errMsg = j.error.description;
      } catch {
        // ignore parse errors
      }
      return { ok: false, statusCode: res.status, error: errMsg };
    }
    const refund = await res.json();
    return { ok: true, refund, statusCode: res.status };
  } catch (err: any) {
    return { ok: false, error: err?.message || 'Razorpay refund API unreachable' };
  } finally {
    clearTimeout(timer);
  }
}
