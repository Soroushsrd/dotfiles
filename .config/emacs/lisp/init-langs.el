;; init-langs.el -*- lexical-binding: t; -*-

;;;; Code:
;;;; Format on save
;; Each formatter is added to `before-save-hook' buffer-locally from its mode
;; hook, so saving a buffer only runs the formatter for that buffer's mode.
(defun my/format-on-save (fn &rest mode-hooks)
  "Run FN before saving buffers whose major mode runs one of MODE-HOOKS."
  (dolist (hook mode-hooks)
    (add-hook hook (lambda () (add-hook 'before-save-hook fn nil t)))))

(defun my/eglot-format-on-save ()
  "Format the buffer through its eglot server, if it has one."
  (when (and (fboundp 'eglot-managed-p) (eglot-managed-p))
    (eglot-format-buffer)))

;;;; Language modes
;;;; QML / quickshell
(defun my/qml-setup ()
  "Buffer-local tweaks for QML."
  (setq-local electric-indent-chars '(?\n ?\( ?\) ?{ ?} ?\[ ?\] ?\; ?,)))

(use-package qml-ts-mode
  :vc (:url "https://github.com/xhcoding/qml-ts-mode" :rev :newest)
  :ensure t
  :mode "\\.qml\\'"
  :hook (qml-ts-mode . my/qml-setup)
  :config
  (setq qml-ts-mode-indent-offset 4))

;; quickshell's qmldir files
(add-to-list 'auto-mode-alist '("\\(?:\\`\\|/\\)qmldir\\'" . conf-unix-mode))

;;;; Go (built-in go-ts-mode; grammars: go, gomod, gowork)
(add-hook 'go-ts-mode-hook #'my/go-setup)
(add-hook 'go-mod-ts-mode-hook #'eglot-ensure)
(add-hook 'go-work-ts-mode-hook #'eglot-ensure)

(defun my/go-setup ()
  "Enable Go indentation, formatting, and language server support."
  (setq-local tab-width 8
              indent-tabs-mode t
              flycheck-eglot-exclusive t)
  ;; gopls formats; import organization stays manual.
  (add-hook 'before-save-hook #'my/eglot-format-on-save -10 t)
  (eglot-ensure))
;;;; OCaml
(use-package tuareg
  :mode (("\\.mli?\\'" . tuareg-mode)
         ("\\.eliomi?\\'" . tuareg-mode))
  :config
  (setq tuareg-indent-align-with-first-arg t
        tuareg-match-patterns-aligned t))

(use-package dune)  ; dune / dune-project files

(use-package utop
  :hook (tuareg-mode . utop-minor-mode)
  :config
  (setq utop-command "opam exec -- dune utop . -- -emacs"))

;; OCaml formats via eglot (ocamllsp → ocamlformat), see "Format on save".
(defun my/dune-fmt-on-save ()
  "Format dune files via `dune format-dune-file'."
    (let ((tmp (make-temp-file "dune-fmt")))
      (unwind-protect
          (when (zerop (call-process-region (point-min) (point-max)
                                            "dune" nil `((:file ,tmp) nil) nil
                                            "format-dune-file"))
            (let ((pos (point)))
              (erase-buffer)
              (insert-file-contents tmp)
              (goto-char (min pos (point-max)))))
      (delete-file tmp))))
(my/format-on-save #'my/dune-fmt-on-save 'dune-mode-hook)

;; CMake and TOML use the built-in cmake-ts-mode and toml-ts-mode, which
;; register their own file associations.
(use-package tla-ts-mode
  :vc (:url "https://github.com/Davidbrcz/tla-ts-mode" :rev :newest)
  :mode "\\.tla\\'"
  :ensure t
  :config
  (setq treesit-load-name-override-list '((tla "libtree-sitter-tlaplus" "tree_sitter_tlaplus"))))

(use-package rustic
  :init (setq rustic-lsp-client 'eglot))
;;;; Typst
(use-package typst-ts-mode
  :mode "\\.typ\\'"
  :custom
  (typst-ts-watch-options '("--open"))     ; C-c C-c w: live-recompile + open PDF
  (typst-ts-mode-enable-raw-blocks-highlight t))

;; Typst formats via eglot (tinymist → typstyle), see "Format on save".


;;;; Lean 4
;; lean4-mode is built on lsp-mode (not eglot) because its goal/info view
;; relies on Lean's LSP extensions. lsp-mode is only started from
;; lean4-mode, so every other language stays on eglot.
(use-package lsp-mode
  :commands (lsp lsp-deferred)
  :init
  (setq lsp-keymap-prefix "C-c l"
        lsp-headerline-breadcrumb-enable nil
        lsp-inlay-hint-enable t)
  :config
  (set-face-attribute 'lsp-inlay-hint-face nil :foreground "#54546D" :height 0.8))

;; lsp-mode has no handler for `workspace/inlayHint/refresh', which the Lean
;; server sends while elaborating, so each one logged an "Unknown request
;; method" warning. Answer it and re-fetch hints in the visible Lean buffers.
(defun my/lean4-inlay-hint-refresh (workspace _params)
  (dolist (buf (lsp--workspace-buffers workspace))
    (when-let* (((bufferp buf))
                (win (get-buffer-window buf)))
      (with-current-buffer buf
        (when (bound-and-true-p lsp-inlay-hints-mode)
          (lsp-update-inlay-hints (window-start win) (window-end win t))))))
  nil)

(defun my/lean4-fmt-on-save ()
  "Format the current Lean buffer via lean-fmt's language server."
  (when (and (bound-and-true-p lsp-managed-mode)
             (lsp-feature? "textDocument/formatting"))
    (lsp-format-buffer)))

(use-package lean4-mode
  :vc (:url "https://github.com/leanprover-community/lean4-mode.git"
            :rev :last-release)
  :commands lean4-mode
  :mode ("\\.lean\\'" . lean4-mode)
  :hook (lean4-mode . lsp-deferred)
  :init
  ;; VS Code completes a partial abbreviation (\fo -> \forall); Emacs's quail
  ;; input method only matches exact keys. Add the short forms the Lean
  ;; guides use that abbreviations.json lacks. Must be set before
  ;; lean4-input loads.
  (setq lean4-input-user-translations
        '(("fo" "∀")
          ("intersect" "∩")
          ("s" "σ")))
  :config
  (puthash "workspace/inlayHint/refresh" #'my/lean4-inlay-hint-refresh
           (lsp--client-request-handlers (gethash 'lean4-lsp lsp-clients)))
  ;; Formatting: Lean's server has none. lean-fmt (built from
  ;; github.com/jcreinhold/lean-fmt at the tag matching the toolchain, then
  ;; `make install' into ~/.local/bin) runs its own LSP server beside it; as
  ;; the only server with a formatting provider, it serves `lsp-format-buffer'.
  (when (executable-find "lean-fmt")
    (lsp-register-client
     (make-lsp-client
      :new-connection (lsp-stdio-connection '("lean-fmt" "lsp"))
      :major-modes '(lean4-mode)
      :server-id 'lean-fmt
      :priority 0
      :add-on? t
      :initialization-options (lambda () (list :debounceMs 150))))
    (my/format-on-save #'my/lean4-fmt-on-save 'lean4-mode-hook))
  (with-eval-after-load 'evil
    (evil-define-key 'normal lean4-mode-map
      (kbd "K") #'lsp-describe-thing-at-point)))

;;;; Racket
(use-package racket-mode
  :if (executable-find "racket")
  :mode ("\\.rkt\\'" . racket-mode)
  :hook ((racket-mode . racket-xp-mode)          ; background check + xref + eldoc
         (racket-repl-mode . racket-xp-mode))
  :config
  (setq racket-show-functions '(racket-show-echo-area))) ; hints in echo area, not overlays

;;;; Local lisp
(defun my/elisp-format-on-save ()
  "Re-indent the whole buffer (emacs-lisp-mode only, not *scratch*)."
  (when (eq major-mode 'emacs-lisp-mode)
    (indent-region (point-min) (point-max))))
(my/format-on-save #'my/elisp-format-on-save 'emacs-lisp-mode-hook)

(require 'cpp-templates)
(setq cpp-template-author-name "Soroosh Sardashti"
      cpp-template-author-email "sardashtisoroosh@gmail.com"
      cpp-template-std-version "c++23")

(require 'cargo-toml-helper)
(setq cargo-toml-helper-show-inline-versions t)
;; conf-toml-mode is the fallback if the toml grammar is ever missing.
(dolist (hook '(toml-ts-mode-hook conf-toml-mode-hook))
  (add-hook hook #'cargo-toml-helper-setup))  ; also adds crate-name completion

;;;; Auto-actions on save
(my/format-on-save #'my/eglot-format-on-save
                   'rust-ts-mode-hook 'rustic-mode-hook             ; rust-analyzer
                   'c-mode-hook 'c++-mode-hook                      ; clangd
                   'c-ts-mode-hook 'c++-ts-mode-hook
                   'tuareg-mode-hook                                ; ocamllsp
                   'typst-ts-mode-hook)                             ; tinymist

(defun my/racket-fmt-on-save ()
  "Indent whole Racket buffer on save."
  (indent-region (point-min) (point-max)))
(my/format-on-save #'my/racket-fmt-on-save 'racket-mode-hook)

(defun my/auto-cmake-on-save ()
  "Regenerate build files when CMakeLists.txt is saved."
  (when (and (buffer-file-name)
             (string-match-p "CMakeLists\\.txt$" (buffer-file-name)))
    (let* ((project-root (locate-dominating-file default-directory "CMakeLists.txt"))
           (default-directory (or project-root default-directory)))
      (message "Running cmake -B build...")
      (make-process
       :name "cmake-rebuild"
       :buffer "*CMake*"
       :command '("cmake" "-B" "build" "-DCMAKE_EXPORT_COMPILE_COMMANDS=ON")
       :sentinel (lambda (_proc event)
                   (when (string-match-p "finished" event)
                     (message "CMake finished, restarting Eglot...")
                     (dolist (buf (buffer-list))
                       (with-current-buffer buf
                         (when (and (derived-mode-p 'c-mode 'c++-mode 'c-ts-mode 'c++-ts-mode)
                                    (fboundp 'eglot-managed-p)
                                    (eglot-managed-p))
                           (eglot-reconnect (eglot-current-server)))))))))))

(defvar my/qmlformat (or (executable-find "qmlformat")
                         (executable-find "qmlformat6")))

(defun my/qml-fmt-on-save ()
  "Format the current QML buffer via qmlformat."
  (when my/qmlformat
    (let ((tmp (make-temp-file "qmlfmt" nil ".qml")))
      (unwind-protect
          (progn
            (write-region (point-min) (point-max) tmp nil 'silent)
            (when (zerop (call-process my/qmlformat nil nil nil "-i" tmp))
              (let ((pos (point)))
                (erase-buffer)
                (insert-file-contents tmp)
                (goto-char (min pos (point-max))))))
        (delete-file tmp)))))

(my/format-on-save #'my/qml-fmt-on-save 'qml-ts-mode-hook)
(add-hook 'cmake-ts-mode-hook
          (lambda () (add-hook 'after-save-hook #'my/auto-cmake-on-save nil t)))

(provide 'init-langs)
;;; init-langs.el ends here
