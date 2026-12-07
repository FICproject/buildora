import React, { useEffect, useState } from 'react';
import { useNavigate } from 'react-router-dom';
import {
  AlertCircle,
  Bell,
  Boxes,
  Check,
  CheckCheck,
  IndianRupee,
  Info,
  RefreshCw,
  ShoppingCart,
  Trash2,
} from 'lucide-react';
import { VendorNotification } from '@buildora/types';
import { useVendorNotificationStore } from '../../store/useVendorNotificationStore';
import { useVendorAuthStore } from '../../store/useVendorAuthStore';
import { toast } from '../../store/useToastStore';
import { navigateFromVendorNotification } from '../../utils/notificationNavigation';
import {
  Badge,
  Button,
  Card,
  ConfirmDialog,
  EmptyState,
  PageHeader,
} from '../../components/common';

const CATEGORY_TABS = [
  { id: 'ALL', label: 'All Alerts' },
  { id: 'ORDER', label: 'Orders' },
  { id: 'STOCK', label: 'Stock Alerts' },
  { id: 'SETTLEMENT', label: 'Settlements' },
] as const;

const READ_STATUS_FILTERS: Array<{ id: 'ALL' | 'UNREAD' | 'READ'; label: string }> = [
  { id: 'ALL', label: 'All' },
  { id: 'UNREAD', label: 'Unread' },
  { id: 'READ', label: 'Read' },
];

type ConfirmMode =
  | { kind: 'SINGLE'; item: VendorNotification }
  | { kind: 'CLEAR_READ' }
  | { kind: 'CLEAR_ALL' }
  | null;

function formatNotificationTime(iso?: string): string {
  if (!iso) return '—';
  const d = new Date(iso);
  if (Number.isNaN(d.getTime())) return '—';
  const now = new Date();
  const sameDay =
    d.getFullYear() === now.getFullYear() &&
    d.getMonth() === now.getMonth() &&
    d.getDate() === now.getDate();
  if (sameDay) {
    return d.toLocaleTimeString('en-IN', { hour: '2-digit', minute: '2-digit' });
  }
  return d.toLocaleDateString('en-IN', {
    day: '2-digit',
    month: 'short',
    hour: '2-digit',
    minute: '2-digit',
  });
}

export const VendorNotificationsPage: React.FC = () => {
  const navigate = useNavigate();
  const vendorStatus = useVendorAuthStore((s) => s.vendor?.status);
  const {
    notifications,
    unreadCount,
    readCount,
    totalCount,
    isLoading,
    error,
    busyAction,
    fetchNotifications,
    markAsRead,
    markAllAsRead,
    clearNotification,
    clearReadNotifications,
    clearAllNotifications,
  } = useVendorNotificationStore();

  const [filterType, setFilterType] = useState<string>('ALL');
  const [readStatus, setReadStatus] = useState<'ALL' | 'UNREAD' | 'READ'>('ALL');
  const [confirmState, setConfirmState] = useState<ConfirmMode>(null);

  useEffect(() => {
    void fetchNotifications({ type: filterType, readStatus });
  }, [fetchNotifications, filterType, readStatus]);

  const getIcon = (type: string) => {
    switch (String(type || '').toUpperCase()) {
      case 'ORDER':
      case 'ORDERS':
      case 'RETURN':
        return <ShoppingCart className="w-4 h-4 text-[#943D24]" />;
      case 'STOCK':
      case 'INVENTORY':
      case 'LOW_STOCK':
        return <Boxes className="w-4 h-4 text-[#D99B16]" />;
      case 'SETTLEMENT':
      case 'SETTLEMENTS':
      case 'PAYMENT':
      case 'PAYOUT':
      case 'FINANCE':
        return <IndianRupee className="w-4 h-4 text-[#15966B]" />;
      default:
        return <Info className="w-4 h-4 text-[#78716C]" />;
    }
  };

  const handleMarkSingleRead = async (
    e: React.MouseEvent,
    item: VendorNotification
  ) => {
    e.stopPropagation();
    try {
      await markAsRead(item.id);
      toast.success('Notification marked as read.');
    } catch (err: any) {
      toast.error(err?.message || 'Unable to mark notification as read.');
    }
  };

  const handleMarkAllRead = async () => {
    try {
      const updated = await markAllAsRead();
      toast.success(
        updated > 0
          ? `Marked ${updated} notification(s) as read.`
          : 'All notifications are now marked as read.'
      );
    } catch (err: any) {
      toast.error(err?.message || 'Unable to mark all notifications as read.');
    }
  };

  const handleConfirmClear = async () => {
    if (!confirmState) return;
    try {
      if (confirmState.kind === 'SINGLE') {
        await clearNotification(confirmState.item.id);
        toast.success('Notification cleared from your active list.');
      } else if (confirmState.kind === 'CLEAR_READ') {
        const count = await clearReadNotifications();
        toast.success(
          count > 0
            ? `Cleared ${count} read notification(s). Unread alerts remain active.`
            : 'No read notifications to clear.'
        );
      } else if (confirmState.kind === 'CLEAR_ALL') {
        const count = await clearAllNotifications();
        toast.success(
          count > 0
            ? `Cleared ${count} notification(s) from your active list.`
            : 'All notifications cleared.'
        );
      }
      setConfirmState(null);
    } catch (err: any) {
      toast.error(err?.message || 'Unable to clear notifications.');
    }
  };

  const handleRowClick = async (item: VendorNotification) => {
    await navigateFromVendorNotification({
      item,
      navigate,
      markAsRead,
      vendorStatus,
      onError: (msg) => toast.error(msg),
    });
  };

  const isFiltering = filterType !== 'ALL' || readStatus !== 'ALL';

  const confirmDialogConfig = (() => {
    if (!confirmState) return null;
    if (confirmState.kind === 'SINGLE') {
      const isUnread = !(confirmState.item.isRead ?? confirmState.item.read);
      return {
        title: 'Clear Notification',
        message: isUnread
          ? `"${confirmState.item.title}" is still unread. Clearing it will archive it and remove it from your active notifications.`
          : `Clear "${confirmState.item.title}" from your active notification list? Historical notification records are safely archived.`,
        confirmLabel: 'Clear Notification',
        variant: 'danger' as const,
      };
    }
    if (confirmState.kind === 'CLEAR_READ') {
      return {
        title: 'Clear Read Notifications',
        message: `Clear ${readCount} already-read notification(s)? Unread notifications will NOT be cleared and will remain in your inbox.`,
        confirmLabel: 'Clear Read Notifications',
        variant: 'primary' as const,
      };
    }
    return {
      title: 'Clear All Notifications',
      message: `Warning: This will clear and hide all ${totalCount} active notification(s), including unread alerts, from your active notification list. Archived records are preserved for audit purposes.`,
      confirmLabel: 'Clear All Notifications',
      variant: 'danger' as const,
    };
  })();

  return (
    <div className="space-y-5 pb-8">
      <PageHeader
        title="Notifications"
        description="Order alerts, low-stock warnings, and settlement updates."
        actions={
          <div className="flex flex-wrap items-center gap-2">
            <Button
              variant="secondary"
              size="sm"
              data-testid="mark-all-read-btn"
              disabled={unreadCount === 0 || Boolean(busyAction)}
              isLoading={busyAction === 'mark-all'}
              onClick={() => void handleMarkAllRead()}
              leftIcon={<CheckCheck className="w-3.5 h-3.5" />}
            >
              Mark All as Read {unreadCount > 0 ? `(${unreadCount})` : ''}
            </Button>

            <Button
              variant="outline"
              size="sm"
              data-testid="clear-read-btn"
              disabled={readCount === 0 || Boolean(busyAction)}
              isLoading={busyAction === 'clear-read'}
              onClick={() => setConfirmState({ kind: 'CLEAR_READ' })}
              leftIcon={<Trash2 className="w-3.5 h-3.5" />}
            >
              Clear Read Notifications
            </Button>

            {totalCount > 0 && (
              <Button
                variant="danger"
                size="sm"
                data-testid="clear-all-btn"
                disabled={Boolean(busyAction)}
                isLoading={busyAction === 'clear-all'}
                onClick={() => setConfirmState({ kind: 'CLEAR_ALL' })}
                leftIcon={<Trash2 className="w-3.5 h-3.5" />}
              >
                Clear All Notifications
              </Button>
            )}
          </div>
        }
      />

      {/* Category & Read Status Filter Toolbar */}
      <div className="flex flex-col md:flex-row md:items-center justify-between gap-3">
        <div className="flex flex-wrap gap-2">
          {CATEGORY_TABS.map((t) => (
            <button
              key={t.id}
              type="button"
              data-testid={`notif-category-tab-${t.id}`}
              aria-pressed={filterType === t.id}
              onClick={() => setFilterType(t.id)}
              className={`px-3.5 py-1.5 text-xs font-medium rounded-lg transition-colors cursor-pointer ${
                filterType === t.id
                  ? 'bg-[#943D24] text-white shadow-sm'
                  : 'bg-white border border-[#E7E5E4] text-[#78716C] hover:text-[#292524]'
              }`}
            >
              {t.label}
            </button>
          ))}
        </div>

        <div className="flex flex-wrap items-center gap-1.5 bg-white border border-[#E7E5E4] rounded-lg p-1 self-start md:self-auto">
          {READ_STATUS_FILTERS.map((st) => (
            <button
              key={st.id}
              type="button"
              data-testid={`notif-status-filter-${st.id}`}
              aria-pressed={readStatus === st.id}
              onClick={() => setReadStatus(st.id)}
              className={`px-3 py-1 text-xs font-semibold rounded-md transition-colors cursor-pointer ${
                readStatus === st.id
                  ? 'bg-[#292524] text-white'
                  : 'text-[#78716C] hover:text-[#292524]'
              }`}
            >
              {st.label}
              {st.id === 'UNREAD' && unreadCount > 0 ? ` (${unreadCount})` : ''}
              {st.id === 'READ' && readCount > 0 ? ` (${readCount})` : ''}
            </button>
          ))}
        </div>
      </div>

      {/* Main Notification List */}
      <Card>
        {isLoading && notifications.length === 0 ? (
          <div data-testid="notifications-loading" className="divide-y divide-[#E7E5E4]">
            {[1, 2, 3].map((row) => (
              <div key={row} className="p-4 flex items-start gap-3.5 animate-pulse">
                <div className="w-9 h-9 rounded-lg bg-[#E7E5E4]/60 shrink-0" />
                <div className="flex-1 space-y-2">
                  <div className="h-3.5 w-1/3 bg-[#E7E5E4]/60 rounded" />
                  <div className="h-3 w-2/3 bg-[#E7E5E4]/60 rounded" />
                </div>
              </div>
            ))}
          </div>
        ) : error && notifications.length === 0 ? (
          <div data-testid="notifications-error" className="p-8 text-center space-y-3">
            <div className="inline-flex items-center gap-2 text-sm font-semibold text-[#DC4545]">
              <AlertCircle className="w-4 h-4" />
              <span>{error}</span>
            </div>
            <div>
              <Button
                size="sm"
                variant="outline"
                onClick={() => void fetchNotifications({ type: filterType, readStatus })}
                leftIcon={<RefreshCw className="w-3.5 h-3.5" />}
              >
                Retry
              </Button>
            </div>
          </div>
        ) : notifications.length === 0 ? (
          <EmptyState
            icon={<Bell className="w-5 h-5" />}
            title={
              readStatus === 'UNREAD'
                ? 'No unread notifications'
                : readStatus === 'READ'
                  ? 'No read notifications'
                  : 'No notifications'
            }
            description={
              isFiltering
                ? 'No notifications match your selected category and status filters.'
                : 'You are all caught up. New order, stock, and settlement updates will appear here.'
            }
            action={
              isFiltering ? (
                <Button
                  size="sm"
                  variant="outline"
                  onClick={() => {
                    setFilterType('ALL');
                    setReadStatus('ALL');
                  }}
                >
                  Reset Filters
                </Button>
              ) : undefined
            }
          />
        ) : (
          <div data-testid="notifications-list" className="divide-y divide-[#E7E5E4]">
            {notifications.map((item) => {
              const isRead = Boolean(item.isRead ?? item.read);
              const isItemBusy = busyAction === item.id;

              return (
                <div
                  key={item.id}
                  data-testid={`notification-row-${item.id}`}
                  onClick={() => void handleRowClick(item)}
                  className={`p-4 flex flex-col sm:flex-row sm:items-center gap-3.5 transition-colors cursor-pointer ${
                    !isRead
                      ? 'bg-[#FBF3F0]/70 hover:bg-[#FBF3F0] border-l-4 border-l-[#943D24]'
                      : 'bg-white hover:bg-[#F8F7F5]'
                  }`}
                >
                  <div className="flex items-start gap-3.5 flex-1 min-w-0">
                    <div className="w-9 h-9 rounded-lg bg-white border border-[#E7E5E4] flex items-center justify-center shrink-0">
                      {getIcon(item.type)}
                    </div>

                    <div className="flex-1 min-w-0">
                      <div className="flex flex-wrap items-center gap-2">
                        {!isRead && (
                          <span
                            className="w-2 h-2 rounded-full bg-[#943D24] shrink-0"
                            aria-label="Unread indicator"
                          />
                        )}
                        <h4
                          className={`text-xs sm:text-sm truncate ${
                            !isRead ? 'font-bold text-[#292524]' : 'font-medium text-[#57534E]'
                          }`}
                        >
                          {item.title}
                        </h4>
                        {!isRead ? (
                          <Badge variant="accent" size="sm">
                            Unread
                          </Badge>
                        ) : (
                          <span className="text-[10px] font-medium text-[#78716C] bg-[#F8F7F5] px-1.5 py-0.5 rounded border border-[#E7E5E4]">
                            Read
                          </span>
                        )}
                      </div>
                      <p className="text-xs text-[#78716C] mt-1 leading-relaxed break-words">
                        {item.message}
                      </p>
                    </div>
                  </div>

                  {/* Timestamp & Per-Notification Actions */}
                  <div className="flex flex-wrap sm:flex-nowrap items-center justify-between sm:justify-end gap-2 sm:gap-2.5 shrink-0 pl-12 sm:pl-0">
                    <span className="text-[11px] text-[#78716C] whitespace-nowrap">
                      {formatNotificationTime(item.createdAt)}
                    </span>

                    <div className="flex items-center gap-1.5">
                      {!isRead && (
                        <button
                          type="button"
                          data-testid={`mark-read-${item.id}`}
                          disabled={isItemBusy || Boolean(busyAction)}
                          onClick={(e) => void handleMarkSingleRead(e, item)}
                          className="px-2.5 py-1.5 rounded-lg text-[11px] font-semibold bg-white border border-[#E7E5E4] text-[#292524] hover:border-[#943D24]/40 hover:text-[#943D24] inline-flex items-center gap-1 cursor-pointer disabled:opacity-50 transition-colors whitespace-nowrap"
                        >
                          <Check className="w-3 h-3" />
                          <span>Mark as Read</span>
                        </button>
                      )}

                      <button
                        type="button"
                        data-testid={`clear-notification-${item.id}`}
                        disabled={isItemBusy || Boolean(busyAction)}
                        onClick={(e) => {
                          e.stopPropagation();
                          setConfirmState({ kind: 'SINGLE', item });
                        }}
                        title="Clear notification"
                        aria-label={`Clear ${item.title}`}
                        className="px-2.5 py-1.5 rounded-lg text-[11px] font-semibold bg-white border border-[#E7E5E4] text-[#78716C] hover:text-[#DC4545] hover:border-[#DC4545]/40 hover:bg-[#DC4545]/5 inline-flex items-center gap-1 cursor-pointer disabled:opacity-50 transition-colors whitespace-nowrap"
                      >
                        <Trash2 className="w-3 h-3" />
                        <span>Clear</span>
                      </button>
                    </div>
                  </div>
                </div>
              );
            })}
          </div>
        )}
      </Card>

      {confirmDialogConfig && (
        <ConfirmDialog
          isOpen={Boolean(confirmState)}
          onClose={() => setConfirmState(null)}
          onConfirm={() => void handleConfirmClear()}
          title={confirmDialogConfig.title}
          message={confirmDialogConfig.message}
          confirmLabel={confirmDialogConfig.confirmLabel}
          variant={confirmDialogConfig.variant}
          isLoading={Boolean(busyAction)}
        />
      )}
    </div>
  );
};

export default VendorNotificationsPage;
