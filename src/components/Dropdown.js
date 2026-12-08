import React, { useState, useRef, useEffect } from 'react';
import { ChevronDownIcon } from '@heroicons/react/24/outline';
import { CheckIcon } from '@heroicons/react/20/solid';
import useEscapeToClose from '../hooks/useEscapeToClose';

/**
 * Compact custom select — a trigger button + an anchored popover list,
 * replacing native <select> (whose option list can't be themed) while
 * staying lighter-weight than the full bottom-sheet pickers (TagSelect,
 * AccountSelect) used for the form's primary tag/account fields.
 */
const Dropdown = ({ value, options, onChange, renderTrigger, align = 'left', triggerClassName, panelClassName = '' }) => {
  const [open, setOpen] = useState(false);
  const ref = useRef(null);
  useEscapeToClose(open, () => setOpen(false));

  useEffect(() => {
    if (!open) return;
    const onPointerDown = (e) => { if (ref.current && !ref.current.contains(e.target)) setOpen(false); };
    document.addEventListener('mousedown', onPointerDown);
    return () => document.removeEventListener('mousedown', onPointerDown);
  }, [open]);

  const selected = options.find((o) => o.value === value);

  return (
    <div className="relative inline-block" ref={ref}>
      <button
        type="button"
        onClick={() => setOpen((o) => !o)}
        aria-haspopup="listbox"
        aria-expanded={open}
        className={triggerClassName}
      >
        {renderTrigger ? renderTrigger(selected) : <span>{selected?.label}</span>}
        <ChevronDownIcon className="w-3.5 h-3.5 text-gray-400 flex-shrink-0" />
      </button>

      {open && (
        <div
          role="listbox"
          className={`absolute z-30 mt-1 ${align === 'right' ? 'right-0' : 'left-0'} max-h-60 overflow-y-auto rounded-lg border border-gray-200 dark:border-gray-700 bg-white dark:bg-gray-800 shadow-lg py-1 ${panelClassName}`}
        >
          {options.map((o) => (
            <button
              key={o.value}
              type="button"
              role="option"
              aria-selected={o.value === value}
              onClick={() => { onChange(o.value); setOpen(false); }}
              className={`w-full flex items-center justify-between gap-3 px-3 py-1.5 text-left text-sm whitespace-nowrap hover:bg-gray-50 dark:hover:bg-gray-700 ${
                o.value === value ? 'text-[var(--primary-600)] dark:text-[var(--primary-400)] font-medium' : 'text-gray-700 dark:text-gray-200'
              }`}
            >
              <span className="flex items-center gap-1.5">{o.icon}{o.label}</span>
              {o.value === value && <CheckIcon className="w-4 h-4 flex-shrink-0" />}
            </button>
          ))}
        </div>
      )}
    </div>
  );
};

export default Dropdown;
