# Bare Linux machines for tests/run_container_test.bash: a user with sudo and
# only what must be there before the install. Leave out anything that the
# dotfiles install themselves, or the test can't notice when they stop doing so.
FROM ubuntu:24.04 AS base
RUN apt-get update \
  && apt-get install --yes --no-install-recommends ca-certificates curl git sudo \
  && rm -rf /var/lib/apt/lists/* \
  && useradd --create-home --shell /bin/bash tester \
  && echo 'tester ALL=(ALL) NOPASSWD:ALL' >/etc/sudoers.d/tester
COPY --chown=tester dotfiles.git /opt/dotfiles.git
COPY install.bash /opt/install.bash
USER tester
WORKDIR /home/tester
ENTRYPOINT ["/bin/bash", "/opt/install.bash"]

FROM base AS ephemeral
CMD ["ephemeral"]

# build-essential, file, procps: Homebrew's requirements, as listed by
#   run_onchange_before_install-packages.sh.tmpl.
# zsh: macOS ships it, and packages.toml does not install it on Linux.
FROM base AS permanent
USER root
RUN apt-get update \
  && apt-get install --yes --no-install-recommends build-essential file procps zsh \
  && rm -rf /var/lib/apt/lists/* \
  && usermod --shell /usr/bin/zsh tester
USER tester
CMD ["permanent"]
