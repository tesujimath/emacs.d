;;; init-prog-clojure --- setup Clojure  -*- lexical-binding: t -*-

;;; Commentary:

;;; Code:

(defconst tesujimath/clojure-project-markers
  '("deps.edn" "bb.edn" "project.clj" "shadow-cljs.edn"))

;; Root Clojure projects at their project file rather than the VC root, so that
;; clojure-lsp doesn't watch every directory of a large non-Clojure monorepo.
(with-eval-after-load 'project
  (dolist (marker tesujimath/clojure-project-markers)
    (add-to-list 'project-vc-extra-root-markers marker)))

(defun tesujimath/clojure-in-project-p ()
  "Non-nil if the current file has a Clojure project file above it."
  (when-let* ((file (buffer-file-name)))
    (seq-some (lambda (marker) (locate-dominating-file file marker))
              tesujimath/clojure-project-markers)))

(defun tesujimath/clojure-eglot-ensure ()
  "Start eglot, except for standalone scripts where the project root would be wrong."
  (when (tesujimath/clojure-in-project-p)
    (eglot-ensure)))

(use-package clojure-ts-mode
  :hook ((clojure-ts-mode . tesujimath/clojure-eglot-ensure))
  :custom
  (clojure-ts-docstring-fill-column 120)
  (clojure-ts-directory-prefixes '("^\\(?:[^/]+/\\)*clj[csxd]*/" "src/")))

(with-eval-after-load 'apheleia
  (dolist (mode '(clojure-mode clojure-ts-mode))
    (setf (alist-get mode apheleia-mode-alist) 'zprint))
  ;; Clojure autoformat using zprint
  ;; zprint -c: read config from project if present
  (setf (alist-get 'zprint apheleia-formatters) '("zprint" "{:fn-map {\"f/attempt-all\" :binding, \"prop/for-all\" :binding}}")))

(defun tesujimath/clojure-ts-insert-ns-new-file ()
  "Insert namespace form for new Clojure files."
  (when (and (buffer-file-name)
             (= (point-min) (point-max)))
    (clojure-ts-insert-ns-form)
    (insert "\n\n")))

(add-hook 'clojure-ts-mode-hook #'tesujimath/clojure-ts-insert-ns-new-file)

(use-package cider :defer t
  :hook ((cider-repl-mode . smartparens-mode)
         (cider-repl-mode . smartparens-strict-mode)))

(provide 'init-prog-clojure)
;;; init-prog-clojure.el ends here
