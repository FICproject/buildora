import { create } from 'zustand';
import { api } from '../services/api';

export interface SupportTicketMessage {
  id: string;
  sender: string;
  senderRole?: 'CUSTOMER' | 'AGENT' | 'ADMIN' | 'SUPPORT_AGENT' | 'SYSTEM' | 'VENDOR';
  senderName: string;
  message: string;
  text?: string;
  timestamp: string;
  visibility?: 'EXTERNAL' | 'INTERNAL' | 'SYSTEM';
  attachments?: any[];
}

export interface SupportTicketItem {
  id: string;
  ticketNumber: string;
  subject: string;
  description?: string;
  category: string;
  categoryId?: string;
  categoryLabel?: string;
  issueTypeId?: string;
  issueTypeLabel?: string;
  priority: 'LOW' | 'NORMAL' | 'HIGH' | 'URGENT';
  status: string;
  statusLabel?: string;
  preferredContactMethod?: string;
  orderId?: string;
  relatedOrderId?: string;
  relatedOrderNumber?: string;
  relatedProductId?: string;
  relatedProductName?: string;
  relatedProductImage?: string;
  affectedQuantity?: number;
  refundRequested?: boolean;
  refundStatus?: string;
  refundPolicyNotice?: string;
  resolutionSummary?: string;
  slaDueAt?: string;
  isOverdue?: boolean;
  attachments?: any[];
  createdAt: string;
  updatedAt?: string;
  messages: SupportTicketMessage[];
}

export interface CreateSupportTicketInput {
  categoryId?: string;
  category: string;
  issueTypeId?: string;
  issueType?: string;
  priority: 'LOW' | 'NORMAL' | 'HIGH' | 'URGENT';
  subject: string;
  description: string;
  preferredContactMethod?: string;
  orderId?: string;
  relatedOrderId?: string;
  productId?: string;
  relatedProductId?: string;
  affectedQuantity?: number;
  attachments?: any[];
}

interface SupportState {
  tickets: SupportTicketItem[];
  statusCounts: Record<string, number>;
  isLoading: boolean;
  error: string | null;
  syncTickets: (params?: { status?: string; category?: string; search?: string }) => Promise<void>;
  createTicket: (ticketData: CreateSupportTicketInput) => Promise<{ success: boolean; ticket?: SupportTicketItem; error?: string }>;
  addMessage: (ticketId: string, text: string, attachments?: any[]) => Promise<{ success: boolean; error?: string }>;
  clearTickets: () => void;
}

export const useSupportStore = create<SupportState>()((set, get) => ({
  tickets: [],
  statusCounts: {},
  isLoading: false,
  error: null,

  syncTickets: async (params) => {
    set({ isLoading: true, error: null });
    try {
      const res = await api.getSupportTicketsPaginated({ ...params, limit: 50 });
      set({
        tickets: res.data || [],
        statusCounts: res.statusCounts || {},
        isLoading: false,
      });
    } catch (err: any) {
      set({ isLoading: false, error: err?.message || 'Unable to load support tickets.' });
    }
  },

  createTicket: async (ticketData) => {
    const res = await api.createSupportTicket(ticketData);
    if (!res?.success || !res?.data) {
      return {
        success: false,
        error: res?.message || 'Unable to create support ticket. Please verify the details and try again.',
      };
    }
    const created = res.data as SupportTicketItem;
    set((state) => ({
      tickets: [created, ...state.tickets.filter((t) => t.id !== created.id)],
    }));
    await get().syncTickets();
    return { success: true, ticket: created };
  },

  addMessage: async (ticketId, text, attachments) => {
    const res = await api.addSupportMessage(ticketId, text, attachments);
    if (!res?.success || !res?.data) {
      return {
        success: false,
        error: res?.message || 'Failed to send reply.',
      };
    }
    const updated = res.data as SupportTicketItem;
    set((state) => ({
      tickets: state.tickets.map((t) => (t.id === updated.id || t.id === ticketId ? updated : t)),
    }));
    return { success: true };
  },

  clearTickets: () => set({ tickets: [], statusCounts: {}, error: null }),
}));
