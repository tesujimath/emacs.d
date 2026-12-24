;;; init-ai-agent-shell-sandbox --- agent-shell agents in the agent-sandbox  -*- lexical-binding: t -*-

;;; Commentary:

;; Agents that run in the agent-sandbox (~/vc/smartly/agent-sandbox.nix).
;;
;; agent-shell serves fs/read_text_file and fs/write_text_file for any path on
;; the Mac, whatever capabilities it advertised, and anything in the container
;; can write to the agent's stdout.  So for sandboxed agents, refuse every
;; agent-to-client request that isn't on the allowlist.  New request types in
;; future agent-shell versions are then refused by default.

;;; Code:

(defvar tesujimath/agent-sandbox-command
  (list "nix" "run" (expand-file-name "~/vc/smartly/agent-sandbox.nix") "--")
  "Command and parameters that run the agent-sandbox launcher.")

(defconst tesujimath/agent-sandbox-identifiers '(dirge-sandbox dirge-sandbox-open)
  "Identifiers of agent-shell configs that run in the agent-sandbox.")

(defconst tesujimath/agent-sandbox-allowed-requests '("session/request_permission")
  "Agent-to-client request methods a sandboxed agent may send.")

(defun tesujimath/agent-sandbox-guard (orig &rest args)
  "Call ORIG with ARGS, unless a sandboxed agent sent a disallowed request."
  (let* ((state (plist-get args :state))
         (request (plist-get args :acp-request))
         (method (map-elt request 'method)))
    (if (or (not (memq (map-nested-elt state '(:agent-config :identifier))
                       tesujimath/agent-sandbox-identifiers))
            (member method tesujimath/agent-sandbox-allowed-requests))
        (apply orig args)
      (display-warning 'agent-sandbox
                       (format "Refused %S request from a sandboxed agent" method)
                       :warning)
      (acp-send-response
       :client (map-elt state :client)
       :response `((:request-id . ,(map-elt request 'id))
                   (:error . ,(acp-make-error
                               :code -32601
                               :message (format "Refused by agent-sandbox: %s" method))))))))

(with-eval-after-load 'agent-shell
  (advice-add 'agent-shell--on-request :around #'tesujimath/agent-sandbox-guard))

(defun tesujimath/agent-sandbox-guard-active-p ()
  "Return non-nil if the request guard is attached to agent-shell's dispatcher."
  (and (fboundp 'agent-shell--on-request)
       (advice-member-p #'tesujimath/agent-sandbox-guard 'agent-shell--on-request)))

(defvar tesujimath/agent-sandbox-root (expand-file-name "~/vc/smartly")
  "The directory the agent-sandbox VM mounts.  Every repo must be under it.")

(defun tesujimath/agent-sandbox-repos ()
  "Return the names of the git repos under `tesujimath/agent-sandbox-root'."
  (seq-filter (lambda (name)
                (file-directory-p
                 (expand-file-name ".git" (expand-file-name name tesujimath/agent-sandbox-root))))
              (directory-files tesujimath/agent-sandbox-root nil "\\`[^.]")))

(defun tesujimath/agent-shell-dirge-sandbox-make-agent-config (&optional open with with-rw)
  "Create a config for dirge in the agent-sandbox.
With OPEN, the sandbox allows the whole public internet.  WITH and
WITH-RW are lists of extra repos to mount read-only and writable."
  (agent-shell-make-agent-config
   :identifier (if open 'dirge-sandbox-open 'dirge-sandbox)
   :mode-line-name (if open "Dirge[open]" "Dirge[sandbox]")
   :buffer-name (if open "Dirge (sandbox, open)" "Dirge (sandbox)")
   :shell-prompt "Dirge> "
   :shell-prompt-regexp "Dirge> "
   :client-maker
   (lambda (buffer)
     ;; Fail closed: an agent-shell update may rename the dispatcher.
     (unless (tesujimath/agent-sandbox-guard-active-p)
       (error "The agent-sandbox request guard isn't active; refusing to start"))
     (with-current-buffer buffer
       (setq-local agent-shell-text-file-capabilities nil)
       (agent-shell--make-acp-client
        :command (car tesujimath/agent-sandbox-command)
        :command-params (append (cdr tesujimath/agent-sandbox-command)
                                (list "acp")
                                (when open (list "--open"))
                                (mapcan (lambda (dir) (list "--with" dir)) with)
                                (mapcan (lambda (dir) (list "--with-rw" dir)) with-rw)
                                (list (expand-file-name (agent-shell-cwd))))
        :context-buffer buffer)))
   :install-instructions "Needs nix and ~/vc/smartly/agent-sandbox.nix."))

(defun tesujimath/agent-shell-dirge-sandbox-start-agent (&optional ask)
  "Start dirge in the agent-sandbox.
With prefix argument ASK, prompt for open network access and for extra
repos to mount.  These are asked here rather than read from the project,
because the agent can write to the project."
  (interactive "P")
  (let* ((repos (remove (file-name-nondirectory (directory-file-name (agent-shell-cwd)))
                        (tesujimath/agent-sandbox-repos)))
         (open (and ask (y-or-n-p "Allow the whole public internet? ")))
         (with (and ask (completing-read-multiple "Extra repos, read-only: " repos nil t)))
         (with-rw (and ask (completing-read-multiple
                            "Extra repos, writable: " (seq-difference repos with) nil t)))
         (expand (lambda (names)
                   (mapcar (lambda (name) (expand-file-name name tesujimath/agent-sandbox-root))
                           names))))
    (agent-shell--dwim :config (tesujimath/agent-shell-dirge-sandbox-make-agent-config
                                open (funcall expand with) (funcall expand with-rw))
                       :new-shell t)))

(with-eval-after-load 'agent-shell
  (add-to-list 'agent-shell-agent-configs
               #'tesujimath/agent-shell-dirge-sandbox-make-agent-config t)
  (add-to-list 'agent-shell-agent-configs
               (lambda () (tesujimath/agent-shell-dirge-sandbox-make-agent-config t)) t))

(provide 'init-ai-agent-shell-sandbox)
;;; init-ai-agent-shell-sandbox.el ends here
