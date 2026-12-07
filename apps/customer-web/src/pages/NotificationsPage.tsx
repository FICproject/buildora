import React, { useEffect } from 'react';
import { useNavigate } from 'react-router-dom';
import { Bell, Check, Zap, Truck, Tag, Info, ChevronRight } from 'lucide-react';
import { useNotificationStore } from '../store/useNotificationStore';
import { useAuthStore } from '../store/useAuthStore';

const TYPE_ICONS = {
  DISPATCH: Truck,
  WALLET: Zap,
  OFFER: Tag,
  ANNOUNCEMENT: Info
};

const TYPE_COLORS = {
  DISPATCH: 'bg-amber-500 text-white',
  WALLET: 'bg-emerald-600 text-white',
  OFFER: 'bg-brand-blue-900 text-white',
  ANNOUNCEMENT: 'bg-purple-600 text-white'
};

export const NotificationsPage: React.FC = () => {
  const navigate = useNavigate();
  const { isAuthenticated } = useAuthStore();
  const {
    getVisibleNotifications,
    unreadCount,
    syncNotifications,
    markAsRead,
    markAllAsRead,
    clearAll
  } = useNotificationStore();

  useEffect(() => {
    if (isAuthenticated) {
      void syncNotifications();
    }
  }, [isAuthenticated, syncNotifications]);

  const notifications = getVisibleNotifications(isAuthenticated);
  const unread = unreadCount(isAuthenticated);

  return (
    <div className="bg-white rounded-2xl border border-slate-200/80 shadow-card p-6 sm:p-8 space-y-6">
      <div className="flex flex-wrap items-center justify-between gap-2 pb-4 border-b border-slate-100">
        <div className="min-w-0">
          <div className="flex flex-wrap items-center gap-2.5">
            <h2 className="text-xl font-black text-slate-900">Notifications &amp; Site Alerts</h2>
            {unread > 0 ? (
              <span
                data-testid="notifications-unread-badge"
                className="inline-flex items-center gap-1.5 px-2.5 py-0.5 rounded-full text-xs font-bold bg-brand-orange-100 text-brand-orange-900 border border-brand-orange-200"
              >
                <span className="w-2 h-2 rounded-full bg-brand-orange-500" aria-hidden="true" />
                {unread} Unread
              </span>
            ) : (
              <span className="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-semibold bg-slate-100 text-slate-600 border border-slate-200">
                All Read
              </span>
            )}
          </div>
          <p className="text-xs text-slate-500 mt-0.5">
            Real-time material dispatch alerts, warehouse updates, and wallet notifications.
          </p>
        </div>
        <div className="flex items-center gap-3 text-xs flex-shrink-0">
          {unread > 0 && (
            <>
              <button
                type="button"
                onClick={() => void markAllAsRead(isAuthenticated)}
                className="text-brand-blue-800 font-bold hover:underline cursor-pointer"
              >
                Mark all read
              </button>
              <span className="text-slate-300">|</span>
            </>
          )}
          <button
            type="button"
            onClick={() => void clearAll(isAuthenticated)}
            className="text-slate-400 font-semibold hover:text-red-600 cursor-pointer"
          >
            Clear all
          </button>
        </div>
      </div>

      {notifications.length === 0 ? (
        <div className="py-12 text-center text-xs text-slate-400 space-y-2">
          <Bell className="w-10 h-10 mx-auto text-slate-300" />
          <p>You have no notifications at the moment.</p>
        </div>
      ) : (
        <div className="space-y-2.5">
          {notifications.map((n) => {
            const Icon = TYPE_ICONS[n.type] || Info;
            const colorCls = TYPE_COLORS[n.type] || 'bg-slate-700 text-white';
            const isUnread = !n.read;

            return (
              <div
                key={n.id}
                role="button"
                tabIndex={0}
                data-notification-status={isUnread ? 'unread' : 'read'}
                onClick={() => {
                  void markAsRead(n.id, isAuthenticated);
                  if (n.link && n.link !== '/notifications' && n.link !== '/account/notifications') {
                    navigate(n.link);
                  }
                }}
                onKeyDown={(e) => {
                  if (e.key === 'Enter' || e.key === ' ') {
                    e.preventDefault();
                    void markAsRead(n.id, isAuthenticated);
                    if (n.link && n.link !== '/notifications' && n.link !== '/account/notifications') {
                      navigate(n.link);
                    }
                  }
                }}
                className={`p-3.5 rounded-xl flex items-start gap-3 transition-colors cursor-pointer border ${
                  isUnread
                    ? 'bg-blue-50/85 border-brand-blue-200 border-l-4 border-l-brand-orange-500 shadow-2xs hover:bg-blue-100/70'
                    : 'bg-white border-slate-200/80 hover:bg-slate-50/80'
                }`}
              >
                <div
                  className={`w-8 h-8 rounded-xl flex items-center justify-center flex-shrink-0 ${colorCls} ${
                    isUnread ? '' : 'opacity-75'
                  }`}
                >
                  <Icon className="w-4 h-4" />
                </div>
                <div className="flex-1 min-w-0 text-xs">
                  <div className="flex flex-wrap items-center justify-between gap-2">
                    <div className="flex items-center gap-2 min-w-0">
                      {isUnread && (
                        <span
                          className="w-2.5 h-2.5 rounded-full bg-brand-orange-500 flex-shrink-0"
                          aria-hidden="true"
                        />
                      )}
                      <h4
                        className={`truncate ${
                          isUnread ? 'font-bold text-slate-950' : 'font-medium text-slate-600'
                        }`}
                      >
                        {n.title}
                      </h4>
                      {isUnread ? (
                        <span className="inline-flex items-center px-2 py-0.5 rounded-full text-[10px] font-bold bg-brand-orange-100 text-brand-orange-900 border border-brand-orange-200 flex-shrink-0">
                          Unread
                        </span>
                      ) : (
                        <span className="inline-flex items-center px-2 py-0.5 rounded-full text-[10px] font-semibold bg-slate-100 text-slate-500 border border-slate-200 flex-shrink-0">
                          Read
                        </span>
                      )}
                    </div>
                    <div className="flex items-center gap-2 flex-shrink-0">
                      <span className="text-[11px] text-slate-500">{n.time}</span>
                      {isUnread && (
                        <button
                          type="button"
                          onClick={(e) => {
                            e.stopPropagation();
                            void markAsRead(n.id, isAuthenticated);
                          }}
                          className="inline-flex items-center gap-1 px-2 py-0.5 rounded-md border border-brand-blue-200 bg-white hover:bg-slate-50 text-[11px] font-semibold text-brand-blue-900 cursor-pointer"
                        >
                          <Check className="w-3 h-3" /> Mark as read
                        </button>
                      )}
                    </div>
                  </div>
                  <p
                    className={`mt-1 leading-relaxed ${
                      isUnread ? 'text-slate-700 font-medium' : 'text-slate-500'
                    }`}
                  >
                    {n.message}
                  </p>
                </div>
                {n.link && n.link !== '/notifications' && n.link !== '/account/notifications' && (
                  <ChevronRight className="w-4 h-4 text-slate-400 self-center flex-shrink-0" />
                )}
              </div>
            );
          })}
        </div>
      )}
    </div>
  );
};
