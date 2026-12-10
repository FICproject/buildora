import { useAdminAuthStore } from '../store/useAdminAuthStore';
import { ADMIN_APP_CONFIG } from '../config';

const API_BASE = ADMIN_APP_CONFIG.apiBaseUrl;

const PUBLIC_ADMIN_AUTH_PATHS = new Set([
  '/company-admin/auth/login',
  '/company-admin/auth/refresh',
  '/company-admin/auth/forgot-password',
  '/company-admin/auth/reset-password',
]);

let inFlightRefreshPromise: Promise<boolean> | null = null;

function decodeJwtPayload(token: string): Record<string, any> | null {
  try {
    const parts = token.split('.');
    if (parts.length !== 3) return null;
    const base64 = parts[1].replace(/-/g, '+').replace(/_/g, '/');
    const padded = base64 + '='.repeat((4 - (base64.length % 4)) % 4);
    const json = atob(padded);
    return JSON.parse(json);
  } catch {
    return null;
  }
}

export function isAdminTokenExpired(token?: string | null, skewSeconds = 10): boolean {
  if (!token) return true;
  const payload = decodeJwtPayload(token);
  if (!payload || typeof payload.exp !== 'number') return false;
  return payload.exp <= Math.floor(Date.now() / 1000) + skewSeconds;
}

export async function refreshAdminSession(): Promise<boolean> {
  if (inFlightRefreshPromise) {
    return inFlightRefreshPromise;
  }

  const refreshToken = useAdminAuthStore.getState().refreshToken;
  if (!refreshToken) {
    useAdminAuthStore.getState().clearSession();
    return false;
  }

  inFlightRefreshPromise = (async () => {
    const controller = new AbortController();
    const timeoutId = setTimeout(() => controller.abort(), ADMIN_APP_CONFIG.requestTimeoutMs);
    try {
      const refreshRes = await fetch(`${API_BASE}/company-admin/auth/refresh`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ refreshToken }),
        signal: controller.signal,
      });
      if (refreshRes.ok) {
        const refreshJson = await refreshRes.json().catch(() => null);
        if (refreshJson?.data?.accessToken) {
          useAdminAuthStore.getState().setSession({
            user: refreshJson.data.user,
            tenant: refreshJson.data.tenant,
            accessToken: refreshJson.data.accessToken,
            refreshToken: refreshJson.data.refreshToken || refreshToken,
          });
          return true;
        }
      }
      useAdminAuthStore.getState().clearSession();
      return false;
    } catch {
      useAdminAuthStore.getState().clearSession();
      return false;
    } finally {
      clearTimeout(timeoutId);
      inFlightRefreshPromise = null;
    }
  })();

  return inFlightRefreshPromise;
}

export const formatINR = (val: number | string | undefined) => {
  const n = Number(val || 0);
  return `₹${n.toLocaleString('en-IN')}`;
};

export const formatDate = (iso?: string) => {
  if (!iso) return '—';
  const d = new Date(iso);
  if (Number.isNaN(d.getTime())) return iso;
  return d.toLocaleDateString('en-IN', { day: '2-digit', month: 'short', year: 'numeric' });
};

export const formatDateTime = (iso?: string) => {
  if (!iso) return '—';
  const d = new Date(iso);
  if (Number.isNaN(d.getTime())) return iso;
  return d.toLocaleString('en-IN', {
    day: '2-digit',
    month: 'short',
    hour: '2-digit',
    minute: '2-digit',
  });
};

async function rawRequest<T = any>(
  path: string,
  options: RequestInit = {},
  retryRefresh = true
): Promise<T> {
  const cleanPath = path.split('?')[0];
  const isPublicAuth = PUBLIC_ADMIN_AUTH_PATHS.has(cleanPath);

  if (!isPublicAuth) {
    let current = useAdminAuthStore.getState();
    if (!current.accessToken) {
      if (retryRefresh && current.refreshToken) {
        const ok = await refreshAdminSession();
        if (!ok) throw new Error('Session expired. Please sign in again.');
        current = useAdminAuthStore.getState();
      } else {
        throw new Error('Authentication required. Please sign in again.');
      }
    } else if (retryRefresh && isAdminTokenExpired(current.accessToken, 10) && current.refreshToken) {
      const ok = await refreshAdminSession();
      if (!ok) throw new Error('Session expired. Please sign in again.');
    }
  }

  const store = useAdminAuthStore.getState();
  const headers: Record<string, string> = {
    'Content-Type': 'application/json',
    ...((options.headers as Record<string, string>) || {}),
  };

  if (store.accessToken) {
    headers['Authorization'] = `Bearer ${store.accessToken}`;
  }
  if (store.tenant?.id) {
    headers['x-tenant-id'] = store.tenant.id;
  }

  const controller = new AbortController();
  const timeoutId = setTimeout(() => controller.abort(), ADMIN_APP_CONFIG.requestTimeoutMs);
  let res: Response;
  const method = (options.method || 'GET').toUpperCase();
  try {
    if (method === 'GET' && !headers['Cache-Control']) {
      headers['Cache-Control'] = 'no-cache';
    }
    res = await fetch(`${API_BASE}${path}`, {
      ...options,
      cache: options.cache || (method === 'GET' ? 'no-store' : undefined),
      signal: controller.signal,
      headers,
    });
  } finally {
    clearTimeout(timeoutId);
  }

  if (res.status === 401 && !isPublicAuth) {
    if (retryRefresh && store.refreshToken) {
      const refreshed = await refreshAdminSession();
      if (refreshed) {
        return rawRequest<T>(path, options, false);
      }
    } else {
      useAdminAuthStore.getState().clearSession();
    }
  }

  const json = await res.json().catch(() => ({}));
  if (!res.ok) {
    throw new Error(json?.message || `Request failed with status ${res.status}`);
  }
  return json.data !== undefined ? json.data : json;
}

export const adminApi = {
  // Auth
  login: (payload: { email: string; password: string; tenantId?: string }) =>
    rawRequest<any>(
      '/company-admin/auth/login',
      { method: 'POST', body: JSON.stringify(payload) },
      false
    ),
  me: () => rawRequest<any>('/company-admin/auth/me'),
  logout: (refreshToken?: string) =>
    rawRequest<any>(
      '/company-admin/auth/logout',
      { method: 'POST', body: JSON.stringify({ refreshToken }) },
      false
    ),
  changePassword: (payload: { currentPassword: string; newPassword: string }) =>
    rawRequest<any>('/company-admin/auth/change-password', {
      method: 'PUT',
      body: JSON.stringify(payload),
    }),

  // Dashboard & Activity
  getDashboard: (period = '30d', from?: string, to?: string) => {
    const params = new URLSearchParams({ period });
    if (from) params.set('from', from);
    if (to) params.set('to', to);
    return rawRequest<any>(`/company-admin/dashboard?${params.toString()}`);
  },
  getAuditLogs: (mod?: string) =>
    rawRequest<any[]>(
      `/company-admin/audit-logs${mod ? `?module=${encodeURIComponent(mod)}` : ''}`
    ),

  // Vendors
  getVendors: (status = 'ALL', search = '') =>
    rawRequest<any[]>(
      `/company-admin/vendors?status=${encodeURIComponent(status)}&search=${encodeURIComponent(search)}`
    ),
  getVendorsDirectory: (params: {
    status?: string;
    search?: string;
    sort?: string;
    page?: number;
    limit?: number;
  }) => {
    const q = new URLSearchParams({ includeMeta: '1' });
    if (params.status) q.set('status', params.status);
    if (params.search) q.set('search', params.search);
    if (params.sort) q.set('sort', params.sort);
    if (params.page) q.set('page', String(params.page));
    if (params.limit) q.set('limit', String(params.limit));
    return rawRequest<{
      items: any[];
      summary: {
        totalVendors: number;
        newApplications: number;
        pendingKyc: number;
        documentsAwaitingVerification: number;
        approvedVendors: number;
        rejectedOrSuspendedVendors: number;
      };
      tabCounts: Record<string, number>;
      meta: { total: number; page: number; limit: number; totalPages: number };
    }>(`/company-admin/vendors?${q.toString()}`);
  },
  getVendorDetail: (id: string) => rawRequest<any>(`/company-admin/vendors/${id}`),
  approveVendor: (id: string, body?: { notes?: string; commissionRate?: number }) =>
    rawRequest<any>(`/company-admin/vendors/${id}/approve`, {
      method: 'PATCH',
      body: JSON.stringify(body || {}),
    }),
  rejectVendor: (id: string, reason: string) =>
    rawRequest<any>(`/company-admin/vendors/${id}/reject`, {
      method: 'PATCH',
      body: JSON.stringify({ reason }),
    }),
  requestVendorCorrection: (
    id: string,
    payload: string | { reason: string; docId?: string; docType?: string }
  ) =>
    rawRequest<any>(`/company-admin/vendors/${id}/request-correction`, {
      method: 'PATCH',
      body: JSON.stringify(typeof payload === 'string' ? { reason: payload } : payload),
    }),
  suspendVendor: (id: string, reason?: string) =>
    rawRequest<any>(`/company-admin/vendors/${id}/suspend`, {
      method: 'PATCH',
      body: JSON.stringify({ reason }),
    }),
  activateVendor: (id: string) =>
    rawRequest<any>(`/company-admin/vendors/${id}/activate`, { method: 'PATCH' }),
  verifyVendorDocument: (
    vendorId: string,
    docId: string,
    status: 'VERIFIED' | 'REJECTED' | 'UNDER_REVIEW',
    notesOrPayload?:
      | string
      | {
        notes?: string;
        reason?: string;
        additionalInstructions?: string;
      }
  ) => {
    const payload =
      typeof notesOrPayload === 'string'
        ? { status, notes: notesOrPayload, reason: notesOrPayload }
        : {
          status,
          ...(notesOrPayload?.notes ? { notes: notesOrPayload.notes } : {}),
          ...(notesOrPayload?.reason ? { reason: notesOrPayload.reason } : {}),
          ...(notesOrPayload?.additionalInstructions
            ? { additionalInstructions: notesOrPayload.additionalInstructions }
            : {}),
        };
    return rawRequest<any>(
      `/company-admin/vendors/${encodeURIComponent(vendorId)}/documents/${encodeURIComponent(docId)}/verify`,
      {
        method: 'PATCH',
        body: JSON.stringify(payload),
      }
    );
  },
  requestAdditionalKycDocument: (
    vendorId: string,
    payload: {
      documentName: string;
      description?: string;
      reasonForRequest?: string;
      documentNumberRequired?: boolean;
      isMandatory?: boolean;
      instructions?: string;
      dueDate?: string;
    }
  ) =>
    rawRequest<any>(`/company-admin/vendors/${encodeURIComponent(vendorId)}/kyc-requests`, {
      method: 'POST',
      body: JSON.stringify(payload),
    }),
  removeAdditionalKycRequest: (vendorId: string, requestId: string, reason?: string) =>
    rawRequest<any>(
      `/company-admin/vendors/${encodeURIComponent(vendorId)}/kyc-requests/${encodeURIComponent(requestId)}`,
      {
        method: 'DELETE',
        body: JSON.stringify({ reason }),
      }
    ),
  getVendorKycHistory: (vendorId: string) =>
    rawRequest<any>(`/company-admin/vendors/${encodeURIComponent(vendorId)}/kyc-history`),
  verifyVendorBank: (
    vendorId: string,
    status: 'VERIFIED' | 'REJECTED',
    notes?: string
  ) =>
    rawRequest<any>(`/company-admin/vendors/${encodeURIComponent(vendorId)}/bank/verify`, {
      method: 'PATCH',
      body: JSON.stringify({ status, notes }),
    }),
  getVendorDocumentAccessUrl: (vendorId: string, docId: string) =>
    rawRequest<{
      docId: string;
      vendorId: string;
      fileName: string;
      mimeType: string;
      fileSize: number;
      expiresAt: string;
      inlineStreamPath: string;
      downloadStreamPath: string;
    }>(`/company-admin/vendors/${encodeURIComponent(vendorId)}/documents/${encodeURIComponent(docId)}/access-url`),
  fetchVendorDocumentBlob: async (
    vendorId: string,
    docId: string,
    download = false
  ): Promise<{ blob: Blob; contentType: string; fileName: string }> => {
    const store = useAdminAuthStore.getState();
    const url = `${API_BASE}/company-admin/vendors/${encodeURIComponent(vendorId)}/documents/${encodeURIComponent(docId)}/file${download ? '?download=true' : ''
      }`;
    const res = await fetch(url, {
      method: 'GET',
      cache: 'no-store',
      headers: {
        ...(store.accessToken ? { Authorization: `Bearer ${store.accessToken}` } : {}),
        ...(store.tenant?.id ? { 'x-tenant-id': store.tenant.id } : {}),
      },
    });
    if (!res.ok) {
      const json = await res.json().catch(() => ({}));
      throw new Error(json?.message || `Unable to load document (HTTP ${res.status}).`);
    }
    const blob = await res.blob();
    if (!blob || blob.size === 0) {
      throw new Error('Document file appears to be empty or corrupted.');
    }
    const contentType = res.headers.get('content-type') || blob.type || 'application/octet-stream';
    const disposition = res.headers.get('content-disposition') || '';
    const match = /filename="?([^"]+)"?/i.exec(disposition);
    const fileName = match ? match[1] : `kyc-document-${docId}`;
    return { blob, contentType, fileName };
  },
  resolveApiStreamUrl: (relativePath: string) => `${API_BASE}${relativePath}`,

  // Products & Catalog
  getProducts: (status = 'ALL', search = '', extra?: {
    stockStatus?: string;
    categoryId?: string;
    mainCategoryId?: string;
    childCategoryId?: string;
    submittedDate?: string;
    vendorId?: string;
    vendorSearch?: string;
    sortBy?: string;
    sortDir?: 'asc' | 'desc';
    includeMeta?: boolean;
    page?: number;
    limit?: number;
  }) => {
    const q = new URLSearchParams();
    q.set('status', status);
    if (search) q.set('search', search);
    if (extra?.stockStatus) q.set('stockStatus', extra.stockStatus);
    if (extra?.categoryId) q.set('categoryId', extra.categoryId);
    if (extra?.mainCategoryId) q.set('mainCategoryId', extra.mainCategoryId);
    if (extra?.childCategoryId) q.set('childCategoryId', extra.childCategoryId);
    if (extra?.submittedDate) q.set('submittedDate', extra.submittedDate);
    if (extra?.vendorId) q.set('vendorId', extra.vendorId);
    if (extra?.vendorSearch) q.set('vendorSearch', extra.vendorSearch);
    if (extra?.sortBy) q.set('sortBy', extra.sortBy);
    if (extra?.sortDir) q.set('sortDir', extra.sortDir);
    if (extra?.includeMeta) q.set('includeMeta', '1');
    if (extra?.page) q.set('page', String(extra.page));
    if (extra?.limit) q.set('limit', String(extra.limit));
    return rawRequest<any>(`/company-admin/products?${q.toString()}`);
  },
  getProductApprovals: (params?: {
    status?: string;
    search?: string;
    categoryId?: string;
    mainCategoryId?: string;
    childCategoryId?: string;
    submittedDate?: string;
    vendorId?: string;
    vendorSearch?: string;
    sortBy?: string;
    sortDir?: 'asc' | 'desc';
    page?: number;
    limit?: number;
  }) => {
    const q = new URLSearchParams();
    q.set('status', params?.status || 'APPROVED');
    q.set('includeMeta', '1');
    q.set('sortBy', params?.sortBy || 'submittedAt');
    q.set('sortDir', params?.sortDir || 'desc');
    if (params?.search) q.set('search', params.search);
    if (params?.categoryId) q.set('categoryId', params.categoryId);
    if (params?.mainCategoryId) q.set('mainCategoryId', params.mainCategoryId);
    if (params?.childCategoryId) q.set('childCategoryId', params.childCategoryId);
    if (params?.submittedDate) q.set('submittedDate', params.submittedDate);
    if (params?.vendorId) q.set('vendorId', params.vendorId);
    if (params?.vendorSearch) q.set('vendorSearch', params.vendorSearch);
    if (params?.page) q.set('page', String(params.page));
    if (params?.limit) q.set('limit', String(params.limit));
    return rawRequest<any>(`/company-admin/products/approvals?${q.toString()}`);
  },
  getProductDetail: (id: string) =>
    rawRequest<any>(`/company-admin/products/${encodeURIComponent(id)}`),
  approveProduct: (id: string, notes?: string) =>
    rawRequest<any>(`/company-admin/products/${id}/approve`, {
      method: 'PATCH',
      ...(notes ? { body: JSON.stringify({ notes }) } : {}),
    }),
  rejectProduct: (id: string, reason: string) =>
    rawRequest<any>(`/company-admin/products/${id}/reject`, {
      method: 'PATCH',
      body: JSON.stringify({ reason }),
    }),
  bulkApproveProducts: (productIds: string[]) =>
    rawRequest<any>('/company-admin/products/bulk-approve', {
      method: 'POST',
      body: JSON.stringify({ productIds }),
    }),
  updateProduct: (id: string, payload: Record<string, any>) =>
    rawRequest<any>(`/company-admin/products/${id}`, {
      method: 'PATCH',
      body: JSON.stringify(payload),
    }),
  toggleProductVisibility: (id: string, isActive: boolean) =>
    rawRequest<any>(`/company-admin/products/${id}/visibility`, {
      method: 'PATCH',
      body: JSON.stringify({ isActive }),
    }),
  suspendProduct: (id: string, reason?: string) =>
    rawRequest<any>(`/company-admin/products/${id}/suspend`, {
      method: 'PATCH',
      body: JSON.stringify({ reason }),
    }),
  unsuspendProduct: (id: string) =>
    rawRequest<any>(`/company-admin/products/${id}/unsuspend`, {
      method: 'PATCH',
    }),
  getCatalogTaxonomy: () => rawRequest<any>('/company-admin/catalog/categories'),
  getDesktopNavigation: () => rawRequest<any>('/company-admin/catalog/navigation'),
  createDesktopNavItem: (payload: any) =>
    rawRequest<any>('/company-admin/catalog/navigation', {
      method: 'POST',
      body: JSON.stringify(payload),
    }),
  updateDesktopNavItem: (id: string, payload: any) =>
    rawRequest<any>(`/company-admin/catalog/navigation/${encodeURIComponent(id)}`, {
      method: 'PATCH',
      body: JSON.stringify(payload),
    }),
  deleteDesktopNavItem: (id: string, saveAsDraft = false, cascade = false) => {
    const params = new URLSearchParams();
    if (saveAsDraft) params.set('saveAsDraft', 'true');
    if (cascade) params.set('cascade', 'true');
    const qs = params.toString();
    return rawRequest<any>(
      `/company-admin/catalog/navigation/${encodeURIComponent(id)}${qs ? `?${qs}` : ''}`,
      { method: 'DELETE' }
    );
  },
  reorderDesktopNav: (orderedIds: string[], saveAsDraft = false) =>
    rawRequest<any>('/company-admin/catalog/navigation/reorder', {
      method: 'PUT',
      body: JSON.stringify({ orderedIds, saveAsDraft }),
    }),
  publishCatalogChanges: () =>
    rawRequest<any>('/company-admin/catalog/publish', { method: 'POST', body: JSON.stringify({}) }),
  discardCatalogDraft: () =>
    rawRequest<any>('/company-admin/catalog/discard-draft', { method: 'POST', body: JSON.stringify({}) }),
  createMainCategory: (payload: any) =>
    rawRequest<any>('/company-admin/catalog/main-categories', {
      method: 'POST',
      body: JSON.stringify(payload),
    }),
  updateMainCategory: (id: string, payload: any) =>
    rawRequest<any>(`/company-admin/catalog/main-categories/${encodeURIComponent(id)}`, {
      method: 'PATCH',
      body: JSON.stringify(payload),
    }),
  deleteMainCategory: (id: string, options?: { reassignToMainId?: string; saveAsDraft?: boolean }) => {
    const q = new URLSearchParams();
    if (options?.reassignToMainId) q.set('reassignToMainId', options.reassignToMainId);
    if (options?.saveAsDraft) q.set('saveAsDraft', 'true');
    const qs = q.toString() ? `?${q.toString()}` : '';
    return rawRequest<any>(`/company-admin/catalog/main-categories/${encodeURIComponent(id)}${qs}`, {
      method: 'DELETE',
    });
  },
  createChildCategory: (payload: any) =>
    rawRequest<any>('/company-admin/catalog/child-categories', {
      method: 'POST',
      body: JSON.stringify(payload),
    }),
  updateChildCategory: (id: string, payload: any) =>
    rawRequest<any>(`/company-admin/catalog/child-categories/${encodeURIComponent(id)}`, {
      method: 'PATCH',
      body: JSON.stringify(payload),
    }),
  deleteChildCategory: (id: string, options?: { reassignToChildId?: string; saveAsDraft?: boolean }) => {
    const q = new URLSearchParams();
    if (options?.reassignToChildId) q.set('reassignToChildId', options.reassignToChildId);
    if (options?.saveAsDraft) q.set('saveAsDraft', 'true');
    const qs = q.toString() ? `?${q.toString()}` : '';
    return rawRequest<any>(`/company-admin/catalog/child-categories/${encodeURIComponent(id)}${qs}`, {
      method: 'DELETE',
    });
  },
  createProductType: (payload: any) =>
    rawRequest<any>('/company-admin/catalog/product-types', {
      method: 'POST',
      body: JSON.stringify(payload),
    }),
  updateProductType: (id: string, payload: any) =>
    rawRequest<any>(`/company-admin/catalog/product-types/${encodeURIComponent(id)}`, {
      method: 'PATCH',
      body: JSON.stringify(payload),
    }),
  deleteProductType: (id: string, options?: { reassignToTypeId?: string; saveAsDraft?: boolean }) => {
    const q = new URLSearchParams();
    if (options?.reassignToTypeId) q.set('reassignToTypeId', options.reassignToTypeId);
    if (options?.saveAsDraft) q.set('saveAsDraft', 'true');
    const qs = q.toString() ? `?${q.toString()}` : '';
    return rawRequest<any>(`/company-admin/catalog/product-types/${encodeURIComponent(id)}${qs}`, {
      method: 'DELETE',
    });
  },
  reorderMainCategories: (orderedIds: string[], saveAsDraft = false) =>
    rawRequest<any>('/company-admin/catalog/main-categories/reorder', {
      method: 'PUT',
      body: JSON.stringify({ orderedIds, saveAsDraft }),
    }),
  reorderChildCategories: (orderedIds: string[], saveAsDraft = false) =>
    rawRequest<any>('/company-admin/catalog/child-categories/reorder', {
      method: 'PUT',
      body: JSON.stringify({ orderedIds, saveAsDraft }),
    }),
  reorderProductTypes: (orderedIds: string[], saveAsDraft = false) =>
    rawRequest<any>('/company-admin/catalog/product-types/reorder', {
      method: 'PUT',
      body: JSON.stringify({ orderedIds, saveAsDraft }),
    }),
  getNewLaunchesAdmin: () =>
    rawRequest<any>('/company-admin/catalog/new-launches'),
  previewNewLaunches: () =>
    rawRequest<any>('/company-admin/catalog/new-launches/preview'),
  reconcileNewLaunches: () =>
    rawRequest<any>('/company-admin/catalog/reconcile-new-launches', {
      method: 'POST',
      body: JSON.stringify({}),
    }),
  createNewLaunchCollection: (payload: any) =>
    rawRequest<any>('/company-admin/catalog/new-launches', {
      method: 'POST',
      body: JSON.stringify(payload),
    }),
  updateNewLaunchCollection: (id: string, payload: any) =>
    rawRequest<any>(`/company-admin/catalog/new-launches/${encodeURIComponent(id)}`, {
      method: 'PATCH',
      body: JSON.stringify(payload),
    }),
  reorderNewLaunchCollections: (orderedIds: string[], saveAsDraft = false) =>
    rawRequest<any>('/company-admin/catalog/new-launches/reorder', {
      method: 'PUT',
      body: JSON.stringify({ orderedIds, saveAsDraft }),
    }),
  upsertNewLaunchMapping: (collectionId: string, payload: any) =>
    rawRequest<any>(`/company-admin/catalog/new-launches/${encodeURIComponent(collectionId)}/mappings`, {
      method: 'POST',
      body: JSON.stringify(payload),
    }),
  removeNewLaunchMapping: (collectionId: string, mappingId: string, saveAsDraft = false) =>
    rawRequest<any>(
      `/company-admin/catalog/new-launches/${encodeURIComponent(collectionId)}/mappings/${encodeURIComponent(mappingId)}${saveAsDraft ? '?saveAsDraft=true' : ''}`,
      { method: 'DELETE' }
    ),
  publishOneNewLaunch: (id: string, confirmIncompleteMappings = false) =>
    rawRequest<any>(`/company-admin/catalog/new-launches/${encodeURIComponent(id)}/publish`, {
      method: 'POST',
      body: JSON.stringify({ confirmIncompleteMappings }),
    }),
  unpublishOneNewLaunch: (id: string) =>
    rawRequest<any>(`/company-admin/catalog/new-launches/${encodeURIComponent(id)}/unpublish`, {
      method: 'POST',
      body: JSON.stringify({}),
    }),
  publishAllNewLaunches: (confirmIncompleteMappings = false) =>
    rawRequest<any>('/company-admin/catalog/new-launches/publish', {
      method: 'POST',
      body: JSON.stringify({ confirmIncompleteMappings }),
    }),
  deleteNewLaunchCollection: (id: string, saveAsDraft = false) =>
    rawRequest<any>(
      `/company-admin/catalog/new-launches/${encodeURIComponent(id)}${saveAsDraft ? '?saveAsDraft=true' : ''}`,
      { method: 'DELETE' }
    ),
  createCategory: (payload: any) =>
    rawRequest<any>('/company-admin/catalog/categories', {
      method: 'POST',
      body: JSON.stringify(payload),
    }),
  uploadCatalogImage: async (file: File): Promise<{ url: string; fileName?: string }> => {
    const store = useAdminAuthStore.getState();
    const formData = new FormData();
    formData.append('image', file);
    const headers: Record<string, string> = {};
    if (store.accessToken) headers['Authorization'] = `Bearer ${store.accessToken}`;
    if (store.tenant?.id) headers['x-tenant-id'] = store.tenant.id;
    const res = await fetch(`${API_BASE}/company-admin/catalog/upload-image`, {
      method: 'POST',
      headers,
      body: formData,
    });
    const json = await res.json().catch(() => ({}));
    if (!res.ok) throw new Error(json?.message || 'Failed to upload image');
    return json.data || json;
  },
  getCategoryFields: (childCategoryId?: string) =>
    rawRequest<any[]>(
      `/company-admin/catalog/fields${childCategoryId ? `?childCategoryId=${encodeURIComponent(childCategoryId)}` : ''}`
    ),
  createCategoryField: (payload: any) =>
    rawRequest<any>('/company-admin/catalog/fields', {
      method: 'POST',
      body: JSON.stringify(payload),
    }),
  updateCategoryField: (id: string, payload: any) =>
    rawRequest<any>(`/company-admin/catalog/fields/${encodeURIComponent(id)}`, {
      method: 'PATCH',
      body: JSON.stringify(payload),
    }),
  deleteCategoryField: (id: string) =>
    rawRequest<any>(`/company-admin/catalog/fields/${encodeURIComponent(id)}`, {
      method: 'DELETE',
    }),
  getCategoryFilterConfigs: (
    childCategoryId?: string,
    useDraft = true,
    productTypeId?: string,
    newLaunchCollectionId?: string
  ) => {
    const q = new URLSearchParams();
    if (childCategoryId) q.set('childCategoryId', childCategoryId);
    if (newLaunchCollectionId) q.set('newLaunchCollectionId', newLaunchCollectionId);
    if (productTypeId && productTypeId !== 'ALL') q.set('productTypeId', productTypeId);
    q.set('useDraft', String(useDraft));
    return rawRequest<any[]>(`/company-admin/catalog/filters?${q.toString()}`);
  },
  syncCategoryFilters: (payload: {
    childCategoryId?: string;
    newLaunchCollectionId?: string;
    productTypeId?: string;
    resetOverride?: boolean;
    filters: any[];
  }) =>
    rawRequest<any[]>('/company-admin/catalog/filters/sync', {
      method: 'PUT',
      body: JSON.stringify(payload),
    }),
  createCategoryFilterConfig: (payload: any) =>
    rawRequest<any>('/company-admin/catalog/filters', {
      method: 'POST',
      body: JSON.stringify(payload),
    }),
  updateCategoryFilterConfig: (id: string, payload: any) =>
    rawRequest<any>(`/company-admin/catalog/filters/${encodeURIComponent(id)}`, {
      method: 'PATCH',
      body: JSON.stringify(payload),
    }),
  deleteCategoryFilterConfig: (id: string, saveAsDraft = false) =>
    rawRequest<any>(
      `/company-admin/catalog/filters/${encodeURIComponent(id)}${saveAsDraft ? '?saveAsDraft=true' : ''}`,
      { method: 'DELETE' }
    ),
  getCategoryNodeProducts: (id: string) =>
    rawRequest<any[]>(`/company-admin/catalog/categories/${encodeURIComponent(id)}/products`),
  reconcileCivilTaxonomy: () =>
    rawRequest<any>('/company-admin/catalog/reconcile-civil', { method: 'POST', body: JSON.stringify({}) }),
  createBrand: (payload: any) =>
    rawRequest<any>('/company-admin/catalog/brands', {
      method: 'POST',
      body: JSON.stringify(payload),
    }),
  updateBrand: (id: string, payload: any) =>
    rawRequest<any>(`/company-admin/catalog/brands/${encodeURIComponent(id)}`, {
      method: 'PATCH',
      body: JSON.stringify(payload),
    }),
  deleteBrand: (id: string) =>
    rawRequest<any>(`/company-admin/catalog/brands/${encodeURIComponent(id)}`, {
      method: 'DELETE',
    }),
  createAttribute: (payload: any) =>
    rawRequest<any>('/company-admin/catalog/attributes', {
      method: 'POST',
      body: JSON.stringify(payload),
    }),
  updateAttribute: (id: string, payload: any) =>
    rawRequest<any>(`/company-admin/catalog/attributes/${encodeURIComponent(id)}`, {
      method: 'PATCH',
      body: JSON.stringify(payload),
    }),
  deleteAttribute: (id: string) =>
    rawRequest<any>(`/company-admin/catalog/attributes/${encodeURIComponent(id)}`, {
      method: 'DELETE',
    }),

  // Inventory & Warehouses
  getInventory: (
    filter = 'ALL',
    search = '',
    extra?: {
      warehouseId?: string;
      vendorId?: string;
      movementType?: string;
      referenceNumber?: string;
      from?: string;
      to?: string;
    }
  ) => {
    const q = new URLSearchParams();
    q.set('filter', filter);
    if (search) q.set('search', search);
    if (extra?.warehouseId) q.set('warehouseId', extra.warehouseId);
    if (extra?.vendorId) q.set('vendorId', extra.vendorId);
    if (extra?.movementType) q.set('movementType', extra.movementType);
    if (extra?.referenceNumber) q.set('referenceNumber', extra.referenceNumber);
    if (extra?.from) q.set('from', extra.from);
    if (extra?.to) q.set('to', extra.to);
    return rawRequest<any>(`/company-admin/inventory?${q.toString()}`);
  },
  adjustInventory: (payload: {
    productId: string;
    adjustmentType: 'ADD' | 'SUBTRACT' | 'SET' | 'RESERVE' | 'RELEASE' | 'RETURN';
    quantity: number;
    reason?: string;
    remarks?: string;
    warehouseId?: string;
    referenceNumber?: string;
  }) =>
    rawRequest<any>('/company-admin/inventory/adjust', {
      method: 'POST',
      body: JSON.stringify(payload),
    }),
  transferWarehouseStock: (payload: {
    productId: string;
    fromWarehouseId: string;
    toWarehouseId: string;
    quantity: number;
    reason?: string;
    remarks?: string;
  }) =>
    rawRequest<any>('/company-admin/warehouses/transfer', {
      method: 'POST',
      body: JSON.stringify(payload),
    }),
  getWarehouses: (filters?: {
    search?: string;
    vendorId?: string;
    city?: string;
    state?: string;
    status?: string;
    includeMeta?: boolean;
  }) => {
    const q = new URLSearchParams();
    if (filters?.search) q.set('search', filters.search);
    if (filters?.vendorId && filters.vendorId !== 'ALL') q.set('vendorId', filters.vendorId);
    if (filters?.city && filters.city !== 'ALL') q.set('city', filters.city);
    if (filters?.state && filters.state !== 'ALL') q.set('state', filters.state);
    if (filters?.status && filters.status !== 'ALL') q.set('status', filters.status);
    if (filters?.includeMeta) q.set('includeMeta', '1');
    const qs = q.toString();
    return rawRequest<any>(`/company-admin/warehouses${qs ? `?${qs}` : ''}`);
  },
  updateWarehouseStatus: (id: string, isActive: boolean) =>
    rawRequest<any>(`/company-admin/warehouses/${encodeURIComponent(id)}/status`, {
      method: 'PATCH',
      body: JSON.stringify({ isActive, status: isActive ? 'ACTIVE' : 'INACTIVE' }),
    }),
  getWarehouseDetail: (
    id: string,
    filters?: { filter?: string; search?: string; vendorId?: string }
  ) => {
    const q = new URLSearchParams();
    if (filters?.filter && filters.filter !== 'ALL') q.set('filter', filters.filter);
    if (filters?.search) q.set('search', filters.search);
    if (filters?.vendorId && filters.vendorId !== 'ALL') q.set('vendorId', filters.vendorId);
    const qs = q.toString();
    return rawRequest<any>(
      `/company-admin/warehouses/${encodeURIComponent(id)}${qs ? `?${qs}` : ''}`
    );
  },
  getGlobalLogs: (params?: {
    module?: string;
    category?: string;
    activityType?: string;
    severity?: string;
    status?: string;
    warehouseId?: string;
    vendorId?: string;
    productSearch?: string;
    performedBy?: string;
    from?: string;
    to?: string;
    search?: string;
    sortDir?: 'asc' | 'desc';
    page?: number;
    limit?: number;
  }) => {
    const q = new URLSearchParams();
    if (params?.module && params.module !== 'ALL') q.set('module', params.module);
    if (params?.category && params.category !== 'ALL') q.set('category', params.category);
    if (params?.activityType && params.activityType !== 'ALL') q.set('activityType', params.activityType);
    if (params?.severity && params.severity !== 'ALL') q.set('severity', params.severity);
    if (params?.status && params.status !== 'ALL') q.set('status', params.status);
    if (params?.warehouseId && params.warehouseId !== 'ALL') q.set('warehouseId', params.warehouseId);
    if (params?.vendorId && params.vendorId !== 'ALL') q.set('vendorId', params.vendorId);
    if (params?.productSearch) q.set('productSearch', params.productSearch);
    if (params?.performedBy && params.performedBy !== 'ALL') q.set('performedBy', params.performedBy);
    if (params?.from) q.set('from', params.from);
    if (params?.to) q.set('to', params.to);
    if (params?.search) q.set('search', params.search);
    if (params?.sortDir) q.set('sortDir', params.sortDir);
    if (params?.page) q.set('page', String(params.page));
    if (params?.limit) q.set('limit', String(params.limit));
    const qs = q.toString();
    return rawRequest<any>(`/company-admin/logs${qs ? `?${qs}` : ''}`);
  },
  createWarehouse: (payload: any) =>
    rawRequest<any>('/company-admin/warehouses', {
      method: 'POST',
      body: JSON.stringify(payload),
    }),
  updateWarehouse: (id: string, payload: any) =>
    rawRequest<any>(`/company-admin/warehouses/${encodeURIComponent(id)}`, {
      method: 'PATCH',
      body: JSON.stringify(payload),
    }),
  deleteWarehouse: (id: string) =>
    rawRequest<any>(`/company-admin/warehouses/${encodeURIComponent(id)}`, {
      method: 'DELETE',
    }),

  // Orders & Returns
  getOrders: (status = 'ALL', search = '') =>
    rawRequest<any[]>(
      `/company-admin/orders?status=${encodeURIComponent(status)}&search=${encodeURIComponent(search)}`
    ),
  getOrdersKpis: () => rawRequest<any>('/company-admin/orders/kpis'),
  getOrderDetail: (id: string) =>
    rawRequest<any>(`/company-admin/orders/${encodeURIComponent(id)}`),
  updateOrderStatus: (id: string, status: string, note?: string) =>
    rawRequest<any>(`/company-admin/orders/${encodeURIComponent(id)}/status`, {
      method: 'PATCH',
      body: JSON.stringify({ status, note }),
    }),
  completeOrder: (id: string) =>
    rawRequest<any>(`/company-admin/orders/${encodeURIComponent(id)}/complete`, {
      method: 'POST',
    }),
  downloadOrderInvoicePdf: async (orderId: string, invoiceId = 'primary', filename?: string) => {
    const store = useAdminAuthStore.getState();
    const headers: Record<string, string> = {};
    if (store.accessToken) headers['Authorization'] = `Bearer ${store.accessToken}`;
    if (store.tenant?.id) headers['x-tenant-id'] = store.tenant.id;
    const res = await fetch(
      `${API_BASE}/company-admin/orders/${encodeURIComponent(orderId)}/invoices/${encodeURIComponent(invoiceId)}/pdf`,
      { headers }
    );
    if (!res.ok) throw new Error('Failed to download GST Tax Invoice PDF.');
    const blob = await res.blob();
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = filename || `Tax-Invoice-${orderId}.pdf`;
    document.body.appendChild(a);
    a.click();
    a.remove();
    URL.revokeObjectURL(url);
  },
  getReturns: () => rawRequest<any[]>('/company-admin/returns'),
  reviewReturn: (id: string, status: 'APPROVED' | 'REJECTED' | 'REFUNDED', resolutionNote?: string) =>
    rawRequest<any>(`/company-admin/returns/${id}`, {
      method: 'PATCH',
      body: JSON.stringify({ status, resolutionNote }),
    }),

  // Pricing & Promotions
  getPricingPromotions: () => rawRequest<any>('/company-admin/pricing-promotions'),
  createCoupon: (payload: any) =>
    rawRequest<any>('/company-admin/coupons', {
      method: 'POST',
      body: JSON.stringify(payload),
    }),
  updateCoupon: (code: string, payload: any) =>
    rawRequest<any>(`/company-admin/coupons/${encodeURIComponent(code)}`, {
      method: 'PATCH',
      body: JSON.stringify(payload),
    }),
  deleteCoupon: (code: string) =>
    rawRequest<any>(`/company-admin/coupons/${encodeURIComponent(code)}`, {
      method: 'DELETE',
    }),
  createPromotion: (payload: any) =>
    rawRequest<any>('/company-admin/promotions', {
      method: 'POST',
      body: JSON.stringify(payload),
    }),
  updatePromotionStatus: (id: string, status: 'ACTIVE' | 'EXPIRED') =>
    rawRequest<any>(`/company-admin/promotions/${id}/status`, {
      method: 'PATCH',
      body: JSON.stringify({ status }),
    }),
  updateProductBulkPricing: (productId: string, bulkPricing: any[]) =>
    rawRequest<any>(`/company-admin/products/${encodeURIComponent(productId)}/bulk-pricing`, {
      method: 'PATCH',
      body: JSON.stringify({ bulkPricing }),
    }),

  // Website Content
  uploadBannerImage: async (
    file: File,
    variant: 'DESKTOP' | 'MOBILE' = 'DESKTOP'
  ): Promise<{ url: string; width: number; height: number; fileSize: number; mimeType: string; variant: 'DESKTOP' | 'MOBILE' }> => {
    const store = useAdminAuthStore.getState();
    const formData = new FormData();
    formData.append('image', file);
    formData.append('variant', variant);
    const headers: Record<string, string> = {};
    if (store.accessToken) headers['Authorization'] = `Bearer ${store.accessToken}`;
    if (store.tenant?.id) headers['x-tenant-id'] = store.tenant.id;
    const res = await fetch(`${API_BASE}/company-admin/content/upload-banner-image?variant=${encodeURIComponent(variant)}`, {
      method: 'POST',
      headers,
      body: formData,
    });
    const json = await res.json().catch(() => ({}));
    if (!res.ok) throw new Error(json?.message || 'Failed to upload banner image');
    return json.data || json;
  },
  getContent: (type = 'ALL', approvalStatus = 'ALL') =>
    rawRequest<any[]>(
      `/company-admin/content?type=${encodeURIComponent(type)}&approvalStatus=${encodeURIComponent(approvalStatus)}`
    ),
  createContent: (payload: any) =>
    rawRequest<any>('/company-admin/content', {
      method: 'POST',
      body: JSON.stringify(payload),
    }),
  updateContentDraft: (id: string, payload: any) =>
    rawRequest<any>(`/company-admin/content/${id}`, {
      method: 'PATCH',
      body: JSON.stringify(payload),
    }),
  publishContent: (id: string) =>
    rawRequest<any>(`/company-admin/content/${id}/publish`, { method: 'POST' }),
  unpublishContent: (id: string) =>
    rawRequest<any>(`/company-admin/content/${id}/unpublish`, { method: 'POST' }),
  approveContent: (id: string, payload?: { publishNow?: boolean; notes?: string; position?: number }) =>
    rawRequest<any>(`/company-admin/content/${encodeURIComponent(id)}/approve`, {
      method: 'POST',
      body: JSON.stringify(payload || { publishNow: true }),
    }),
  rejectContent: (id: string, reason: string) =>
    rawRequest<any>(`/company-admin/content/${encodeURIComponent(id)}/reject`, {
      method: 'POST',
      body: JSON.stringify({ reason }),
    }),
  requestContentChanges: (id: string, notes: string) =>
    rawRequest<any>(`/company-admin/content/${encodeURIComponent(id)}/request-changes`, {
      method: 'POST',
      body: JSON.stringify({ notes }),
    }),
  reorderContent: (orderedIds: string[]) =>
    rawRequest<any>('/company-admin/content/reorder', {
      method: 'POST',
      body: JSON.stringify({ orderedIds }),
    }),
  deleteContent: (id: string) =>
    rawRequest<any>(`/company-admin/content/${encodeURIComponent(id)}`, { method: 'DELETE' }),
  getKnowledgeHub: () => rawRequest<any>('/company-admin/content/knowledge-hub'),
  createKnowledgeArticle: (payload: any) =>
    rawRequest<any>('/company-admin/content/knowledge-hub', {
      method: 'POST',
      body: JSON.stringify(payload),
    }),
  updateKnowledgeArticle: (id: string, payload: any) =>
    rawRequest<any>(`/company-admin/content/knowledge-hub/${encodeURIComponent(id)}`, {
      method: 'PATCH',
      body: JSON.stringify(payload),
    }),
  deleteKnowledgeArticle: (id: string) =>
    rawRequest<any>(`/company-admin/content/knowledge-hub/${encodeURIComponent(id)}`, {
      method: 'DELETE',
    }),
  createFaq: (payload: any) =>
    rawRequest<any>('/company-admin/content/faqs', {
      method: 'POST',
      body: JSON.stringify(payload),
    }),
  updateFaq: (id: string, payload: any) =>
    rawRequest<any>(`/company-admin/content/faqs/${encodeURIComponent(id)}`, {
      method: 'PATCH',
      body: JSON.stringify(payload),
    }),
  deleteFaq: (id: string) =>
    rawRequest<any>(`/company-admin/content/faqs/${encodeURIComponent(id)}`, {
      method: 'DELETE',
    }),

  // Customers
  getCustomerStats: () =>
    rawRequest<{ totalCustomers: number; activeCustomers: number; inactiveCustomers: number }>(
      '/company-admin/customers/stats'
    ),
  getCustomers: (type = 'ALL', search = '') =>
    rawRequest<any[]>(
      `/company-admin/customers?type=${encodeURIComponent(type)}&search=${encodeURIComponent(search)}`
    ),
  getCustomerDetail: (id: string) => rawRequest<any>(`/company-admin/customers/${id}`),
  toggleCustomerStatus: (id: string, status: 'ACTIVE' | 'INACTIVE' | 'BLOCKED') =>
    rawRequest<any>(`/company-admin/customers/${id}/status`, {
      method: 'PATCH',
      body: JSON.stringify({ status }),
    }),
  deleteCustomer: (id: string) =>
    rawRequest<any>(`/company-admin/customers/${id}`, {
      method: 'DELETE',
    }),

  // Delivery & Logistics
  getDeliveryOverview: () => rawRequest<any>('/company-admin/delivery/overview'),
  getVehicleConfigs: () => rawRequest<any>('/company-admin/delivery/vehicle-configs'),
  updateVehicleConfig: (code: string, payload: any) =>
    rawRequest<any>(`/company-admin/delivery/vehicle-configs/${encodeURIComponent(code)}`, {
      method: 'PATCH',
      body: JSON.stringify(payload),
    }),
  getSmartAssignmentsOverview: () =>
    rawRequest<any>('/company-admin/delivery/assignments-overview'),
  createDeliveryPartner: (payload: any) =>
    rawRequest<any>('/company-admin/delivery/partners', {
      method: 'POST',
      body: JSON.stringify(payload),
    }),
  updateDeliveryPartner: (id: string, payload: any) =>
    rawRequest<any>(`/company-admin/delivery/partners/${encodeURIComponent(id)}`, {
      method: 'PATCH',
      body: JSON.stringify(payload),
    }),
  upsertPincodeZone: (payload: any) =>
    rawRequest<any>('/company-admin/delivery/pincodes', {
      method: 'POST',
      body: JSON.stringify(payload),
    }),
  deletePincodeZone: (pincode: string) =>
    rawRequest<any>(`/company-admin/delivery/pincodes/${encodeURIComponent(pincode)}`, {
      method: 'DELETE',
    }),
  assignDelivery: (payload: any) =>
    rawRequest<any>('/company-admin/delivery/assign', {
      method: 'POST',
      body: JSON.stringify(payload),
    }),
  updateDeliveryStatus: (
    orderId: string,
    payload:
      | string
      | {
        status: string;
        vendorOrderId?: string;
        location?: string;
        note?: string;
        delayReason?: string;
        failureReason?: string;
        otp?: string;
        recipientName?: string;
      }
  ) =>
    rawRequest<any>(`/company-admin/delivery/assignments/${encodeURIComponent(orderId)}/status`, {
      method: 'PATCH',
      body: JSON.stringify(typeof payload === 'string' ? { status: payload } : payload),
    }),
  confirmSiteDelivery: (
    orderId: string,
    payload: {
      vendorOrderId?: string;
      otp: string;
      recipientName: string;
      proofOfDeliveryUrl?: string;
      notes?: string;
      markCompleted?: boolean;
    }
  ) =>
    rawRequest<any>(`/company-admin/delivery/assignments/${encodeURIComponent(orderId)}/confirm-delivery`, {
      method: 'POST',
      body: JSON.stringify(payload),
    }),

  // Delivery Partner KYC Verification & Re-upload Workflow
  getDeliveryPartnerKycList: (kycStatus?: string) =>
    rawRequest<any>(
      kycStatus && kycStatus !== 'ALL'
        ? `/company-admin/delivery-partners?kycStatus=${encodeURIComponent(kycStatus)}`
        : '/company-admin/delivery-partners'
    ),
  getDeliveryPartnerKycDetail: (id: string) =>
    rawRequest<any>(`/company-admin/delivery-partners/${encodeURIComponent(id)}`),
  reviewDeliveryPartnerDocument: (
    id: string,
    docId: string,
    payload: { status: 'APPROVED' | 'REJECTED' | 'REUPLOAD_REQUIRED'; rejectionReason?: string }
  ) =>
    rawRequest<any>(
      `/company-admin/delivery-partners/${encodeURIComponent(id)}/kyc/${encodeURIComponent(docId)}`,
      {
        method: 'PATCH',
        body: JSON.stringify(payload),
      }
    ),
  verifyDeliveryPartnerApplication: (
    id: string,
    payload: {
      decision: 'UNDER_REVIEW' | 'APPROVED' | 'REJECTED' | 'RESUBMISSION_REQUIRED' | 'SUSPENDED';
      reason?: string;
      remarks?: string;
    }
  ) =>
    rawRequest<any>(`/company-admin/delivery-partners/${encodeURIComponent(id)}/verify`, {
      method: 'PATCH',
      body: JSON.stringify(payload),
    }),
  fetchDeliveryPartnerDocBlob: async (id: string, docId: string): Promise<Blob> => {
    const { accessToken, user } = useAdminAuthStore.getState();
    const tenantId = user?.tenantId || ADMIN_APP_CONFIG.defaultTenantId;
    const res = await fetch(
      `${API_BASE}/company-admin/delivery-partners/${encodeURIComponent(id)}/kyc/${encodeURIComponent(docId)}/file`,
      {
        headers: {
          ...(accessToken ? { Authorization: `Bearer ${accessToken}` } : {}),
          ...(tenantId ? { 'x-tenant-id': tenantId } : {}),
        },
      }
    );
    if (!res.ok) {
      throw new Error('Unable to load protected KYC document.');
    }
    return res.blob();
  },

  // Finance
  getFinanceOverview: () => rawRequest<any>('/company-admin/finance/overview'),
  getRazorpayConfig: () => rawRequest<any>('/payments/razorpay/config'),
  generateSettlement: (vendorId: string) =>
    rawRequest<any>('/company-admin/finance/settlements/generate', {
      method: 'POST',
      body: JSON.stringify({ vendorId }),
    }),
  markSettlementPaid: (
    id: string,
    payload: { paymentReference: string; paymentMode: string; remarks?: string }
  ) =>
    rawRequest<any>(`/company-admin/finance/settlements/${id}/mark-paid`, {
      method: 'PATCH',
      body: JSON.stringify(payload),
    }),

  // Team & Roles
  getTeam: () => rawRequest<any>('/company-admin/team'),
  inviteTeamMember: (payload: any) =>
    rawRequest<any>('/company-admin/team', {
      method: 'POST',
      body: JSON.stringify(payload),
    }),
  updateTeamMember: (id: string, payload: any) =>
    rawRequest<any>(`/company-admin/team/${id}`, {
      method: 'PATCH',
      body: JSON.stringify(payload),
    }),

  // Reports
  getReports: (type = 'sales', from?: string, to?: string) => {
    const q = new URLSearchParams({ type });
    if (from) q.set('from', from);
    if (to) q.set('to', to);
    return rawRequest<any>(`/company-admin/reports?${q.toString()}`);
  },

  // Support & Notifications
  getSupportNotifications: () => rawRequest<any>('/company-admin/support-notifications'),
  markAlertRead: (id: string) =>
    rawRequest<any>(`/company-admin/alerts/${encodeURIComponent(id)}/read`, { method: 'PATCH' }),
  markAllAlertsRead: () => rawRequest<any>('/company-admin/alerts/read-all', { method: 'POST' }),
  updateTicket: (id: string, status: string, resolutionNote?: string) =>
    rawRequest<any>(`/company-admin/tickets/${id}`, {
      method: 'PATCH',
      body: JSON.stringify({ status, resolutionNote }),
    }),
  createTemplate: (payload: any) =>
    rawRequest<any>('/company-admin/templates', {
      method: 'POST',
      body: JSON.stringify(payload),
    }),
  updateTemplate: (id: string, payload: any) =>
    rawRequest<any>(`/company-admin/templates/${id}`, {
      method: 'PUT',
      body: JSON.stringify(payload),
    }),

  // Centralized Support Ticket Workspace
  getAdminSupportTickets: (params?: {
    sourceType?: string;
    status?: string;
    priority?: string;
    category?: string;
    assignedToId?: string;
    overdueOnly?: boolean;
    search?: string;
    from?: string;
    to?: string;
    page?: number;
    limit?: number;
  }) => {
    const q = new URLSearchParams();
    if (params?.sourceType && params.sourceType !== 'ALL') q.set('sourceType', params.sourceType);
    if (params?.status && params.status !== 'ALL') q.set('status', params.status);
    if (params?.priority && params.priority !== 'ALL') q.set('priority', params.priority);
    if (params?.category && params.category !== 'ALL') q.set('categoryId', params.category);
    if (params?.assignedToId && params.assignedToId !== 'ALL') q.set('assignedTo', params.assignedToId);
    if (params?.overdueOnly) q.set('overdueOnly', 'true');
    if (params?.search) q.set('search', params.search);
    if (params?.from) q.set('createdDate', params.from);
    if (params?.to) q.set('updatedDate', params.to);
    if (params?.page) q.set('page', String(params.page));
    if (params?.limit) q.set('limit', String(params.limit));
    const qs = q.toString() ? `?${q.toString()}` : '';
    return rawRequest<any>(`/company-admin/support/tickets${qs}`);
  },
  getAdminSupportTicketDetail: (id: string) =>
    rawRequest<any>(`/company-admin/support/tickets/${encodeURIComponent(id)}`),
  updateAdminSupportTicket: (
    id: string,
    payload: {
      status?: string;
      priority?: string;
      resolutionSummary?: string;
      resolutionNote?: string;
      internalNote?: string;
    }
  ) =>
    rawRequest<any>(`/company-admin/support/tickets/${encodeURIComponent(id)}`, {
      method: 'PATCH',
      body: JSON.stringify(payload),
    }),
  assignAdminSupportTicket: (
    id: string,
    payload: { assignedToId?: string | null; assignedToName?: string }
  ) =>
    rawRequest<any>(`/company-admin/support/tickets/${encodeURIComponent(id)}/assign`, {
      method: 'POST',
      body: JSON.stringify(payload),
    }),
  escalateAdminSupportTicket: (id: string, reason: string) =>
    rawRequest<any>(`/company-admin/support/tickets/${encodeURIComponent(id)}/escalate`, {
      method: 'POST',
      body: JSON.stringify({ reason }),
    }),
  replyAdminSupportTicket: (
    id: string,
    payload: {
      message: string;
      visibility: 'EXTERNAL' | 'INTERNAL';
      nextStatus?: string;
    }
  ) =>
    rawRequest<any>(`/company-admin/support/tickets/${encodeURIComponent(id)}/reply`, {
      method: 'POST',
      body: JSON.stringify(payload),
    }),
  getAdminSupportCategories: (partyType?: string) => {
    const qs = partyType ? `?partyType=${encodeURIComponent(partyType)}` : '';
    return rawRequest<any>(`/company-admin/support/categories${qs}`);
  },
  createAdminSupportCategory: (payload: any) =>
    rawRequest<any>('/company-admin/support/categories', {
      method: 'POST',
      body: JSON.stringify(payload),
    }),
  updateAdminSupportCategory: (id: string, payload: any) =>
    rawRequest<any>(`/company-admin/support/categories/${encodeURIComponent(id)}`, {
      method: 'PUT',
      body: JSON.stringify(payload),
    }),
  getAdminSupportSlaConfigs: () => rawRequest<any>('/company-admin/support/sla-configs'),
  updateAdminSupportSlaConfig: (
    priority: string,
    payload: { firstResponseHours?: number; resolutionHours?: number }
  ) =>
    rawRequest<any>(`/company-admin/support/sla-configs/${encodeURIComponent(priority)}`, {
      method: 'PUT',
      body: JSON.stringify(payload),
    }),
  fetchAdminSupportAttachmentBlobUrl: async (storageKey: string): Promise<string | null> => {
    const token = useAdminAuthStore.getState().accessToken;
    try {
      const res = await fetch(
        `${API_BASE}/company-admin/support/attachments/${encodeURIComponent(storageKey)}`,
        {
          headers: token ? { Authorization: `Bearer ${token}` } : {},
        }
      );
      if (!res.ok) return null;
      const blob = await res.blob();
      return URL.createObjectURL(blob);
    } catch {
      return null;
    }
  },

  // Settings
  getSettings: () => rawRequest<any>('/company-admin/settings'),
  updateSettings: (payload: any) =>
    rawRequest<any>('/company-admin/settings', {
      method: 'PUT',
      body: JSON.stringify(payload),
    }),
};
