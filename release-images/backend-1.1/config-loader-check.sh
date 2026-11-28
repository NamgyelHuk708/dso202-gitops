#!/bin/sh
# =============================================================================
# File        : release-images/backend-1.1/config-loader-check.sh
# Assignment  : DSO202 Assignment 4
# Descriptor  : Task 7 preparation - release images
# Purpose     : Entrypoint wrapper of backend release 1.1 ("internal refactoring
#               of configuration loading; API unchanged").
#
# Release 1.1 only supports configuration loader version 2, selected with
# CONFIG_LOADER_VERSION=2. Without it the container must not start half-
# configured: it prints ONE line saying which variable is needed and with
# which value, and exits 1. Kubernetes then restarts it (CrashLoopBackOff),
# the readiness probe never passes, and the Deployment reports
# ProgressDeadlineExceeded after progressDeadlineSeconds (contract C6).
#
# With the variable set, it hands over to the 1.0 image's own entrypoint
# with the original arguments, so the application starts exactly as in 1.0.
# =============================================================================
set -eu

if [ "${CONFIG_LOADER_VERSION:-}" != "2" ]; then
  # stderr, so it appears in 'kubectl logs' next to the application's output.
  echo "[config] FATAL: backend 1.1 requires environment variable CONFIG_LOADER_VERSION=2 (got: '${CONFIG_LOADER_VERSION:-<unset>}'); refusing to start" >&2
  exit 1
fi

exec docker-entrypoint.sh "$@"
