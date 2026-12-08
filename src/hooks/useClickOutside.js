import { useEffect } from 'react';

/** Calls `onOutside` on any pointerdown outside `ref`'s element, while `enabled`. */
const useClickOutside = (ref, onOutside, enabled = true) => {
  useEffect(() => {
    if (!enabled) return;
    const onPointerDown = (e) => { if (ref.current && !ref.current.contains(e.target)) onOutside(); };
    document.addEventListener('mousedown', onPointerDown);
    return () => document.removeEventListener('mousedown', onPointerDown);
  }, [enabled, ref, onOutside]);
};

export default useClickOutside;
