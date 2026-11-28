# =============================================================================
# File        : release-images/backend-1.1/Dockerfile
# Assignment  : DSO202 Assignment 4
# Descriptor  : Task 7 preparation - release images (Unit III 3.2, Unit IV 4.3)
# Purpose     : Builds backend release 1.1 as namgyelhuk708/dso202-backend:1.1.
#
# Why this file exists: Task 7, Part B releases a backend 1.1 whose release
# note reads "internal refactoring of configuration loading; API unchanged",
# and which fails in dev until a new setting is supplied as a value
# (contract C2, fix-forward). The module tutor did not publish
# sarojsanyasi/dso202-backend:1.1 (Docker Hub lists only 1.0, see
# docs/evidence.md, "Task 7 preparation"), so the student builds it from the
# tutor's 1.0 image, and documents it in README.md ("Release images").
#
# What changes: only the start-up path. A wrapper checks that the new
# configuration loader is selected (CONFIG_LOADER_VERSION=2) and otherwise
# stops with one log line naming the variable and the value it needs. The
# application code in /app is not modified, so the API is unchanged.
#
# Build : docker buildx build --platform linux/arm64 --load \
#           -t namgyelhuk708/dso202-backend:1.1 release-images/backend-1.1
# =============================================================================

# Pinned by digest to the exact 1.0 image the cluster already runs.
FROM sarojsanyasi/dso202-backend:1.0@sha256:1fe3f34c8c2dacc9b97312eab10b67e5c44cd42370c0316cec49ee0aef136df4

LABEL org.opencontainers.image.title="dso202-backend" \
      org.opencontainers.image.version="1.1" \
      org.opencontainers.image.description="Task Tracker backend 1.1: internal refactoring of configuration loading; API unchanged" \
      org.opencontainers.image.source="https://github.com/NamgyelHuk708/dso202-gitops.git" \
      org.opencontainers.image.base.name="docker.io/sarojsanyasi/dso202-backend:1.0"

# Owned by root and not writable by the 'app' user that runs the container;
# 0755 so 'app' can execute it.
COPY --chmod=0755 config-loader-check.sh /usr/local/bin/config-loader-check.sh

# The 1.0 image starts with ENTRYPOINT ["docker-entrypoint.sh"] and
# CMD ["node", "src/server.js"] as user 'app' in /app. The wrapper runs first
# and then hands over to that same entrypoint with the same arguments.
# Setting ENTRYPOINT clears the inherited CMD, so CMD is declared again,
# unchanged. USER (app) and WORKDIR (/app) are inherited as they are.
ENTRYPOINT ["config-loader-check.sh"]
CMD ["node", "src/server.js"]
