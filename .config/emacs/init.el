;; init.el -*- lexical-binding: t; -*-

(setq shell-file-name "/bin/bash")
(setq explicit-shell-file-name "/bin/bash")
;;; Custom file — keep machine-generated junk out of init.el
(setq custom-file (expand-file-name "custom.el" user-emacs-directory))
(add-to-list 'custom-theme-load-path (expand-file-name "themes/" user-emacs-directory))
(add-to-list 'load-path              (expand-file-name "themes/" user-emacs-directory))
(load custom-file 'noerror)

(defun my/add-to-path (dir)
  "Prepend DIR to `exec-path' and $PATH when DIR exists and isn't there yet.
Emacs launched from the desktop doesn't inherit the login shell's PATH."
  (let ((dir (expand-file-name dir)))
    (when (file-directory-p dir)
      (add-to-list 'exec-path dir)
      (unless (member dir (split-string (or (getenv "PATH") "") path-separator))
        (setenv "PATH" (concat dir path-separator (getenv "PATH")))))))

;; Later entries end up first on PATH.
(dolist (dir '("~/.local/share/nvim/mason/bin"
               "~/.local/bin"
               "~/.cargo/bin"      ; emacs-lsp-booster
               "~/.elan/bin"       ; lean, lake
               "~/.cabal/bin"      ; `cabal install'ed tools (e.g. hoogle)
               "~/.ghcup/bin"))    ; ghc, cabal, stack, haskell-language-server
  (my/add-to-path dir))


;;;; Package setup
;; Packages are activated before init.el by `package-quickstart' (early-init.el).
;; After installing/updating outside package.el, run M-x package-quickstart-refresh.
(require 'package)
(setq package-archives
      '(("gnu"    . "https://elpa.gnu.org/packages/")
        ("nongnu" . "https://elpa.nongnu.org/nongnu/")
        ("melpa"  . "https://melpa.org/packages/")))
(require 'use-package)
(setq use-package-always-ensure t)

(defun my/load (file)
  "Load FILE from the lisp/ subdirectory of 'user-emacs-directory'."
  (load (expand-file-name (concat "lisp/" file) user-emacs-directory)
        nil 'nomessage))
(add-to-list 'load-path (expand-file-name "lisp/" user-emacs-directory))
;; order matters
(my/load "init-defaults")
(my/load "init-treesit")
(my/load "init-evil")
(my/load "init-lsp")
(my/load "init-org")
(my/load "init-ui")
(my/load "init-tools")
(my/load "init-claude")
(my/load "init-langs")
