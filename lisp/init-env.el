;;; init-env --- setup environment  -*- lexical-binding: t -*-

;;; Commentary:

;;; Code:

;; TODO: resolve.  `exec-path-from-shell-initialize' spawns a login shell on
;; every startup, which is the largest remaining cost now that packages are
;; deferred: measured around 0.25s warm and 2.8s cold for one `zsh -l -i'.
;; Since we only extract PATH and __NIX_DARWIN_SET_ENVIRONMENT_DONE, and
;; nix-darwin makes those stable between rebuilds, the value could be cached to
;; a file and reused.  The risk is a stale cache after a rebuild, which shows up
;; as language servers quietly failing to launch, so any cache wants
;; invalidating off the nix profile's mtime rather than needing a manual
;; refresh.  The alternative is to drop this entirely and have Home Manager
;; generate a static `setenv'/`exec-path' form.
;;
;; Note also that the `window-system' guard below means a daemon gets no PATH
;; fixup at all, so this silently stops running if we ever move to
;; `emacs --daemon'.
(use-package exec-path-from-shell
  :config
  ;; macOS launcher doesn't give us a good environment
  (when (memq window-system '(mac ns x))
    (setq exec-path-from-shell-variables
          ;; we need both of these to avoid path reset from nrepl server
          '("PATH" "__NIX_DARWIN_SET_ENVIRONMENT_DONE"
            ;; copying the DONE flag stops subshells sourcing set-environment,
            ;; so anything else it exports must be copied too
            ;;
            ;; enable setting of explicit shell from Nix:
            "ESHELL"
            ;; ensure we pick up the zscaler CA certs:
            "NIX_SSL_CERT_FILE" "SSL_CERT_FILE" "REQUESTS_CA_BUNDLE"
            ;; points docker at Colima's socket:
            "DOCKER_HOST"
            ;; for agent-shell:
            "MODELHUB_QWEN_APIKEY" "MODELHUB_AWS_BEDROCK_APIKEY"
            "LOCALHOST_OMLX_APIKEY"
            ;; these from exec-path-from-shell README:
            ;; "SSH_AUTH_SOCK" "SSH_AGENT_PID" "GPG_AGENT_INFO" "LANG" "LC_CTYPE" "NIX_SSL_CERT_FILE" "NIX_PATH"
            ))
    (exec-path-from-shell-initialize))
  )

;; Default to UTF-8 everywhere.  On Windows the language environment otherwise
;; follows the system codepage (cp1252), so saving a buffer containing
;; anything outside that prompts for a coding system.
(set-language-environment "UTF-8")
(prefer-coding-system 'utf-8-unix)
;; the Windows clipboard speaks UTF-16, so don't let the above clobber it
(when (eq system-type 'windows-nt)
  (setq selection-coding-system 'utf-16le-dos))

(provide 'init-env)
;;; init-env.el ends here
