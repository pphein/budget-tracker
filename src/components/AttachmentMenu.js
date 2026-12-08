import React, { useState, useRef } from 'react';
import { PaperClipIcon, CameraIcon, PhotoIcon } from '@heroicons/react/24/outline';
import useEscapeToClose from '../hooks/useEscapeToClose';
import useClickOutside from '../hooks/useClickOutside';

/**
 * Single attachment trigger — tapping it reveals a small menu to choose
 * Camera vs Gallery, instead of showing both as separate always-visible
 * buttons.
 */
const AttachmentMenu = ({
  onCamera, onGallery, hasAttachment, triggerClassName, iconClassName = 'w-5 h-5',
  align = 'left', renderTrigger, label = 'Add photo', disabled = false,
}) => {
  const [open, setOpen] = useState(false);
  const ref = useRef(null);
  useEscapeToClose(open, () => setOpen(false));
  useClickOutside(ref, () => setOpen(false), open);

  const choose = (action) => {
    setOpen(false);
    action();
  };

  return (
    <div className="relative inline-block" ref={ref}>
      <button
        type="button"
        onClick={() => setOpen((o) => !o)}
        disabled={disabled}
        title={label}
        aria-label={label}
        aria-haspopup="menu"
        aria-expanded={open}
        className={triggerClassName ?? `p-2 rounded-lg border flex-shrink-0 ${hasAttachment ? 'border-[var(--primary-500)] text-[var(--primary-500)]' : 'border-gray-300 dark:border-gray-600 text-gray-400 dark:text-gray-500'}`}
      >
        {renderTrigger ? renderTrigger() : <PaperClipIcon className={iconClassName} />}
      </button>

      {open && (
        <div
          role="menu"
          className={`absolute z-30 mt-1 ${align === 'right' ? 'right-0' : 'left-0'} min-w-[140px] rounded-lg border border-gray-200 dark:border-gray-700 bg-white dark:bg-gray-800 shadow-lg py-1`}
        >
          <button
            type="button"
            role="menuitem"
            onClick={() => choose(onCamera)}
            className="w-full flex items-center gap-2 px-3 py-2 text-left text-sm whitespace-nowrap text-gray-700 dark:text-gray-200 hover:bg-gray-50 dark:hover:bg-gray-700"
          >
            <CameraIcon className="w-4 h-4 flex-shrink-0" />
            Camera
          </button>
          <button
            type="button"
            role="menuitem"
            onClick={() => choose(onGallery)}
            className="w-full flex items-center gap-2 px-3 py-2 text-left text-sm whitespace-nowrap text-gray-700 dark:text-gray-200 hover:bg-gray-50 dark:hover:bg-gray-700"
          >
            <PhotoIcon className="w-4 h-4 flex-shrink-0" />
            Gallery
          </button>
        </div>
      )}
    </div>
  );
};

export default AttachmentMenu;
