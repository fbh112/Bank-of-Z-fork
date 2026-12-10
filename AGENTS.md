# AGENTS.md

This file provides guidance to agents when working with code in this repository.

## Commands (nothing builds or runs locally — everything executes on z/OS USS)
- There is no local build/lint/test toolchain. Build = DBB on z/OS, driven from `.setup/*.sh`. Local `.vscode/tasks.json` tasks (`setup-local.sh`, `pipeline-local.sh`) only orchestrate remote USS via Zowe CLI (profile `bankz`, `rse-api-for-zowe-cli`). The git branch is cloned remotely, so **changes must be committed and pushed before a remote run sees them**.
- Full install (phases on USS): `bash .setup/setup-common.sh <validate-prereqs|environment|install-bank-of-z|verify-installation|deprovision-db2>`.
- Incremental rebuild + redeploy: `bash .setup/pipeline-common.sh <build|deploy|build-and-deploy> [full]` (default is impact/incremental build). Start/stop servers: `bash .setup/runtime-manage.sh <stop|start|restart|verify> <all|ims|cics|frontend>`.
- All tests: `bash tests/run-all.sh` (runs every `tests/test_*.sh`; needs a live deployment; `IMS_DISABLED=true` skips scripts with `_ims` in the name).
- Single test: `bash tests/test_get_customer_cics.sh` (override targets with `BASE_URL`, `FRONTEND_URL`, `BASE_HTTPS_URL`, `FRONTEND_HTTPS_URL`; defaults come from `.setup/config/setenv.sh`).
- Python unit tests (run locally, no z/OS needed): `python3 -m unittest tests.test_db2_provisioning` or one case: `python3 -m unittest tests.test_db2_provisioning.ProvisioningTests.test_catalog_override_and_default`.
- Static analysis: ZCodeScan rules in `zcodescan/zcodescan-rules.yaml` (run on z/OS via `.setup/tasks/task-zcodescan-static-scan.sh`, scans `src/base`, `max_rc: 4`).
- Secrets: pre-commit runs IBM `detect-secrets` against `.secrets.baseline` with `--fail-on-unaudited`; new high-entropy strings need auditing.
- **Commits must be signed off**: `git commit -s -m "..."` (DCO enforced; see `.bob/git-commit-guidelines.md`).

## Layout / architecture
- `src/base/{cics,ims,batch,mq}` — COBOL/PL/I/BMS/HLASM/Java. COBOL sources must sit under a `cobol/` dir, PL/I under `pli/` (DBB globs in `dbb-app.yaml`). Directory decides deploy type: `ims/cobol`→IMSLOAD, `cics/cobol`→CICSLOAD, `ims/PSB`→PSBLOAD, `ims/DBD`→DBDLOAD, `batch`→LOAD.
- `src/api` — z/OS Connect API. `openapi.yaml` + `operations/<url-encoded path>/<verb>/*.yaml` (dir names are percent-encoded, e.g. `%2Faccounts%2F%7BaccountId%7D`). `/ims/...` routes are separate operations from the CICS ones.
- `src/frontend` — zero-build vanilla JS + Carbon web components (see `src/frontend/README.md`).
- `.setup/` — setup/pipeline scripts, Jinja2 (`.j2`) JCL templates, `config/config.yaml` (single source of config → `setenv.sh` exports env vars), DBB languages in `build/`, Wazi Deploy in `deploy/`.
- Customer ID routing: `C…` = CICS, `I…` = IMS; IMS has no create/delete/transfer/transactions routes (frontend guard `imsNotImplementedError` in `js/api.js`). Sort code is fixed `987654`.

## Code style / gotchas
- Source encoding: mainframe files (`.cbl .cpy .bms .pli .asm .jcl .sh .lnk .data` …) are EBCDIC `ibm-1047` on z/OS via `.gitattributes`; `.json .xml .yml .md .java` are UTF-8. Do not change `.gitattributes` encodings or add binary/UTF-8 content to those file types. `.yaml` is listed twice (ibm-1047 then utf-8; last wins); `config.yaml` is `iso8859-1`.
- COBOL: fixed-format (code from col 8, comments `*` in col 7); compiler options via leading `CBL CICS('SP,EDF')` / `CBL SQL` lines. Copybooks live in `src/base/{cics,ims}/copy` (`.cpy`, 8-char names, see `zapp.yaml` syslib). Programs abend through `ABNDPROC` rather than returning errors silently. DB2 host variables use `HV-` prefix.
- Compile options are derived by DBB (`LIB` + `CICS`/`SQL` auto-appended). `IBTRAN.cbl` has special compile/link options (31→64-bit Java bridge) — do not "normalize" them in `dbb-app.yaml`.
- ZCodeScan severity/limits to respect: no GOTO/ALTER/NEXT SENTENCE, no SELECT *, check SQLCODE after every EXEC SQL, explicit scope terminators (`END-IF/END-EVALUATE/END-READ/END-CALL`), EVALUATE needs `WHEN OTHER`, inline PERFORM ≤30 lines, nesting ≤6, procedure ≤100 lines.
- Shell scripts: `set -e`, source `config/setenv.sh`, use `print_info/print_success/print_error/print_stage` from `.setup/lib/`. Files ending `-local.sh` run on the workstation; `-remote.sh`/`-common.sh` run on z/OS (z/OS bash is not at `/bin/bash` assumption-safe: use `/usr/lpp/IBM/foz/...` paths from `dbb-app.yaml`).
- `.setup/config/config.yaml` `app_short_name` is max 3 chars and is embedded in region/server names (`CICSBOZ`, `BAQBOZ`, `FEBOZ`).
- Never commit `.setup/config/.env`, `.env`, `.zdx.json`, `zowe.config.user.json`, or `logs/` (gitignored).

## Workspace Type
Application platform: IBM Z
Languages: IBM Enterprise COBOL for z/OS, PL/I, HLASM (IMS DBD/PSB), BMS, JCL, Java (IMS JMP / MQ), shell/Python tooling.
No data dictionary exists (no `bobz/DD.json`); do not assume one.

## Coding Standards
No workspace coding-standards skill is defined. Apply the ZCodeScan rules listed above (`zcodescan/zcodescan-rules.yaml`) as the enforced standard.

## Technical Documentation
Docs are a Jekyll site under `docs/docs/`. **All newly created documentation (specs, analyses, architecture notes, guides, diagrams) must be saved under the `docs/` folder** (e.g. `docs/docs/<section>/<name>.md`), never beside the source or in the repo root. Existing program-level specs beside the source (e.g. `src/base/batch/MonthlyStatementSpecification.md`) are legacy and stay where they are.

| Area | Documentation File(s) | Purpose |
|------|----------------------|---------|
| `src/base/cics`, `src/base/ims` programs | `docs/docs/architecture/application-components.md`, `application-flow.md` | Component roles and request flow |
| `src/base/batch` (statement programs) | `src/base/batch/MonthlyStatementSpecification.md` | Spec for `BNKSTMTC`/`BNKSTMTP`; JCL must use `SYSPRINT` DD |
| `.setup/`, `dbb-app.yaml` | `docs/docs/architecture/build-and-deployment.md`, `docs/docs/reference/commands-reference.md` | Build/deploy pipeline and commands |
| `.setup/config/config.yaml` | `docs/docs/reference/configuration-reference.md`, `docs/docs/installation-and-setup/environment-configuration.md` | Configuration options |
| Repository layout | `docs/docs/reference/repository-structure.md` | Directory map |
| All programs (CICS, IMS, batch, Java) | `docs/docs/architecture/application-inventory.md` | Program inventory: type, role, dependencies |

Auto-update rules: when changing code or config, check the mapped doc above and prompt to update it if out of sync; consult the mapped doc when analyzing a program; extend this table when adding programs or docs (new doc paths must be under `docs/`).

## ZAPP Configuration

**File:** `zapp.yaml`
**Reference:** https://ibm.github.io/zopeneditor-about/Docs/zapp.html

**Property groups defined:** search-all-local (language unset), cobol-local (COBOL), remote-libraries (COBOL)

**Syslib paths (copybook/include resolution):**
- `cobol-local` (local): `src/base/cics/copy`, `src/base/ims/copy`
- `search-all-local` (local): `src/base/cics/copy`, `src/base/ims/copy`; (mvs): `${DTE_COPYBOOK_DATASET}`
- `remote-libraries` (mvs): `BANKZ.DBB.BMS.COPY`, `CICSTS63.CICS.SDFHCOB`

**Analysis profile (`my-analysis`, type: analysis):**
- `cobol-scope`: `src/base/cics/cobol`, `src/base/ims/cobol`, `src/base/batch/cobol`
- `pl1-scope`: `src/base/ims/pli`, `src/base/batch/pli`
- `jcl-scope`: `src/base/batch/jcl`
- IMS libraries: `ims-psb` = `src/base/ims/PSB`, `ims-dbd` = `src/base/ims/DBD`
- `imsRuntime: IMS_CICS`, `containsCics: true`
- No PL/I include, HLASM, or JCL proclib directories exist in the workspace, so no property groups are defined for them.

**Zowe/other profiles:** `taz-test` (test), `zcodescan` (zcodescan), `BankOfZFullBuild` and `BankOfZAppBuild` (userbuild)

**Custom variables used:** `${DTE_COPYBOOK_DATASET}`, `${ZOS_USER}`, `${ZOS_HOST}`, `${ZOS_WORKSPACE}`, `${application}` (define under `zopeneditor.zapp.variables` in VS Code user settings)
