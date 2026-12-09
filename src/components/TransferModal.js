import React, { useState, useEffect, forwardRef } from 'react';
import { XMarkIcon } from '@heroicons/react/24/outline';
import DatePicker from 'react-datepicker';
import 'react-datepicker/dist/react-datepicker.css';
import TagSelect from './TagSelect';
import AccountSelect from './AccountSelect';
import NumPad from './NumPad';
import useEscapeToClose from '../hooks/useEscapeToClose';
import { useLanguage } from '../i18n/LanguageContext';

const DateBtn = forwardRef(({ value, onClick, className }, ref) => (
  <button type="button" onClick={onClick} ref={ref} className={className}>
    {value}
  </button>
));

const TransferModal = ({ isOpen, onClose, onSave, transaction, tags, accounts }) => {
  useEscapeToClose(isOpen, onClose);
  const { t } = useLanguage();
  const [amount,        setAmount]        = useState('');
  const [tag,           setTag]           = useState('');
  const [date,          setDate]          = useState(new Date());
  const [notes,         setNotes]         = useState('');
  const [accountId,     setAccountId]     = useState('cash');
  const [toAccountId,   setToAccountId]   = useState('');

  useEffect(() => {
    if (!isOpen) return;
    if (transaction) {
      setAmount(String(transaction.amount ?? ''));
      setTag(transaction.tag ?? '');
      setDate(transaction.date ? new Date(transaction.date) : new Date());
      setNotes(transaction.notes ?? '');
      setAccountId(transaction.accountId ?? 'cash');
      setToAccountId(transaction.toAccountId ?? '');
    } else {
      setAmount('');
      setTag('');
      setDate(new Date());
      setNotes('');
      setAccountId('cash');
      setToAccountId('');
    }
  }, [isOpen, transaction]);

  const sameAccount = !!toAccountId && toAccountId === accountId;
  const canSave = !!amount && !!toAccountId && !sameAccount;

  const handleSave = () => {
    if (!canSave) return;
    onSave(transaction?.id ?? null, {
      amount: parseFloat(amount), tag, date: date?.toISOString(), notes, accountId, toAccountId,
    });
    onClose();
  };

  if (!isOpen) return null;

  return (
    <div className="fixed inset-0 z-[45] flex items-center justify-center p-4" role="dialog" aria-modal="true">
      <div className="absolute inset-0 bg-black/40" onClick={onClose} />

      <div className="relative w-full max-w-sm rounded-2xl bg-white dark:bg-gray-800 shadow-xl">
        <div className="flex items-center justify-between px-5 pt-5 pb-4 border-b border-gray-100 dark:border-gray-700">
          <h2 className="text-base font-semibold text-gray-800 dark:text-white">
            {transaction?.id ? t('transfer.editTitle') : t('transfer.addTitle')}
          </h2>
          <button
            onClick={onClose}
            aria-label="Close"
            className="p-1.5 rounded-lg text-gray-400 hover:bg-gray-100 dark:hover:bg-gray-700"
          >
            <XMarkIcon className="w-5 h-5" />
          </button>
        </div>

        <div className="px-5 pt-4 pb-5 space-y-4">
          <div>
            <label className="block text-xs font-medium text-gray-500 dark:text-gray-400 mb-1.5">{t('transfer.fromAccount')}</label>
            <AccountSelect accounts={accounts || []} value={accountId} onChange={setAccountId} />
          </div>

          <div>
            <label className="block text-xs font-medium text-gray-500 dark:text-gray-400 mb-1.5">{t('transfer.toAccount')}</label>
            <AccountSelect accounts={accounts || []} value={toAccountId} onChange={setToAccountId} />
            {sameAccount && (
              <p className="text-xs text-red-500 mt-1">{t('transfer.sameAccountError')}</p>
            )}
          </div>

          <div>
            <label className="block text-xs font-medium text-gray-500 dark:text-gray-400 mb-1.5">Category</label>
            <TagSelect tags={tags || []} value={tag} onChange={setTag} />
          </div>

          <div>
            <label className="block text-xs font-medium text-gray-500 dark:text-gray-400 mb-1.5">Date</label>
            <DatePicker
              selected={date}
              onChange={setDate}
              dateFormat="dd MMM yyyy"
              withPortal
              customInput={
                <DateBtn className="w-full text-left px-3 py-2.5 border border-gray-300 dark:border-gray-600 rounded-lg text-sm bg-gray-50 dark:bg-gray-700 text-gray-800 dark:text-gray-200" />
              }
            />
          </div>

          <div>
            <label className="block text-xs font-medium text-gray-500 dark:text-gray-400 mb-1.5">Amount</label>
            <NumPad value={amount} onChange={setAmount} placeholder="Enter amount" />
          </div>

          <div>
            <label className="block text-xs font-medium text-gray-500 dark:text-gray-400 mb-1.5">Note</label>
            <input
              type="text"
              value={notes}
              onChange={(e) => setNotes(e.target.value)}
              placeholder="Optional note"
              className="w-full px-3 py-2.5 text-sm border border-gray-300 dark:border-gray-600 rounded-lg bg-gray-50 dark:bg-gray-700 text-gray-800 dark:text-gray-200 focus:outline-none placeholder-gray-400 dark:placeholder-gray-500"
            />
          </div>
        </div>

        <div className="flex gap-2 px-5 pb-5">
          <button
            onClick={onClose}
            className="flex-1 py-2.5 rounded-xl bg-gray-100 dark:bg-gray-700 text-gray-700 dark:text-gray-200 text-sm font-medium"
          >
            Cancel
          </button>
          <button
            onClick={handleSave}
            disabled={!canSave}
            className="flex-1 py-2.5 rounded-xl bg-[var(--primary-500)] active:bg-[var(--primary-600)] text-white text-sm font-medium transition-colors disabled:opacity-40"
          >
            Save
          </button>
        </div>
      </div>
    </div>
  );
};

export default TransferModal;
