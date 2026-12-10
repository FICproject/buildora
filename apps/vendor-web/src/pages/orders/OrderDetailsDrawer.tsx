import React from 'react';
import {
  AlertTriangle,
  Building2,
  CheckCircle2,
  Clock,
  Download,
  FileText,
  MapPin,
  Package,
  Phone,
  ShieldCheck,
  Truck,
  User,
  XCircle,
} from 'lucide-react';
import { Drawer } from '../../components/common/Drawer';
import { Badge } from '../../components/common/Badge';
import { Button } from '../../components/common/Button';

interface OrderDetailsDrawerProps {
  order: any | null;
  isLoadingDetail?: boolean;
  busyId: string | null;
  onClose: () => void;
  onAccept: (order: any) => void;
  onOpenReject: (order: any) => void;
  onStartPreparing: (order: any) => void;
  onOpenReadyForPickup: (order: any) => void;
  onDownloadPdf: (order: any) => void;
}

export function formatOrderStatusLabel(status?: string): string {
  const st = String(status || 'NEW').toUpperCase();
  const map: Record<string, string> = {
    NEW: 'New',
    ORDER_PLACED: 'New',
    PAYMENT_VERIFIED: 'New',
    VENDOR_ACCEPTED: 'Accepted',
    ACCEPTED: 'Accepted',
    CONFIRMED: 'Accepted',
    PREPARING: 'Preparing',
    PICKING_IN_PROGRESS: 'Preparing',
    PACKING_IN_PROGRESS: 'Preparing',
    PROCESSING: 'Preparing',
    PACKED: 'Preparing',
    READY_FOR_PICKUP: 'Ready for Pickup',
    READY_FOR_DISPATCH: 'Ready for Pickup',
    PICKED_UP: 'Picked Up',
    DISPATCHED: 'Picked Up',
    IN_TRANSIT: 'Picked Up',
    OUT_FOR_DELIVERY: 'Out for Delivery',
    DELIVERED: 'Delivered',
    COMPLETED: 'Delivered',
    REJECTED: 'Rejected',
    CANCELLED: 'Cancelled',
  };
  return map[st] || st.replace(/_/g, ' ');
}

export function getOrderStatusBadgeVariant(
  status?: string
): 'success' | 'warning' | 'danger' | 'info' | 'neutral' {
  const st = String(status || '').toUpperCase();
  if (['DELIVERED', 'COMPLETED', 'ACCEPTED', 'VENDOR_ACCEPTED'].includes(st)) return 'success';
  if (['REJECTED', 'CANCELLED', 'FAILED_ATTEMPT'].includes(st)) return 'danger';
  if (
    ['READY_FOR_PICKUP', 'READY_FOR_DISPATCH', 'PICKED_UP', 'DISPATCHED', 'IN_TRANSIT', 'OUT_FOR_DELIVERY'].includes(
      st
    )
  ) {
    return 'info';
  }
  if (['NEW', 'ORDER_PLACED', 'PAYMENT_VERIFIED'].includes(st)) return 'warning';
  return 'neutral';
}

export function getPaymentBadgeVariant(
  status?: string
): 'success' | 'warning' | 'danger' | 'info' | 'neutral' {
  const st = String(status || '').toUpperCase();
  if (['PAID', 'SUCCESS', 'CAPTURED'].includes(st)) return 'success';
  if (['FAILED', 'CANCELLED'].includes(st)) return 'danger';
  if (['REFUNDED', 'REFUND_INITIATED'].includes(st)) return 'info';
  return 'warning';
}

function formatInr(val: number): string {
  return `₹${Number(val || 0).toLocaleString('en-IN', {
    minimumFractionDigits: 2,
    maximumFractionDigits: 2,
  })}`;
}

function findTimelineTimestamp(order: any, statuses: string[], directField?: string): string | undefined {
  if (directField && order?.[directField]) return order[directField];
  const upperSet = new Set(statuses.map((s) => s.toUpperCase()));
  const fromHistory = (order?.statusHistory || []).find((h: any) =>
    upperSet.has(String(h.newStatus || '').toUpperCase())
  );
  if (fromHistory?.timestamp) return fromHistory.timestamp;
  const fromTimeline = (order?.timeline || []).find((t: any) =>
    upperSet.has(String(t.status || '').toUpperCase())
  );
  if (fromTimeline?.timestamp) return fromTimeline.timestamp;
  if (order?.shipment?.trackingEvents) {
    const fromShp = order.shipment.trackingEvents.find((e: any) =>
      upperSet.has(String(e.status || '').toUpperCase())
    );
    if (fromShp?.timestamp) return fromShp.timestamp;
  }
  return undefined;
}

export const OrderDetailsDrawer: React.FC<OrderDetailsDrawerProps> = ({
  order,
  isLoadingDetail,
  busyId,
  onClose,
  onAccept,
  onOpenReject,
  onStartPreparing,
  onOpenReadyForPickup,
  onDownloadPdf,
}) => {
  if (!order) {
    return (
      <Drawer isOpen={false} onClose={onClose} title="Order Details">
        <></>
      </Drawer>
    );
  }

  const rawStatus = String(order.status || 'NEW').toUpperCase();
  const bucket = String(order.statusBucket || rawStatus).toUpperCase();
  const addr = order.deliveryAddress || {};
  const isRejected = rawStatus === 'REJECTED';
  const isCancelled = rawStatus === 'CANCELLED';
  const isTerminalNegative = isRejected || isCancelled;
  const isBusy = busyId === order.id;

  const hasStockIssue = (order.items || []).some((it: any) =>
    ['INSUFFICIENT', 'UNAVAILABLE'].includes(String(it.stockReservationStatus || ''))
  );
  const payMethod = String(order.paymentMethod || 'COD').toUpperCase();
  const payStatus = String(order.paymentStatus || 'PENDING').toUpperCase();
  const isPaymentBlocking =
    payMethod !== 'COD' && ['PENDING', 'FAILED', 'CANCELLED'].includes(payStatus);

  const stageRankMap: Record<string, number> = {
    NEW: 1,
    ACCEPTED: 2,
    PREPARING: 3,
    READY_FOR_PICKUP: 4,
    PICKED_UP: 6,
    OUT_FOR_DELIVERY: 7,
    DELIVERED: 8,
  };
  const currentRank =
    bucket === 'READY_FOR_PICKUP' && order.deliveryPartner
      ? 5
      : stageRankMap[bucket] || 1;

  const timelineSteps = [
    {
      key: 'PLACED',
      rank: 1,
      label: 'Order Placed',
      timestamp: order.createdAt,
    },
    {
      key: 'ACCEPTED',
      rank: 2,
      label: 'Vendor Accepted',
      timestamp: findTimelineTimestamp(order, ['VENDOR_ACCEPTED', 'ACCEPTED'], 'acceptedAt'),
    },
    {
      key: 'PREPARING',
      rank: 3,
      label: 'Preparing',
      timestamp: findTimelineTimestamp(
        order,
        ['PREPARING', 'PICKING_IN_PROGRESS', 'PACKING_IN_PROGRESS', 'PROCESSING', 'PACKED'],
        'preparingAt'
      ),
    },
    {
      key: 'READY_FOR_PICKUP',
      rank: 4,
      label: 'Ready for Pickup',
      timestamp: findTimelineTimestamp(
        order,
        ['READY_FOR_PICKUP', 'READY_FOR_DISPATCH'],
        'readyForPickupAt'
      ) || order.readyForDispatchAt,
    },
    {
      key: 'PARTNER_ASSIGNED',
      rank: 5,
      label: 'Delivery Partner Assigned',
      timestamp:
        order.deliveryPartner?.assignedAt ||
        findTimelineTimestamp(order, ['ASSIGNED']),
    },
    {
      key: 'PICKED_UP',
      rank: 6,
      label: 'Picked Up',
      timestamp:
        order.deliveryPartner?.pickedUpAt ||
        findTimelineTimestamp(order, ['PICKED_UP', 'DISPATCHED', 'IN_TRANSIT'], 'pickedUpAt'),
    },
    {
      key: 'OUT_FOR_DELIVERY',
      rank: 7,
      label: 'Out for Delivery',
      timestamp: findTimelineTimestamp(order, ['OUT_FOR_DELIVERY'], 'outForDeliveryAt'),
    },
    {
      key: 'DELIVERED',
      rank: 8,
      label: 'Delivered',
      timestamp:
        order.deliveryPartner?.deliveredAt ||
        findTimelineTimestamp(order, ['DELIVERED', 'COMPLETED'], 'deliveredAt'),
    },
  ];

  const pickup = order.pickupLocation || {};
  const inv = order.invoice;

  return (
    <Drawer
      isOpen={Boolean(order)}
      onClose={onClose}
      title={`Order ${order.orderNumber}`}
      subtitle={`Reference: ${order.id} • Status: ${formatOrderStatusLabel(rawStatus)}`}
    >
      <div className="space-y-5 text-xs text-[#292524]">
        {isLoadingDetail && (
          <div className="px-3 py-2 rounded-lg bg-[#FAF7F4] border border-[#E7E5E4] text-[#78716C] flex items-center gap-2">
            <Clock className="w-3.5 h-3.5 animate-spin text-[#943D24]" />
            Refreshing live inventory, delivery status, and invoice records...
          </div>
        )}

        {/* Warnings before actions */}
        {bucket === 'NEW' && hasStockIssue && (
          <div className="p-3 rounded-xl bg-rose-50 border border-rose-200 text-rose-800 flex items-start gap-2.5">
            <AlertTriangle className="w-4 h-4 shrink-0 mt-0.5 text-rose-600" />
            <div>
              <p className="font-bold">Insufficient Live Inventory</p>
              <p className="mt-0.5 text-[11px]">
                One or more ordered SKUs do not have enough available stock in your live catalog. Reconcile your stock in Inventory or reject this order with a reason.
              </p>
            </div>
          </div>
        )}

        {bucket === 'NEW' && isPaymentBlocking && (
          <div className="p-3 rounded-xl bg-amber-50 border border-amber-200 text-amber-900 flex items-start gap-2.5">
            <AlertTriangle className="w-4 h-4 shrink-0 mt-0.5 text-amber-600" />
            <div>
              <p className="font-bold">Payment Verification Required</p>
              <p className="mt-0.5 text-[11px]">
                Online payment is currently <strong>{payStatus}</strong>. Acceptance is locked until payment succeeds.
              </p>
            </div>
          </div>
        )}

        {/* Vendor Action Bar (Status-driven) */}
        <div className="p-3.5 rounded-xl bg-[#FAF7F4] border border-[#E7E5E4] flex flex-wrap items-center justify-between gap-2.5">
          <div className="flex flex-wrap items-center gap-2">
            {bucket === 'NEW' && (
              <>
                <Button
                  size="sm"
                  variant="success"
                  onClick={() => onAccept(order)}
                  isLoading={isBusy}
                  disabled={hasStockIssue || isPaymentBlocking}
                >
                  <CheckCircle2 className="w-3.5 h-3.5 mr-1.5" /> Accept Order
                </Button>
                <Button
                  size="sm"
                  variant="danger"
                  onClick={() => onOpenReject(order)}
                  disabled={isBusy}
                >
                  <XCircle className="w-3.5 h-3.5 mr-1.5" /> Reject Order
                </Button>
              </>
            )}

            {bucket === 'ACCEPTED' && (
              <>
                <Button
                  size="sm"
                  onClick={() => onStartPreparing(order)}
                  isLoading={isBusy}
                >
                  <Package className="w-3.5 h-3.5 mr-1.5" /> Start Preparing
                </Button>
                <Button
                  size="sm"
                  variant="danger"
                  onClick={() => onOpenReject(order)}
                  disabled={isBusy}
                >
                  <XCircle className="w-3.5 h-3.5 mr-1.5" /> Reject Order
                </Button>
              </>
            )}

            {bucket === 'PREPARING' && (
              <Button
                size="sm"
                onClick={() => onOpenReadyForPickup(order)}
                isLoading={isBusy}
              >
                <CheckCircle2 className="w-3.5 h-3.5 mr-1.5" /> Mark Ready for Pickup
              </Button>
            )}

            {bucket === 'READY_FOR_PICKUP' && (
              <div className="flex items-center gap-2 text-blue-900 bg-blue-50 border border-blue-200 px-3 py-1.5 rounded-lg">
                <Truck className="w-4 h-4 shrink-0 text-blue-700" />
                <span className="font-medium">
                  Ready for Pickup — waiting for Delivery Partner collection.
                </span>
              </div>
            )}

            {['PICKED_UP', 'OUT_FOR_DELIVERY', 'DELIVERED'].includes(bucket) && (
              <div className="flex items-center gap-2 text-[#57534E]">
                <ShieldCheck className="w-4 h-4 shrink-0 text-[#943D24]" />
                <span>
                  Delivery progress is updated automatically by the authorized Delivery Partner workflow.
                </span>
              </div>
            )}

            {isTerminalNegative && (
              <div className="flex items-center gap-2 text-rose-800">
                <XCircle className="w-4 h-4 shrink-0 text-rose-600" />
                <span>
                  {isRejected
                    ? `Rejected${order.rejectionReason ? `: ${order.rejectionReason}` : ''}`
                    : 'Order Cancelled'}
                </span>
              </div>
            )}
          </div>

          <Badge variant={getOrderStatusBadgeVariant(rawStatus)}>
            {formatOrderStatusLabel(rawStatus)}
          </Badge>
        </div>

        {/* Section A: Order Information */}
        <section className="space-y-2">
          <h3 className="font-bold text-[11px] uppercase tracking-wider text-[#78716C]">
            A. Order Information
          </h3>
          <div className="grid grid-cols-2 sm:grid-cols-3 gap-3 p-3.5 rounded-xl border border-[#E7E5E4] bg-white">
            <div>
              <p className="text-[10px] text-[#78716C]">Order ID</p>
              <p className="font-bold font-mono">{order.orderNumber}</p>
            </div>
            <div>
              <p className="text-[10px] text-[#78716C]">Order Date & Time</p>
              <p className="font-medium">{new Date(order.createdAt).toLocaleString('en-IN')}</p>
            </div>
            <div className="min-w-0">
              <p className="text-[10px] text-[#78716C]">Vendor Order Ref</p>
              <p className="font-mono text-[11px] font-medium text-[#1C1917] whitespace-normal break-words [overflow-wrap:anywhere] select-all">
                {order.id}
              </p>
            </div>
            <div>
              <p className="text-[10px] text-[#78716C]">Current Status</p>
              <Badge variant={getOrderStatusBadgeVariant(rawStatus)}>
                {formatOrderStatusLabel(rawStatus)}
              </Badge>
            </div>
            <div>
              <p className="text-[10px] text-[#78716C]">Payment Status</p>
              <div className="flex items-center gap-1.5 mt-0.5">
                <Badge variant={getPaymentBadgeVariant(payStatus)}>{payStatus}</Badge>
                {order.refundStatus && (
                  <span className="text-[10px] font-semibold text-blue-700">
                    ({String(order.refundStatus).replace(/_/g, ' ')})
                  </span>
                )}
              </div>
            </div>
            <div>
              <p className="text-[10px] text-[#78716C]">Payment Method</p>
              <p className="font-semibold">{payMethod}</p>
            </div>
          </div>
        </section>

        {/* Section B: Customer Information */}
        <section className="space-y-2">
          <h3 className="font-bold text-[11px] uppercase tracking-wider text-[#78716C]">
            B. Customer Information
          </h3>
          <div className="p-3.5 rounded-xl border border-[#E7E5E4] bg-white space-y-2">
            <div className="flex flex-wrap items-center justify-between gap-2">
              <p className="font-bold flex items-center gap-1.5">
                <User className="w-3.5 h-3.5 text-[#943D24]" />
                {order.customerName || addr.recipientName || 'Customer'}
              </p>
              {(order.customerPhone || addr.mobile) && (
                <p className="font-mono text-[#57534E] flex items-center gap-1">
                  <Phone className="w-3 h-3 text-[#78716C]" />
                  {order.customerPhone || addr.mobile}
                </p>
              )}
            </div>
            <p className="text-[#57534E] flex items-start gap-1.5">
              <MapPin className="w-3.5 h-3.5 shrink-0 mt-0.5 text-[#943D24]" />
              <span>
                {[addr.building, addr.street, addr.area, addr.city, addr.state, addr.pincode]
                  .filter(Boolean)
                  .join(', ') || order.deliveryAddressText || 'Address on file'}
              </span>
            </p>
            <div className="grid grid-cols-3 gap-2 pt-1 text-[11px] text-[#78716C] border-t border-[#F5F5F4]">
              <span>Pincode: <strong className="text-[#292524]">{addr.pincode || order.pincode || '—'}</strong></span>
              <span>City: <strong className="text-[#292524]">{addr.city || '—'}</strong></span>
              <span>State: <strong className="text-[#292524]">{addr.state || '—'}</strong></span>
            </div>
          </div>
        </section>

        {/* Section C: Ordered Products */}
        <section className="space-y-2">
          <h3 className="font-bold text-[11px] uppercase tracking-wider text-[#78716C]">
            C. Ordered Products (Vendor Items Only)
          </h3>
          <div className="border border-[#E7E5E4] rounded-xl bg-white divide-y divide-[#F5F5F4]">
            {(order.items || []).map((item: any, idx: number) => {
              const attrParts: string[] = [];
              if (item.variantName) attrParts.push(item.variantName);
              if (item.selectedAttributes && typeof item.selectedAttributes === 'object') {
                for (const [k, v] of Object.entries(item.selectedAttributes)) {
                  if (v) attrParts.push(`${k}: ${v}`);
                }
              }
              return (
                <div key={`${item.productId}-${idx}`} className="p-3 flex gap-3 items-start">
                  {item.image ? (
                    <img
                      src={item.image}
                      alt={item.name}
                      className="w-12 h-12 rounded-lg object-cover border border-[#E7E5E4] shrink-0 bg-[#FAF7F4]"
                    />
                  ) : (
                    <div className="w-12 h-12 rounded-lg border border-[#E7E5E4] bg-[#FAF7F4] flex items-center justify-center shrink-0">
                      <Package className="w-5 h-5 text-[#A8A29E]" />
                    </div>
                  )}
                  <div className="flex-1 min-w-0">
                    <p className="font-bold text-[#292524] truncate">{item.name}</p>
                    <p className="text-[11px] text-[#78716C] mt-0.5">
                      SKU: <span className="font-mono">{item.sku || '—'}</span> • Brand:{' '}
                      <span>{item.brand || '—'}</span>
                    </p>
                    {attrParts.length > 0 && (
                      <p className="text-[11px] text-[#943D24] mt-0.5">
                        Attributes: {attrParts.join(' • ')}
                      </p>
                    )}
                    <div className="flex flex-wrap gap-x-4 gap-y-0.5 mt-1 text-[11px] text-[#57534E]">
                      <span>
                        Qty: <strong>{item.quantity}</strong> {item.unit || 'Unit'}
                      </span>
                      <span>Unit Price: {formatInr(item.unitPrice)}</span>
                      <span>
                        GST ({item.gstRate ?? 18}%): {formatInr(item.gstAmount)}
                      </span>
                    </div>
                  </div>
                  <div className="text-right shrink-0">
                    <p className="font-bold text-[#292524]">{formatInr(item.totalAmount)}</p>
                    <p className="text-[10px] text-[#78716C]">Line Total</p>
                  </div>
                </div>
              );
            })}

            <div className="p-3.5 bg-[#FAF9F7] space-y-1.5 text-[11px]">
              <div className="flex justify-between text-[#57534E]">
                <span>Vendor Taxable Subtotal</span>
                <span className="font-medium">{formatInr(order.subtotal)}</span>
              </div>
              <div className="flex justify-between text-[#57534E]">
                <span>Total GST (CGST + SGST / IGST)</span>
                <span className="font-medium">{formatInr(order.gstAmount ?? order.gstTotal)}</span>
              </div>
              <div className="flex justify-between text-[#292524] font-bold text-xs pt-1 border-t border-[#E7E5E4]">
                <span>Vendor Order Total</span>
                <span className="text-[#943D24]">{formatInr(order.totalAmount)}</span>
              </div>
            </div>
          </div>
        </section>

        {/* Section D: Stock Information */}
        <section className="space-y-2">
          <h3 className="font-bold text-[11px] uppercase tracking-wider text-[#78716C]">
            D. Live Stock & Reservation Status
          </h3>
          <div className="border border-[#E7E5E4] rounded-xl bg-white divide-y divide-[#F5F5F4]">
            {(order.items || []).map((item: any, idx: number) => {
              const stLabel = String(item.stockReservationStatus || 'RESERVED');
              const variant =
                stLabel === 'INSUFFICIENT' || stLabel === 'UNAVAILABLE'
                  ? 'danger'
                  : stLabel === 'RELEASED'
                  ? 'neutral'
                  : 'success';
              return (
                <div key={`stk-${item.productId}-${idx}`} className="p-3 flex flex-wrap items-center justify-between gap-2">
                  <div className="min-w-0 flex-1">
                    <p className="font-semibold truncate">{item.name}</p>
                    <p className="text-[11px] text-[#78716C]">
                      Ordered: <strong>{item.quantity}</strong> • Available:{' '}
                      <strong>{item.availableStock ?? 0}</strong> • Reserved:{' '}
                      <strong>{item.reservedStock ?? 0}</strong>
                    </p>
                  </div>
                  <Badge variant={variant}>{stLabel.replace(/_/g, ' ')}</Badge>
                </div>
              );
            })}
          </div>
        </section>

        {/* Pickup Location & Delivery Partner */}
        <section className="grid grid-cols-1 sm:grid-cols-2 gap-3">
          <div className="p-3.5 rounded-xl border border-[#E7E5E4] bg-white space-y-1.5">
            <p className="font-bold text-[11px] uppercase tracking-wider text-[#78716C] flex items-center gap-1.5">
              <Building2 className="w-3.5 h-3.5 text-[#943D24]" /> Vendor Pickup Location
            </p>
            <p className="font-bold">{pickup.warehouseName || order.pickupWarehouseName || 'Registered Address'}</p>
            <p className="text-[11px] text-[#57534E]">
              {pickup.address || order.pickupAddressSnapshot || 'Registered Business Address'}
            </p>
            <p className="text-[11px] text-[#78716C]">
              {[pickup.city, pickup.state, pickup.pincode].filter(Boolean).join(', ')}
            </p>
            {pickup.warning && (
              <p className="text-[10px] text-amber-700 bg-amber-50 border border-amber-200 rounded p-1.5 mt-1">
                {pickup.warning}
              </p>
            )}
          </div>

          <div className="p-3.5 rounded-xl border border-[#E7E5E4] bg-white space-y-1.5">
            <p className="font-bold text-[11px] uppercase tracking-wider text-[#78716C] flex items-center gap-1.5">
              <Truck className="w-3.5 h-3.5 text-[#943D24]" /> Delivery Partner Integration
            </p>
            {order.deliveryPartner ? (
              <>
                <p className="font-bold">{order.deliveryPartner.partnerName}</p>
                <p className="text-[11px] text-[#57534E]">
                  Rider: <strong>{order.deliveryPartner.driverName}</strong> ({order.deliveryPartner.driverPhone || '—'})
                </p>
                <p className="text-[11px] text-[#57534E]">
                  Vehicle: {order.deliveryPartner.vehicleType} •{' '}
                  <span className="font-mono font-semibold">{order.deliveryPartner.vehicleNumber}</span>
                </p>
                <Badge variant="info">{String(order.deliveryPartner.assignmentStatus || 'ASSIGNED').replace(/_/g, ' ')}</Badge>
              </>
            ) : (
              <>
                <p className="font-medium text-[#57534E]">
                  {bucket === 'READY_FOR_PICKUP'
                    ? 'Awaiting Delivery Partner Assignment'
                    : 'Triggered after Ready for Pickup'}
                </p>
                <p className="text-[11px] text-[#78716C]">
                  {typeof order.eligiblePartnersCount === 'number'
                    ? `${order.eligiblePartnersCount} active partner(s) available in service zone.`
                    : 'Delivery assignment engine notifies partners automatically when ready.'}
                </p>
              </>
            )}
          </div>
        </section>

        {/* Section E: Vertical Order Timeline */}
        <section className="space-y-2">
          <h3 className="font-bold text-[11px] uppercase tracking-wider text-[#78716C]">
            E. Order Timeline
          </h3>
          <div className="p-3.5 rounded-xl border border-[#E7E5E4] bg-white space-y-3">
            {timelineSteps.map((step, idx) => {
              const completed =
                !isTerminalNegative &&
                (Boolean(step.timestamp) || step.rank <= currentRank);
              return (
                <div key={step.key} className="flex items-start gap-3">
                  <div className="flex flex-col items-center">
                    <div
                      className={`w-5 h-5 rounded-full flex items-center justify-center border text-[10px] font-bold ${
                        completed
                          ? 'bg-[#943D24] border-[#943D24] text-white'
                          : 'bg-white border-[#D6D3D1] text-[#A8A29E]'
                      }`}
                    >
                      {completed ? '✓' : idx + 1}
                    </div>
                    {idx < timelineSteps.length - 1 && (
                      <div
                        className={`w-0.5 h-5 mt-0.5 ${
                          completed ? 'bg-[#943D24]/40' : 'bg-[#E7E5E4]'
                        }`}
                      />
                    )}
                  </div>
                  <div className="flex-1 flex flex-wrap items-center justify-between gap-1 pt-0.5">
                    <span className={completed ? 'font-bold text-[#292524]' : 'text-[#78716C]'}>
                      {step.label}
                    </span>
                    <span className="text-[11px] text-[#78716C]">
                      {step.timestamp
                        ? new Date(step.timestamp).toLocaleString('en-IN')
                        : 'Pending'}
                    </span>
                  </div>
                </div>
              );
            })}

            {isTerminalNegative && (
              <div className="flex items-start gap-3 pt-2 border-t border-rose-100">
                <div className="w-5 h-5 rounded-full bg-rose-600 text-white flex items-center justify-center text-[10px] font-bold shrink-0">
                  ✕
                </div>
                <div className="flex-1 flex flex-wrap items-center justify-between gap-1">
                  <div>
                    <p className="font-bold text-rose-800">
                      {isRejected ? 'Rejected by Vendor' : 'Order Cancelled'}
                    </p>
                    {order.rejectionReason && (
                      <p className="text-[11px] text-rose-700 mt-0.5">
                        Reason: {order.rejectionReason}
                      </p>
                    )}
                  </div>
                  <span className="text-[11px] text-rose-700">
                    {new Date(order.rejectedAt || order.cancelledAt || order.updatedAt || order.createdAt).toLocaleString('en-IN')}
                  </span>
                </div>
              </div>
            )}
          </div>
        </section>

        {/* Section F: GST Tax Invoice */}
        <section className="space-y-2">
          <h3 className="font-bold text-[11px] uppercase tracking-wider text-[#78716C]">
            GST Tax Invoice
          </h3>
          {inv ? (
            <div className="p-3.5 rounded-xl border border-emerald-200 bg-emerald-50/40 space-y-3">
              <div className="flex flex-wrap items-center justify-between gap-2">
                <div>
                  <p className="font-bold text-emerald-950 flex items-center gap-1.5">
                    <FileText className="w-4 h-4 text-emerald-700" />
                    {inv.invoiceNumber}
                  </p>
                  <p className="text-[11px] text-emerald-800">
                    Date: {inv.invoiceDate} • Status: {inv.status}
                  </p>
                </div>
                <Button size="sm" variant="outline" onClick={() => onDownloadPdf(order)}>
                  <Download className="w-3.5 h-3.5 mr-1.5" /> Download PDF
                </Button>
              </div>

              <div className="grid grid-cols-1 sm:grid-cols-2 gap-2.5 text-[11px] bg-white p-2.5 rounded-lg border border-emerald-100">
                <div>
                  <p className="text-[#78716C] font-semibold">Seller Details</p>
                  <p className="font-bold">{inv.sellerLegalName || 'Authorized Vendor'}</p>
                  <p className="font-mono text-[10px]">GSTIN: {inv.sellerGstin || '—'}</p>
                </div>
                <div>
                  <p className="text-[#78716C] font-semibold">Customer Details</p>
                  <p className="font-bold">{inv.buyerName || order.customerName}</p>
                  <p className="font-mono text-[10px]">
                    GSTIN: {inv.buyerGstin || order.buyerGstin || 'B2C / Unregistered'}
                  </p>
                </div>
              </div>

              {Array.isArray(inv.items) && inv.items.length > 0 && (
                <div className="overflow-x-auto bg-white rounded-lg border border-emerald-100">
                  <table className="w-full text-left text-[10px]">
                    <thead className="bg-emerald-50 text-emerald-900">
                      <tr>
                        <th className="py-1.5 px-2">Item</th>
                        <th className="py-1.5 px-2">HSN</th>
                        <th className="py-1.5 px-2 text-right">Taxable</th>
                        <th className="py-1.5 px-2 text-right">GST %</th>
                        <th className="py-1.5 px-2 text-right">Total</th>
                      </tr>
                    </thead>
                    <tbody className="divide-y divide-emerald-50">
                      {inv.items.map((it: any, i: number) => (
                        <tr key={i}>
                          <td className="py-1.5 px-2 font-medium">{it.name} × {it.quantity}</td>
                          <td className="py-1.5 px-2 font-mono">{it.hsnCode || '—'}</td>
                          <td className="py-1.5 px-2 text-right">{formatInr(it.taxableValue)}</td>
                          <td className="py-1.5 px-2 text-right">{it.gstRate}%</td>
                          <td className="py-1.5 px-2 text-right font-semibold">{formatInr(it.lineTotal)}</td>
                        </tr>
                      ))}
                    </tbody>
                  </table>
                </div>
              )}

              <div className="grid grid-cols-2 sm:grid-cols-4 gap-2 text-[11px] bg-white p-2.5 rounded-lg border border-emerald-100">
                <div>
                  <span className="text-[#78716C] block text-[10px]">Taxable Value</span>
                  <span className="font-semibold">{formatInr(inv.taxableAmount)}</span>
                </div>
                {Number(inv.igstAmount || 0) > 0 ? (
                  <div>
                    <span className="text-[#78716C] block text-[10px]">IGST</span>
                    <span className="font-semibold">{formatInr(inv.igstAmount)}</span>
                  </div>
                ) : (
                  <div>
                    <span className="text-[#78716C] block text-[10px]">CGST + SGST</span>
                    <span className="font-semibold">
                      {formatInr(inv.cgstAmount)} + {formatInr(inv.sgstAmount)}
                    </span>
                  </div>
                )}
                <div>
                  <span className="text-[#78716C] block text-[10px]">Invoice Total</span>
                  <span className="font-bold text-emerald-900">{formatInr(inv.totalAmount)}</span>
                </div>
              </div>
            </div>
          ) : (
            <div className="p-3 rounded-xl border border-[#E7E5E4] bg-[#FAF9F7] text-[#78716C]">
              GST Tax Invoice has not been generated yet. It is generated automatically once the order is picked up / delivered in accordance with seller tax rules.
            </div>
          )}
        </section>
      </div>
    </Drawer>
  );
};
