# Errors

## ERR-20260531-001 GitHub API rate limit during setup

**Logged**: 2026-05-31T17:00:00+08:00

**Context**: `scripts/02-install-llama-cuda.ps1` originally used the GitHub REST API to resolve the latest `ggml-org/llama.cpp` release.

**Error**: GitHub returned `API rate limit exceeded`.

**Root Cause**: Unauthenticated REST API calls are rate limited for the shared network egress IP.

**Fix**: Resolve the latest release tag through the public `/releases/latest` redirect and download assets by deterministic release URLs instead of calling the REST API.

**Prevention**: Prefer non-API release redirects or pinned tags for bootstrap scripts that must work without user GitHub credentials.

## ERR-20260531-002 PowerShell script path default evaluated too early

**Logged**: 2026-05-31T17:00:00+08:00

**Context**: `scripts/02-install-llama-cuda.ps1` used `$PSScriptRoot` in a `param()` default for `InstallDir`.

**Error**: The install path resolved to `\..\tools\llama.cpp-cuda`, which PowerShell expanded under `C:\tools` instead of the workspace.

**Root Cause**: In this execution path, `$PSScriptRoot` was not populated during parameter default evaluation.

**Fix**: Resolve `$ScriptRoot` and `$RepoRoot` after `param()` and derive default paths in the script body.

**Prevention**: Avoid `$PSScriptRoot` in `param()` defaults for portable setup scripts; compute defaults after parameters are bound.

## ERR-20260531-003 PowerShell query string interpolation in download URL

**Logged**: 2026-05-31T17:00:00+08:00

**Context**: `scripts/03-download-model.ps1` built a Hugging Face URL with `$FileName?download=true`.

**Error**: `curl` returned HTTP 404 even though the file existed in the Hugging Face model API and `HEAD` worked with the literal URL.

**Root Cause**: PowerShell variable interpolation did not clearly delimit `$FileName` before the `?download=true` query string.

**Fix**: Use `${FileName}?download=true` and fail fast when `curl` returns a non-zero exit code.

**Prevention**: Use `${var}` whenever appending query strings or punctuation immediately after interpolated PowerShell variables.
