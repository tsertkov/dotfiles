ARG FROM=debian:bookworm
FROM ${FROM} as base

# install software deps
RUN set -eu; \
  apt update; \
  apt upgrade -y; \
  apt install -y zsh vim stow curl git time make; \
  rm -rf /var/lib/apt/lists/*

# install starship and zoxide release binaries (newer than the Debian packages)
ARG STARSHIP_VERSION=1.28.1
ARG ZOXIDE_VERSION=0.11.0
RUN set -eu; \
  arch="$(uname -m)"; \
  gh=https://github.com; \
  curl -fsSL "$gh/starship/starship/releases/download/v${STARSHIP_VERSION}/starship-${arch}-unknown-linux-musl.tar.gz" \
    | tar -xz -C /usr/local/bin starship; \
  curl -fsSL "$gh/ajeetdsouza/zoxide/releases/download/v${ZOXIDE_VERSION}/zoxide-${ZOXIDE_VERSION}-${arch}-unknown-linux-musl.tar.gz" \
    | tar -xz -C /usr/local/bin zoxide; \
  starship --version; zoxide --version

# setup local user
ENV HOME=/home/test-user
ENV USER=test-user
RUN set -eu; \
  useradd -s /usr/bin/zsh -d $HOME -m $USER
USER $USER

COPY --chown=$USER . $HOME/dotfiles
WORKDIR $HOME/dotfiles
VOLUME $HOME/dotfiles/ci-artifacts

# final test image stage
FROM base as test
CMD [ "make", "test" ]

# final demo image stage
FROM base as dotfiles
RUN make install
WORKDIR $HOME
CMD [ "zsh", "-l" ]
