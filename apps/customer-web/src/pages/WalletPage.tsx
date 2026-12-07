import React, { useCallback, useEffect, useRef, useState } from 'react';
import { Link } from 'react-router-dom';
import {
  AlertCircle,
  ArrowDownLeft,
  ArrowUpRight,
  CheckCircle2,
  Clock,
  Gift,
  Plus,
  RefreshCw,
  ShieldCheck,
  XCircle,
} from 'lucide-react';
import { useAuthStore } from '../store/useAuthStore';
import { formatCurrency } from '@buildora/utils';
import { Button } from '../components/ui/Button';
import { Modal } from '../components/ui/Modal';
import { WalletTransaction } from '@buildora/types';
import { api } from '../services/api';
import { loadRazorpayCheckoutScript } from '../utils/razorpay';

const PENDING_TOPUP_STORAGE_KEY = 'buildora_pending_wallet_topup';

type TopupFlowState =
  | 'IDLE'
  | 'CREATING_ORDER'
  | 'CHECKOUT_OPEN'
  | 'VERIFYING'
  | 'FAILED'
  | 'CANCELLED'
  | 'PENDING';

const isVerifiedCreditStatus = (status?: string) =>
  status === 'SUCCESS' || status === 'COMPLETED';

const getStatusBadgeClasses = (status?: string) => {
  switch (status) {
    case 'SUCCESS':
    case 'COMPLETED':
      return 'bg-emerald-100 text-emerald-800 border border-emerald-200';
    case 'PENDING':
    case 'CREATED':
      return 'bg-amber-100 text-amber-800 border border-amber-200';
    case 'FAILED':
      return 'bg-rose-100 text-rose-800 border border-rose-200';
    case 'CANCELLED':
    default:
      return 'bg-slate-100 text-slate-700 border border-slate-200';
  }
};

export const WalletPage: React.FC = () => {
  const { user, setWalletBalance } = useAuthStore();
  const [topupAmount, setTopupAmount] = useState<number | ''>(1000);
  const [minLimit, setMinLimit] = useState<number>(100);
  const [maxLimit, setMaxLimit] = useState<number>(100000);
  const [pendingBalance, setPendingBalance] = useState<number>(0);
  const [isTopupModalOpen, setIsTopupModalOpen] = useState(false);
  const [activeFilter, setActiveFilter] = useState<'ALL' | 'CREDIT' | 'DEBIT' | 'REFUND' | 'REWARD'>('ALL');
  const [selectedTx, setSelectedTx] = useState<WalletTransaction | null>(null);
  const [successToast, setSuccessToast] = useState<string | null>(null);
  const [pageError, setPageError] = useState<string | null>(null);
  const [flowState, setFlowState] = useState<TopupFlowState>('IDLE');
  const [modalMessage, setModalMessage] = useState<string | null>(null);
  const [transactions, setTransactions] = useState<WalletTransaction[]>([]);
  const [loadingLedger, setLoadingLedger] = useState<boolean>(true);
  const [reconcilingTxId, setReconcilingTxId] = useState<string | null>(null);

  const lockRef = useRef<boolean>(false);
  const attemptIdemKeyRef = useRef<string>('');

  const syncWalletFromServer = useCallback(async () => {
    try {
      const [summary, txList] = await Promise.all([
        api.getWallet(),
        api.getWalletTransactions(),
      ]);
      if (summary && typeof summary.currentBalance === 'number') {
        setWalletBalance(summary.currentBalance);
        setPendingBalance(Number(summary.pendingBalance || 0));
        if (typeof summary.minTopupAmount === 'number') setMinLimit(summary.minTopupAmount);
        if (typeof summary.maxTopupAmount === 'number') setMaxLimit(summary.maxTopupAmount);
      }
      if (Array.isArray(txList)) {
        setTransactions(txList);
      }
    } finally {
      setLoadingLedger(false);
    }
  }, [setWalletBalance]);

  // Initial sync + automatic reconciliation if user refreshed browser during Razorpay Checkout
  useEffect(() => {
    let mounted = true;
    const initWallet = async () => {
      await syncWalletFromServer();
      try {
        const rawPending = sessionStorage.getItem(PENDING_TOPUP_STORAGE_KEY);
        if (rawPending && mounted) {
          const parsed = JSON.parse(rawPending) as { transactionId?: string; createdAt?: number };
          if (parsed?.transactionId && Date.now() - (parsed.createdAt || 0) < 30 * 60 * 1000) {
            const rec = await api.reconcileWalletTopup(parsed.transactionId);
            if (!mounted) return;
            if (rec?.reconciled && typeof rec.newBalance === 'number') {
              sessionStorage.removeItem(PENDING_TOPUP_STORAGE_KEY);
              setWalletBalance(rec.newBalance);
              setSuccessToast(
                `Payment verified! ₹${Number(rec.transaction?.amount || 0).toLocaleString('en-IN')} credited to your Buildora Wallet.`
              );
              await syncWalletFromServer();
            } else if (rec?.status === 'FAILED' || rec?.status === 'CANCELLED') {
              sessionStorage.removeItem(PENDING_TOPUP_STORAGE_KEY);
              await syncWalletFromServer();
            }
          } else {
            sessionStorage.removeItem(PENDING_TOPUP_STORAGE_KEY);
          }
        }
      } catch {
        // Ignore session storage errors
      }
    };
    void initWallet();
    return () => {
      mounted = false;
    };
  }, [syncWalletFromServer, setWalletBalance]);

  const numericAmount = Number(topupAmount);
  const amountValidationError =
    topupAmount === '' || !Number.isFinite(numericAmount) || numericAmount <= 0
      ? `Enter a valid amount between ₹${minLimit.toLocaleString('en-IN')} and ₹${maxLimit.toLocaleString('en-IN')}.`
      : numericAmount < minLimit
        ? `Minimum wallet top-up is ₹${minLimit.toLocaleString('en-IN')}.`
        : numericAmount > maxLimit
          ? `Maximum wallet top-up per transaction is ₹${maxLimit.toLocaleString('en-IN')}.`
          : null;

  const isBusy =
    flowState === 'CREATING_ORDER' ||
    flowState === 'CHECKOUT_OPEN' ||
    flowState === 'VERIFYING';

  const openTopupModal = () => {
    setFlowState('IDLE');
    setModalMessage(null);
    setPageError(null);
    lockRef.current = false;
    attemptIdemKeyRef.current = `wt_${Date.now()}_${Math.random().toString(36).slice(2, 8)}`;
    setIsTopupModalOpen(true);
  };

  const closeTopupModal = () => {
    if (isBusy) return;
    setIsTopupModalOpen(false);
    setFlowState('IDLE');
    setModalMessage(null);
  };

  const handleProceedToRazorpay = async () => {
    if (lockRef.current || isBusy || amountValidationError) return;
    lockRef.current = true;
    setFlowState('CREATING_ORDER');
    setModalMessage('Initiating secure Razorpay Test Mode order...');
    setPageError(null);

    try {
      const scriptLoaded = await loadRazorpayCheckoutScript();
      if (!scriptLoaded || typeof (window as any).Razorpay !== 'function') {
        lockRef.current = false;
        setFlowState('FAILED');
        setModalMessage(
          'Razorpay Checkout script could not be loaded from checkout.razorpay.com. Check your connection/ad-blocker and retry.'
        );
        return;
      }

      if (!attemptIdemKeyRef.current) {
        attemptIdemKeyRef.current = `wt_${Date.now()}_${Math.random().toString(36).slice(2, 8)}`;
      }

      const orderRes = await api.createWalletTopupOrder(
        Math.round(numericAmount * 100) / 100,
        attemptIdemKeyRef.current
      );

      if (!orderRes?.success || !orderRes?.data?.razorpayOrderId || !orderRes?.data?.keyId) {
        lockRef.current = false;
        setFlowState('FAILED');
        setModalMessage(
          orderRes?.message || 'Unable to create Razorpay top-up order. Your wallet was not charged.'
        );
        return;
      }

      const {
        transactionId,
        referenceNumber,
        razorpayOrderId,
        amountInPaise,
        currency,
        keyId,
        customer,
      } = orderRes.data;

      try {
        sessionStorage.setItem(
          PENDING_TOPUP_STORAGE_KEY,
          JSON.stringify({ transactionId, razorpayOrderId, createdAt: Date.now() })
        );
      } catch {
        // ignore storage quota
      }

      await syncWalletFromServer();
      setFlowState('CHECKOUT_OPEN');
      setModalMessage('Complete payment in the Razorpay Checkout window...');

      const options = {
        key: keyId,
        amount: amountInPaise,
        currency: currency || 'INR',
        name: 'BUILDORA 60',
        description: `Buildora Cash Wallet Top-Up (${referenceNumber})`,
        order_id: razorpayOrderId,
        prefill: {
          name: customer?.name || user?.name || '',
          email: customer?.email || user?.email || '',
          contact: customer?.contact || '',
        },
        notes: {
          purpose: 'WALLET_TOPUP',
          walletTransactionId: transactionId,
          referenceNumber,
        },
        theme: { color: '#0f172a' },
        handler: async (response: {
          razorpay_payment_id: string;
          razorpay_order_id: string;
          razorpay_signature: string;
        }) => {
          setFlowState('VERIFYING');
          setModalMessage('Verifying Razorpay payment with server...');
          try {
            const verifyRes = await api.verifyWalletTopupPayment({
              transactionId,
              razorpay_order_id: response.razorpay_order_id,
              razorpay_payment_id: response.razorpay_payment_id,
              razorpay_signature: response.razorpay_signature,
            });

            if (verifyRes?.success && verifyRes?.data?.verified) {
              try {
                sessionStorage.removeItem(PENDING_TOPUP_STORAGE_KEY);
              } catch {
                // ignore
              }
              setWalletBalance(verifyRes.data.newBalance);
              await syncWalletFromServer();
              lockRef.current = false;
              setFlowState('IDLE');
              setIsTopupModalOpen(false);
              setModalMessage(null);
              setSuccessToast(
                `${formatCurrency(verifyRes.data.transaction?.amount || numericAmount)} verified & credited to your Buildora Wallet (Ref: ${verifyRes.data.walletCreditRef || referenceNumber}).`
              );
              setTimeout(() => setSuccessToast(null), 7000);
            } else {
              const isPending = verifyRes?.code === 'PAYMENT_PENDING';
              if (!isPending) {
                try {
                  sessionStorage.removeItem(PENDING_TOPUP_STORAGE_KEY);
                } catch {
                  // ignore
                }
              }
              await syncWalletFromServer();
              lockRef.current = false;
              setFlowState(isPending ? 'PENDING' : 'FAILED');
              setModalMessage(
                verifyRes?.message ||
                  'Payment verification failed on server. Wallet balance was NOT credited.'
              );
            }
          } catch (err: any) {
            await syncWalletFromServer();
            lockRef.current = false;
            setFlowState('FAILED');
            setModalMessage(
              err?.message ||
                'Network error while verifying payment. Use Check Status in transaction history — wallet was NOT credited.'
            );
          }
        },
        modal: {
          ondismiss: async () => {
            try {
              sessionStorage.removeItem(PENDING_TOPUP_STORAGE_KEY);
            } catch {
              // ignore
            }
            await api
              .failWalletTopupPayment({
                transactionId,
                razorpayOrderId,
                cancelled: true,
                reason: 'Customer closed Razorpay Checkout modal.',
              })
              .catch(() => {});
            await syncWalletFromServer();
            attemptIdemKeyRef.current = `wt_${Date.now()}_${Math.random().toString(36).slice(2, 8)}`;
            lockRef.current = false;
            setFlowState('CANCELLED');
            setModalMessage('Payment was cancelled. Your wallet balance was not changed.');
          },
        },
      };

      const rzp = new (window as any).Razorpay(options);
      rzp.on('payment.failed', async (resp: any) => {
        try {
          sessionStorage.removeItem(PENDING_TOPUP_STORAGE_KEY);
        } catch {
          // ignore
        }
        const desc = resp?.error?.description || 'Payment failed inside Razorpay Checkout.';
        await api
          .failWalletTopupPayment({
            transactionId,
            razorpayOrderId,
            razorpayPaymentId: resp?.error?.metadata?.payment_id,
            cancelled: false,
            reason: desc,
          })
          .catch(() => {});
        await syncWalletFromServer();
        attemptIdemKeyRef.current = `wt_${Date.now()}_${Math.random().toString(36).slice(2, 8)}`;
        lockRef.current = false;
        setFlowState('FAILED');
        setModalMessage(`Payment failed: ${desc} Your wallet balance was not credited.`);
      });
      rzp.open();
    } catch (err: any) {
      lockRef.current = false;
      setFlowState('FAILED');
      setModalMessage(err?.message || 'Unable to start Razorpay checkout. Please try again.');
    }
  };

  const handleManualReconcile = async (txId: string, e?: React.MouseEvent) => {
    if (e) e.stopPropagation();
    if (reconcilingTxId) return;
    setReconcilingTxId(txId);
    setPageError(null);
    try {
      const rec = await api.reconcileWalletTopup(txId);
      if (rec?.reconciled && typeof rec.newBalance === 'number') {
        setWalletBalance(rec.newBalance);
        setSuccessToast(
          `Payment verified! ${formatCurrency(rec.transaction?.amount || 0)} credited to your wallet.`
        );
        setTimeout(() => setSuccessToast(null), 6000);
      } else if (rec?.status === 'PENDING') {
        setPageError('Payment is still pending confirmation at Razorpay. Wallet balance has not been credited yet.');
      } else if (rec?.status === 'FAILED' || rec?.status === 'CANCELLED') {
        setPageError(`Payment status is ${rec.status}. Wallet was not credited.`);
      }
      await syncWalletFromServer();
    } catch (err: any) {
      setPageError(err?.message || 'Unable to reconcile payment status right now.');
    } finally {
      setReconcilingTxId(null);
    }
  };

  const filteredTransactions = transactions.filter((tx) => {
    if (activeFilter === 'CREDIT') {
      return tx.type === 'CREDIT' && isVerifiedCreditStatus(tx.status) && tx.category !== 'REFUND';
    }
    if (activeFilter === 'DEBIT') return tx.type === 'DEBIT';
    if (activeFilter === 'REFUND') return tx.category === 'REFUND';
    if (activeFilter === 'REWARD') return tx.category === 'REWARD';
    return true;
  });

  return (
    <div className="bg-white rounded-2xl border border-slate-200/80 shadow-card p-6 sm:p-8 space-y-6">
      {/* Header */}
      <div className="pb-4 border-b border-slate-100 flex flex-col sm:flex-row items-start sm:items-center justify-between gap-4">
        <div>
          <h1 className="text-xl sm:text-2xl font-black text-slate-900">Buildora Cash Wallet</h1>
          <p className="text-xs text-slate-500 mt-0.5">
            1-Click site checkouts, instant refund processing, and exclusive contractor cashbacks.
          </p>
        </div>
        <div className="flex items-center gap-1.5 text-xs text-emerald-800 bg-emerald-50 px-3 py-1.5 rounded-full border border-emerald-200 font-bold">
          <ShieldCheck className="w-4 h-4 text-emerald-600" /> 100% Escrow Protected
        </div>
      </div>

      {successToast && (
        <div
          data-testid="wallet-success-banner"
          className="p-3.5 bg-emerald-50 border border-emerald-200 text-emerald-900 text-xs font-bold rounded-xl flex items-center gap-2"
        >
          <CheckCircle2 className="w-4 h-4 text-emerald-600 flex-shrink-0" />
          <span>{successToast}</span>
        </div>
      )}

      {pageError && (
        <div
          role="alert"
          className="p-3.5 bg-amber-50 border border-amber-200 text-amber-900 text-xs font-semibold rounded-xl flex items-center gap-2"
        >
          <AlertCircle className="w-4 h-4 text-amber-600 flex-shrink-0" />
          <span>{pageError}</span>
        </div>
      )}

      {/* Balance Hero Card */}
      <div className="bg-gradient-to-r from-brand-blue-950 via-brand-blue-900 to-slate-900 text-white p-6 sm:p-8 rounded-3xl shadow-xl flex flex-col md:flex-row items-start md:items-center justify-between gap-6 relative overflow-hidden">
        <div className="space-y-1.5 z-10">
          <div className="flex items-center gap-2">
            <span className="text-xs text-slate-300 uppercase tracking-widest font-extrabold">
              Available Wallet Balance
            </span>
            <span className="bg-emerald-500/20 text-emerald-300 text-[10px] font-black px-2 py-0.5 rounded-full border border-emerald-500/30">
              Active
            </span>
          </div>
          <div data-testid="wallet-available-balance" className="text-3xl sm:text-5xl font-black tracking-tight">
            {formatCurrency(user?.walletBalance || 0)}
          </div>
          <p className="text-xs text-slate-300 max-w-md">
            Usable for 100% of material purchases, logistics speed fees, and truck delivery charges at checkout.
          </p>
        </div>

        <div className="flex flex-col gap-2.5 w-full md:w-auto z-10">
          <Button
            variant="secondary"
            size="md"
            data-testid="open-wallet-topup-btn"
            onClick={openTopupModal}
            leftIcon={<Plus className="w-4 h-4" />}
            className="w-full sm:w-auto font-black shadow-lg"
          >
            Add Money to Wallet
          </Button>

          <div className="flex items-center gap-1.5 text-[11px] text-slate-300">
            <Clock className="w-3.5 h-3.5 text-amber-400" />
            <span>
              Pending Clearance: <strong>{formatCurrency(pendingBalance)}</strong>
            </span>
          </div>
        </div>
      </div>

      {/* Filter Tabs */}
      <div className="flex items-center justify-between gap-4 pt-2 border-b border-slate-100 pb-3">
        <div className="flex gap-2 overflow-x-auto no-scrollbar text-xs font-bold text-slate-600">
          {(['ALL', 'CREDIT', 'DEBIT', 'REFUND', 'REWARD'] as const).map((tab) => (
            <button
              key={tab}
              type="button"
              onClick={() => setActiveFilter(tab)}
              className={`px-3 py-1.5 rounded-xl whitespace-nowrap flex-shrink-0 transition-all cursor-pointer ${
                activeFilter === tab
                  ? 'bg-brand-blue-900 text-white shadow-sm'
                  : 'bg-slate-100 hover:bg-slate-200 text-slate-700'
              }`}
            >
              {tab === 'ALL'
                ? `All Transactions (${transactions.length})`
                : tab === 'CREDIT'
                  ? 'Verified Credits'
                  : tab === 'DEBIT'
                    ? 'Order Payments'
                    : tab === 'REFUND'
                      ? 'Site Refunds'
                      : 'Reward Credits'}
            </button>
          ))}
        </div>
      </div>

      {/* Transactions Ledger List */}
      <div className="space-y-3">
        <h3 className="font-extrabold text-sm text-slate-900 flex items-center justify-between">
          <span>Immutable Transaction Ledger</span>
          <span className="text-xs text-slate-400 font-normal">Audit Trail Verified</span>
        </h3>

        {loadingLedger ? (
          <div className="py-10 text-center text-xs text-slate-400 bg-slate-50 rounded-2xl border border-slate-100">
            Loading wallet transactions...
          </div>
        ) : filteredTransactions.length === 0 ? (
          <div className="py-12 text-center text-xs text-slate-400 bg-slate-50 rounded-2xl border border-slate-100">
            No wallet transactions matching this filter.
          </div>
        ) : (
          <div className="divide-y divide-slate-100 text-xs border border-slate-100 rounded-2xl overflow-hidden">
            {filteredTransactions.map((tx) => {
              const isCredit = tx.type === 'CREDIT';
              const isVerifiedCredit = isCredit && isVerifiedCreditStatus(tx.status);
              const isPendingAttempt = tx.status === 'PENDING' || tx.status === 'CREATED';
              return (
                <div
                  key={tx.id}
                  onClick={() => setSelectedTx(tx)}
                  className="p-3.5 sm:p-4 flex items-center justify-between gap-3 hover:bg-slate-50/80 transition-colors cursor-pointer"
                >
                  <div className="flex items-center gap-3 min-w-0 flex-1">
                    <div
                      className={`w-10 h-10 rounded-xl flex items-center justify-center font-bold flex-shrink-0 ${
                        isVerifiedCredit
                          ? 'bg-emerald-100 text-emerald-800'
                          : tx.status === 'FAILED'
                            ? 'bg-rose-100 text-rose-700'
                            : isPendingAttempt
                              ? 'bg-amber-100 text-amber-800'
                              : 'bg-slate-100 text-slate-700'
                      }`}
                    >
                      {isVerifiedCredit ? (
                        <ArrowDownLeft className="w-5 h-5 text-emerald-700" />
                      ) : tx.status === 'FAILED' || tx.status === 'CANCELLED' ? (
                        <XCircle className="w-5 h-5" />
                      ) : isPendingAttempt ? (
                        <Clock className="w-5 h-5" />
                      ) : (
                        <ArrowUpRight className="w-5 h-5 text-slate-600" />
                      )}
                    </div>
                    <div className="min-w-0 flex-1">
                      <div className="flex items-center gap-2 flex-wrap">
                        {tx.category === 'REWARD' && (
                          <span className="inline-flex items-center gap-1 text-[10px] font-bold px-2 py-0.5 rounded-full bg-amber-50 text-amber-800 border border-amber-200">
                            <Gift className="w-3 h-3" />
                            Product Purchase Reward
                          </span>
                        )}
                        <span className="font-black text-slate-900 text-sm truncate">{tx.description}</span>
                        <span
                          className={`text-[10px] font-bold px-2 py-0.5 rounded-full ${getStatusBadgeClasses(tx.status)}`}
                        >
                          {tx.category === 'REWARD' && isVerifiedCreditStatus(tx.status) ? 'Credited' : tx.status}
                        </span>
                      </div>
                      <div className="text-[11px] text-slate-500 mt-0.5 flex flex-wrap items-center gap-x-2 gap-y-0.5">
                        <span className="font-mono text-slate-400">Ref: {tx.referenceNumber}</span>
                        {tx.orderId && (
                          <Link
                            to={`/account/orders/${encodeURIComponent(tx.orderId)}`}
                            onClick={(e) => e.stopPropagation()}
                            className="font-semibold text-brand-blue-800 hover:underline"
                          >
                            Order #{tx.orderId}
                          </Link>
                        )}
                        {tx.category === 'REWARD' && Number(tx.rewardPoints || 0) > 0 && (
                          <span className="font-bold text-amber-700">
                            +{Number(tx.rewardPoints).toLocaleString('en-IN')} pts &rarr; {formatCurrency(tx.amount)} Wallet Credit
                          </span>
                        )}
                        {tx.razorpayPaymentId && <span className="font-mono text-slate-400">PayID: {tx.razorpayPaymentId}</span>}
                        {tx.walletCreditRef && <span className="font-mono text-slate-400">CreditRef: {tx.walletCreditRef}</span>}
                        <span className="text-slate-400">{new Date(tx.createdAt).toLocaleString()}</span>
                      </div>
                    </div>
                  </div>

                  <div className="text-right flex-shrink-0 flex flex-col items-end gap-1">
                    <div
                      className={`font-black text-sm ${
                        isVerifiedCredit
                          ? 'text-emerald-700'
                          : isCredit
                            ? 'text-slate-400 line-through'
                            : 'text-slate-900'
                      }`}
                    >
                      {isCredit ? '+' : '-'} {formatCurrency(tx.amount)}
                    </div>
                    <div className="text-[10px] text-slate-400">
                      Bal: {formatCurrency(tx.balanceAfter)}
                    </div>
                    {isPendingAttempt && tx.category === 'TOPUP' && (
                      <button
                        type="button"
                        onClick={(e) => handleManualReconcile(tx.id, e)}
                        disabled={reconcilingTxId === tx.id}
                        className="inline-flex items-center gap-1 text-[10px] font-bold text-brand-blue-800 hover:underline cursor-pointer disabled:opacity-50"
                      >
                        <RefreshCw className={`w-3 h-3 ${reconcilingTxId === tx.id ? 'animate-spin' : ''}`} />
                        {reconcilingTxId === tx.id ? 'Checking...' : 'Check Status'}
                      </button>
                    )}
                  </div>
                </div>
              );
            })}
          </div>
        )}
      </div>

      {/* Top-Up Modal */}
      {isTopupModalOpen && (
        <Modal
          isOpen={true}
          onClose={closeTopupModal}
          title="Top Up Buildora Cash Wallet"
        >
          <div className="space-y-4 text-xs">
            <p className="text-slate-600">
              Load funds into your contractor wallet via verified Razorpay Test Mode Checkout for instant site material dispatches.
            </p>

            <div className="space-y-2">
              <label className="block font-bold text-slate-800">Select Amount</label>
              <div className="grid grid-cols-2 sm:grid-cols-4 gap-2">
                {[500, 1000, 2500, 5000].map((amt) => (
                  <button
                    key={amt}
                    type="button"
                    disabled={isBusy}
                    onClick={() => setTopupAmount(amt)}
                    className={`p-2.5 rounded-xl border text-center font-bold transition-all cursor-pointer disabled:opacity-50 ${
                      topupAmount === amt
                        ? 'border-brand-blue-600 bg-brand-blue-50 text-brand-blue-900 shadow-sm'
                        : 'border-slate-200 hover:border-slate-300 text-slate-700'
                    }`}
                  >
                    +{formatCurrency(amt)}
                  </button>
                ))}
              </div>
            </div>

            <div>
              <label className="block font-bold text-slate-800 mb-1">Custom Amount (₹)</label>
              <input
                type="number"
                data-testid="wallet-custom-amount-input"
                min={minLimit}
                max={maxLimit}
                disabled={isBusy}
                value={topupAmount}
                onChange={(e) => {
                  const val = e.target.value;
                  setTopupAmount(val === '' ? '' : Number(val));
                }}
                placeholder={`Enter amount (₹${minLimit} – ₹${maxLimit.toLocaleString('en-IN')})`}
                className="w-full p-2.5 border border-slate-200 rounded-xl font-bold focus:outline-none focus:border-brand-blue-500 disabled:bg-slate-50"
              />
              {amountValidationError && (
                <p className="mt-1.5 text-[11px] font-semibold text-rose-600">
                  {amountValidationError}
                </p>
              )}
            </div>

            {modalMessage && (
              <div
                role="status"
                data-testid="wallet-topup-status"
                className={`p-3 rounded-xl border text-xs font-semibold flex items-start gap-2 ${
                  flowState === 'FAILED'
                    ? 'bg-rose-50 border-rose-200 text-rose-800'
                    : flowState === 'CANCELLED' || flowState === 'PENDING'
                      ? 'bg-amber-50 border-amber-200 text-amber-900'
                      : 'bg-blue-50 border-blue-200 text-blue-900'
                }`}
              >
                <AlertCircle className="w-4 h-4 flex-shrink-0 mt-0.5" />
                <span>{modalMessage}</span>
              </div>
            )}

            <div className="flex flex-wrap gap-2 justify-end pt-2">
              <Button
                variant="ghost"
                size="sm"
                disabled={isBusy}
                onClick={closeTopupModal}
              >
                Cancel
              </Button>
              <Button
                variant="primary"
                size="sm"
                data-testid="wallet-proceed-payment-btn"
                isLoading={isBusy}
                disabled={Boolean(amountValidationError) || isBusy}
                onClick={handleProceedToRazorpay}
              >
                {isBusy
                  ? 'Processing Payment...'
                  : `Proceed to UPI Payment (${formatCurrency(Number(topupAmount) || 0)})`}
              </Button>
            </div>
          </div>
        </Modal>
      )}

      {/* Transaction Details Modal */}
      {selectedTx && (
        <Modal
          isOpen={true}
          onClose={() => setSelectedTx(null)}
          title="Transaction Details"
        >
          <div className="space-y-4 text-xs">
            <div className="p-4 rounded-2xl bg-slate-50 border border-slate-200 text-center space-y-1">
              <div className="text-slate-500 font-semibold uppercase tracking-wider text-[10px]">
                {selectedTx.type === 'CREDIT' ? 'Credit Amount' : 'Debit Amount'}
              </div>
              <div
                className={`text-3xl font-black ${
                  selectedTx.type === 'CREDIT' && isVerifiedCreditStatus(selectedTx.status)
                    ? 'text-emerald-700'
                    : selectedTx.type === 'CREDIT'
                      ? 'text-slate-500'
                      : 'text-slate-900'
                }`}
              >
                {selectedTx.type === 'CREDIT' ? '+' : '-'} {formatCurrency(selectedTx.amount)}
              </div>
              <span
                className={`inline-block text-[10px] font-bold px-2.5 py-0.5 rounded-full ${getStatusBadgeClasses(selectedTx.status)}`}
              >
                {selectedTx.status}
              </span>
            </div>

            <div className="divide-y divide-slate-100 border border-slate-100 rounded-xl overflow-hidden">
              <div className="p-3 flex justify-between gap-2 bg-white">
                <span className="text-slate-500">Transaction ID</span>
                <span className="font-mono font-bold text-slate-900 break-all text-right">{selectedTx.id}</span>
              </div>
              <div className="p-3 flex justify-between gap-2 bg-white">
                <span className="text-slate-500">Reference Number</span>
                <span className="font-mono font-bold text-slate-900">{selectedTx.referenceNumber}</span>
              </div>
              {selectedTx.razorpayOrderId && (
                <div className="p-3 flex justify-between gap-2 bg-white">
                  <span className="text-slate-500">Razorpay Order ID</span>
                  <span className="font-mono font-bold text-slate-800 break-all text-right">{selectedTx.razorpayOrderId}</span>
                </div>
              )}
              {selectedTx.razorpayPaymentId && (
                <div className="p-3 flex justify-between gap-2 bg-white">
                  <span className="text-slate-500">Razorpay Payment ID</span>
                  <span className="font-mono font-bold text-emerald-800 break-all text-right">{selectedTx.razorpayPaymentId}</span>
                </div>
              )}
              {(selectedTx.paymentChannelDetails || selectedTx.paymentMethod) && (
                <div className="p-3 flex justify-between gap-2 bg-white">
                  <span className="text-slate-500">Payment Method</span>
                  <span className="font-bold text-slate-800">
                    {selectedTx.paymentChannelDetails || selectedTx.paymentMethod}
                  </span>
                </div>
              )}
              {selectedTx.walletCreditRef && (
                <div className="p-3 flex justify-between gap-2 bg-white">
                  <span className="text-slate-500">Wallet Credit Ref</span>
                  <span className="font-mono font-bold text-emerald-700">{selectedTx.walletCreditRef}</span>
                </div>
              )}
              <div className="p-3 flex justify-between gap-2 bg-white">
                <span className="text-slate-500">Transaction Type</span>
                <span className="font-bold text-slate-800">
                  {selectedTx.category === 'REWARD' ? 'Product Purchase Reward' : selectedTx.category}
                </span>
              </div>
              {selectedTx.category === 'REWARD' && Number(selectedTx.rewardPoints || 0) > 0 && (
                <div className="p-3 flex justify-between gap-2 bg-amber-50/50">
                  <span className="text-amber-800 font-semibold">Reward Points Credited</span>
                  <span className="font-bold text-amber-900">
                    {Number(selectedTx.rewardPoints).toLocaleString('en-IN')} pts (= {formatCurrency(selectedTx.amount)})
                  </span>
                </div>
              )}
              <div className="p-3 flex justify-between gap-2 bg-white">
                <span className="text-slate-500">Date &amp; Time</span>
                <span className="text-slate-800">{new Date(selectedTx.createdAt).toLocaleString()}</span>
              </div>
              <div className="p-3 flex justify-between gap-2 bg-white">
                <span className="text-slate-500">Balance After Transaction</span>
                <span className="font-bold text-slate-900">{formatCurrency(selectedTx.balanceAfter)}</span>
              </div>
              {selectedTx.failureReason && (
                <div className="p-3 flex justify-between gap-2 bg-rose-50/60">
                  <span className="text-rose-700 font-semibold">Reason</span>
                  <span className="text-rose-800 text-right">{selectedTx.failureReason}</span>
                </div>
              )}
              {selectedTx.orderId && (
                <div className="p-3 flex justify-between gap-2 bg-white">
                  <span className="text-slate-500">Order ID</span>
                  <Link
                    to={`/account/orders/${encodeURIComponent(selectedTx.orderId)}`}
                    onClick={() => setSelectedTx(null)}
                    className="font-bold text-brand-blue-800 hover:underline"
                  >
                    #{selectedTx.orderId}
                  </Link>
                </div>
              )}
            </div>

            <div className="flex justify-end gap-2 pt-2">
              {(selectedTx.status === 'PENDING' || selectedTx.status === 'CREATED') &&
                selectedTx.category === 'TOPUP' && (
                  <Button
                    variant="secondary"
                    size="sm"
                    isLoading={reconcilingTxId === selectedTx.id}
                    onClick={() => handleManualReconcile(selectedTx.id)}
                  >
                    Check Payment Status
                  </Button>
                )}
              <Button variant="primary" size="sm" onClick={() => setSelectedTx(null)}>
                Close
              </Button>
            </div>
          </div>
        </Modal>
      )}
    </div>
  );
};
