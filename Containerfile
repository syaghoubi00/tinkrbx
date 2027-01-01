FROM registry.fedoraproject.org/fedora:45

LABEL org.opencontainers.image.description="General-purpose SSH development environment"

ENV LANG=C.UTF-8

# Fedora container images may disable RPM documentation. Keep it for new
# packages and any future derived images without replacing other DNF defaults.
RUN sed -i \
    -e '/^[[:space:]]*tsflags[[:space:]]*=/d' \
    -e '/^[[:space:]]*\[main\][[:space:]]*$/a tsflags=' \
    /etc/dnf/dnf.conf

RUN dnf install -y --setopt=tsflags= --setopt=install_weak_deps=False \
    ansible \
    bash \
    bash-completion \
    bat \
    bind-utils \
    btop \
    bubblewrap \
    ca-certificates \
    curl \
    fd-find \
    fzf \
    gcc \
    gcc-c++ \
    gh \
    git \
    glibc-langpack-en \
    golang \
    iputils \
    jq \
    less \
    make \
    man-db \
    man-pages \
    ncdu \
    neovim \
    nodejs \
    npm \
    openssh-clients \
    openssh-server \
    opentofu \
    python3 \
    python3-pip \
    ripgrep \
    rsync \
    shadow-utils \
    ShellCheck \
    tini \
    tmux \
    tree \
    unzip \
    util-linux \
    uv \
    wget \
    yq \
    zoxide \
    && dnf clean all \
    && rm -rf /var/cache/libdnf5 \
    && rm -f /etc/ssh/ssh_host_*_key*

RUN groupadd --gid 1000 dev \
    && useradd --uid 1000 --gid 1000 --shell /bin/bash --no-create-home dev

COPY sshd_config /etc/ssh/sshd_config
COPY --chmod=755 entrypoint.sh /usr/local/bin/entrypoint

EXPOSE 22

ENTRYPOINT ["/usr/bin/tini", "--", "/usr/local/bin/entrypoint"]
CMD ["/usr/sbin/sshd", "-D", "-e"]
