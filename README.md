# go-scan

`go-scan` is a Go command-line tool for authorized penetration testing of networks and services. It collects host, port, and web service information and includes active security checks. The module path is `github.com/devsolux/go-scan`.

## Penetration testing and remediation

Penetration testing helps defenders see a system from an attacker's perspective. It helps answer what an attacker could discover, which weaknesses they could use, and what the impact would be. Use those findings to prioritize fixes such as closing unnecessary services, patching vulnerable software, and tightening access controls. Retest the affected systems to confirm that the fixes closed the gaps.

## Repository layout

| Path | Purpose |
| --- | --- |
| `main.go` | CLI entry point |
| `internal/common` | Configuration, input parsing, and logging |
| `internal/plugins` | Network scanning and protocol handlers |
| `internal/webscan` | Web service inspection and embedded assets |
| `.github/workflows/go.yaml` | Manually triggered Go dependency checks |

## Dependency maintenance

The project requires Go 1.27.5 or later. The Makefile targets require Make. JSON update reporting also requires `jq`.

| Command | Purpose |
| --- | --- |
| `make verify` | Show the active Go version and toolchain setting |
| `make verify-modules` | Check the integrity of dependencies in the local module cache |
| `make updates-direct` | List direct dependencies and available updates |
| `make updates-json` | Report available module updates as JSON objects |

Review changes to `go.mod` and `go.sum` together when updating dependencies.

## GitHub Actions

In the Actions tab, select **Go dependency checks**, then **Run workflow**. The job runs on Ubuntu 24.04 with read-only repository access. It reads the Go version from `go.mod`, checks that Cosign is installed, and verifies that the dependency graph resolves without changes to the checked-in manifests.

## License

MIT. [License](LICENSE)
