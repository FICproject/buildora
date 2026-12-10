import type { Server } from 'socket.io';

export type RealtimeEventName =
  | 'vendor.application.submitted'
  | 'vendor.application.approved'
  | 'vendor.application.rejected'
  | 'vendor.document.uploaded'
  | 'vendor.document.reviewed'
  | 'vendor.kyc.request_created'
  | 'product.submitted'
  | 'product.approved'
  | 'product.rejected'
  | 'product.updated'
  | 'product.suspended'
  | 'inventory.updated'
  | 'warehouse.updated'
  | 'taxonomy.draft_saved'
  | 'taxonomy.published'
  | 'navigation.updated'
  | 'category.updated'
  | 'childCategory.updated'
  | 'productType.updated'
  | 'newLaunches.updated'
  | 'content.published'
  | 'banner.submitted'
  | 'banner.approved'
  | 'banner.rejected'
  | 'banner.changes_requested'
  | 'pricing.updated'
  | 'settings.updated'
  | 'serviceability.updated'
  | 'filters.updated'
  | 'order.created'
  | 'order.status.updated'
  | 'order.ready_for_pickup'
  | 'delivery.partner.assigned'
  | 'delivery.request.created'
  | 'delivery.request.sent'
  | 'delivery.request.claimed'
  | 'delivery.request.rejected'
  | 'delivery.request.expired'
  | 'delivery.request.cancelled'
  | 'delivery.assignment.updated'
  | 'delivery.assignment.manual_review_required'
  | 'delivery.assignment.no_partner_available'
  | 'vehicle_config.updated'
  | 'delivery.location.updated'
  | 'delivery.tracking.stopped'
  | 'payment.status.updated'
  | 'wallet.balance.updated'
  | 'membership.updated'
  | 'settlement.status.updated'
  | 'delivery_partner.kyc.updated'
  | 'delivery_partner.availability.updated'
  | 'notification.created'
  | 'notification.updated'
  | 'support.ticket.created'
  | 'support.ticket.updated'
  | 'customer.registered'
  | 'customer.updated'
  | 'customer.status.updated'
  | 'customer.deleted';

class RealtimeBus {
  private server: Server | null = null;
  private readonly defaultTenant = 'tenant-buildora-blr';

  attachServer(server: Server) {
    this.server = server;
  }

  private wrapPayload(event: RealtimeEventName, data: Record<string, any>) {
    return {
      event,
      timestamp: new Date().toISOString(),
      ...data,
    };
  }

  emitPublic(event: RealtimeEventName, data: Record<string, any>, tenantId = this.defaultTenant) {
    if (!this.server) return;
    const payload = this.wrapPayload(event, { tenantId, ...data });
    // Scope public storefront/vendor broadcasts strictly to the target tenant room
    this.server.to(`tenant:${tenantId}:public`).emit(event, payload);
  }

  emitToAdmin(event: RealtimeEventName, data: Record<string, any>, tenantId = this.defaultTenant) {
    if (!this.server) return;
    const payload = this.wrapPayload(event, { tenantId, ...data });
    this.server.to(`tenant:${tenantId}:admin`).emit(event, payload);
  }

  emitToVendor(vendorId: string, event: RealtimeEventName, data: Record<string, any>, tenantId = this.defaultTenant) {
    if (!this.server || !vendorId) return;
    const payload = this.wrapPayload(event, { tenantId, vendorId, ...data });
    this.server.to(`vendor:${vendorId}`).to(`tenant:${tenantId}:vendor:${vendorId}`).emit(event, payload);
  }

  emitToCustomer(customerId: string, event: RealtimeEventName, data: Record<string, any>, tenantId = this.defaultTenant) {
    if (!this.server || !customerId) return;
    const payload = this.wrapPayload(event, { tenantId, customerId, ...data });
    this.server.to(`customer:${customerId}`).to(`tenant:${tenantId}:customer:${customerId}`).emit(event, payload);
  }

  emitVendorAndAdmin(vendorId: string, event: RealtimeEventName, data: Record<string, any>, tenantId = this.defaultTenant) {
    this.emitToVendor(vendorId, event, data, tenantId);
    this.emitToAdmin(event, data, tenantId);
  }

  emitToDeliveryPartner(partnerId: string, event: RealtimeEventName, data: Record<string, any>, tenantId = this.defaultTenant) {
    if (!this.server || !partnerId) return;
    const payload = this.wrapPayload(event, { tenantId, partnerId, ...data });
    this.server.to(`partner:${partnerId}`).to(`tenant:${tenantId}:partner:${partnerId}`).emit(event, payload);
  }
}

export const realtimeBus = new RealtimeBus();
