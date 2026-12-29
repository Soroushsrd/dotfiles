;; init-tools.el -*- lexical-binding: t; -*-

;;; Code:

;;;; ClaudeCode
;; Talks to Claude through the `claude-agent-acp' bridge:
;;   npm install -g @agentclientprotocol/claude-agent-acp
;; Login is shared with the claude CLI. Keys: SPC a (init-evil.el); the
;; in-buffer evil bindings come from evil-collection.
(use-package agent-shell
  :commands (agent-shell agent-shell-toggle agent-shell-new-shell
             agent-shell-switch-buffer agent-shell-send-file)
  :config
  (setq agent-shell-preferred-agent-config 'claude-code
        ;; Open beside the code instead of replacing it.
        agent-shell-display-action
        '((display-buffer-reuse-window
           display-buffer-pop-up-window
           display-buffer-use-some-window)
          (inhibit-same-window . t))))

(use-package eat
  :commands (eat eat-other-window))

;;;; File tree — Treemacs
(use-package treemacs
  :defer t
  :config
  (setq treemacs-width 35
        treemacs-follow-after-init t
        ;; no-other-window makes RET/visit and SPC ' focus fight the file buffer
        treemacs-is-never-other-window nil
        treemacs-sorting 'alphabetic-asc
        treemacs-show-hidden-files t
        treemacs-no-png-images nil
        treemacs-indentation 2)
  (treemacs-follow-mode t)
  (treemacs-project-follow-mode t)
  (treemacs-filewatch-mode t)
  (treemacs-fringe-indicator-mode 'always)
  (treemacs-git-mode 'deferred))

(use-package treemacs-evil
  :after (treemacs evil)
  :config
  ;; treemacs state enables motion but is not `motion', so the leader
  ;; map never applied inside the tree — SPC ' had to be pressed twice
  ;; (focus away, then close). Bind the same prefix here.
  (general-define-key
   :states 'treemacs
   :keymaps 'override
   :prefix "SPC"
   "'" #'my/treemacs-here))
(use-package treemacs-nerd-icons
  :after treemacs
  :config (treemacs-load-theme "nerd-icons"))

(use-package treemacs-magit :after (treemacs magit))

(defun my/treemacs-here ()
  "Toggle treemacs for the current project.

When the tree is on screen, close it in one press (never select-first).
When it is hidden, show only the current project so a persisted
workspace cannot stick around after startup."
  (interactive)
  (require 'treemacs)
  (if-let* ((win (treemacs-get-local-window)))
      (delete-window win)
    (let* ((root (or (when-let* ((proj (project-current)))
                       (project-root proj))
                     (when-let* ((file (buffer-file-name)))
                       (file-name-directory file))
                     default-directory))
           (path (treemacs-canonical-path root))
           (name (treemacs--filename (directory-file-name path)))
           (file (buffer-file-name)))
      ;; Replace the whole workspace; do not select-instead-of-toggle when
      ;; the same project is already loaded (exclusive's default behavior).
      (treemacs--show-single-project path name)
      (when (and file (file-exists-p file))
        (ignore-errors (treemacs-goto-file-node file))))))

(defun my/project-root ()
  "Return the current project root or `default-directory' if none."
  (if-let* ((proj (project-current)))
      (project-root proj)
    default-directory))

;;;; Git
(use-package magit
  :defer t
  :config
  (setq magit-bury-buffer-function #'magit-restore-window-configuration))


(use-package diff-hl
  :ensure t
  :hook ((after-init . global-diff-hl-mode)
         ;; Refresh the gutter after commits, stages and checkouts.
         (magit-pre-refresh . diff-hl-magit-pre-refresh)
         (magit-post-refresh . diff-hl-magit-post-refresh))
  :config
  (add-hook 'diff-hl-mode-on-hook
            (lambda ()
              (unless (display-graphic-p)
                (diff-hl-margin-local-mode)))))

;;;; Terminal
(use-package vterm
  :commands (vterm vterm-other-window)
  :config
  (setq vterm-max-scrollback 10000
        vterm-shell "/usr/bin/nu"
        vterm-timer-delay 0.01))

(defun my/vterm-toggle ()
  "Toggle a vterm buffer at the bottom of the frame.  Kill the window+buffer automatically when the shell process exits."
  (interactive)
  (let ((buf (get-buffer "*vterm*")))
    (cond
     ;; already visible → hide it
     ((and buf (get-buffer-window buf))
      (delete-window (get-buffer-window buf)))
     ;; exists but hidden → show it
     (buf
      (let ((win (split-window-below -15)))
        (select-window win)
        (switch-to-buffer buf)
        (evil-insert-state)))
     ;; doesn't exist → create it
     (t
      (let ((default-directory (my/project-root))
            (win (split-window-below -15)))
        (select-window win)
        (vterm))))))

(defun my/vterm-exit-cleanup (buf _event)
  "Close the window showing BUF when its shell exits."
  (when (buffer-live-p buf)
    (let ((win (get-buffer-window buf)))
      (when (and win (not (one-window-p t)))
        (delete-window win)))))

(with-eval-after-load 'vterm
  (setq vterm-kill-buffer-on-exit t)
  (add-hook 'vterm-exit-functions #'my/vterm-exit-cleanup))

(use-package elfeed
  :commands (elfeed elfeed-update)
  :config
  (setq elfeed-feeds
        '(;; --- existing emacs ---
          ("https://irreal.org/blog/?feed=rss2"                emacs blog)
          ("https://nullprogram.com/feed/"                     emacs blog)
          ("http://yummymelon.com/devnull/feeds/all.atom.xml"  emacs blog)
          ("https://karthinks.com/index.xml"                   emacs blog)
          ("https://xania.org/rss/Coding"                      compilers cpp)
          ("https://xania.org/rss/Rust"                        compilers rust)

          ;; --- compilers / LLVM / PLT ---
          ("https://blog.regehr.org/feed"                      compilers undefined-behavior)  ; John Regehr — UB, fuzzing, LLVM
          ("https://mcyoung.xyz/index.xml"                     compilers llvm)               ; you've read his SSA post
          ("https://blog.yossarian.net/feed.xml"               compilers llvm security)      ; William Woodruff — LLVM IR explainers
          ("https://eli.thegreenplace.net/feeds/all.atom.xml"  compilers low-level)          ; Eli Bendersky — deep compiler/syscall posts
          ("https://www.cs.cornell.edu/~asampson/blog/feed.xml" compilers plt)               ; Adrian Sampson — runs CS 6120 (compilers)
          ("https://www.jntrnr.com/atom.xml"                   compilers rust)               ; JT — nushell/Rust compiler internals
          ("https://www.philipzucker.com/rss.xml"              plt category-theory)          ; abstract interpretation, categorical stuff
          ("https://lambdaland.org/index.xml"                  plt scheme)                   ; Ashton Wiersdorf — Scheme/PL
          ("https://bernsteinbear.com/feed.xml"                compilers plt)                ; Max Bernstein — runtime/compiler posts
          ("https://wingolog.org/feed/atom"                    compilers plt)                ; Andy Wingo — Guile, JIT, GC, deep stuff
          ("https://lobste.rs/t/compilers.rss"                 compilers aggregator)         ; lobste.rs compiler tag

          ;; --- rust / systems ---
          ("https://fasterthanli.me/index.xml"                 rust systems)                 ; Amos — long-form Rust internals
          ("https://matklad.github.io/feed.xml"                rust ide compilers)           ; rust-analyzer's author
          ("https://without.boats/index.xml"                   rust async)                   ; withoutboats — async Rust design
          ("https://blog.cliffle.com/rss.xml"                  rust embedded systems)        ; Cliff Biffle — embedded Rust, RTOS
          ("https://blog.rust-lang.org/feed.xml"               rust official)
          ("https://this-week-in-rust.org/rss.xml"             rust news)
          ("https://www.ralfj.de/blog/feed.rss"                rust unsafe semantics)        ; Ralf Jung — MiriFlow, stacked borrows
          ("https://smallcultfollowing.com/babysteps/atom.xml" rust language-design)         ; Niko Matsakis

          ;; --- low-level / performance / HFT-adjacent ---
          ("https://lemire.me/blog/feed/"                      performance simd)             ; Daniel Lemire — SIMD, bit hacks, perf
          ("https://travisdowns.github.io/feed.xml"            performance cpu)              ; Travis Downs — CPU performance
          ("https://easyperf.net/blog/feed.xml"                performance cpu)              ; Denis Bakhvalov — perf engineering
          ("https://danluu.com/atom.xml"                       systems performance)          ; Dan Luu — performance, systems

          ;; --- c++ ---
          ("https://www.modernescpp.com/index.php?format=feed&type=rss" cpp)                 ; Rainer Grimm
          ("https://artificial-mind.net/blog/rss.xml"          cpp graphics)
          ("https://herbsutter.com/feed/"                      cpp)
          ("https://devblogs.microsoft.com/cppblog/feed/"      cpp msvc))))



(use-package wakatime-mode
  :ensure t
  :init
  (when (executable-find "wakatime-cli") (global-wakatime-mode))
  :config
  (setq wakatime-cli-path (expand-file-name "~/.wakatime/wakatime-cli")))

(use-package markdown-mode
  :ensure t
  :mode ("README\\.md\\'" . gfm-mode)
  :init (setq markdown-command "pandoc")
  :bind (:map markdown-mode-map
              ("C-c C-e" . markdown-do))
  ;; gfm-mode derives from markdown-mode, so these hooks cover both.
  :hook ((markdown-mode . visual-line-mode)
         (markdown-mode . valign-mode)                  ; aligned tables, like org
         (markdown-mode . my/markdown-maybe-show-images))
  :config
  (defun my/markdown-maybe-show-images ()
    "Show inline images, but only where the frame can display them.
`markdown-display-inline-images' errors on tty/batch frames."
    (when (display-images-p)
      (markdown-display-inline-images)))
  ;; Rendered look comparable to the org setup in init-org.el.
  ;; Buffer-local variable, so set the default rather than the current buffer.
  (setq-default markdown-hide-markup t)        ; hide **, `, # and link URLs (C-c C-x C-m toggles)
  (setq markdown-fontify-code-blocks-natively t ; highlight ``` blocks in their language
        markdown-list-item-bullets '("•" "◦" "▸" "▹")
        markdown-enable-math t)
  ;; setopt (not setq) so the :set function rebuilds the header faces.
  (setopt markdown-header-scaling t
          markdown-header-scaling-values '(1.6 1.4 1.2 1.1 1.0 1.0)))

(provide 'init-tools)
;;; init-tools.el ends here

