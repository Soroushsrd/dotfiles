;; init-treesit.el -*- lexical-binding: t; -*-

;;;; Code:
;;;; Tree-sitter
(setq treesit-language-source-alist
      '((cpp  "https://github.com/tree-sitter/tree-sitter-cpp"
              "v0.23.4")
        (c    "https://github.com/tree-sitter/tree-sitter-c")
        (tlaplus "https://github.com/tlaplus-community/tree-sitter-tlaplus")
        (rust "https://github.com/tree-sitter/tree-sitter-rust")
        (typst "https://github.com/uben0/tree-sitter-typst")))

(setopt treesit-auto-install-grammar 'ask)
(setopt treesit-enabled-modes t)
(setq treesit-font-lock-level 4)
;; rustic derives from rust-mode; this makes rust-mode (and thus rustic)
;; use rust-ts-mode under the hood. `rustic-treesitter-derive' is not a
;; real variable — the switch lives in rust-mode.
(setq rust-mode-treesitter-derive t)
(setopt c-ts-mode-enable-doxygen t)              ; new in 31
(setopt rust-ts-mode-fontify-number-suffix-as-type t)

(provide 'init-treesit)
;;; init-treesit.el ends here
