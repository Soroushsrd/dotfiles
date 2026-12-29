;;; init-lsp.el -*- lexical-binding:t ; -*-

;;;; Completion framework
(use-package vertico :init (vertico-mode))
(use-package savehist :init (savehist-mode))
(use-package marginalia :init (marginalia-mode))
(use-package orderless
  :init (setq completion-styles '(orderless basic)
              completion-category-overrides
              '((file (styles basic partial-completion)))))
(use-package consult :defer t)
(use-package embark :defer t)
(use-package embark-consult :after (embark consult))
(use-package corfu
  :init
  (setq global-corfu-minibuffer
        (lambda ()
          (not (or (bound-and-true-p vertico--input)
                   (eq (current-local-map) read-passwd-map)
                   (memq this-command
                         '(evil-ex
                           evil-ex-search-forward
                           evil-ex-search-backward
                           evil-ex-search-word-forward
                           evil-ex-search-word-backward))))))
  (global-corfu-mode)
  :config
  (setq corfu-auto t
        corfu-auto-delay 0.1
        corfu-auto-prefix 1
        corfu-cycle t
        corfu-popupinfo-delay '(0.5 . 0.2)
        ;; Don't replace text AFTER point (e.g. the `<usize>` in `Cell|<usize>`).
        corfu-preview-current nil)
  (corfu-popupinfo-mode)
  ;; Capf often returns the whole symbol as [beg,end] even when point is in
  ;; the middle; clamp end to point so the suffix after the cursor survives.
  (defun my/corfu-clamp-end (orig beg end table pred)
    (when (> end (point))
      (setq end (point-marker)))
    (funcall orig beg end table pred))
  (advice-add #'corfu--setup :around #'my/corfu-clamp-end))

(use-package cape
  :init
  (add-hook 'completion-at-point-functions #'cape-file)
  (add-hook 'completion-at-point-functions #'cape-dabbrev))


;;;; LSP — performance
(setq read-process-output-max (* 3 1024 1024)) ; 3mb, rust-analyzer is chatty

;;;; Snippets — Eglot only advertises LSP snippetSupport when yasnippet is
;;;; loaded. With it, completing a function inserts `foo(arg1, arg2)' with
;;;; TAB-able placeholders instead of just `foo'.
(use-package yasnippet
  :hook (eglot-managed-mode . yas-minor-mode))

;;;; LSP — Eglot
(use-package eglot
  :ensure nil ;; built-in
  ;; Eglot already turns on inlay hints + semantic tokens in
  ;; `eglot--maybe-activate-editing-mode'.  Do NOT add
  ;; `eglot-inlay-hints-mode' to `eglot-managed-mode-hook': that call
  ;; has no argument, so it toggles them back OFF right after enable.
  :hook ((rustic-mode   . eglot-ensure)
         (c-mode        . eglot-ensure)
         (c++-mode      . eglot-ensure)
         (c-ts-mode     . eglot-ensure)
         (c++-ts-mode   . eglot-ensure)
         (typst-ts-mode . eglot-ensure))
  :config
  (setq eglot-connect-timeout 60
        ;; Logging off. To debug a server: '(:size 2000000 :format short)
        eglot-events-buffer-config '(:size 0 :format short)
        eglot-sync-connect 10
        eglot-send-changes-idle-time 0.1)
  (setq-default eglot-workspace-configuration
                '(:rust-analyzer
                  (:inlayHints
                   (:typeHints (:enable t)
                               :closureReturnTypeHints (:enable "always")
                               :parameterHints (:enable t)
                               :chainingHints (:enable t)
                               :lifetimeElisionHints (:enable "skip_trivial")))
                  ;; ormolu is bundled with HLS; same formatter as in neovim
                  :haskell (:formattingProvider "ormolu")
                  ))
  ;; rust-analyzer and neocmakelsp come from eglot's defaults.
  (add-to-list 'eglot-server-programs
               '(typst-ts-mode . ("tinymist")))
  ;; One HLS serves both the sources and the .cabal file of a project.
  (add-to-list 'eglot-server-programs
               '((haskell-mode (haskell-cabal-mode :language-id "cabal"))
                 . ("haskell-language-server-wrapper" "--lsp")))
  (add-to-list 'eglot-server-programs
               '((c-mode c++-mode c-ts-mode c++-ts-mode) .
                 ("clangd"
                  "--background-index"
                  "--clang-tidy"
                  "--completion-style=detailed"
                  "--header-insertion=iwyu"
                  "--header-insertion-decorators=1"
                  "--fallback-style=llvm"
                  "--query-driver=/usr/bin/g++-*,/usr/bin/clang++-*"))))

;; Wrap every eglot server in emacs-lsp-booster (cargo install
;; --git https://github.com/blahgeek/emacs-lsp-booster): it buffers the
;; server's output off the main thread so Emacs doesn't stall on big replies.
;; io-only: Emacs 30+'s native JSON parser is fast, so only use it for I/O.
(use-package eglot-booster
  :vc (:url "https://github.com/jdtsmith/eglot-booster" :rev :newest)
  :after eglot
  :if (executable-find "emacs-lsp-booster")
  :config
  (setq eglot-booster-io-only t)
  (eglot-booster-mode))

(with-eval-after-load 'eglot
  (set-face-attribute 'eglot-inlay-hint-face nil :foreground "#54546D" :height 0.8)

  ;; Emacs 31's eglot ignores workspace/semanticTokens/refresh (clangd/lean
  ;; spam it). rust-analyzer sends one after indexing; without a flush the
  ;; buffer keeps treesit colors until an edit forces a re-request — the
  ;; "touch file then revert" workaround.
  (cl-defmethod eglot-handle-request :after
    (server (_method (eql workspace/semanticTokens/refresh)))
    (when-let* ((info (eglot--server-info server))
                (name (plist-get info :name))
                ((string-match-p "rust-analyzer" name)))
      (dolist (buf (eglot--managed-buffers server))
        (when (buffer-live-p buf)
          (with-current-buffer buf
            (setq eglot--semtok-state nil)
            (when (bound-and-true-p eglot-inlay-hints-mode)
              (eglot--update-hints-1 (point-min) (point-max)))
            (font-lock-flush)))))

  ;; Eglot 1.24 (Emacs 31) always applies InsertReplaceEdit's *replace*
  ;; range, which eats the next token: completing `Cell` in `Cell|<usize>`
  ;; becomes `Cellize>`. Eglot 1.25 adds `eglot-completion-replace-semantics';
  ;; this is the same idea for 1.24 — clamp completion edits to end at the
  ;; CAPF boundary (point when completion started).
  (defvar my/eglot--clamp-completion-end nil
    "When non-nil, shorten completion text edits so they end here.")
  (defun my/eglot-range-region-clamp (region)
    (when (and my/eglot--clamp-completion-end (consp region)
               (number-or-marker-p (car region))
               (number-or-marker-p (cdr region))
               (<= (car region) my/eglot--clamp-completion-end)
               (> (cdr region) my/eglot--clamp-completion-end))
      (setcdr region my/eglot--clamp-completion-end))
    region)
  (advice-add #'eglot-range-region :filter-return #'my/eglot-range-region-clamp)
  (defun my/eglot-completion-insert-semantics (orig &rest args)
    (when-let* ((ret (apply orig args)))
      (let* ((capf-end (nth 1 ret))
             (props (copy-sequence (nthcdr 3 ret)))
             (exit (plist-get props :exit-function)))
        (when exit
          (setf (plist-get props :exit-function)
                (lambda (proxy status)
                  (let ((my/eglot--clamp-completion-end capf-end))
                    (funcall exit proxy status)))))
        (append (list (nth 0 ret) (nth 1 ret) (nth 2 ret)) props))))
  (advice-add #'eglot-completion-at-point :around
              #'my/eglot-completion-insert-semantics)))

;;;; Eldoc + eldoc-box
(use-package eldoc
  :ensure nil
  :config
  (setq eldoc-echo-area-use-multiline-p t
        eldoc-echo-area-prefer-doc-buffer nil
        eldoc-idle-delay 0.1))

(add-to-list 'display-buffer-alist
             '("\\`\\*eldoc\\(\\*\\| for \\)"
               (display-buffer-no-window)
               (allow-no-window . t)))


(use-package eldoc-box
  :after eldoc
  :config
  (setq eldoc-box-max-pixel-width
        (lambda () (if (display-graphic-p) 800 (max 40 (- (frame-width) 8))))
        eldoc-box-max-pixel-height
        (lambda () (if (display-graphic-p) 600 (max 8 (/ (frame-height) 3))))
        eldoc-box-offset '(16 16 16))
  ;; visible cursor inside the child frame (upstream sets cursor-type to nil)
  (setf (alist-get 'cursor-type eldoc-box-frame-parameters) 'box))

(defun my/eldoc-box-offset (fn &rest args)
  (let ((eldoc-box-offset (if (display-graphic-p) '(16 16 16) '(2 2 1))))
    (apply fn args)))

(advice-add 'eldoc-box--default-upper-corner-position-function
            :around #'my/eldoc-box-offset)

;; Upstream measures with `window-text-pixel-size' and clamps against
;; (- (frame-pixel-width parent) 32). On a TTY those units are character
;; cells, so the box collapses to one row. Count visible lines instead.
(defun my/eldoc-box--tty-geometry (frame window)
  (let* ((parent (frame-parent frame))
         (max-w (max 20 (- (frame-width parent) 6)))
         (max-h (max 4  (- (frame-height parent) 6)))
         (dims (with-current-buffer (window-buffer window)
                 (save-excursion
                   (goto-char (point-min))
                   (let ((n 0) (w 0))
                     (while (not (eobp))
                       (unless (invisible-p (line-beginning-position))
                         (setq n (1+ n)
                               w (max w (- (line-end-position)
                                           (line-beginning-position)))))
                       (forward-line 1))
                     (cons n w)))))
         (height (max 1 (min max-h (car dims))))
         (width  (max 10 (min max-w (+ 2 (cdr dims)))))
         (frame-resize-pixelwise t)
         (pos (funcall eldoc-box-position-function width height)))
    (set-frame-size frame width height t)
    (set-frame-position frame (car pos) (cdr pos))))

(define-advice eldoc-box--update-childframe-geometry
    (:around (fn frame window) tty-safe)
  (if (display-graphic-p frame)
      (funcall fn frame window)
    (my/eldoc-box--tty-geometry frame window)))
(defun my/lsp-doc-at-point ()
  "Render `eldoc-doc-buffer' in a child frame; focus it if already shown."
  (interactive)
  (if (eldoc-box--frame-visible-p)
      (eldoc-box-focus-frame)
    (eldoc)
    (run-at-time
     0.15 nil
     (lambda ()
       (let ((doc (and (buffer-live-p eldoc--doc-buffer)
                       (with-current-buffer eldoc--doc-buffer
                         (buffer-substring (point-min) (point-max))))))
         (cond
          ((null doc) (message "No documentation at point"))
          ((or (display-graphic-p) (featurep 'tty-child-frames))
           (let ((eldoc-box-position-function eldoc-box-at-point-position-function))
             (eldoc-box--display doc)
             (setq eldoc-box--help-at-point-last-point (point))
             (run-with-timer 0.1 nil #'eldoc-box--help-at-point-cleanup)))
          (t (eldoc-doc-buffer t))))))))

(when (featurep 'tty-child-frames)
  (standard-display-unicode-special-glyphs)
  (tty-tip-mode 1))          ; tooltips in the terminal

(unless (display-graphic-p)
  (prettify-special-glyphs-mode 1))  ; nicer truncation/continuation glyphs


(with-eval-after-load 'evil
  (with-eval-after-load 'eglot
    (evil-define-key 'normal eglot-mode-map
      (kbd "K") #'my/lsp-doc-at-point)))

(provide 'init-lsp)
;;; init-lsp.el ends here
