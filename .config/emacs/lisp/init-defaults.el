;;; init-defaults.el -*- lexical-binding: t; -*-

;;; Code:
;;;; Sane defaults
(setq frame-resize-pixelwise t)
(setq-default indent-tabs-mode nil
              tab-width 4
              fill-column 100)

(setq make-backup-files nil
      auto-save-default nil
      create-lockfiles nil
      ring-bell-function 'ignore
      use-short-answers t
      scroll-margin 20
      scroll-conservatively 50
      scroll-preserve-screen-position t
      select-enable-primary t
      confirm-kill-emacs nil)

(global-auto-revert-mode 1)
(setq auto-revert-verbose nil)
(delete-selection-mode 1)
(electric-pair-mode 1)
(setq show-paren-delay 0)

(recentf-mode 1)
(setq recentf-max-saved-items 200)

(setq display-line-numbers-type 'absolute)
(global-display-line-numbers-mode)

;;;; Fonts
;; (defvar my/font-family "Robotomono Nerd Font Propo")
(defvar my/font-family "JetBrainsMono Nerd Font")
(set-face-attribute 'default nil
                    :family my/font-family
                    ;; :family "JetBrainsMono Nerd Font"
                    :height 130
                    :weight 'semibold)
(set-face-attribute 'fixed-pitch nil
                    :family my/font-family
                    :height 1.0
                    :weight 'bold
                    :slant 'italic)
(set-face-attribute 'variable-pitch nil
                    :family "Inter"
                    :height 1.0)

(setq-default line-spacing 0.15)

;;;; Clipboard (Wayland)
(setq wl-copy-process nil)

(defun wl-copy (text)
  "Set copying settings for the TEXT."
  (setq wl-copy-process (make-process :name "wl-copy"
                                      :buffer nil
                                      :command '("wl-copy" "-f" "-n")
                                      :connection-type 'pipe
                                      :noquery t))
  (process-send-string wl-copy-process text)
  (process-send-eof wl-copy-process))

(defun wl-paste ()
  "Set pasting settings."
  (if (and wl-copy-process (process-live-p wl-copy-process))
      nil
    (with-temp-buffer
      (call-process "wl-paste" nil t nil "-n")
      (call-process-region (point-min) (point-max) "tr" t t nil "-d" "\r")
      (buffer-string))))

(setq interprogram-cut-function 'wl-copy
      interprogram-paste-function 'wl-paste)

;; project roots
(with-eval-after-load 'project
  (setq project-find-functions
        (cons 'project-try-vc (remq 'project-try-vc project-find-functions)))
  (setq project-vc-extra-root-markers
        '("go.mod" "go.work"  "mix.exs" "build.zig" "compile_commands.json" ".project"))
  ;; Modules must be found before VC (including modules inside a monorepo).
  (defun my/project-find-go (dir)
    "Find the nearest Go module or workspace containing DIR."
    (when-let* ((root (locate-dominating-file
                       dir (lambda (parent)
                             (or (file-exists-p (expand-file-name "go.mod" parent))
                                 (file-exists-p (expand-file-name "go.work" parent)))))))
      (cons 'go-module root)))
  (cl-defmethod project-root ((project (head go-module)))
    (cdr project))
  (add-hook 'project-find-functions #'my/project-find-go)
  ;; Not done with `project-vc-extra-root-markers': "*.cabal" there would match
  ;; the ~/.cabal directory, and would split a multi-package workspace into one
  ;; project (and one language server) per package.
  (defun my/project-find-haskell (dir)
    "Find the Haskell workspace (cabal.project, stack.yaml) or package of DIR."
    (when-let* ((root (or (locate-dominating-file
                           dir (lambda (parent)
                                 (or (file-exists-p (expand-file-name "cabal.project" parent))
                                     (file-exists-p (expand-file-name "stack.yaml" parent)))))
                          (locate-dominating-file
                           dir (lambda (parent)
                                 (and (file-directory-p parent)
                                      (directory-files parent nil "\\`[^.].*\\.cabal\\'" t 1)))))))
      ;; Same shape as `project-try-vc' returns, so git ignores still apply.
      (list 'vc (ignore-errors (vc-responsible-backend root)) root)))
  (setq project-vc-ignores '("dist-newstyle/" ".stack-work/"))  ; for projects without git
  (add-hook 'project-find-functions #'my/project-find-haskell))
(setopt xterm-update-cursor t)

(provide 'init-defaults)
;;; init-defaults.el ends here
