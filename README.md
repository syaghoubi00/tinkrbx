# Tinkrbx

A general-purpose Fedora 45 development container for SSH-based development. One common image, independent tinkrbxes, and one persistent volume per instance. Designed for Apple Container; the OCI image is also usable with Docker and Podman.

## Quick start (macOS)

Install [Apple Container](https://github.com/apple/container), then start its service:

```sh
container system start
cp .env.example .env.work-tinkrbx
```

Edit `.env.work-tinkrbx` to provide a trusted SSH public key or HTTPS key URL, and optionally your dotfiles repository. For example:

```dotenv
SSH_AUTHORIZED_KEYS_URL=https://github.com/USERNAME.keys
DOTFILES_REPO=https://github.com/USERNAME/dotfiles.git
```

Build the image and create a tinkrbx:

```sh
make build
make create NAME=work-tinkrbx
```

Connect directly by the container's reachable IP address or hostname:

```sh
container inspect work-tinkrbx
ssh dev@CONTAINER_IP
```

No SSH port publishing is needed when the host can reach the container directly.

### Convenient DNS names

If you already have container DNS configured, use your existing domain. To set up `test` on current Apple Container releases, add or update this section of `~/.config/container/config.toml` on macOS:

```toml
[dns]
domain = "test"
```

Restart the container service (this can interrupt running containers), then register the domain with macOS:

```sh
container system stop
container system start
sudo container system dns create test
```

Custom-network DNS support depends on the runtime version. If DNS fails, inspect the container IP and use `make ssh NAME=work-tinkrbx SSH_HOST=CONTAINER_IP`.

Connect using:

```sh
ssh dev@work-tinkrbx.test
# or:
make ssh NAME=work-tinkrbx
```

For details and version-specific commands, see Apple's [networking guide](https://github.com/apple/container/blob/main/docs/networking.md). If your installed release predates the configuration-file interface, consult its matching release documentation rather than overwriting your existing configuration.

Optional host SSH configuration:

```sshconfig
Host work-tinkrbx.test personal-tinkrbx.test
    User dev
    ForwardAgent yes
```

With this, `ssh work-tinkrbx.test` also forwards your agent, if available. Enable agent forwarding only for trusted tinkrbxes; you can instead opt in per connection with `ssh -A dev@work-tinkrbx.test`. VS Code Remote SSH can use the same host settings.

## Configuration

Set variables in the ignored `.env.<name>` file, or supply them through your runtime at container creation.

| Variable | Description |
| --- | --- |
| `SSH_AUTHORIZED_KEYS` | One or more SSH public keys. Use one key on a single line in an env file. |
| `SSH_AUTHORIZED_KEYS_URL` | HTTPS URL serving newline-separated public keys (e.g. a GitHub account's `.keys` endpoint). |
| `DOTFILES_REPO` | Optional Git repository to clone into `~/.dotfiles`. |

All variables are optional and unset by default. Empty values are equivalent to unset values. If no environment file exists, Make warns and starts without provisioning. A fresh volume without keys cannot accept SSH logins, but `make admin NAME=<name>` remains available to provision keys manually. Never supply private keys.

If both key sources are configured, the entrypoint combines them. Each startup with a configured key source replaces `authorized_keys` only after successful download and validation. Bad or empty key responses fail startup and preserve the existing file. If no sources are configured, existing keys are retained. Remove revoked keys from the configured sources or directly from the persistent file if sources are unset.

GitHub key URLs authorize every public authentication key published by that account. Prefer a specific local public key if narrower authorization is needed. Only trust HTTPS key URLs you control.

To supply multiple local keys without relying on multiline env-file parsing, pass a multiline value directly to the runtime with `-e SSH_AUTHORIZED_KEYS="$(cat path/to/authorized_public_keys)"`.

## Manage tinkrbxes

The Makefile is a convenience wrapper around Apple Container. Each named instance gets its own network and named volume automatically. Run `make` or `make help` for available targets.

```sh
cp .env.example .env.personal-tinkrbx
# Edit .env.personal-tinkrbx before creation.
make create NAME=personal-tinkrbx
make logs NAME=personal-tinkrbx
make shell NAME=personal-tinkrbx
make admin NAME=personal-tinkrbx
make stop NAME=personal-tinkrbx
make start NAME=personal-tinkrbx
make remove NAME=personal-tinkrbx
```

`remove` removes the container, not its named home volume or network.

| Make variable | Default |
| --- | --- |
| `NAME` | `tinkrbx` |
| `IMAGE` | `localhost/tinkrbx:latest` |
| `NETWORK` | `$(NAME)` |
| `VOLUME` | `$(NAME)-home` |
| `ENV_FILE` | `.env.$(NAME)` |
| `DOMAIN` | `test` |
| `SSH_HOST` | `$(NAME).$(DOMAIN)` |
| `CPUS` | Empty; use the runtime's default CPU count |
| `MEMORY` | Empty; use the runtime's default memory allocation |
| `RUN_ARGS` | Empty; optional extra runtime flags |

To select resources when creating a tinkrbx, set either or both Make variables:

```sh
make create NAME=work-tinkrbx CPUS=4 MEMORY=8G
```

Unset or empty values leave the corresponding runtime default unchanged. `RUN_ARGS` still accepts additional runtime flags, including resource flags when the corresponding Make variable is unset. CPU and memory settings apply at creation; to change an existing instance, stop and remove it, then recreate it with the desired values and the same home volume and network.


Unset or empty values preserve the runtime defaults. `RUN_ARGS` accepts additional runtime flags, including resource flags when the corresponding Make variable is unset.

For example, to publish a port to `localhost`, 

```sh
make create NAME=work-tinkrbx \
  RUN_ARGS="-p 5173:5173 -p 8080:8080"
```

> [!TIP]
> Ports do not need to be published to access a container, just to bind to localhost. Services can be accessed at `CONTAINER_IP:PORT` (or `CONTAINER_NAME:PORT` if dns is configured).

CPU and memory allocations are set at creation. To change an existing instance's resources, stop and remove the container, then recreate it using the same home volume and network.

Apple Container's global runtime defaults can be configured in ~/.config/container/config.toml:

```toml
[container]
cpus = 8
memory = "8g"
```

> [!NOTE]
> Changes to Apple Container's configuration require restarting the container system:
>
> `container system stop && container system start`
>
> **Previously running containers must be restarted manually.**

Configuration is per instance by default; use `ENV_FILE=.env.shared` to explicitly share it. There is no automatic shared-file fallback; all `.env.*` files except the example are ignored by Git. Use distinct home volumes for every simultaneously running tinkrbx.

### Manual run

Make is optional:

```sh
container network create tinkrbx
container volume create tinkrbx-home
container run -d \
    --name tinkrbx \
    --network tinkrbx \
    --env-file .env.tinkrbx \
    --volume tinkrbx-home:/home \
    localhost/tinkrbx:latest
```

The manual example assumes `.env.tinkrbx` exists; omit the env-file flag if not needed.

For Docker or Podman, build with `docker build -f Containerfile -t localhost/tinkrbx:latest .` (or substitute `podman`). Create a named volume and use the equivalent `run` flags. On runtimes where the host cannot reach the container directly, add a localhost-only port mapping, such as `-p 127.0.0.1:2222:22`, and connect with `ssh -p 2222 dev@localhost`. A different port avoids collisions; it is not a security boundary. Omit the mapping when direct networking works.

## Dotfiles

When configured, the repository is cloned with submodules into `~/.dotfiles` if the destination does not exist. Its optional `install.sh` is executed as `dev` with `DOTFILES_SKIP_PACKAGES=1`. Only use trusted repositories supporting this convention.

The entrypoint does not automatically pull changes or rerun the installer on later starts. Clone or install failures are logged without blocking SSH startup. For a private repository, omit automatic provisioning and clone manually after authenticating.

### Update

From an SSH session in the tinkrbx:

```sh
cd ~/.dotfiles
git pull --ff-only
git submodule update --init --recursive
DOTFILES_SKIP_PACKAGES=1 bash install.sh
exec bash -l
```

Run the installer only when needed. Symlinked configuration files immediately refer to the updated checkout, although running applications may need to reload. A repository without an installer can be configured manually.

### Edit, commit and push

The checkout is writable and persistent. Configure your Git identity, then work on it normally:

```sh
cd ~/.dotfiles
git switch -c fix/shell-config
# Edit and commit changes, then:
git push -u origin HEAD
```

To authenticate through a forwarded SSH agent, switch the remote as needed:

```sh
git remote set-url origin git@github.com:USERNAME/dotfiles.git
```

Alternatively use HTTPS and your normal GitHub CLI credential configuration. Existing checkouts and uncommitted changes survive container replacement.

### Bash completion

Bash completion is installed via Fedora packages. Additional per-user completions may be placed in `~/.local/share/bash-completion/completions/` or managed in your dotfiles.

## Update the system image

System dependencies are image-managed, not installed as the development user. Edit the Containerfile for new packages, then rebuild:

```sh
make rebuild
make stop NAME=work-tinkrbx
make remove NAME=work-tinkrbx
make create NAME=work-tinkrbx
```

Repeat the replacement steps for other tinkrbxes when convenient. Use the original instance name, volume and provisioning configuration. The rebuild pulls the current base image and bypasses build cache; update the Fedora base tag as appropriate for release upgrades.

### Extend the image (optional)

Most tools are already installed, so maintain derived images only if needed. For example, a Rust-specific environment can use the same SSH and provisioning configuration:

```dockerfile
FROM localhost/tinkrbx:latest
RUN dnf install -y cargo rust && dnf clean all
```

Build it with an engine that can access the base image, and supply the derived image name via `IMAGE` when creating a tinkrbx.

## Included tools

- Bash, bash-completion, tmux and zoxide
- Neovim, bat, fd, fzf, ripgrep, tree, less and ncdu
- Git, GitHub CLI, GCC/G++, Make and ShellCheck
- Go, Node.js/npm, Python/pip and uv
- OpenTofu and Ansible
- jq and yq
- OpenSSH, curl, wget, rsync, dig and ping
- btop, Bubblewrap, Tini and unzip
- Local man pages and UTF-8 locale support

The Containerfile clears DNF's `tsflags` setting before installing packages to retain RPM documentation, rather than replacing the entire DNF configuration. Documentation stripped from already-installed base packages is not restored automatically; reinstall those packages if necessary, for example as root: `dnf reinstall bash`. Verify with `dnf5 --dump-main-config | grep tsflags` and `man ssh`.

## Persistence and security

The image uses a fixed non-administrative account, `dev` (UID/GID 1000). No sudo privileges are granted. The root entrypoint initializes directories and host identity, runs user provisioning as `dev`, then starts sshd under Tini.

```text
/home/                         root-owned volume
├── .tinkrbx/ssh/               root-only system state
│   ├── ssh_host_ed25519_key
│   └── ssh_host_ed25519_key.pub
└── dev/                       user-owned home
    ├── .ssh/authorized_keys
    ├── .dotfiles/
    ├── .config/
    └── ...
```

Back up the named volume securely; it contains SSH host identity, repositories, potentially authentication tokens, and personal files. Never share a home volume between independent tinkrbxes. Reusing a volume preserves the host identity across rebuilds.

Root login, password authentication, and keyboard-interactive authentication are disabled. Fedora's SSH drop-ins remain included for system cryptographic policy. Agent and TCP forwarding are enabled for development convenience. Consider disabling agent forwarding for untrusted environments and do not publish SSH beyond interfaces you intend to expose.

### Administration and troubleshooting

```sh
make logs NAME=work-tinkrbx
make admin NAME=work-tinkrbx
container exec --user root work-tinkrbx /usr/sbin/sshd -t
container exec --user root work-tinkrbx /usr/sbin/sshd -T
```

From inside the unprivileged tinkrbx, test whether Bubblewrap can create a user namespace:

```sh
bwrap --unshare-user --ro-bind / / true
```

The installed package does not guarantee that required namespace and mount capabilities are available; those depend on the container runtime and kernel. Test your coding agent's sandbox separately.

If moving from an older layout, back up the old home and SSH host keys, then migrate user files to `/home/dev` and the existing host key pair to root-owned `/home/.tinkrbx/ssh` with private key mode 0600 before starting sshd. Do not mount a previous `/home/dev` volume directly at `/home` without reorganizing it.
