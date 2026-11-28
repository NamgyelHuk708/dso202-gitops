# =============================================================================
# File        : release-images/frontend-1.1/Dockerfile
# Assignment  : DSO202 Assignment 4
# Descriptor  : Task 7 preparation - release images (Unit III 3.2, Unit IV 4.3)
# Purpose     : Builds frontend release 1.1 as namgyelhuk708/dso202-frontend:1.1.
#
# Why this file exists: Task 7 promotes a frontend release 1.1 from dev to
# staging, but the module tutor did not publish sarojsanyasi/dso202-frontend:1.1
# (Docker Hub lists only 1.0, see docs/evidence.md, "Task 7 preparation").
# This image is built by the student from the tutor's 1.0 image instead, and
# documented in README.md ("Release images").
#
# The only change from 1.0: the page header shows the release number, so a
# browser can tell which release is deployed (Task 7, Part A). Nothing else in
# the image is touched: same nginx, same user, same entrypoint and port.
#
# Build : docker buildx build --platform linux/arm64 --load \
#           -t namgyelhuk708/dso202-frontend:1.1 release-images/frontend-1.1
# =============================================================================

# Pinned by digest to the exact 1.0 image the cluster already runs, so 1.1 is
# "1.0 plus this one change" and cannot drift if the 1.0 tag is ever re-pushed.
FROM sarojsanyasi/dso202-frontend:1.0@sha256:4edca4c0348606995a1421638711396eff68740cb55700d4ca5bbe38431d825f

LABEL org.opencontainers.image.title="dso202-frontend" \
      org.opencontainers.image.version="1.1" \
      org.opencontainers.image.description="Task Tracker frontend 1.1: 1.0 with the release number in the page header" \
      org.opencontainers.image.source="https://github.com/NamgyelHuk708/dso202-gitops.git" \
      org.opencontainers.image.base.name="docker.io/sarojsanyasi/dso202-frontend:1.0"

# Editing the file needs root; the base image runs as 'nginx'.
USER root

# Change the <h1> in place instead of copying a whole index.html, so the diff
# from 1.0 is exactly this line. The first grep fails the build if the 1.0
# header is not where expected; the last one fails it if the edit did not land.
# The file keeps its original owner (nginx) and mode.
RUN f=/usr/share/nginx/html/index.html \
 && grep -q '<h1>Field&nbsp;Log</h1>' "$f" \
 && sed -i 's#<h1>Field&nbsp;Log</h1>#<h1>Field\&nbsp;Log\&nbsp;v1.1</h1>#' "$f" \
 && chown nginx:nginx "$f" \
 && grep -q '<h1>Field&nbsp;Log&nbsp;v1.1</h1>' "$f"

# Back to the base image's unprivileged user.
USER nginx
