import React, { useCallback, useEffect, useState } from 'react';
import { Link } from 'react-router-dom';
import {
  Award,
  Clock,
  CheckCircle2,
  ShieldCheck,
  Wallet,
  AlertCircle,
  XCircle,
  RefreshCw,
  ArrowRight,
  Coins,
} from 'lucide-react';
import { RewardCreditRecord } from '@buildora/types';
import { formatCurrency } from '@buildora/utils';
import { api } from '../services/api';
import { useAuthStore } from '../store/useAuthStore';
import { Button } from '../components/ui/Button';

interface RewardsSummaryState {
  walletBalance: number;
  pointValueInr: number;
  waitingPeriodDays: number;
  totalPendingPoints: number;
  totalBlockedPoints: number;
  totalCreditedPoints: number;
  legacyPointsBalance: number;
  pendingCredits: Array<RewardCreditRecord & { remainingMs?: number }>;
  history: RewardCreditRecord[];
}

function formatRemainingCountdown(creditEligibleAt: string): string {
  const diff = Date.parse(creditEligibleAt) - Date.now();
  if (!Number.isFinite(diff) || diff <= 0) {
    return 'Eligible for wallet credit on next check';
  }
  const totalHours = Math.ceil(diff / (1000 * 60 * 60));
  const days = Math.floor(totalHours / 24);
  const hours = totalHours % 24;
  if (days > 0) {
    return `${days}d ${hours}h remaining (3-day hold)`;
  }
  return `${hours}h remaining (3-day hold)`;
}

function getRewardBadgeClasses(status: string): string {
  switch (status) {
    case 'CREDITED':
      return 'bg-emerald-50 text-emerald-800 border border-emerald-200';
    case 'PENDING':
    case 'ELIGIBLE':
      return 'bg-amber-50 text-amber-800 border border-amber-200';
    case 'SUSPENDED':
      return 'bg-orange-50 text-orange-800 border border-orange-200';
    case 'CANCELLED':
    default:
      return 'bg-rose-50 text-rose-700 border border-rose-200';
  }
}

export const RewardsPage: React.FC = () => {
  const { user, setWalletBalance } = useAuthStore();
  const [summary, setSummary] = useState<RewardsSummaryState>({
    walletBalance: user?.walletBalance || 0,
    pointValueInr: 1,
    waitingPeriodDays: 3,
    totalPendingPoints: 0,
    totalBlockedPoints: 0,
    totalCreditedPoints: 0,
    legacyPointsBalance: 0,
    pendingCredits: [],
    history: [],
  });
  const [loading, setLoading] = useState(true);

  const loadRewards = useCallback(async () => {
    setLoading(true);
    try {
      const data = await api.getWalletRewards();
      if (data) {
        setSummary(data);
        if (typeof data.walletBalance === 'number') {
          setWalletBalance(data.walletBalance);
        }
      }
    } finally {
      setLoading(false);
    }
  }, [setWalletBalance]);

  useEffect(() => {
    void loadRewards();
  }, [loadRewards]);

  return (
    <div className="bg-white rounded-2xl border border-slate-200/80 shadow-card p-6 sm:p-8 space-y-6">
      <div className="pb-4 border-b border-slate-100 flex flex-col sm:flex-row items-start sm:items-center justify-between gap-3">
        <div>
          <h1 className="text-xl sm:text-2xl font-black text-slate-900">
            Buildora Product Reward Points
          </h1>
          <p className="text-xs text-slate-500 mt-0.5">
            Earn product reward points configured by suppliers. Eligible points are credited to your Buildora Wallet {summary.waitingPeriodDays} days after successful delivery (1 Point = {formatCurrency(summary.pointValueInr)}).
          </p>
        </div>
        <Button
          variant="outline"
          size="sm"
          onClick={loadRewards}
          disabled={loading}
          leftIcon={<RefreshCw className={`w-3.5 h-3.5 ${loading ? 'animate-spin' : ''}`} />}
        >
          Refresh
        </Button>
      </div>

      {/* Unified Wallet + Reward Points Summary Cards */}
      <div className="grid grid-cols-1 md:grid-cols-3 gap-4">
        <div className="bg-gradient-to-br from-brand-blue-950 via-brand-blue-900 to-slate-900 text-white p-5 rounded-2xl shadow-lg space-y-2">
          <div className="flex items-center justify-between text-xs text-brand-blue-100 font-bold uppercase tracking-wider">
            <span>Redeemable Wallet Balance</span>
            <Wallet className="w-4 h-4 text-emerald-300" />
          </div>
          <div className="text-3xl font-black">
            {formatCurrency(summary.walletBalance)}
          </div>
          <div className="pt-1 flex items-center justify-between text-[11px] text-slate-300">
            <span>Includes credited rewards</span>
            <Link to="/account/wallet" className="font-bold text-amber-300 hover:underline inline-flex items-center gap-1">
              Open Wallet <ArrowRight className="w-3 h-3" />
            </Link>
          </div>
        </div>

        <div className="bg-amber-50/90 border border-amber-200 p-5 rounded-2xl space-y-2">
          <div className="flex items-center justify-between text-xs text-amber-900 font-bold uppercase tracking-wider">
            <span>Pending 3-Day Verification</span>
            <Clock className="w-4 h-4 text-amber-600" />
          </div>
          <div className="text-3xl font-black text-amber-950">
            {summary.totalPendingPoints.toLocaleString('en-IN')}{' '}
            <span className="text-base font-bold text-amber-800">pts</span>
          </div>
          <p className="text-[11px] text-amber-800">
            Worth {formatCurrency(summary.totalPendingPoints * summary.pointValueInr)} •{' '}
            {summary.totalBlockedPoints > 0
              ? `${summary.totalBlockedPoints.toLocaleString('en-IN')} pts currently on hold`
              : 'Auto-credits after 3 complete days'}
          </p>
        </div>

        <div className="bg-emerald-50/80 border border-emerald-200 p-5 rounded-2xl space-y-2">
          <div className="flex items-center justify-between text-xs text-emerald-900 font-bold uppercase tracking-wider">
            <span>Credited to Wallet</span>
            <Award className="w-4 h-4 text-emerald-600" />
          </div>
          <div className="text-3xl font-black text-emerald-950">
            {summary.totalCreditedPoints.toLocaleString('en-IN')}{' '}
            <span className="text-base font-bold text-emerald-800">pts</span>
          </div>
          <p className="text-[11px] text-emerald-800">
            Lifetime credited value: {formatCurrency(summary.totalCreditedPoints * summary.pointValueInr)}
          </p>
        </div>
      </div>

      {/* Preservation notice only if historical balance > 0 */}
      {summary.legacyPointsBalance > 0 && (
        <div className="p-3.5 rounded-xl bg-slate-50 border border-slate-200 text-xs text-slate-700 flex items-center justify-between gap-3">
          <div className="flex items-center gap-2">
            <Coins className="w-4 h-4 text-amber-600 flex-shrink-0" />
            <span>
              Preserved legacy contractor reward balance:{' '}
              <strong>{summary.legacyPointsBalance.toLocaleString('en-IN')} pts</strong>
            </span>
          </div>
        </div>
      )}

      {/* Program Rules Box */}
      <div className="p-4 rounded-2xl bg-slate-50 border border-slate-200/80 text-xs text-slate-600 flex items-start gap-3">
        <ShieldCheck className="w-5 h-5 text-emerald-600 flex-shrink-0 mt-0.5" />
        <div className="space-y-1">
          <div className="font-bold text-slate-900">How Buildora Reward Points Work</div>
          <p className="leading-relaxed">
            Eligible products display their Reward Points Per Unit directly on the product page, cart, and checkout summary. After delivery is confirmed at your site, points wait through a {summary.waitingPeriodDays}-day verification window to confirm there are no cancellations, returns, refunds, or delivery disputes, then credit straight into your Buildora Cash Wallet for 100% checkout redemption.
          </p>
        </div>
      </div>

      {/* Pending / Hold Queue */}
      <div className="space-y-3">
        <h2 className="font-extrabold text-sm text-slate-900">
          Pending Release Queue ({summary.pendingCredits.length})
        </h2>
        {loading ? (
          <div className="p-6 text-center text-xs text-slate-400 bg-slate-50 rounded-2xl border border-slate-100">
            Loading reward schedule...
          </div>
        ) : summary.pendingCredits.length === 0 ? (
          <div className="p-6 text-center text-xs text-slate-500 bg-slate-50 rounded-2xl border border-slate-100">
            No pending post-delivery rewards right now. Order eligible construction materials to start earning points.
          </div>
        ) : (
          <div className="space-y-2.5">
            {summary.pendingCredits.map((rec) => (
              <div
                key={rec.id}
                className="p-4 rounded-2xl border border-slate-200 bg-white flex flex-col sm:flex-row sm:items-center justify-between gap-3 text-xs"
              >
                <div className="space-y-1">
                  <div className="flex items-center gap-2 flex-wrap">
                    <Link
                      to={`/orders/${rec.orderNumber}`}
                      className="font-black text-slate-900 hover:text-brand-blue-800 hover:underline"
                    >
                      Order #{rec.orderNumber}
                    </Link>
                    <span className={`px-2 py-0.5 rounded-full text-[10px] font-bold ${getRewardBadgeClasses(rec.status)}`}>
                      {rec.status === 'SUSPENDED' ? 'ON HOLD' : 'WAITING PERIOD'}
                    </span>
                  </div>
                  <div className="text-slate-500">
                    Delivered: {new Date(rec.deliveredAt).toLocaleDateString('en-IN', { day: '2-digit', month: 'short', year: 'numeric' })}
                    {' • '}
                    {rec.status === 'SUSPENDED'
                      ? (rec.suspensionReason || 'Held pending return/dispute resolution')
                      : formatRemainingCountdown(rec.creditEligibleAt)}
                  </div>
                </div>
                <div className="text-left sm:text-right flex-shrink-0">
                  <div className="text-sm font-black text-amber-800">
                    +{rec.eligibleRewardPoints.toLocaleString('en-IN')} pts
                  </div>
                  <div className="text-[11px] text-slate-500">
                    Value: {formatCurrency(rec.walletCreditAmountInr)}
                  </div>
                </div>
              </div>
            ))}
          </div>
        )}
      </div>

      {/* Historical Ledger */}
      <div className="space-y-3">
        <h2 className="font-extrabold text-sm text-slate-900">
          Reward Activity History ({summary.history.length})
        </h2>
        {summary.history.length === 0 ? (
          <div className="p-6 text-center text-xs text-slate-400 bg-slate-50 rounded-2xl border border-slate-100">
            No reward transactions recorded yet.
          </div>
        ) : (
          <div className="divide-y divide-slate-100 border border-slate-200 rounded-2xl overflow-hidden text-xs">
            {summary.history.map((rec) => {
              const Icon =
                rec.status === 'CREDITED'
                  ? CheckCircle2
                  : rec.status === 'PENDING' || rec.status === 'ELIGIBLE'
                    ? Clock
                    : rec.status === 'SUSPENDED'
                      ? AlertCircle
                      : XCircle;
              return (
                <div key={rec.id} className="p-3.5 sm:p-4 flex items-center justify-between gap-3">
                  <div className="flex items-start gap-3 min-w-0">
                    <Icon className={`w-4 h-4 flex-shrink-0 mt-0.5 ${rec.status === 'CREDITED' ? 'text-emerald-600' : rec.status === 'PENDING' || rec.status === 'ELIGIBLE' ? 'text-amber-600' : 'text-rose-500'}`} />
                    <div className="min-w-0">
                      <div className="font-bold text-slate-900">
                        Order #{rec.orderNumber}
                        <span className={`ml-2 px-2 py-0.5 rounded-full text-[10px] font-bold ${getRewardBadgeClasses(rec.status)}`}>
                          {rec.status === 'SUSPENDED' ? 'ON HOLD' : rec.status}
                        </span>
                      </div>
                      <div className="text-slate-500 mt-0.5 truncate">
                        {rec.status === 'CREDITED' && rec.creditedAt
                          ? `Credited ${formatCurrency(rec.walletCreditAmountInr)} to Buildora Wallet on ${new Date(rec.creditedAt).toLocaleDateString('en-IN')}`
                          : rec.cancellationReason ||
                            rec.suspensionReason ||
                            `Scheduled wallet credit after ${summary.waitingPeriodDays}-day hold`}
                      </div>
                    </div>
                  </div>
                  <div className="text-right font-black text-slate-900 flex-shrink-0">
                    {rec.status === 'CREDITED'
                      ? `+${rec.eligibleRewardPoints.toLocaleString('en-IN')} pts`
                      : rec.status === 'CANCELLED'
                        ? '0 pts'
                        : `${rec.eligibleRewardPoints.toLocaleString('en-IN')} pts`}
                  </div>
                </div>
              );
            })}
          </div>
        )}
      </div>
    </div>
  );
};
