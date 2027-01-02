# Day 0 — First-Time Setup

## Prerequisites

- Node 22.13.0+ (`engines.node`; CI, the dev container, and hosted setup use the exact version in the managed `scripts/.node-version`, so install that one to match them), npm 10+ as the launcher, Git, Bash, `jq`, and Python 3. Governance npm operations use exact lock-verified npm 11.21.3.
- Claude Code, Codex, or another agent that can read `AGENTS.md`

The exact governance checker intentionally fails closed when Bash, `jq`, or Python 3 is unavailable,
because the authenticated hook corpus currently contains both shell and Python predicates. On
Windows, use the committed Linux dev container or WSL2. Native Windows is unsupported and the
checker fails closed; an unregistered environment that merely has similarly named executables is
not an approved substitute. Do not treat a skipped native-hook run as certified governance.

## Setup

```text
git clone https://github.com/ajenchen/design-system-for-app
cd design-system-for-app
npm run setup:all
```

`setup:all` is the provider-neutral single local, devcontainer, and hosted-setup entrypoint. It first executes the
role-specific `setup:governance` primitive, then installs and version-probes the lock-bound CLI
capabilities declared by the provider toolchain registry. CLI provisioning is not independent-review
activation or certification. A usable review still requires an activated managed broker, an exact
provider/runtime/surface/product-consumer certification tuple, author/reviewer separation, and the
required external evidence/readback. Until those bindings exist, the launcher remains plan-only and
must report `REVIEW-BLOCKED`. The host provider process remains vendor-managed; repository tooling
never claims to replace or certify that host runtime.

`setup:governance` ends by installing the Playwright Chromium pinned by `package-lock.json` into
`node_modules` (`PLAYWRIGHT_BROWSERS_PATH=0`, so a read-only image works too; on Linux together with
its system libraries, which needs root or passwordless sudo) and reading its exact version back;
`npm run audit:a11y` launches that copy first, not an image's default browser of another revision.
The browser comes from the Playwright CDN, not from the npm registry or a configured npm mirror. When
`governance/npm-registry.json` declares `"closedNetwork": true`, a failed browser download prints one
`GOV-PLAYWRIGHT-NOTICE` line instead of failing setup (the browser part of `audit:a11y` is not measured on that machine; with GitHub the
`Verify consumer` check still measures it in CI, without GitHub see "Without GitHub" below); without the
declaration the download failure still fails setup. Details: `docs/05-troubleshooting.md`, section "Playwright 瀏覽器".

### Without GitHub

For a copy of this repository that does not live on GitHub (a company git server, or no remote yet),
including a network that reaches only an `http://` npm mirror:

- **The checks.** `npm run verify:consumer` runs the same checks as the `Verify consumer` CI job on GitHub:
  `governance:check`, `typecheck`, `lint:imports`, `build`, `audit:a11y`, stopping at the first failure. The
  list lives only in that `package.json` script; `audit.yml` and the pre-push hook below only call it, so a
  check added there is run everywhere. Running it anywhere gives the same verdict.
- **Before every push.** `npm run setup:all` writes a `pre-push` hook into this clone's git hooks folder
  (`git rev-parse --git-path hooks/pre-push`; an existing hook that setup did not write is left alone). Pushing
  to a remote that is not GitHub runs `npm run verify:consumer` on the checked-out commit and blocks the push
  when it fails; it also blocks when the pushed commit is not `HEAD` or the working tree has changes, because
  the checks would then measure something else. Pushes to GitHub skip it (the protected-main `Verify consumer`
  check blocks there). `git push --no-verify` skips it once; `npm run governance:check` then lists the pushed
  commit as `GOV-PRE-PUSH-001` (a warning, it does not fail) until that commit passes once.
- **Accessibility and UI geometry in a closed network.** `audit:a11y` measures WCAG with axe and, in the same
  browser, the DS UI-geometry rules (every row of the installed `@qijenchen/design-system/tools/ui-geometry/contract.json`;
  failures are named `ui-geometry-<rule>`). It takes the first browser it finds: the Playwright
  Chromium pinned by `package-lock.json` that setup installed (from the Playwright CDN, or from
  `"playwrightBrowserMirror"` when declared), then an installed Google Chrome or Microsoft Edge on that machine
  (not the pinned revision), and prints which one and its version. Before measuring with an installed Chrome / Edge it
  opens a small control page with the same browser and options and prints whether it rendered (`對照頁:` line); if it
  does not, that browser counts as unusable on this machine. The Playwright browser does not come from the npm mirror. With
  `"closedNetwork": true` and no `"playwrightBrowserMirror"` in `governance/npm-registry.json` ("Company
  npm registry mirror"), nothing the repository arranges provides a browser: `governance:check` lists `GOV-A11Y-COVERAGE-001`,
  and on a machine without a usable Chrome or Edge `audit:a11y` prints one `沒量到:` line naming the declaration (and the control-page
  failure, if any), checks the four rules that need no browser
  (`html-has-lang`, `html-lang-valid`, `document-title`, `meta-viewport` on each built `dist/index.html`) and
  does not fail the chain for the missing browser. Every other check still fails on errors. Without that
  declaration a missing browser fails `audit:a11y` (`INSTRUMENT-FAIL`) when neither the pinned one nor a usable Chrome /
  Edge is found: an unmeasured run is never read as a pass. When the control page renders but an app page does not,
  `audit:a11y` fails (`INSTRUMENT-FAIL`) with or without the declaration — that is not a limit of the environment.
- **Upgrades.** There is no automatic upgrade merge request outside GitHub (`sync-design-system.yml` runs only
  there). Run `npm run sync-all -- --apply --to X.Y.Z` on a branch and open the merge request yourself; from
  0.1.0-beta.164 an upgrade needs only the npm registry (docs/04-ds-upgrade.md, "Networks that reach only npm").

A successful command prints `scope=local-bootstrap`, `providerCertification=not-checked`,
`externalActivationRequired=false`, and `recordedContentDebt=<N>`. Treat these as an explicit boundary: the checkout bootstrap is
verified, but cloud/provider runtime certification and external activation still require their
independent target-bound evidence and readback. `recordedContentDebt` counts the content findings
the product has registered as existing debt (below); it is never a content-compliance claim.

### Recorded content debt

The last setup stage replays every content rule (layout magic numbers, consumer app invariants,
escape-marker ratchet, `any`, and so on) over the product source. A product that already has such
findings would otherwise fail `setup:all` with `GOV-CONTENT-001` until every one is fixed — and it
cannot fix them without a working environment. Register the existing findings once instead:

```text
npm run governance:check                       # see what fails
npm run governance:debt -- --record --by "<who>" --reason "<why these are accepted for now>"
git add governance/content-debt-baseline.json  # commit it in the same PR, where reviewers see it
```

`governance/content-debt-baseline.json` is product-owned; its format is the upstream-managed
`governance/schemas/content-debt-baseline.schema.json`. Each cell is rule + file + hook + event, and
holds line-number-free fingerprints of the findings, so moving code does not change it. The same
installed checker reads the same baseline in `setup:all`, `npm run governance:check`, and the
`Verify consumer` CI job:

- a finding that is in the baseline does not block;
- a new finding blocks and names the file: a file, rule, or hook not in the baseline, or a finding
  line the hook did not report when the baseline was recorded. The granularity is the hook's own
  report — a hook that reports one line per kind of violation (for example one line for every
  hand-written `<table>` in a file) shows a new kind, not a second occurrence of the same kind. The
  count is in report lines: a file with no recorded debt for that hook counts the hook's whole report,
  including its fixed explanation, so it is larger than the number of blocked source lines. The
  message quotes every report line that is not in the baseline as the hook printed it, in report
  order, with the source line numbers (for example `462: <div role="group" …>`);
- a recorded finding that no longer occurs blocks (`GOV-CONTENT-DEBT-002`) until you shrink the
  baseline with `npm run governance:debt -- --prune` — the baseline may only shrink;
- a hand-edited baseline (its `entriesSha256` no longer matches) blocks as `GOV-CONTENT-DEBT-001`;
  growth goes only through `--record`, which writes who registered the findings and why. To recover,
  restore the file with `git checkout -- governance/content-debt-baseline.json`, or rebuild it from
  scratch with `--record` (the rebuilt file does not keep the old registrations; `--prune` refuses an
  invalid baseline);
- without a baseline file every finding blocks, as before.

`npm run governance:debt -- --list` shows recorded, unrecorded, and fixed-but-still-recorded findings,
one line per finding, without writing. It replays every hook on every file even when there is no
baseline yet, so its unrecorded findings are exactly what `--record` would register. (Without a
baseline, `governance:check` and `setup:all` stop at the first failing hook of each file, so they can
name fewer findings than `--list`.) This is the same model as ESLint bulk suppressions
([eslint.org/docs/latest/use/suppressions](https://eslint.org/docs/latest/use/suppressions):
existing violations are not reported while new code is enforced, and once a suppressed violation is
fixed ESLint exits non-zero until `--prune-suppressions` removes it). Native write-time hooks are
per-write accelerators and do not read the baseline; the hooks-off checker above is the authority.

The environment's npm only launches committed Node scripts. The governance phase resolves the canonical
npm tarball URL and SHA-512 from the committed lock, downloads those bytes with Node HTTPS,
closed-parses them into a disposable root, probes the exact CLI, and uses that same independent
runtime for the lifecycle-disabled install and signature audit. It never executes PATH npm or an
ignored `node_modules/npm` as authority. It then runs the exact installed hooks-off governance check;
any failed step stops setup. A malicious committed Git snapshot, host, Node/TLS runtime, or canonical
registry endpoint is outside this repository-only proof. The last stage is the local deterministic conformance boundary, not provider runtime
certification. It verifies the exact package/lock/BOM, installed governance corpus, each provider's
declared native-event projection and explicit hard-gate fallback, shared skills, and generated
digests without relying on native hooks or changing the checkout. Runtime certification remains
`not-certified` until independently signed target-bound evidence and external enforcement readback
are activated.

## Local, cloud, and container setup

Use the same canonical fresh-checkout bootstrap everywhere; run it locally and configure it explicitly in each hosted environment:

The Node.js version has one source: the managed `scripts/.node-version` (an exact `X.Y.Z`, delivered
and updated by `npm run sync-all`; it lives under `scripts/` because an upgrade can only deliver managed
files inside the paths its transaction owns). CI (`actions/setup-node` `node-version-file`), the dev
container image, and `scripts/cloud-setup.sh` use it, and the design-system repository checks they
agree before a release ships. `engines.node` is the wider range
consumers may run.

- Local macOS/Linux: install the Node.js version in `scripts/.node-version` (nvm, fnm, mise, or the
  official installer), then run `npm run setup:all` from the repository root.
- Hosted environments run the managed `scripts/cloud-setup.sh` (delivered and updated by
  `npm run sync-all`): it installs the exact Node.js in `scripts/.node-version` from the official release on
  nodejs.org, verifies the archive against the release's `SHASUMS256.txt`, runs `npm run setup:all`
  with that Node.js, and returns that command's own exit status; a failed download or checksum exits
  non-zero. The environment itself keeps only the short Setup script below: it enters
  `<repository-folder>` when the session starts one level above the checkout (the official guide does
  not document the script's working directory; a Setup script run on Claude Code on the web started in the directory that
  contains the checkout, with the repository in its own subfolder), skips with exit 0 when that folder has no
  `scripts/cloud-setup.sh` (another repository), and
  otherwise returns `cloud-setup.sh`'s exit status. Replace `<repository-folder>` with this
  repository's folder name; left unreplaced, it still works when the session starts at the repository root.
- Codex Cloud: set both the environment **Setup script** and **Maintenance script** to the script
  below. Codex runs setup after checkout and maintenance after restoring a cached container, and setup
  scripts run with internet access, as described in the [official Codex Cloud environment guide](https://developers.openai.com/codex/cloud/environments);
  its **Set package versions** setting does not document exact-patch pins, so `cloud-setup.sh` installs
  the exact `scripts/.node-version` itself.
- Claude Code on the web: put the Setup script below in an environment used only for this
  repository's sessions. The official guide says the setup script runs the first time you start a
  session in an environment; when it finishes within roughly five minutes the filesystem is saved as a
  snapshot that later sessions start from, skipping the setup script, and the script runs again only
  when the environment's setup script or allowed network hosts change or the cache expires after
  roughly two days. The guide does not say the cache is kept per repository, so in an environment
  shared with other repositories (such as **Default**) a first session for another repository makes
  the script skip, and this repository's later sessions start from a snapshot with neither the exact
  Node.js nor a completed `setup:all` (not yet measured). To add the environment: on the new-session
  screen at claude.ai/code open the environment selector (the first control in the row under the
  message box), select **New environment**, set **Network access** to **Limited** with **Allow package
  managers** checked, paste the script into **Setup script**, select **Add environment**, and choose
  that environment in the selector whenever you start a session for this repository. The official
  guide documents that the script runs as root on Ubuntu 24.04 before Claude Code launches, that each
  session's VM is x86_64, that the environment's own variables are not set yet, that a script that exits
  non-zero makes the session fail to start or start without what it failed to install, and that the
  preinstalled Node.js versions are 20, 21, and 22 (22 on `PATH`). `nodejs.org` is on the default
  allowlist of **Limited** network access with **Allow package managers** checked; if that box is
  cleared, add `nodejs.org` under **Allowed domains**.
  Because the short script itself does not change when `scripts/cloud-setup.sh`, `scripts/.node-version`,
  or the committed lock change in the repository, such a change does not rebuild the cached snapshot
  (only an edit to the environment's setup script or allowed hosts, or the roughly two-day expiry,
  does). `setup:all` only requires Node.js 22.13.0 or newer, so it does not flag a session that still
  has the previous `scripts/.node-version`. After such a change (for example a design-system upgrade),
  either run `bash scripts/cloud-setup.sh` in the session (the same approach the guide gives for a
  setup script change: run the commands in the session), or save any edit to the environment's Setup
  script so the next session rebuilds the snapshot. If the environment's first session ran before this
  repository had `scripts/cloud-setup.sh`, the cached snapshot holds that skip; rebuild it the same way.
  To check a new session, run `node --version` (expected: the version in `scripts/.node-version`) and
  `npm run governance:check` (it runs the checker that `setup:all` installs, so it fails when setup did
  not complete). The installed Node.js is also linked into `/usr/local/bin`, but a session's own `PATH`
  puts the preinstalled `/opt/node22/bin` ahead of it (measured in a workspace session; the guide says
  22 is on `PATH` by default), and a Setup script's `export` does not reach the session. So the
  SessionStart hook pins each session's Node.js to `scripts/.node-version`: in a cloud session it runs
  `scripts/cloud-setup.sh --pin-session-path`, which appends `export PATH="/opt/node-v<version>/bin:$PATH"`
  to the session environment file that every later command runs first (the documented route in
  [Persist environment variables](https://code.claude.com/docs/en/hooks#persist-environment-variables));
  it skips local sessions, and when that Node.js is missing it warns at session start without
  blocking. Repository hooks load only in a single-repository session outside a project thread
  ([Setup scripts vs. SessionStart hooks](https://code.claude.com/docs/en/cloud-environments#setup-scripts-vs-sessionstart-hooks)).
  Codex Cloud runs the Setup script in a separate shell from the agent, so `cloud-setup.sh` writes the
  same line into a marked block at the top of `~/.bashrc`, as the
  [Codex Cloud environment guide](https://developers.openai.com/codex/cloud/environments) recommends
  for anything that must persist. To check a session's Node.js, run `command -v node; node -v`
  (expected: `/opt/node-v<version>/bin/node` and the version in `scripts/.node-version`). See
  [Setup scripts](https://code.claude.com/docs/en/cloud-environments#setup-scripts),
  [Environment caching](https://code.claude.com/docs/en/cloud-environments#environment-caching),
  [Configure your environment](https://code.claude.com/docs/en/cloud-environments#configure-your-environment),
  [Default allowed domains](https://code.claude.com/docs/en/cloud-environments#default-allowed-domains),
  and [Setup script failed](https://code.claude.com/docs/en/web-quickstart#setup-script-failed).

  One line (enters the repository folder when the session starts one level above it; skips quietly
  when `scripts/cloud-setup.sh` is absent):

  ```bash
  cd "<repository-folder>" 2>/dev/null; [ ! -f scripts/cloud-setup.sh ] || exec bash scripts/cloud-setup.sh
  ```
- GitHub Codespaces/devcontainer: the committed `postCreateCommand` invokes the same
  `setup:all` implementation after checking the pinned system tools.

The environment's npm is only the launcher for `npm run setup:all`. Once the committed Node
script starts, it reads the canonical npm tarball URL and SHA-512 from the committed lock, downloads
those bytes with Node HTTPS, closed-parses them into a disposable root, probes that exact CLI, and
uses the same independent runtime for both the lifecycle-disabled install and registry-signature
verification. Neither PATH npm nor an ignored `node_modules/npm` is executed as authority. It then
calls the exact installed provider-neutral checker with hooks off. This repository proof assumes the
committed Git snapshot, Node runtime/TLS, and canonical registry endpoint are not malicious; it
cannot certify a hostile host. Any step failing stops setup. Repository SessionStart remains verification-only; it never installs
or repairs dependencies. The same `setup:all` works on local macOS/Linux, Codex Cloud, Codespaces, and other Linux
devcontainer hosts; Claude Code on the web runs it through the Setup script above (see the network
note below). Native Windows is unsupported; use WSL2 or the committed Linux
dev container.

Outbound HTTPS that a proxy re-signs (Claude Code on the web, most corporate proxies) works when
the proxy CA is in the host system trust store and Node.js is 22.15.0 or newer: every registry
request in the locked setup chain then trusts Node's bundled CA store plus the system store (the
exact npm runs with `--use-system-ca`) and still ignores CA and `NODE_OPTIONS` environment
variables. A credential-free `HTTPS_PROXY` / `NO_PROXY` is used only for routing and adds no trust
(TLS still trusts only those two stores); a proxy URL that carries credentials is still ignored. On
Node.js 22.13.x–22.14.x the locked npm trusts only Node's bundled store, so such a host needs
Node.js 22.15.0+. Install a proxy CA into the system trust store; `NODE_EXTRA_CA_CERTS` or
`SSL_CERT_FILE` alone is not used.

Network on Claude Code on the web: the locked setup connects directly unless a credential-free
`HTTPS_PROXY` is set, in which case every host outside `NO_PROXY` goes through that proxy (routing
only, see above). Besides the npm registry, the registry signature audit (`audit signatures`)
downloads Sigstore TUF metadata from `tuf-repo-cdn.sigstore.dev`, and `setup:all` downloads the locked
Playwright Chromium from `cdn.playwright.dev` (fallback `playwright.download.prss.microsoft.com`); with
**Limited** network access, add those hosts under **Allowed domains** when they are not already allowed. In a Setup script run there no
proxy variable was set and both hosts were reached directly; inside a session that CDN is reachable
only through the session's credential-free `HTTPS_PROXY`, which the locked setup forwards, so when `setup:all` is rerun in the session (for example after a committed-lock change) the
signature audit reaches that CDN through the proxy. A
session where `setup:all` did not complete is degraded; do not claim compliance there.

Successful `setup:all` output is intentionally scoped as `scope=local-bootstrap`,
`providerCertification=not-checked`, and `externalActivationRequired=false`. Ordinary bootstrap is
complete on its own; per-surface certification and external activation are opt-in hardening lanes,
not preconditions.

## Company npm registry mirror (Artifactory, Nexus, Verdaccio)

Without a configuration every install and governance step uses `https://registry.npmjs.org/`. A
network that can reach only a company mirror commits one file, `governance/npm-registry.json`
(product-owned: `sync-all` never writes it; delete the file to go back to the official registry):

```json
{
  "schemaVersion": 1,
  "registry": "https://artifactory.example.com/artifactory/api/npm/npm-remote/",
  "auth": { "kind": "environment-variable", "name": "ARTIFACTORY_NPM_TOKEN" }
}
```

- `registry` is the npm endpoint your mirror documents (Artifactory:
  `https://<host>/artifactory/api/npm/<repo>/`; Nexus: `https://<host>/repository/<repo>/`).
  `https://` and `http://` are accepted, without user name, password, query, or fragment; the trailing
  slash is added. For `https://` the TLS certificate must chain to the Node.js bundle or the host system
  trust store (Node.js 22.15.0+ reads the system store).
- A plain `http://` mirror installs normally (from 0.1.0-beta.163), and every `setup:all` prints a `GOV-NPM-REGISTRY-NOTICE`
  block naming what plain HTTP cannot protect. Packages already in `package-lock.json` must still match
  their SHA-512, so a modified tarball still fails. But the hashes written when you add or upgrade a
  package arrive over the same plain connection (create and update the lock on a machine that reaches
  `https://registry.npmjs.org/`); the signing keys, signatures, advisories, and attestation list arrive
  over it too, so someone on the network path can replace them together; and a mirror token is sent in
  clear text. Use `https://` whenever the mirror offers it.
- `"closedNetwork": true` (optional; only `true` is accepted, delete the key for the default) declares a
  network that reaches neither `registry.npmjs.org` nor `tuf-repo-cdn.sigstore.dev`. Setup then never
  contacts them: registry signatures are verified against the mirror's own `-/npm/v1/keys` (a bad
  signature still fails), and the vulnerability audit runs against the mirror's
  `-/npm/v1/security/advisories/bulk` (a real advisory still fails). Whatever the mirror does not serve,
  and attestations (they need the Sigstore trust root), are not checked; setup continues and lists each
  such check in the same `GOV-NPM-REGISTRY-NOTICE` block. The lock SHA-512 is still compared. Nothing
  is downgraded without this key: an unreachable endpoint still stops setup, either with
  `GOV-NPM-REGISTRY-002` or, when npm's own registry-signature audit cannot reach the Sigstore trust
  root, with the failing setup step's own error. With this key, a failed browser download produces
  `GOV-PLAYWRIGHT-NOTICE`. Without a configured browser mirror, `governance:check` reports
  `GOV-A11Y-COVERAGE-001` even on a machine with a working browser. Check the browser and version
  printed by `npm run audit:a11y`. For acceptance, set `DS_REQUIRE_BROWSER=1` in the environment
  before running `npm run verify:consumer`. This makes a missing browser measurement fail the run.
  See [Playwright 瀏覽器](05-troubleshooting.md) for offline installation and result interpretation.
- `"playwrightBrowserMirror": "<url>"` (optional; from 0.1.0-beta.168) names a company-internal copy of the
  Playwright browser downloads, laid out like the Playwright CDN (`<url>/builds/chromium/<revision>/…`;
  https://playwright.dev/docs/browsers). `setup:all` downloads the browser from it (Playwright's
  `PLAYWRIGHT_DOWNLOAD_HOST`, set only from this file; the variable in your environment is still stripped) and
  still reads back the exact version. The URL follows the same rules as `registry` (no credentials, query, or
  fragment).
- Upgrades follow the same key from 0.1.0-beta.164: `sync-all` then needs only the npm registry, not GitHub
  or `tuf-repo-cdn.sigstore.dev`, and a network that reaches only `https://registry.npmjs.org/` itself
  declares the key together with the official registry. The exact file form, what such an upgrade checks
  instead, and what to do when npm rotates its signing key are described once, in docs/04-ds-upgrade.md,
  "Networks that reach only npm".
- `auth` is optional. `environment-variable` names the variable that holds the token (only the name is
  committed; the value stays in your shell or CI secret). `{ "kind": "user-npmrc" }` instead takes the
  one `//<host>/<path>/:_authToken=` (or `:_auth=`) line for that mirror from your `~/.npmrc`. Either way
  only that single line is written into the temporary npm configuration of the locked steps; the token
  never enters the repository, an environment variable of the locked steps, or the logs.
- The mirror source is read only from this committed file. `NPM_CONFIG_*` / `npm_config_*` variables are
  still stripped from every locked step, so the environment cannot redirect downloads.
- Integrity does not depend on the URL: every package must still match the SHA-512 in
  `package-lock.json`, and on upgrade the design-system packages must also match the release BOM
  (read from GitHub), or, with `closedNetwork`, carry npm's registry signature (docs/04-ds-upgrade.md,
  "Networks that reach only npm"). `package-lock.json`
  may record either the official tarball URL or the same `<name>/-/<file>.tgz` path under the configured
  mirror; any other host fails `governance:check` with `GOV-SUPPLY-001`.
- Signatures, provenance, and the vulnerability audit read three small endpoints: `-/npm/v1/keys`,
  `-/npm/v1/attestations/…`, and `-/npm/v1/security/advisories/bulk`. They are asked from the mirror
  first; a mirror that does not forward one of them is answered by a direct read of that one endpoint
  on `registry.npmjs.org`. When the mirror does not forward `-/npm/v1/keys`, setup still verifies both
  things npm's own signature audit verifies: every registry signature against the official keys, and every
  package attestation (signed name and SHA-512 against the lock, publish keys, then the Sigstore
  signature, certificate, and transparency log through the sigstore bundled with the locked npm; its
  trust root comes from `tuf-repo-cdn.sigstore.dev`, the same host npm's audit reads). When an endpoint
  answers from neither place, or a signature or attestation fails, setup stops and names it
  (`GOV-NPM-REGISTRY-002`); no check is skipped unless the file declares `closedNetwork` (above).
- The GitHub-hosted workflows (`Verify consumer` in `audit.yml`, the upgrade receiver
  `sync-design-system.yml`) are given no mirror token: they work through the mirror only when GitHub's
  runners can reach it and it serves reads without a token. With a company-internal mirror, or one that
  needs a token, run `setup:all` and upgrades on machines inside that network (docs/04-ds-upgrade.md,
  "Where to run an upgrade").
- Plain `npm` commands you run yourself (`npm install --package-lock-only`, `npm install` for
  adding a package) do not read this file: put the same `registry=` line (and the token line) in your
  user `~/.npmrc`, or pass `--registry=<same URL>`. The project `.npmrc` stays managed.

## Release authority

Every provider uses the same standard five-step release SSOT:
`pr-checks → merge → publish → readback → consumer`. The upstream release mirror alone delivers an
exact snapshot to the template repository. The product receiver (`.github/workflows/sync-design-system.yml`) is downstream-only: it
dynamically discovers every root-workspace `package.json`, pins governed packages to one exact
release, updates the single package lock, uses that same dynamic path set for status and staging,
and pushes an automation branch; the upstream release orchestrator opens the PR so that `Verify consumer` runs on it. The receiver never opens or merges that PR, publishes, or writes protected `main`.
