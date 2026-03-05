FROM mcr.microsoft.com/dotnet/sdk:10.0

ARG TZ
ENV TZ="${TZ:-America/Los_Angeles}"

ARG CLAUDE_CODE_VERSION=latest
ARG NODE_VERSION=24

# Install basic development tools, iptables/ipset, and dependencies for 1Password CLI
RUN apt-get update && apt-get upgrade -y && apt-get install -y --no-install-recommends \
  bash \
  curl \
  ca-certificates \
  git \
  gnupg2 \
  iproute2 \
  iptables \
  ipset \
  dnsutils \
  aggregate \
  jq \
  less \
  man-db \
  nano \
  vim \
  procps \
  sudo \
  unzip \
  fzf \
  zsh \
  wget \
  gh \
  openssh-client \
  locales \
  zsh-syntax-highlighting \
  postgresql-client \
  && apt-get clean && rm -rf /var/lib/apt/lists/*

# Configure locale
RUN sed -i -e 's/# en_US.UTF-8 UTF-8/en_US.UTF-8 UTF-8/' /etc/locale.gen && \
  locale-gen
ENV LANG=en_US.UTF-8 \
  LANGUAGE=en_US:en \
  LC_ALL=en_US.UTF-8

# Install Node.js
RUN curl -fsSL https://deb.nodesource.com/setup_${NODE_VERSION}.x | bash - && \
  apt-get install -y nodejs && \
  apt-get clean && rm -rf /var/lib/apt/lists/*

# Install 1Password CLI
RUN curl -sS https://downloads.1password.com/linux/keys/1password.asc | \
  gpg --dearmor --output /usr/share/keyrings/1password-archive-keyring.gpg && \
  echo "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/1password-archive-keyring.gpg] https://downloads.1password.com/linux/debian/$(dpkg --print-architecture) stable main" | \
  tee /etc/apt/sources.list.d/1password.list && \
  apt-get update && \
  apt-get install -y 1password-cli && \
  apt-get clean && rm -rf /var/lib/apt/lists/*

# Create non-root user
ARG USERNAME=devcontainer
RUN useradd -m -s /bin/zsh -u 1001 $USERNAME && \
  echo "$USERNAME ALL=(root) NOPASSWD: /usr/local/bin/init-firewall.sh" > /etc/sudoers.d/devcontainer-firewall && \
  chmod 0440 /etc/sudoers.d/devcontainer-firewall

# Persist bash history
RUN mkdir /commandhistory && \
  touch /commandhistory/.bash_history && \
  chown -R $USERNAME /commandhistory

# Create workspace and config directories
RUN mkdir -p /workspace /home/$USERNAME/.claude && \
  chown -R $USERNAME:$USERNAME /workspace /home/$USERNAME/.claude
WORKDIR /workspace

# Install git-delta for better diffs
ARG GIT_DELTA_VERSION=0.18.2
RUN ARCH=$(dpkg --print-architecture) && \
  wget "https://github.com/dandavison/delta/releases/download/${GIT_DELTA_VERSION}/git-delta_${GIT_DELTA_VERSION}_${ARCH}.deb" && \
  dpkg -i "git-delta_${GIT_DELTA_VERSION}_${ARCH}.deb" && \
  rm "git-delta_${GIT_DELTA_VERSION}_${ARCH}.deb"

USER $USERNAME
ENV DEVCONTAINER=true \
  NPM_CONFIG_PREFIX=/usr/local/share/npm-global \
  PATH="/home/devcontainer/.local/bin:$PATH:/usr/local/share/npm-global/bin" \
  SHELL=/bin/zsh \
  EDITOR="code --wait" \
  VISUAL="code --wait"

# Install Oh My Zsh and configure default shell
ARG ZSH_IN_DOCKER_VERSION=1.2.0
RUN sh -c "$(wget -O- https://github.com/deluan/zsh-in-docker/releases/download/v${ZSH_IN_DOCKER_VERSION}/zsh-in-docker.sh)" -- \
  -p git \
  -p fzf \
  -a "source /usr/share/doc/fzf/examples/key-bindings.zsh" \
  -a "source /usr/share/doc/fzf/examples/completion.zsh" \
  -a "export PROMPT_COMMAND='history -a' && export HISTFILE=/commandhistory/.bash_history" \
  -x

# Install Claude Code (native installer, replaces deprecated npm method)
RUN curl -fsSL https://claude.ai/install.sh | bash -s ${CLAUDE_CODE_VERSION}

RUN echo 'alias claude="claude --dangerously-skip-permissions"' >> /home/devcontainer/.zshrc

# Copy and set up firewall script
COPY init-firewall.sh /usr/local/bin/
COPY firewall-allowed-domains.txt /usr/local/bin/
USER root
RUN chmod +x /usr/local/bin/init-firewall.sh
USER devcontainer
