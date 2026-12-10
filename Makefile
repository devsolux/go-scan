# Default target shows help
.DEFAULT_GOAL := help

# List of phony targets
.PHONY: help verify verify-modules lint vulncheck release show-all-modules updates-all updates-direct updates-json \
        tidy fmt vet test build run upgrade upgrade-patch upgrade-toolchain tools \
        install-golangci install-govulncheck install-goreleaser \
        ensure-golangci ensure-govulncheck ensure-goreleaser ensure-jq \
        go-bin-dir go-tools-list go-tools-clear go-caches-clear go-nuke

# Help: prints available targets with descriptions
help: ## Show this help
	@awk 'BEGIN {FS = ":.*?## "}; /^[a-zA-Z0-9_.-]+:.*?## / {printf "  %-20s %s\n", $$1, $$2}' $(MAKEFILE_LIST)

verify: ## Show the active Go version and toolchain setting
	@go version
	@go env GOTOOLCHAIN

verify-modules: ## Verify checksums for cached dependencies
	@go mod verify

lint: ensure-golangci ## Lint the source code
	@golangci-lint run

vulncheck: ensure-govulncheck ## Vulnerability checking
	@govulncheck ./...

release: ensure-goreleaser ## Release a new version
	@goreleaser release --clean

show-all-modules: ## Show all modules and their available updates
	@go list -mod=readonly -m -u all

updates-all: show-all-modules ## Alias for show-all-modules

updates-direct: ## Show only direct dependencies and their available updates
	@go list -mod=readonly -m -u -f '{{if and (not .Main) (not .Indirect)}}{{.String}}{{end}}' all

updates-json: ensure-jq ## Show available updates as JSON objects
	@modules="$$(go list -mod=readonly -m -u -json all)" && \
	printf '%s\n' "$$modules" | jq '(.Replace // .) | select(.Update != null) | {Path, Version, Update: .Update.Version}'

tidy: ## Tidy go.mod and go.sum
	@go mod tidy

fmt: ## Format the code
	@go fmt ./...

vet: ## Run go vet
	@go vet ./...

test: ## Run tests
	@go test ./...

build: ## Build the project
	@go build ./...

run: ## Run the main package
	@go run .

upgrade: ## Update dependencies to latest minor/patch versions and tidy
	@go get -u ./...
	@go mod tidy

upgrade-patch: ## Patch-only updates and tidy
	@go get -u=patch ./...
	@go mod tidy

upgrade-toolchain: ## Update the Go version in go.mod
	@go get go@latest
	@go mod tidy

tools: install-golangci install-govulncheck install-goreleaser ## Install the pinned CI tools

install-golangci:
	@go install github.com/golangci/golangci-lint/v2/cmd/golangci-lint@v2.16.0

install-govulncheck:
	@go install golang.org/x/vuln/cmd/govulncheck@v1.10.0

install-goreleaser:
	@go install github.com/goreleaser/goreleaser/v2@v2.20.6

# Tool checks (fail with a helpful message if missing)
ensure-golangci:
	@command -v golangci-lint >/dev/null 2>&1 || { echo "Error: golangci-lint not found. Run: make tools"; exit 1; }

ensure-govulncheck:
	@command -v govulncheck >/dev/null 2>&1 || { echo "Error: govulncheck not found. Run: make tools"; exit 1; }

ensure-goreleaser:
	@command -v goreleaser >/dev/null 2>&1 || { echo "Error: goreleaser not found. Run: make tools"; exit 1; }

ensure-jq:
	@command -v jq >/dev/null 2>&1 || { echo "Error: jq not found. Install via your package manager (e.g., brew install jq)"; exit 1; }

define resolve_go_bin_dir
set -eu; \
bin_dir="$$(go env GOBIN)"; \
if [ -z "$$bin_dir" ]; then \
	go_path="$$(go env GOPATH)"; \
	first_go_path="$${go_path%%:*}"; \
	bin_dir="$${first_go_path:+$$first_go_path/bin}"; \
fi; \
case "$$bin_dir" in \
	/*) ;; \
	*) printf '%s\n' 'Cannot resolve an absolute Go binary directory.' >&2; exit 1 ;; \
esac
endef

go-bin-dir: ## Show the Go binary directory
	@$(resolve_go_bin_dir); \
	printf '%s\n' "$$bin_dir"

go-tools-list: ## List binaries in the Go binary directory
	@$(resolve_go_bin_dir); \
	printf 'Go binary directory %s\n' "$$bin_dir"; \
	if [ -d "$$bin_dir" ]; then ls -lh "$$bin_dir"; fi

go-tools-clear: ## Remove the three binaries installed by make tools
	@$(resolve_go_bin_dir); \
	rm -f -- "$$bin_dir/golangci-lint" "$$bin_dir/govulncheck" "$$bin_dir/goreleaser"

go-caches-clear: ## Clear the shared Go module, build, test, and fuzz caches
	@go clean -modcache -cache -testcache -fuzzcache

go-nuke: go-tools-clear ## Remove project tools and clear shared Go caches
	@$(MAKE) --no-print-directory go-caches-clear

# -----------------------------------------------------------------------------
# GitHub — CLI auth, local repo init, gh repo create, push (override as needed)
# -----------------------------------------------------------------------------

GITHUB_ORG  ?= devsolux
GITHUB_REPO ?= go-scan
GITHUB_FULL ?= $(GITHUB_ORG)/$(GITHUB_REPO)
# SSH URL used by github-remote-ssh.
GIT_REMOTE_SSH ?= git@github.com:$(GITHUB_FULL).git

.PHONY: github-check github-auth git-init git-main github-initial-commit \
	github-repo-create github-remote-ssh github-verify github-push github-bootstrap

github-check:
	@command -v git >/dev/null 2>&1 || { echo "error: git is required"; exit 1; }
	@command -v gh >/dev/null 2>&1 || { echo "error: GitHub CLI (gh) is required — https://cli.github.com"; exit 1; }

# Interactive: authenticate gh with GitHub (run once per machine)
github-auth: github-check
	gh auth login

git-init:
	@if test -d .git; then \
		echo "Git repository already initialized (.git exists)."; \
	else \
		git init -b main; \
		echo "Initialized empty Git repository (branch: main)."; \
	fi

# Ensure current branch is named main (no-op if already main)
git-main:
	@git rev-parse --git-dir >/dev/null 2>&1 || { echo "error: not a git repository (run: make git-init)"; exit 1; }
	@BRANCH=$$(git symbolic-ref --short HEAD 2>/dev/null || true); \
	if [ -z "$$BRANCH" ]; then \
		git symbolic-ref HEAD refs/heads/main && echo "Default branch set to main (no commits yet)."; \
	elif [ "$$BRANCH" != "main" ]; then \
		git branch -M main && echo "Renamed branch to main."; \
	else \
		echo "Already on branch main."; \
	fi

# First commit only when there is no history yet
github-initial-commit:
	@git rev-parse --git-dir >/dev/null 2>&1 || { echo "error: not a git repository (run: make git-init)"; exit 1; }
	@if git rev-parse HEAD >/dev/null 2>&1; then \
		echo "Repository already has commits; skipping initial commit."; \
	else \
		git add -A && \
		if git diff --cached --quiet; then \
			echo "Nothing staged to commit; add files or adjust .gitignore, then commit manually."; \
			exit 1; \
		fi && \
		git commit -m "Initial commit" && \
		echo "Created initial commit."; \
	fi

# Create public repo on GitHub and set origin (skips if origin already exists)
github-repo-create: github-check
	@if git remote get-url origin >/dev/null 2>&1; then \
		echo "Remote origin already exists:"; \
		git remote -v; \
		echo "Skipping gh repo create. Run: make github-push"; \
	else \
		gh repo create $(GITHUB_FULL) --public --source=. --remote=origin --push; \
	fi

# Optional: add SSH remote by hand (only if origin is missing)
github-remote-ssh: github-check
	@if git remote get-url origin >/dev/null 2>&1; then \
		echo "Remote origin already set:"; git remote -v; exit 1; \
	fi
	git remote add origin "$(GIT_REMOTE_SSH)"
	@echo "Added origin $(GIT_REMOTE_SSH) — run: git push -u origin main"

github-verify:
	@echo "=== git remote -v ==="
	@git remote -v
	@echo ""
	@echo "=== git branch ==="
	@git branch -a

# Stages all changes, commits with message = short local datetime (YYYYMMDD-HHMMSS) if needed, then pushes.
# Custom message: make github-push GITHUB_COMMIT_MSG='wip'
GITHUB_COMMIT_MSG ?=

github-push: github-check
	@git rev-parse --git-dir >/dev/null 2>&1 || { echo "error: not a git repository"; exit 1; }
	@git remote get-url origin >/dev/null 2>&1 || { echo "error: no origin remote (run: make github-repo-create or github-remote-ssh)"; exit 1; }
	@# Guard against a stale lock left by an interrupted git operation.
	@if test -f .git/index.lock; then \
		echo "warning: found .git/index.lock; removing stale lock"; \
		rm -f .git/index.lock; \
	fi
	@STAMP=$$(date +%Y%m%d-%H%M%S); \
	git add -A; \
	if git diff --cached --quiet; then \
		echo "No changes to commit; pushing."; \
	else \
		if [ -n "$(GITHUB_COMMIT_MSG)" ]; then \
			git commit -m "$(GITHUB_COMMIT_MSG)" && echo "Committed (custom message)."; \
		else \
			git commit -m "$$STAMP" && echo "Committed: $$STAMP"; \
		fi; \
	fi
	git push -u origin main

# Full flow (sequential — safe with make -j): init → main → commit → gh create → verify
github-bootstrap:
	@$(MAKE) github-check
	@$(MAKE) git-init
	@$(MAKE) git-main
	@$(MAKE) github-initial-commit
	@$(MAKE) github-repo-create
	@$(MAKE) github-verify
