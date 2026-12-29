;;; rust-banner.el --- Animated Rust logo for dashboard -*- lexical-binding: t; -*-

;;; Commentary:
;; The Rust logo as text, with a glint sweeping across it every few seconds.
;; Art and glint maths ported from https://ascii.rest/rust/ (MIT, (c) 2026
;; bas3line; see banners/rust.LICENSE).
;;
;; Use `rust-banner-insert' in `dashboard-startupify-list' in place of
;; `dashboard-insert-banner'.  Only text properties change between frames, and
;; nothing is animated while the dashboard is off screen.

;;; Code:
(require 'subr-x)

(defvar rust-banner-file
  (expand-file-name "banners/rust.txt" user-emacs-directory)
  "Text file holding the logo.")
(defvar rust-banner-scale 0.55 "Logo text size relative to the default font.")
(defvar rust-banner-interval 5 "Seconds from one glint's start to the next; nil keeps it still.")
(defvar rust-banner-fps 30 "Frames per second while a glint is crossing.")

;; Purple rather than the original Ferris orange.  The glint goes darker on a
;; light background, where a paler one would look like the letters fading out.
(defface rust-banner '((t :foreground "#a855f7")) "The logo at rest." :group 'dashboard)
(defface rust-banner-glow
  '((((background light)) :foreground "#7e22ce") (t :foreground "#c99afb"))
  "The glint's edge." :group 'dashboard)
(defface rust-banner-glint
  '((((background light)) :foreground "#3b0764") (t :foreground "#e9d5ff"))
  "The glint's centre." :group 'dashboard)

(defconst rust-banner--pass 2.0 "Seconds a glint takes to cross.")
(defconst rust-banner--half 5 "Half the glint's width, in cells.")
(defconst rust-banner--lean 0.9 "Cells the glint shifts left per row down.")
(defconst rust-banner--solid (string-to-list "8dbqpPYOo0")
  "Characters the glint turns into slashes; thin edges keep their shape.")

(defvar rust-banner--timer nil)
(defvar rust-banner--start nil "Marker at the logo's first character.")
(defvar rust-banner--rows nil "Vector of (OFFSET . TEXT), one per row.")
(defvar rust-banner--lo 0 "Leftmost slanted position of the logo's ink.")
(defvar rust-banner--hi 0 "Rightmost slanted position of the logo's ink.")

(defun rust-banner--face (name)
  "Return a face spec for NAME at the banner's scale."
  `(:inherit ,name :height ,rust-banner-scale))

(defun rust-banner--measure (text)
  "Record the rows of TEXT and the extent of its ink."
  (let ((offset 0) (y 0) (lo 1e6) (hi -1e6) rows)
    (dolist (row (split-string text "\n"))
      (dotimes (x (length row))
        (unless (eq (aref row x) ?\s)
          (let ((s (+ x (* rust-banner--lean y))))
            (setq lo (min lo s) hi (max hi s)))))
      (push (cons offset row) rows)
      (setq offset (+ offset (length row) 1)
            y (1+ y)))
    (setq rust-banner--rows (vconcat (nreverse rows))
          rust-banner--lo lo
          rust-banner--hi hi)))

(defun rust-banner--draw (time)
  "Draw the logo TIME seconds into a glint; nil draws it at rest.
The current buffer must hold the logo at `rust-banner--start'."
  (let* ((start (marker-position rust-banner--start))
         (last-row (aref rust-banner--rows (1- (length rust-banner--rows))))
         (end (+ start (car last-row) (length (cdr last-row))))
         (glow (rust-banner--face 'rust-banner-glow))
         (glint (rust-banner--face 'rust-banner-glint))
         (at (and time
                  (+ (- rust-banner--lo rust-banner--half)
                     (/ (* time (+ (- rust-banner--hi rust-banner--lo)
                                   (* 2 rust-banner--half)))
                        rust-banner--pass)))))
    (with-silent-modifications
      (put-text-property start end 'face (rust-banner--face 'rust-banner))
      (remove-text-properties start end '(display nil))
      (when at
        (dotimes (y (length rust-banner--rows))
          (pcase-let* ((`(,offset . ,row) (aref rust-banner--rows y))
                       (centre (- at (* rust-banner--lean y)))
                       (x (max 0 (ceiling (- centre rust-banner--half))))
                       (stop (min (1- (length row))
                                  (floor (+ centre rust-banner--half)))))
            (while (<= x stop)
              (let* ((ch (aref row x))
                     (pos (+ start offset x))
                     (d (- 1 (/ (abs (- x centre)) (float rust-banner--half))))
                     (k (* d d (- 3 (* 2 d))))) ; smoothstep
                (unless (eq ch ?\s)
                  (when (> k 0.25)
                    (put-text-property pos (1+ pos) 'face (if (> k 0.6) glint glow)))
                  ;; A fresh string per cell: neighbours sharing one would merge.
                  (when (and (> k 0.55) (memq ch rust-banner--solid))
                    (put-text-property pos (1+ pos) 'display (string ?/)))))
              (setq x (1+ x)))))))))

(defun rust-banner-stop ()
  "Stop the animation."
  (interactive)
  (when (timerp rust-banner--timer)
    (cancel-timer rust-banner--timer))
  (setq rust-banner--timer nil))

(defun rust-banner--schedule (delay began)
  "Draw the next frame in DELAY seconds, for a glint that BEGAN then, or nil."
  (setq rust-banner--timer
        (run-with-timer delay nil #'rust-banner--tick began)))

(defun rust-banner--tick (began)
  "Draw one frame of the glint that BEGAN at a float time; nil starts a new one."
  (setq rust-banner--timer nil)
  (when-let* ((buffer (and rust-banner--start (marker-buffer rust-banner--start))))
    (let* ((now (float-time))
           (began (or began now))
           (time (- now began))
           (crossing (and (get-buffer-window buffer 'visible)
                          (< time rust-banner--pass))))
      (with-current-buffer buffer
        (rust-banner--draw (and crossing time)))
      (if crossing
          (rust-banner--schedule (/ 1.0 rust-banner-fps) began)
        (rust-banner--schedule (max 0.5 (- rust-banner-interval time)) nil)))))

;; A text property can add line spacing but not remove it, so to close the gaps
;; between the logo's rows the buffer gets none and the rest gets it back.
(defun rust-banner--fix-spacing ()
  "Remove line spacing from the logo only."
  (when (and rust-banner--start
             (eq (marker-buffer rust-banner--start) (current-buffer)))
    (setq-local line-spacing 0)
    (when-let* ((spacing (default-value 'line-spacing)))
      (with-silent-modifications
        (put-text-property
         (save-excursion (goto-char rust-banner--start)
                         (line-beginning-position
                          (1+ (length rust-banner--rows))))
         (point-max) 'line-spacing spacing)))))

(add-hook 'dashboard-mode-hook #'rust-banner--fix-spacing)

(defun rust-banner-insert ()
  "Insert the logo, centred, and start its animation."
  (rust-banner-stop)
  (goto-char (point-max))
  (insert "\n")
  (let* ((text (with-temp-buffer
                 (insert-file-contents rust-banner-file)
                 (string-trim-right (buffer-string))))
         (face (rust-banner--face 'rust-banner))
         (start (point))
         (width (apply #'max (mapcar #'length (split-string text "\n"))))
         (half (/ (string-pixel-width
                   (propertize (make-string width ?8) 'face face))
                  2))
         ;; The prefix needs the small face too, or it sets the row height.
         (prefix (propertize " " 'face face
                             'display `(space :align-to (- center (,half))))))
    (rust-banner--measure text)
    (insert text "\n")
    (add-text-properties start (point)
                         `(face ,face
                           line-prefix ,prefix wrap-prefix ,prefix
                           cursor-intangible t inhibit-isearch t))
    (setq rust-banner--start (copy-marker start t))
    (insert "\n"))
  (when rust-banner-interval
    (rust-banner--schedule 0.5 nil)))

(provide 'rust-banner)
;;; rust-banner.el ends here
