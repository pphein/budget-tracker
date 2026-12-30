import React from 'react';
import useEscapeToClose from '../hooks/useEscapeToClose';

const InfoModal = ({ isOpen, message, onClose }) => {
  useEscapeToClose(isOpen, onClose);
  if (!isOpen) return null;
  return (
    <div className="fixed inset-0 flex items-center justify-center bg-black/40 z-50" role="dialog" aria-modal="true">
      <div className="bg-white dark:bg-gray-800 rounded-lg shadow-lg p-6 max-w-sm w-full mx-4">
        <h2 className="text-lg font-bold mb-4 text-(--primary-600)">Information</h2>
        <p className="mb-4 text-gray-700 dark:text-gray-300">{message}</p>
        <div className="flex justify-end">
          <button
            onClick={onClose}
            className="px-4 py-2 bg-(--primary-500) text-white rounded-sm hover:bg-(--primary-600)"
          >
            OK
          </button>
        </div>
      </div>
    </div>
  );
};

export default InfoModal;
