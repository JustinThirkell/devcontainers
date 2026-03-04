FROM mcr.microsoft.com/dotnet/sdk:10.0

ARG TZ
ENV TZ="${TZ:-America/Los_Angeles}"

ARG CLAUDE_CODE_VERSION=latest
ARG NODE_VERSION=20

# Install basic development tools, iptables/ipset, and dependencies for 1Password CLI
RUN apt-get update && apt-get install -y --no-install-recommends \
  bash \
  curl \
  ca-certificates \
  git \
  gnupg2 \
  iproute2 \
  iptables \
  ipset \
  dnsutils \
  jq \
  less \
  nano \
  procps \
  sudo \
  unzip \
  fzf \
  zsh \
  postgresql-client \
  && apt-get clean && rm -rf /var/lib/apt/lists/*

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
ARG USERNAME=containeruser
RUN useradd -m -s /bin/zsh -u 1001 $USERNAME && \
  echo "$USERNAME ALL=(root) NOPASSWD: /usr/local/bin/init-firewall.sh" > /etc/sudoers.d/containeruser-firewall && \
  chmod 0440 /etc/sudoers.d/containeruser-firewall

# Persist bash history
RUN mkdir /commandhistory && \
  touch /commandhistory/.bash_history && \
  chown -R $USERNAME /commandhistory

ENV DEVCONTAINER=true
ENV SHELL=/bin/zsh
ENV EDITOR=nano
ENV VISUAL=nano

# Create workspace and config directories
RUN mkdir -p /workspace /home/$USERNAME/.claude && \
  chown -R $USERNAME:$USERNAME /workspace /home/$USERNAME/.claude

WORKDIR /workspace

USER $USERNAME

# Install global npm packages
ENV NPM_CONFIG_PREFIX=/usr/local/share/npm-global
ENV PATH=$PATH:/usr/local/share/npm-global/bin

# Install Claude Code (native installer, replaces deprecated npm method)
RUN curl -fsSL https://claude.ai/install.sh | bash -s ${CLAUDE_CODE_VERSION}
ENV PATH="/home/$USERNAME/.local/bin:$PATH"

# Skip the bypass-permissions confirmation prompt (safe inside sandboxed container)
RUN echo 'alias claude="claude --dangerously-skip-permissions"' >> /home/containeruser/.zshrc

# Create Claude config directory (settings.json will be copied by postStartCommand)
RUN mkdir -p /home/$USERNAME/.claude

# Copy and set up firewall script
COPY init-firewall.sh /usr/local/bin/
USER root
RUN chmod +x /usr/local/bin/init-firewall.sh
USER $USERNAME
