import React from 'react';
import { Dialog } from '@headlessui/react';

/** Generic confirm/cancel dialog for destructive or hard-to-reverse actions. */
const ConfirmModal = ({ isOpen, onClose, onConfirm, title, message, confirmLabel = 'Confirm', danger = true }) => (
  <Dialog open={isOpen} onClose={onClose} className="relative z-[60]">
    <div className="fixed inset-0 bg-black/40" aria-hidden="true" />
    <div className="fixed inset-0 flex items-center justify-center p-4">
      <Dialog.Panel className="w-full max-w-sm rounded-xl bg-white dark:bg-gray-800 p-6 shadow-xl">
        <Dialog.Title className="text-lg font-bold text-gray-800 dark:text-white mb-2">
          {title}
        </Dialog.Title>
        <p className="text-sm text-gray-500 dark:text-gray-400 mb-5">{message}</p>
        <div className="flex justify-end gap-2">
          <button
            onClick={onClose}
            className="px-4 py-2 rounded-lg bg-gray-100 dark:bg-gray-700 text-gray-700 dark:text-gray-200 text-sm font-medium"
          >
            Cancel
          </button>
          <button
            onClick={onConfirm}
            className={`px-4 py-2 rounded-lg text-white text-sm font-medium ${
              danger ? 'bg-red-500 hover:bg-red-600' : 'bg-[var(--primary-500)] hover:bg-[var(--primary-600)]'
            }`}
          >
            {confirmLabel}
          </button>
        </div>
      </Dialog.Panel>
    </div>
  </Dialog>
);

export default ConfirmModal;
