import React, { useState, useEffect } from 'react';
import { XMarkIcon, QrCodeIcon } from '@heroicons/react/24/outline';
import { applyQrPayload, applyTxnsQrPayload } from '../utils/qrShare';
import { useLanguage } from '../i18n/LanguageContext';
import QRScannerModal from './QRScannerModal';
import useEscapeToClose from '../hooks/useEscapeToClose';

const intlFmt = new Intl.NumberFormat();

const QRImportModal = ({ isOpen, onClose, onImported }) => {
  useEscapeToClose(isOpen, onClose);
  const { t } = useLanguage();
  const [text, setText] = useState('');
  const [error, setError] = useState('');
  const [busy, setBusy] = useState(false);
  const [txnPreview, setTxnPreview] = useState(null); // parsed { tx: [...] } once a txns payload is detected
  const [isScannerOpen, setIsScannerOpen] = useState(false);

  useEffect(() => {
    if (isOpen) { setText(''); setError(''); setBusy(false); setTxnPreview(null); setIsScannerOpen(false); }
  }, [isOpen]);

  if (!isOpen) return null;

  const handleTextChange = (value) => {
    setText(value);
    setError('');
    if (!value.trim()) { setTxnPreview(null); return; }
    try {
      const data = JSON.parse(value.trim());
      setTxnPreview(data.kind === 'txns' && Array.isArray(data.tx) ? data : null);
    } catch {
      setTxnPreview(null);
    }
  };

  const handleImport = async () => {
    setBusy(true);
    setError('');
    try {
      if (txnPreview) {
        await applyTxnsQrPayload(text.trim());
      } else {
        await applyQrPayload(text.trim());
      }
      onImported?.(txnPreview ? 'txns' : 'config');
      onClose();
    } catch {
      setError(txnPreview ? 'Could not import these transactions' : 'That doesn\'t look like a valid setup code');
    } finally {
      setBusy(false);
    }
  };

  return (
    <div className="fixed inset-0 z-[100] flex items-end justify-center" role="dialog" aria-modal="true">
      <div className="absolute inset-0 bg-black/40" onClick={onClose} />
      <div className="relative w-full max-w-lg bg-white dark:bg-gray-900 rounded-t-2xl">
        <div className="flex items-center justify-between px-4 pt-4 pb-3 border-b border-gray-100 dark:border-gray-800">
          <h2 className="text-base font-semibold text-gray-800 dark:text-white">{t('qr.importTitle')}</h2>
          <button onClick={onClose} aria-label="Close" className="p-1.5 rounded-lg text-gray-400 hover:bg-gray-100 dark:hover:bg-gray-700">
            <XMarkIcon className="w-5 h-5" />
          </button>
        </div>

        <div className="px-4 py-5 space-y-4">
          <p className="text-sm text-gray-500 dark:text-gray-400">
            {txnPreview
              ? 'Paste the text copied from another device\'s "Share Transactions" screen. This adds the listed transactions to your own list.'
              : t('qr.importDesc')}
          </p>
          <button
            onClick={() => setIsScannerOpen(true)}
            className="w-full flex items-center justify-center gap-2 py-3 rounded-xl bg-gray-100 dark:bg-gray-800 text-gray-700 dark:text-gray-200 text-sm font-semibold"
          >
            <QrCodeIcon className="w-4 h-4" /> {t('qr.scanButton')}
          </button>

          <textarea
            value={text}
            onChange={(e) => handleTextChange(e.target.value)}
            rows={5}
            placeholder={t('qr.importPlaceholder')}
            className="w-full px-3 py-2.5 text-sm border border-gray-300 dark:border-gray-600 rounded-lg bg-white dark:bg-gray-800 text-gray-700 dark:text-gray-200 focus:outline-none focus:border-[var(--primary-400)] font-mono"
          />

          {txnPreview && (
            <div className="overflow-x-auto">
              <p className="text-xs font-semibold text-gray-500 dark:text-gray-400 uppercase tracking-wide mb-1">
                Preview ({txnPreview.tx.length} transaction{txnPreview.tx.length !== 1 ? 's' : ''})
              </p>
              <table className="w-full text-xs border-collapse">
                <thead>
                  <tr className="bg-gray-50 dark:bg-gray-800">
                    <th className="border border-gray-200 dark:border-gray-700 px-2 py-1 text-left">Category</th>
                    <th className="border border-gray-200 dark:border-gray-700 px-2 py-1 text-right">Amount</th>
                    <th className="border border-gray-200 dark:border-gray-700 px-2 py-1 text-left">Date</th>
                  </tr>
                </thead>
                <tbody>
                  {txnPreview.tx.slice(0, 5).map((row, i) => (
                    <tr key={i}>
                      <td className="border border-gray-200 dark:border-gray-700 px-2 py-1 text-gray-600 dark:text-gray-400">{row.g}</td>
                      <td className="border border-gray-200 dark:border-gray-700 px-2 py-1 text-right text-gray-600 dark:text-gray-400">{intlFmt.format(row.a)}</td>
                      <td className="border border-gray-200 dark:border-gray-700 px-2 py-1 text-gray-600 dark:text-gray-400 whitespace-nowrap">{row.d}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
              {txnPreview.tx.length > 5 && (
                <p className="text-xs text-gray-400 dark:text-gray-500 mt-1">…and {txnPreview.tx.length - 5} more</p>
              )}
            </div>
          )}

          {error && <p className="text-xs text-red-500 text-center">{error}</p>}
          <button
            onClick={handleImport}
            disabled={busy || !text.trim()}
            className="w-full py-3 rounded-xl bg-[var(--primary-500)] active:bg-[var(--primary-600)] text-white text-sm font-semibold disabled:opacity-40"
          >
            {busy ? 'Importing…' : txnPreview ? `Import ${txnPreview.tx.length} transaction${txnPreview.tx.length !== 1 ? 's' : ''}` : t('qr.import')}
          </button>
        </div>
      </div>

      <QRScannerModal
        isOpen={isScannerOpen}
        onClose={() => setIsScannerOpen(false)}
        onScanned={(data) => {
          setIsScannerOpen(false);
          handleTextChange(data);
        }}
      />
    </div>
  );
};

export default QRImportModal;
