import React, { useEffect, useState } from 'react';
import { useNavigate } from 'react-router-dom';
import { UserCheck, Plus, BellRing, Settings, Shield } from 'lucide-react';
import { adminApi, formatDateTime } from '../services/adminApi';
import { useAdminAuthStore } from '../store/useAdminAuthStore';
import { navigateFromAdminNotification } from '../utils/notificationNavigation';
import {
  PageHeader,
  Card,
  Badge,
  Button,
  Modal,
  statusBadgeVariant,
  useToastStore,
} from '../components/ui';

export const TeamAccessPage: React.FC = () => {
  const pushToast = useToastStore((s) => s.push);
  const [team, setTeam] = useState<{ members: any[]; roles: string[]; permissionMatrix: any }>({
    members: [],
    roles: [],
    permissionMatrix: {},
  });
  const [auditLogs, setAuditLogs] = useState<any[]>([]);
  const [inviteOpen, setInviteOpen] = useState(false);
  const [form, setForm] = useState({
    name: '',
    email: '',
    phone: '+91 ',
    role: 'OPERATIONS_MANAGER',
    department: 'Operations',
  });

  const loadData = async () => {
    const [t, logs] = await Promise.all([adminApi.getTeam(), adminApi.getAuditLogs()]);
    setTeam(t || { members: [], roles: [], permissionMatrix: {} });
    setAuditLogs(logs || []);
  };

  useEffect(() => {
    loadData();
    const onRealtime = (evt: Event) => {
      const eventName = String((evt as CustomEvent)?.detail?.event || '');
      if (eventName.startsWith('support.') || eventName === 'notification.created') {
        void loadData();
      }
    };
    window.addEventListener('buildora:admin:realtime', onRealtime);
    return () => window.removeEventListener('buildora:admin:realtime', onRealtime);
  }, []);

  const handleInvite = async (e: React.FormEvent) => {
    e.preventDefault();
    try {
      await adminApi.inviteTeamMember(form);
      pushToast({ title: 'Team Member Added', message: `${form.email} assigned ${form.role}.` });
      setInviteOpen(false);
      setForm({ name: '', email: '', phone: '+91 ', role: 'OPERATIONS_MANAGER', department: 'Operations' });
      loadData();
    } catch (err: any) {
      pushToast({ title: 'Failed', message: err.message, variant: 'error' });
    }
  };

  return (
    <div className="space-y-5">
      <PageHeader
        title="Employees, Roles & Audit Logs"
        description="Manage company admin staff, enforce granular RBAC permissions & inspect immutable security logs."
        actions={
          <Button size="sm" variant="accent" onClick={() => setInviteOpen(true)}>
            <Plus className="w-4 h-4" /> Invite Admin User
          </Button>
        }
      />

      <Card noPadding title="Company Admin Team Members">
        <div className="overflow-x-auto">
          <table className="w-full text-left border-collapse">
            <thead>
              <tr className="bg-[#F2F0E8] border-b border-[#E8E5D9] text-[11px] font-semibold text-[#25251F] uppercase">
                <th className="py-3 px-4">Employee</th>
                <th className="py-3 px-3">Department</th>
                <th className="py-3 px-3">Role</th>
                <th className="py-3 px-3">Status</th>
                <th className="py-3 px-4 text-right">Manage</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-[#E8E5D9] text-xs bg-white">
              {team.members.map((m) => (
                <tr key={m.id} className="hover:bg-[#FEFCE8] transition-colors">
                  <td className="py-3 px-4">
                    <p className="font-semibold text-[#25251F]">{m.name}</p>
                    <p className="text-[#6F6E65]">{m.email}</p>
                  </td>
                  <td className="py-3 px-3 text-[#6F6E65]">{m.department}</td>
                  <td className="py-3 px-3">
                    <select
                      disabled={m.role === 'COMPANY_OWNER'}
                      value={m.role}
                      onChange={async (e) => {
                        await adminApi.updateTeamMember(m.id, { role: e.target.value });
                        pushToast({ title: 'Role Updated' });
                        loadData();
                      }}
                      className="px-2 py-1 border border-[#E8E5D9] rounded-lg bg-white text-xs text-[#25251F]"
                    >
                      {team.roles.map((r) => (
                        <option key={r} value={r}>
                          {r.replace(/_/g, ' ')}
                        </option>
                      ))}
                    </select>
                  </td>
                  <td className="py-3 px-3">
                    <Badge variant={statusBadgeVariant(m.status)}>{m.status}</Badge>
                  </td>
                  <td className="py-3 px-4 text-right">
                    {m.role !== 'COMPANY_OWNER' && (
                      <Button
                        size="sm"
                        variant="outline"
                        onClick={async () => {
                          const next = m.status === 'ACTIVE' ? 'SUSPENDED' : 'ACTIVE';
                          await adminApi.updateTeamMember(m.id, { status: next });
                          pushToast({ title: `Account ${next}` });
                          loadData();
                        }}
                      >
                        {m.status === 'ACTIVE' ? 'Suspend' : 'Activate'}
                      </Button>
                    )}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </Card>

      <div className="grid grid-cols-1 lg:grid-cols-2 gap-5">
        <Card title="RBAC Permission Matrix">
          <div className="space-y-2.5 text-xs">
            {team.roles.map((role) => (
              <div key={role} className="p-2.5 bg-[#F9F8F4] rounded-lg border border-[#E8E5D9]">
                <p className="font-semibold text-[#315E9B]">{role.replace(/_/g, ' ')}</p>
                <p className="text-[#6F6E65] mt-0.5">
                  {(team.permissionMatrix?.[role] || []).join(', ')}
                </p>
              </div>
            ))}
          </div>
        </Card>

        <Card title="Security & Activity Audit Logs">
          <div className="divide-y divide-[#E8E5D9] max-h-96 overflow-y-auto text-xs">
            {auditLogs.slice(0, 25).map((l) => (
              <div key={l.id} className="py-2.5">
                <div className="flex flex-wrap justify-between gap-1">
                  <span className="font-semibold text-[#25251F]">{l.action}</span>
                  <span className="text-[#6F6E65]">{formatDateTime(l.createdAt)}</span>
                </div>
                <p className="text-[#6F6E65] mt-0.5">{l.details}</p>
                <p className="text-[11px] text-[#25251F] font-medium">
                  {l.actorName} ({l.actorRole})
                </p>
              </div>
            ))}
          </div>
        </Card>
      </div>

      <Modal open={inviteOpen} onClose={() => setInviteOpen(false)} title="Invite Company Admin">
        <form onSubmit={handleInvite} className="space-y-3 text-xs">
          <input
            required
            placeholder="Full Name"
            value={form.name}
            onChange={(e) => setForm({ ...form, name: e.target.value })}
            className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
          />
          <input
            required
            type="email"
            placeholder="Work Email"
            value={form.email}
            onChange={(e) => setForm({ ...form, email: e.target.value })}
            className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
          />
          <select
            value={form.role}
            onChange={(e) => setForm({ ...form, role: e.target.value })}
            className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
          >
            {team.roles.map((r) => (
              <option key={r} value={r}>
                {r.replace(/_/g, ' ')}
              </option>
            ))}
          </select>
          <div className="flex justify-end gap-2 pt-2">
            <Button type="button" variant="outline" onClick={() => setInviteOpen(false)}>
              Cancel
            </Button>
            <Button type="submit">Create & Send Invite</Button>
          </div>
        </form>
      </Modal>
    </div>
  );
};

export const SupportNotificationsPage: React.FC = () => {
  const pushToast = useToastStore((s) => s.push);
  const navigate = useNavigate();
  const hasPermission = useAdminAuthStore((s) => s.hasPermission);
  const [data, setData] = useState<any>({ alerts: [], tickets: [], templates: [] });
  const [markingAllRead, setMarkingAllRead] = useState(false);
  const [markingAlertIds, setMarkingAlertIds] = useState<Record<string, boolean>>({});
  const [tplModal, setTplModal] = useState(false);
  const [editingTplId, setEditingTplId] = useState<string | null>(null);
  const [tplForm, setTplForm] = useState({
    name: '',
    channel: 'EMAIL',
    eventKey: 'ORDER_DISPATCHED',
    subject: '',
    body: '',
    isActive: true,
  });

  const syncHeaderUnreadCount = (alertsList: any[], explicitUnread?: number) => {
    const unread =
      typeof explicitUnread === 'number'
        ? explicitUnread
        : (alertsList || []).filter((a: any) => !a.isRead).length;
    window.dispatchEvent(
      new CustomEvent('buildora:admin:alerts-updated', { detail: { unreadCount: unread } })
    );
  };

  const loadData = async () => {
    const res = await adminApi.getSupportNotifications();
    const next = res || { alerts: [], tickets: [], templates: [] };
    setData(next);
    syncHeaderUnreadCount(next.alerts || [], res?.unreadCount);
  };

  const applyAlertReadLocally = (alertId: string, res?: any) => {
    const backendAlert = res?.alert || res;
    const resolvedIsRead = Boolean(backendAlert?.isRead ?? true);
    const resolvedReadAt = backendAlert?.readAt || new Date().toISOString();
    setData((prev: any) => {
      const updatedAlerts = (prev?.alerts || []).map((x: any) =>
        x.id === alertId
          ? {
              ...x,
              ...(backendAlert && backendAlert.id === alertId ? backendAlert : {}),
              isRead: resolvedIsRead,
              readAt: x.readAt || resolvedReadAt,
            }
          : x
      );
      syncHeaderUnreadCount(
        updatedAlerts,
        typeof res?.unreadCount === 'number' ? res.unreadCount : undefined
      );
      return { ...prev, alerts: updatedAlerts };
    });
  };

  useEffect(() => {
    void loadData();
    const onRealtime = (evt: Event) => {
      const eventName = String((evt as CustomEvent)?.detail?.event || '');
      if (
        eventName.startsWith('support.') ||
        eventName === 'notification.created' ||
        eventName === 'notification.updated'
      ) {
        void loadData();
      }
    };
    const onAlertsUpdated = () => {
      void loadData();
    };
    window.addEventListener('buildora:admin:realtime', onRealtime);
    window.addEventListener('buildora:admin:alerts-updated', onAlertsUpdated);
    return () => {
      window.removeEventListener('buildora:admin:realtime', onRealtime);
      window.removeEventListener('buildora:admin:alerts-updated', onAlertsUpdated);
    };
  }, []);

  return (
    <div className="space-y-5">
      <PageHeader
        title="Notifications, Support & Templates"
        description="Respond to customer/vendor tickets, review system alerts & customize automated messaging."
        actions={
          <div className="flex flex-wrap gap-2">
            <Button
              size="sm"
              variant="primary"
              onClick={() => navigate('/support/tickets')}
            >
              Open Ticket Workspace
            </Button>
            <Button
              size="sm"
              variant="outline"
              disabled={markingAllRead || (data.alerts || []).every((a: any) => Boolean(a.isRead))}
              onClick={async () => {
                if (markingAllRead) return;
                setMarkingAllRead(true);
                try {
                  const res: any = await adminApi.markAllAlertsRead();
                  const readAtFallback = new Date().toISOString();
                  setData((prev: any) => {
                    const updatedAlerts = (prev?.alerts || []).map((a: any) => ({
                      ...a,
                      isRead: true,
                      readAt: a.readAt || readAtFallback,
                    }));
                    syncHeaderUnreadCount(
                      updatedAlerts,
                      typeof res?.unreadCount === 'number' ? res.unreadCount : 0
                    );
                    return { ...prev, alerts: updatedAlerts };
                  });
                  pushToast({ title: 'All Alerts Marked Read' });
                  await loadData();
                } catch (err: any) {
                  pushToast({
                    title: 'Failed to mark alerts as read',
                    message: err?.message || 'Please try again.',
                    variant: 'error',
                  });
                } finally {
                  setMarkingAllRead(false);
                }
              }}
            >
              {markingAllRead ? 'Marking Read...' : 'Mark All Read'}
            </Button>
            <Button
              size="sm"
              variant="accent"
              onClick={() => {
                setEditingTplId(null);
                setTplForm({ name: '', channel: 'EMAIL', eventKey: 'ORDER_DISPATCHED', subject: '', body: '', isActive: true });
                setTplModal(true);
              }}
            >
              <Plus className="w-4 h-4" /> New Template
            </Button>
          </div>
        }
      />

      <div className="grid grid-cols-1 lg:grid-cols-2 gap-5">
        <Card title="System Alerts & Escalations">
          <div className="space-y-2.5 text-xs">
            {(data.alerts || []).map((a: any) => (
              <div
                key={a.id}
                role="button"
                tabIndex={0}
                onClick={() => {
                  void navigateFromAdminNotification({
                    alert: a,
                    navigate,
                    hasPermission,
                    onMarkedRead: (id, res) => {
                      applyAlertReadLocally(id, res);
                    },
                    onError: (title, message) => pushToast({ title, message, variant: 'error' }),
                  });
                }}
                onKeyDown={(e) => {
                  if (e.key === 'Enter' || e.key === ' ') {
                    e.preventDefault();
                    (e.currentTarget as HTMLDivElement).click();
                  }
                }}
                className={`w-full text-left p-3 rounded-lg border transition-colors cursor-pointer hover:border-[#EFD30B] ${
                  a.isRead ? 'bg-white border-[#E8E5D9]' : 'bg-[#F2F0E8] border-[#EFD30B]'
                }`}
              >
                <div className="flex flex-wrap items-center justify-between gap-2">
                  <span className="font-semibold text-[#25251F]">{a.title}</span>
                  <div className="flex items-center gap-1.5 shrink-0">
                    <Badge variant={a.severity === 'WARNING' ? 'warning' : 'info'}>{a.type}</Badge>
                    {!a.isRead ? (
                      <button
                        type="button"
                        disabled={Boolean(markingAlertIds[a.id])}
                        onClick={async (e) => {
                          e.stopPropagation();
                          if (markingAlertIds[a.id]) return;
                          setMarkingAlertIds((prev) => ({ ...prev, [a.id]: true }));
                          try {
                            const res: any = await adminApi.markAlertRead(a.id);
                            applyAlertReadLocally(a.id, res);
                            pushToast({ title: 'Alert marked as read' });
                          } catch (err: any) {
                            pushToast({
                              title: 'Failed to mark alert as read',
                              message: err?.message || 'Please try again.',
                              variant: 'error',
                            });
                          } finally {
                            setMarkingAlertIds((prev) => ({ ...prev, [a.id]: false }));
                          }
                        }}
                        className="px-2 py-0.5 rounded border border-[#E8E5D9] bg-white hover:bg-[#FAF9F5] text-[11px] font-medium text-[#25251F] cursor-pointer disabled:opacity-60"
                      >
                        {markingAlertIds[a.id] ? 'Saving...' : 'Mark as Read'}
                      </button>
                    ) : (
                      <Badge variant="default">Read</Badge>
                    )}
                  </div>
                </div>
                <p className="text-[#6F6E65] mt-1">{a.message}</p>
              </div>
            ))}
          </div>
        </Card>

        <Card title="Customer & Vendor Support Tickets">
          <div className="divide-y divide-[#E8E5D9] text-xs">
            {(data.tickets || []).map((t: any) => (
              <div key={t.id} className="py-3 flex flex-wrap justify-between items-center gap-2">
                <div className="min-w-0 flex-1">
                  <p className="font-semibold text-[#25251F] break-words">
                    {t.ticketNumber ? `${t.ticketNumber} • ` : ''}{t.subject || t.ticketNumber}
                  </p>
                  <p className="text-[#6F6E65]">
                    {t.sourceType || t.source || 'CUSTOMER'} • {t.customerName || t.vendorName || 'Requester'} • Priority: {t.priority}
                  </p>
                </div>
                <div className="flex flex-wrap items-center gap-2 shrink-0">
                  <Badge variant={statusBadgeVariant(t.status)}>{t.status}</Badge>
                  <Button
                    size="sm"
                    variant="outline"
                    onClick={() => navigate(`/support/tickets/${encodeURIComponent(t.id)}`)}
                  >
                    Manage
                  </Button>
                  {t.status !== 'RESOLVED' && t.status !== 'CLOSED' && (
                    <Button
                      size="sm"
                      variant="success"
                      onClick={async () => {
                        await adminApi.updateTicket(t.id, 'RESOLVED', 'Resolved by Company Admin');
                        pushToast({ title: 'Ticket Resolved' });
                        loadData();
                      }}
                    >
                      Resolve
                    </Button>
                  )}
                </div>
              </div>
            ))}
          </div>
        </Card>
      </div>

      <Card title="Email & SMS Notification Templates">
        <div className="grid grid-cols-1 md:grid-cols-3 gap-4 text-xs">
          {(data.templates || []).map((tpl: any) => (
            <div key={tpl.id} className="p-3.5 border border-[#E8E5D9] bg-[#F9F8F4] rounded-lg space-y-1.5 flex flex-col justify-between">
              <div>
                <div className="flex flex-wrap justify-between items-center gap-1.5">
                  <span className="font-semibold text-[#25251F] min-w-0 break-words">{tpl.name}</span>
                  <Badge variant="info">{tpl.channel}</Badge>
                </div>
                <p className="font-medium text-[#25251F] mt-1">{tpl.subject}</p>
                <p className="text-[#6F6E65] mt-0.5">{tpl.body}</p>
              </div>
              <div className="flex justify-between items-center pt-2 border-t border-[#E8E5D9]">
                <Badge variant={tpl.isActive !== false ? 'success' : 'error'}>
                  {tpl.isActive !== false ? 'Active' : 'Paused'}
                </Badge>
                <Button
                  size="sm"
                  variant="outline"
                  onClick={() => {
                    setEditingTplId(tpl.id);
                    setTplForm({
                      name: tpl.name || '',
                      channel: tpl.channel || 'EMAIL',
                      eventKey: tpl.eventKey || 'CUSTOM_EVENT',
                      subject: tpl.subject || '',
                      body: tpl.body || '',
                      isActive: tpl.isActive !== false,
                    });
                    setTplModal(true);
                  }}
                >
                  Edit
                </Button>
              </div>
            </div>
          ))}
        </div>
      </Card>

      <Modal
        open={tplModal}
        onClose={() => {
          setTplModal(false);
          setEditingTplId(null);
        }}
        title={editingTplId ? 'Edit Notification Template' : 'Create Notification Template'}
      >
        <form
          onSubmit={async (e) => {
            e.preventDefault();
            if (editingTplId) {
              await adminApi.updateTemplate(editingTplId, tplForm);
              pushToast({ title: 'Template Updated' });
            } else {
              await adminApi.createTemplate(tplForm);
              pushToast({ title: 'Template Created' });
            }
            setTplModal(false);
            setEditingTplId(null);
            loadData();
          }}
          className="space-y-3 text-xs"
        >
          <input
            required
            placeholder="Template Name"
            value={tplForm.name}
            onChange={(e) => setTplForm({ ...tplForm, name: e.target.value })}
            className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
          />
          <div className="grid grid-cols-1 sm:grid-cols-2 gap-2">
            <select
              value={tplForm.channel}
              onChange={(e) => setTplForm({ ...tplForm, channel: e.target.value })}
              className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
            >
              <option value="EMAIL">EMAIL</option>
              <option value="SMS">SMS</option>
              <option value="WHATSAPP">WHATSAPP</option>
            </select>
            <input
              required
              placeholder="Event Key"
              value={tplForm.eventKey}
              onChange={(e) => setTplForm({ ...tplForm, eventKey: e.target.value })}
              className="px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg font-mono"
            />
          </div>
          <input
            required
            placeholder="Subject / Header"
            value={tplForm.subject}
            onChange={(e) => setTplForm({ ...tplForm, subject: e.target.value })}
            className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
          />
          <textarea
            required
            rows={4}
            placeholder="Message body ({{variables}} supported)"
            value={tplForm.body}
            onChange={(e) => setTplForm({ ...tplForm, body: e.target.value })}
            className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
          />
          <label className="flex items-center gap-2">
            <input
              type="checkbox"
              checked={tplForm.isActive}
              onChange={(e) => setTplForm({ ...tplForm, isActive: e.target.checked })}
            />
            <span>Template Active</span>
          </label>
          <div className="flex justify-end gap-2 pt-2">
            <Button type="button" variant="outline" onClick={() => setTplModal(false)}>
              Cancel
            </Button>
            <Button type="submit">{editingTplId ? 'Save Changes' : 'Create Template'}</Button>
          </div>
        </form>
      </Modal>
    </div>
  );
};

const SUPPORT_PHONE_REGEX = /^[6-9][0-9]{9}$/;

function validateSupportPhone(value: unknown): string | null {
  const raw = String(value ?? '');
  if (!raw) {
    return 'Support phone is required and must be 10 digits starting with 6–9.';
  }
  if (/[^0-9]/.test(raw)) {
    return 'Support phone must contain digits only (no spaces, letters, or symbols).';
  }
  if (raw.length !== 10) {
    return `Support phone must be exactly 10 digits (currently ${raw.length}).`;
  }
  if (!SUPPORT_PHONE_REGEX.test(raw)) {
    return 'Support phone must start with a digit between 6 and 9.';
  }
  return null;
}

export const CompanySettingsPage: React.FC = () => {
  const pushToast = useToastStore((s) => s.push);
  const [settings, setSettings] = useState<any>(null);
  const [saving, setSaving] = useState(false);
  const [phoneTouched, setPhoneTouched] = useState(false);
  const [settingsTab, setSettingsTab] = useState<'COMPANY' | 'PAYMENTS_TAX' | 'DELIVERY' | 'VENDOR_SECURITY'>('COMPANY');

  useEffect(() => {
    adminApi.getSettings().then(setSettings);
  }, []);

  const phoneError = settings ? validateSupportPhone(settings.supportPhone) : null;

  const handleSave = async (e: React.FormEvent) => {
    e.preventDefault();
    setPhoneTouched(true);
    const currentPhoneErr = validateSupportPhone(settings?.supportPhone);
    if (currentPhoneErr) {
      setSettingsTab('COMPANY');
      pushToast({ title: 'Invalid Support Phone', message: currentPhoneErr, variant: 'error' });
      return;
    }
    setSaving(true);
    try {
      const updated = await adminApi.updateSettings(settings);
      setSettings(updated);
      pushToast({ title: 'Company Settings Saved', message: 'All payment, tax, delivery & approval policies synced across portals.' });
    } catch (err: any) {
      pushToast({ title: 'Save Failed', message: err.message, variant: 'error' });
    } finally {
      setSaving(false);
    }
  };

  if (!settings) return <div className="text-xs text-[#6F6E65] p-4">Loading company configuration...</div>;

  return (
    <form onSubmit={handleSave} className="space-y-5">
      <PageHeader
        title="Company Settings & Configuration"
        description="Configure legal registration, COD/commission/GST rules, delivery ETAs & fees, vendor approval requirements & security."
        actions={
          <Button type="submit" disabled={saving}>
            {saving ? 'Saving...' : 'Save Configuration'}
          </Button>
        }
      />

      <div className="flex flex-wrap gap-2 border-b border-[#E8E5D9] pb-2 text-xs">
        {[
          { id: 'COMPANY', label: 'Company & Bank Details' },
          { id: 'PAYMENTS_TAX', label: 'Payments, COD & Tax' },
          { id: 'DELIVERY', label: 'Delivery Rules & ETA' },
          { id: 'VENDOR_SECURITY', label: 'Vendor Approval & Security' },
        ].map((t) => (
          <button
            key={t.id}
            type="button"
            onClick={() => setSettingsTab(t.id as any)}
            className={`px-3.5 py-1.5 rounded-lg font-medium border transition-colors ${
              settingsTab === t.id
                ? 'bg-[#EFD30B] text-[#1A1A19] font-semibold border-[#EFD30B]'
                : 'bg-white text-[#25251F] border-[#E8E5D9] hover:bg-[#F2F0E8]'
            }`}
          >
            {t.label}
          </button>
        ))}
      </div>

      {settingsTab === 'COMPANY' && (
        <div className="grid grid-cols-1 lg:grid-cols-2 gap-5 text-xs">
          <Card title="Company Profile & Tax Registration">
            <div className="space-y-3">
              <div>
                <label className="block font-semibold text-[#25251F] mb-1">Display Workspace Name</label>
                <input
                  value={settings.name || ''}
                  onChange={(e) => setSettings({ ...settings, name: e.target.value })}
                  className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
                />
              </div>
              <div className="grid grid-cols-1 sm:grid-cols-2 gap-2.5 sm:gap-2">
                <div>
                  <label className="block font-semibold text-[#25251F] mb-1">GSTIN</label>
                  <input
                    value={settings.gstin || ''}
                    onChange={(e) => setSettings({ ...settings, gstin: e.target.value })}
                    className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg font-mono"
                  />
                </div>
                <div>
                  <label className="block font-semibold text-[#25251F] mb-1">Support Email</label>
                  <input
                    value={settings.supportEmail || ''}
                    onChange={(e) => setSettings({ ...settings, supportEmail: e.target.value })}
                    className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
                  />
                </div>
              </div>
              <div className="grid grid-cols-1 sm:grid-cols-2 gap-2.5 sm:gap-2">
                <div>
                  <label className="block font-semibold text-[#25251F] mb-1">Support Phone</label>
                  <input
                    type="tel"
                    inputMode="numeric"
                    value={settings.supportPhone || ''}
                    onChange={(e) => {
                      setPhoneTouched(true);
                      setSettings({ ...settings, supportPhone: e.target.value });
                    }}
                    onBlur={() => setPhoneTouched(true)}
                    placeholder="e.g. 9876543210"
                    aria-invalid={Boolean(phoneTouched && phoneError)}
                    className={`w-full px-3 py-2 bg-white border rounded-lg focus:outline-none ${
                      phoneTouched && phoneError
                        ? 'border-[#DC4444] focus:border-[#DC4444]'
                        : 'border-[#E8E5D9] focus:border-[#EFD30B]'
                    }`}
                  />
                  {phoneTouched && phoneError ? (
                    <p className="mt-1 text-[11px] text-[#DC4444] font-medium">{phoneError}</p>
                  ) : (
                    <p className="mt-1 text-[11px] text-[#6F6E65]">
                      10-digit mobile number starting with 6, 7, 8, or 9.
                    </p>
                  )}
                </div>
                <div>
                  <label className="block font-semibold text-[#25251F] mb-1">City</label>
                  <input
                    value={settings.city || ''}
                    onChange={(e) => setSettings({ ...settings, city: e.target.value })}
                    className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
                  />
                </div>
              </div>
            </div>
          </Card>

          <Card title="Company Bank Account (Settlement Source)">
            <div className="space-y-3">
              <div>
                <label className="block font-semibold text-[#25251F] mb-1">Bank Name</label>
                <input
                  value={settings.bankDetails?.bankName || ''}
                  onChange={(e) =>
                    setSettings({
                      ...settings,
                      bankDetails: { ...settings.bankDetails, bankName: e.target.value },
                    })
                  }
                  className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
                />
              </div>
              <div className="grid grid-cols-1 sm:grid-cols-2 gap-2.5 sm:gap-2">
                <div>
                  <label className="block font-semibold text-[#25251F] mb-1">Account Number</label>
                  <input
                    value={settings.bankDetails?.accountNumber || ''}
                    onChange={(e) =>
                      setSettings({
                        ...settings,
                        bankDetails: { ...settings.bankDetails, accountNumber: e.target.value },
                      })
                    }
                    className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg font-mono"
                  />
                </div>
                <div>
                  <label className="block font-semibold text-[#25251F] mb-1">IFSC Code</label>
                  <input
                    value={settings.bankDetails?.ifscCode || ''}
                    onChange={(e) =>
                      setSettings({
                        ...settings,
                        bankDetails: { ...settings.bankDetails, ifscCode: e.target.value },
                      })
                    }
                    className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg font-mono"
                  />
                </div>
              </div>
            </div>
          </Card>
        </div>
      )}

      {settingsTab === 'PAYMENTS_TAX' && (
        <div className="grid grid-cols-1 lg:grid-cols-2 gap-5 text-xs">
          <Card title="Payments, COD & Platform Commission">
            <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
              <div>
                <label className="block font-semibold text-[#25251F] mb-1">Commission Rate (%)</label>
                <input
                  type="number"
                  value={settings.paymentConfig?.platformCommissionPercent ?? 6}
                  onChange={(e) =>
                    setSettings({
                      ...settings,
                      paymentConfig: {
                        ...settings.paymentConfig,
                        platformCommissionPercent: Number(e.target.value),
                      },
                    })
                  }
                  className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
                />
              </div>
              <div>
                <label className="block font-semibold text-[#25251F] mb-1">Settlement Cycle (Days)</label>
                <input
                  type="number"
                  value={settings.paymentConfig?.settlementCycleDays ?? 7}
                  onChange={(e) =>
                    setSettings({
                      ...settings,
                      paymentConfig: {
                        ...settings.paymentConfig,
                        settlementCycleDays: Number(e.target.value),
                      },
                    })
                  }
                  className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
                />
              </div>
              <div>
                <label className="block font-semibold text-[#25251F] mb-1">COD Max Order Value (₹)</label>
                <input
                  type="number"
                  value={settings.paymentConfig?.codMaxOrderValue ?? 50000}
                  onChange={(e) =>
                    setSettings({
                      ...settings,
                      paymentConfig: {
                        ...settings.paymentConfig,
                        codMaxOrderValue: Number(e.target.value),
                      },
                    })
                  }
                  className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
                />
              </div>
              <div className="flex flex-col justify-end gap-2 pb-1">
                <label className="flex items-center gap-2">
                  <input
                    type="checkbox"
                    checked={settings.paymentConfig?.codEnabled !== false}
                    onChange={(e) =>
                      setSettings({
                        ...settings,
                        paymentConfig: { ...settings.paymentConfig, codEnabled: e.target.checked },
                      })
                    }
                  />
                  <span>Enable Pay on Delivery (COD)</span>
                </label>
                <label className="flex items-center gap-2">
                  <input
                    type="checkbox"
                    checked={settings.paymentConfig?.razorpayEnabled !== false}
                    onChange={(e) =>
                      setSettings({
                        ...settings,
                        paymentConfig: { ...settings.paymentConfig, razorpayEnabled: e.target.checked },
                      })
                    }
                  />
                  <span>Enable Online Payment (Razorpay)</span>
                </label>
              </div>
            </div>
          </Card>

          <Card title="GST & TDS Tax Configuration">
            <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
              <div>
                <label className="block font-semibold text-[#25251F] mb-1">Default GST Rate (%)</label>
                <input
                  type="number"
                  value={settings.taxConfig?.defaultGstRate ?? 18}
                  onChange={(e) =>
                    setSettings({
                      ...settings,
                      taxConfig: { ...settings.taxConfig, defaultGstRate: Number(e.target.value) },
                    })
                  }
                  className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
                />
              </div>
              <div>
                <label className="block font-semibold text-[#25251F] mb-1">Vendor TDS Deduction (decimal e.g. 0.01 = 1%)</label>
                <input
                  type="number"
                  step="0.005"
                  value={settings.taxConfig?.tdsRate ?? 0.01}
                  onChange={(e) =>
                    setSettings({
                      ...settings,
                      taxConfig: { ...settings.taxConfig, tdsRate: Number(e.target.value) },
                    })
                  }
                  className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
                />
              </div>
              <div className="sm:col-span-2">
                <label className="block font-semibold text-[#25251F] mb-1">Allowed GST Slabs (comma-separated %)</label>
                <input
                  value={(settings.taxConfig?.gstSlabs || [0, 5, 12, 18, 28]).join(', ')}
                  onChange={(e) =>
                    setSettings({
                      ...settings,
                      taxConfig: {
                        ...settings.taxConfig,
                        gstSlabs: e.target.value
                          .split(',')
                          .map((x) => Number(x.trim()))
                          .filter((x) => !Number.isNaN(x)),
                      },
                    })
                  }
                  className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
                />
              </div>
            </div>
          </Card>
        </div>
      )}

      {settingsTab === 'DELIVERY' && (
        <Card title="Delivery Charges, Free Shipping Threshold & ETA Policies">
          <div className="grid grid-cols-1 md:grid-cols-3 gap-4 text-xs">
            <div>
              <label className="block font-semibold text-[#25251F] mb-1">Standard Delivery Fee (₹)</label>
              <input
                type="number"
                value={settings.deliveryConfig?.defaultShippingCharge ?? 199}
                onChange={(e) =>
                  setSettings({
                    ...settings,
                    deliveryConfig: { ...settings.deliveryConfig, defaultShippingCharge: Number(e.target.value) },
                  })
                }
                className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
              />
            </div>
            <div>
              <label className="block font-semibold text-[#25251F] mb-1">Express 60-Min Delivery Fee (₹)</label>
              <input
                type="number"
                value={settings.deliveryConfig?.expressDeliveryFee ?? 249}
                onChange={(e) =>
                  setSettings({
                    ...settings,
                    deliveryConfig: { ...settings.deliveryConfig, expressDeliveryFee: Number(e.target.value) },
                  })
                }
                className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
              />
            </div>
            <div>
              <label className="block font-semibold text-[#25251F] mb-1">Base Unloading Fee (₹)</label>
              <input
                type="number"
                value={settings.deliveryConfig?.baseUnloadingFee ?? 199}
                onChange={(e) =>
                  setSettings({
                    ...settings,
                    deliveryConfig: { ...settings.deliveryConfig, baseUnloadingFee: Number(e.target.value) },
                  })
                }
                className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
              />
            </div>
            <div>
              <label className="block font-semibold text-[#25251F] mb-1">Free Shipping Threshold (₹)</label>
              <input
                type="number"
                value={settings.deliveryConfig?.freeShippingThreshold ?? 1000}
                onChange={(e) =>
                  setSettings({
                    ...settings,
                    deliveryConfig: { ...settings.deliveryConfig, freeShippingThreshold: Number(e.target.value) },
                  })
                }
                className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
              />
            </div>
            <div>
              <label className="block font-semibold text-[#25251F] mb-1">Express ETA Text</label>
              <input
                value={settings.deliveryConfig?.expressEtaText || 'Delivery in 60 mins'}
                onChange={(e) =>
                  setSettings({
                    ...settings,
                    deliveryConfig: { ...settings.deliveryConfig, expressEtaText: e.target.value },
                  })
                }
                className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
              />
            </div>
            <div>
              <label className="block font-semibold text-[#25251F] mb-1">Standard ETA Text</label>
              <input
                value={settings.deliveryConfig?.standardEtaText || 'Standard Next-Day Delivery'}
                onChange={(e) =>
                  setSettings({
                    ...settings,
                    deliveryConfig: { ...settings.deliveryConfig, standardEtaText: e.target.value },
                  })
                }
                className="w-full px-3 py-2 bg-white border border-[#E8E5D9] rounded-lg"
              />
            </div>
          </div>
        </Card>
      )}

      {settingsTab === 'VENDOR_SECURITY' && (
        <div className="grid grid-cols-1 lg:grid-cols-2 gap-5 text-xs">
          <Card title="Vendor Onboarding & Approval Policy">
            <div className="space-y-2.5">
              <label className="flex items-center gap-2">
                <input
                  type="checkbox"
                  checked={settings.vendorApprovalConfig?.requireGstDoc !== false}
                  onChange={(e) =>
                    setSettings({
                      ...settings,
                      vendorApprovalConfig: { ...settings.vendorApprovalConfig, requireGstDoc: e.target.checked },
                    })
                  }
                />
                <span>Require GST Registration Certificate</span>
              </label>
              <label className="flex items-center gap-2">
                <input
                  type="checkbox"
                  checked={settings.vendorApprovalConfig?.requirePanDoc !== false}
                  onChange={(e) =>
                    setSettings({
                      ...settings,
                      vendorApprovalConfig: { ...settings.vendorApprovalConfig, requirePanDoc: e.target.checked },
                    })
                  }
                />
                <span>Require Company PAN Verification</span>
              </label>
              <label className="flex items-center gap-2">
                <input
                  type="checkbox"
                  checked={settings.vendorApprovalConfig?.requireBankProof !== false}
                  onChange={(e) =>
                    setSettings({
                      ...settings,
                      vendorApprovalConfig: { ...settings.vendorApprovalConfig, requireBankProof: e.target.checked },
                    })
                  }
                />
                <span>Require Cancelled Cheque / Bank Passbook Proof</span>
              </label>
              <label className="flex items-center gap-2">
                <input
                  type="checkbox"
                  checked={Boolean(settings.vendorApprovalConfig?.autoApproveVerifiedGst)}
                  onChange={(e) =>
                    setSettings({
                      ...settings,
                      vendorApprovalConfig: { ...settings.vendorApprovalConfig, autoApproveVerifiedGst: e.target.checked },
                    })
                  }
                />
                <span>Auto-approve vendors upon verified GST match</span>
              </label>
            </div>
          </Card>

          <Card title="Security & Notification Policies">
            <div className="space-y-3">
              <label className="flex items-center gap-2">
                <input
                  type="checkbox"
                  checked={Boolean(settings.securitySettings?.enforce2FA)}
                  onChange={(e) =>
                    setSettings({
                      ...settings,
                      securitySettings: {
                        ...settings.securitySettings,
                        enforce2FA: e.target.checked,
                      },
                    })
                  }
                />
                <span>Enforce Two-Factor Authentication for Finance Managers</span>
              </label>
              <label className="flex items-center gap-2">
                <input
                  type="checkbox"
                  checked={Boolean(settings.notificationPrefs?.emailAlerts)}
                  onChange={(e) =>
                    setSettings({
                      ...settings,
                      notificationPrefs: {
                        ...settings.notificationPrefs,
                        emailAlerts: e.target.checked,
                      },
                    })
                  }
                />
                <span>Send real-time Email Alerts for Vendor KYC & Low Stock</span>
              </label>
            </div>
          </Card>
        </div>
      )}
    </form>
  );
};
