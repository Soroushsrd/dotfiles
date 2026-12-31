;;; init-claude.el -*- lexical-binding: t; -*-

;;; Commentary:
;; The plain `claude' CLI in an Eat terminal, one session per project.
;; Leader keys are in init-evil.el (SPC a c / s / x).
;;
;; By default Claude draws on the terminal's alternate screen, which has no
;; scrollback: Emacs only ever sees one screenful.  We turn that off, so the
;; whole conversation is ordinary buffer text that evil can scroll, search and
;; yank.
;;
;;   insert state   keys go to Claude
;;   ESC            normal state; the view stays put once you move
;;   i / a          back to the prompt
;;   G              back to the prompt, staying in normal state
;;   p              paste into the prompt
;;   M-hjkl         move between windows (both states)

;;; Code:

(use-package eat
  :commands (eat eat-other-window eat-make)
  :config
  (setq eat-term-scrollback-size nil))  ; nil = unlimited

(declare-function my/project-root "init-tools")
(defvar eat-terminal)

(defun my/claude--name ()
  "Return the Claude session name for the current project."
  (concat "claude:" (abbreviate-file-name
                     (directory-file-name (expand-file-name (my/project-root))))))

(defun my/claude--session ()
  "Return the live Claude buffer of the current project, or nil."
  (let ((buf (get-buffer (concat "*" (my/claude--name) "*"))))
    (and buf (process-live-p (get-buffer-process buf)) buf)))

(defun my/claude--require-session ()
  "Return the current project's Claude buffer, or signal a `user-error'."
  (or (my/claude--session)
      (user-error "No Claude session in this project (SPC a c starts one)")))

(defun my/claude--show (buf)
  "Select BUF, splitting to the right unless it is already visible."
  (pop-to-buffer buf '((display-buffer-reuse-window
                        display-buffer-in-direction)
                       (direction . right))))

(defun my/claude ()
  "Open Claude beside the code, in the current project's root.
Go to the project's session if there is one; hide it if already there."
  (interactive)
  (let ((buf (my/claude--session)))
    (cond
     ((and buf (eq buf (current-buffer))) (quit-window))
     (buf (my/claude--show buf) (evil-insert-state))
     ((not (executable-find "claude")) (user-error "`claude' is not on PATH"))
     (t
      (let* ((name (my/claude--name))
             (default-directory (my/project-root))
             (process-environment
              (cons "CLAUDE_CODE_DISABLE_ALTERNATE_SCREEN=1" process-environment)))
        ;; Show the buffer first: Eat sizes the terminal from its window.
        (my/claude--show (get-buffer-create (concat "*" name "*")))
        (setq default-directory (my/project-root))
        (eat-make name "claude")
        (my/claude--setup)
        (evil-insert-state))))))

(defun my/claude-send ()
  "Put a reference to this file, or to the selected lines, in Claude's prompt."
  (interactive)
  (let* ((file (or (buffer-file-name) (user-error "This buffer has no file")))
         (buf (my/claude--require-session))
         (lines (when (use-region-p)
                  (format "#L%d-%d"
                          (line-number-at-pos (region-beginning) t)
                          ;; A linewise selection ends at the next line's start.
                          (line-number-at-pos
                           (max (region-beginning) (1- (region-end))) t))))
         (path (file-relative-name file (my/project-root))))
    ;; Claude reads the file from disk.
    (when (buffer-modified-p) (save-buffer))
    (when lines (evil-normal-state))
    (my/claude--show buf)
    (evil-insert-state)
    (eat-term-send-string-as-yank eat-terminal (concat "@" path lines " "))))

(defun my/claude-interrupt ()
  "Send ESC to Claude, since the ESC key itself leaves insert state."
  (interactive)
  (with-current-buffer (my/claude--require-session)
    (eat-term-send-string eat-terminal "\e")))

(defun my/claude-newline ()
  "Insert a line break in Claude's prompt without submitting it."
  (interactive)
  (eat-term-send-string eat-terminal "\e\r"))

(evil-define-motion my/claude-goto-prompt (count)
  "Go to line COUNT, or to Claude's prompt without a COUNT."
  :type line
  :jump t
  (if count
      (evil-goto-line count)
    (goto-char (eat-term-display-cursor eat-terminal))))

(defun my/claude--set-cursor (terminal state)
  "Apply TERMINAL's cursor STATE, but only while typing.
Claude hides the terminal cursor, which would leave normal state without one."
  (when (evil-insert-state-p)
    (eat--set-cursor terminal state)))

(defun my/claude--enter-insert ()
  "Return to the prompt, however far up the buffer was scrolled."
  (when eat-terminal
    (goto-char (eat-term-display-cursor eat-terminal))
    (eat--set-cursor eat-terminal (eat-term-cursor-type eat-terminal))))

(defun my/claude--on-exit (process)
  "Close the Claude window when PROCESS ends cleanly; keep errors readable."
  (when (and (eq (process-status process) 'exit)
             (zerop (process-exit-status process)))
    (quit-windows-on (process-buffer process) t)))

(defun my/claude--setup ()
  "Make the current Eat buffer behave like a normal evil buffer."
  (display-line-numbers-mode -1)
  (setq-local scroll-margin 0
              ;; Keep point on the prompt after ESC, so the view follows new
              ;; output until you move away.
              evil-move-cursor-back nil)
  (eat-term-set-parameter eat-terminal 'set-cursor-function
                          #'my/claude--set-cursor)
  (add-hook 'evil-insert-state-entry-hook #'my/claude--enter-insert nil t)
  (add-hook 'eat-exit-hook #'my/claude--on-exit nil t)
  ;; Eat's own keymap forwards M-<key> to the terminal, hence buffer-local.
  (dolist (state '(insert normal visual))
    (evil-local-set-key state (kbd "M-h") #'evil-window-left)
    (evil-local-set-key state (kbd "M-j") #'evil-window-down)
    (evil-local-set-key state (kbd "M-k") #'evil-window-up)
    (evil-local-set-key state (kbd "M-l") #'evil-window-right))
  (evil-local-set-key 'insert (kbd "S-<return>") #'my/claude-newline)
  (evil-local-set-key 'normal (kbd "G") #'my/claude-goto-prompt)
  (evil-local-set-key 'visual (kbd "G") #'my/claude-goto-prompt))

(provide 'init-claude)
;;; init-claude.el ends here
