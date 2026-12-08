import { useEffect } from 'react';

/** Closes the caller's modal/sheet when Escape is pressed while it's open. */
const useEscapeToClose = (isOpen, onClose) => {
  useEffect(() => {
    if (!isOpen) return;
    const handler = (e) => { if (e.key === 'Escape') onClose(); };
    document.addEventListener('keydown', handler);
    return () => document.removeEventListener('keydown', handler);
  }, [isOpen, onClose]);
};

export default useEscapeToClose;
