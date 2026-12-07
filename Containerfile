ARG RUST_IMAGE=docker.io/library/rust:1.96.1-trixie@sha256:1f0dbad1df66647807e6952d1db85d0b2bda7606cb2139d82517e4f009967376
ARG AWS_IMAGE=public.ecr.aws/aws-cli/aws-cli:2.35.20@sha256:f311cee20d7a79db2fa5d97ee719e8cc1c1c32ecbb3230c4b4046af860862dfe
ARG NODE_IMAGE=docker.io/library/node:24.18.0-trixie-slim@sha256:ae91dcc111a68c9d2d81ff2a17bda61be126426176fde6fe7d08ab13b7f50573
ARG DOCKER_IMAGE=docker.io/library/docker:29.6.1-cli@sha256:a011361b7e7dbf51ba0db930a7b746a0bb80935ac1b2f5d892a989025c80fab6
ARG HELM_VERSION=v4.2.4
ARG HELM_SHA256=c306b46f719b0a4da32d0f78ee21bf90ce8d602f15b22ab753f0674d1670a7f3

FROM ${RUST_IMAGE} AS rust

RUN curl --fail --silent --show-error --location --retry 3 \
        --output /tmp/rustup-init \
        https://static.rust-lang.org/rustup/archive/1.29.1/x86_64-unknown-linux-gnu/rustup-init \
    && printf '%s  %s\n' dda7234360b7f578ca8b0ddcb80145646fa61a67c1720a5abc7051b35c9fcb71 /tmp/rustup-init | sha256sum --check --status \
    && chmod 755 /tmp/rustup-init \
    && /tmp/rustup-init -y --no-modify-path --default-toolchain none \
    && test "$(rustup --version)" = 'rustup 1.29.1 (d95a37b6a 2026-08-13)' \
    && rm -f /tmp/rustup-init \
    && rustup component add clippy rustfmt

COPY sccache.patch /tmp/sccache.patch

ARG SCCACHE_VERSION=0.16.0
ARG SCCACHE_SHA256=d4462c4a5371468689d3e13b4f1eef708e547010cdf19613debe25a7799a6c53

RUN curl --fail --silent --show-error --location --retry 3 \
        --output /tmp/sccache.crate \
        "https://static.crates.io/crates/sccache/sccache-${SCCACHE_VERSION}.crate" \
    && printf '%s  %s\n' "$SCCACHE_SHA256" /tmp/sccache.crate | sha256sum --check --status \
    && tar --extract --gzip --file /tmp/sccache.crate --directory /tmp \
    && patch --directory "/tmp/sccache-${SCCACHE_VERSION}" --strip 1 --fuzz 0 < /tmp/sccache.patch \
    && cargo install --locked --no-default-features --path "/tmp/sccache-${SCCACHE_VERSION}" \
    && rm -rf /tmp/sccache.crate /tmp/sccache.patch "/tmp/sccache-${SCCACHE_VERSION}"

FROM ${AWS_IMAGE} AS aws

FROM ${DOCKER_IMAGE} AS docker

FROM ${NODE_IMAGE}

LABEL org.opencontainers.image.source="https://github.com/PerishLab/images"
LABEL org.opencontainers.image.description="Perish Guard execution image"

ENV CARGO_HOME=/usr/local/cargo \
    RUSTUP_HOME=/usr/local/rustup \
    PATH=/usr/local/cargo/bin:/usr/local/bin:/usr/bin:/bin

COPY --from=rust /usr/local/cargo /usr/local/cargo
COPY --from=rust /usr/local/rustup /usr/local/rustup
COPY --from=aws /usr/local/aws-cli /usr/local/aws-cli
COPY --from=docker /usr/local/bin/docker /usr/local/bin/docker
COPY --from=docker /usr/local/libexec/docker/cli-plugins/docker-buildx /usr/local/libexec/docker/cli-plugins/docker-buildx

ARG HELM_VERSION
ARG HELM_SHA256
ARG PNPM_VERSION=11.28.5
ARG PNPM_SHA256=8cfc53d32a38d3c5e89777a5c097d910b4a79e660e1988045d05cd81449e42d9
ARG REGCTL_VERSION=v0.11.6
ARG REGCTL_SHA256=8e0e62a497fcdb8048d18aa927a139613176ba0531f412bc541044e28f9856bd

RUN ln -s /usr/local/aws-cli/v2/current/bin/aws /usr/local/bin/aws \
    && apt-get -o Acquire::ForceIPv4=true -o Acquire::http::Timeout=30 -o Acquire::Retries=3 update \
    && apt-get -o Acquire::ForceIPv4=true -o Acquire::http::Timeout=30 -o Acquire::Retries=3 install -y --no-install-recommends \
        build-essential \
        ca-certificates \
        curl \
        git \
        jq \
        libssl-dev \
        openssh-client \
        pkg-config \
        unzip \
        wget \
        xz-utils \
    && rm -rf /var/lib/apt/lists/* \
    && helm=$(mktemp) \
    && curl --fail --silent --show-error --location --retry 3 \
        --output "$helm" \
        "https://get.helm.sh/helm-${HELM_VERSION}-linux-amd64.tar.gz" \
    && printf '%s  %s\n' "$HELM_SHA256" "$helm" | sha256sum --check --status \
    && tar --extract --gzip --file "$helm" --directory /usr/local/bin \
        --strip-components 1 linux-amd64/helm \
    && rm -f "$helm" \
    && pnpm=$(mktemp) \
    && curl --fail --silent --show-error --location --retry 3 \
        --output "$pnpm" \
        "https://github.com/pnpm/pnpm/releases/download/v${PNPM_VERSION}/pnpm-linux-x64.tar.gz" \
    && printf '%s  %s\n' "$PNPM_SHA256" "$pnpm" | sha256sum --check --status \
    && mkdir /opt/pnpm \
    && tar --extract --gzip --file "$pnpm" --directory /opt/pnpm \
    && ln -s /opt/pnpm/pnpm /usr/local/bin/pnpm \
    && rm -f "$pnpm" \
    && curl --fail --silent --show-error --location --retry 3 \
        --output /usr/local/bin/regctl \
        "https://github.com/regclient/regclient/releases/download/${REGCTL_VERSION}/regctl-linux-amd64" \
    && printf '%s  %s\n' "$REGCTL_SHA256" /usr/local/bin/regctl | sha256sum --check --status \
    && chmod 755 /usr/local/bin/regctl \
    && rustc --version \
    && cargo --version \
    && rustfmt --version \
    && cargo clippy --version \
    && sccache --version \
    && node --version \
    && test "$(pnpm --version)" = "$PNPM_VERSION" \
    && aws --version \
    && jq --version \
    && docker --version \
    && docker buildx version \
    && test "$(regctl version --format '{{.VCSTag}}')" = "$REGCTL_VERSION" \
    && helm version \
    && helm package --help >/dev/null \
    && helm push --help >/dev/null \
    && test "$(rustup --version)" = 'rustup 1.29.1 (d95a37b6a 2026-08-13)' \
    && test "$(rustc --version)" = 'rustc 1.96.1 (31fca3adb 2026-06-26)' \
    && test "$(cargo --version)" = 'cargo 1.96.1 (356927216 2026-06-26)' \
    && test "$(node --version)" = v24.18.0 \
    && test "$(getconf GNU_LIBC_VERSION)" = 'glibc 2.41' \
    && aws s3api put-object --generate-cli-skeleton input | jq -e 'has("IfNoneMatch") and has("IfMatch")'

RUN control_home=$(mktemp -d) \
    && curl --fail --silent --show-error --location --retry 3 \
        --output /tmp/manage-plumb.sh \
        https://releases.plumb.perish.uk/manage.sh \
    && HOME="$control_home" PLUMB_CHANNEL=stable PLUMB_VERSION= \
        sh /tmp/manage-plumb.sh install \
    && "$control_home/.local/bin/plumb" --version \
    && test "$(rustup default)" = "$("$control_home/.local/bin/plumb" metadata rust.version)-x86_64-unknown-linux-gnu (default)" \
    && test "$(rustc --version | cut -d ' ' -f 2)" = "$("$control_home/.local/bin/plumb" metadata rust.version)" \
    && test "$(node --version)" = "v$("$control_home/.local/bin/plumb" metadata node.version)" \
    && test "$(pnpm --version)" = "$("$control_home/.local/bin/plumb" metadata pnpm.version)" \
    && curl --fail --silent --show-error --location --retry 3 \
        --output /tmp/manage-ectropy.sh \
        https://releases.ectropy.perish.uk/manage.sh \
    && HOME="$control_home" ECTROPY_CHANNEL=stable ECTROPY_VERSION= \
        sh /tmp/manage-ectropy.sh install \
    && "$control_home/.local/bin/ectropy" --version \
    && rm -rf "$control_home" /tmp/manage-plumb.sh /tmp/manage-ectropy.sh

RUN curl --fail --silent --show-error --location --retry 3 \
        --output /tmp/manage-simplex.sh \
        https://releases.simplex.perish.uk/manage.sh \
    && SIMPLEX_CHANNEL=stable SIMPLEX_VERSION= \
        sh /tmp/manage-simplex.sh install --install-root /opt/simplex --bin-dir /usr/local/bin \
    && SIMPLEX_CHANNEL=stable SIMPLEX_VERSION= \
        sh /tmp/manage-simplex.sh inspect --install-root /opt/simplex --bin-dir /usr/local/bin \
    && simplex --version \
    && sha256sum /usr/local/bin/simplex \
    && rm -f /tmp/manage-simplex.sh

RUN printf 'fn main(){print!("images");}' >/tmp/probe.rs \
    && rustc /tmp/probe.rs -o /tmp/probe \
    && test "$(node -e 'process.stdout.write(require("node:child_process").execFileSync("/tmp/probe"))')" = images \
    && rm -f /tmp/probe.rs /tmp/probe

RUN apt-get -o Acquire::ForceIPv4=true -o Acquire::http::Timeout=30 -o Acquire::Retries=3 update \
    && apt-get -o Acquire::ForceIPv4=true -o Acquire::http::Timeout=30 -o Acquire::Retries=3 install -y --no-install-recommends python3 \
    && rm -rf /var/lib/apt/lists/* \
    && python3 -c 'import gzip, hashlib, json, ssl, subprocess, sys, tarfile, tomllib, urllib.request, zipfile; assert sys.version_info >= (3, 11); assert tomllib.loads("ready = true")["ready"]; assert ssl.create_default_context().get_ca_certs(); assert gzip.decompress(gzip.compress(b"images")) == b"images"; print(sys.version)'

RUN test -x /usr/sbin/policy-rc.d \
    && policy_status=0 && /usr/sbin/policy-rc.d ssh start || policy_status=$?; \
    test "$policy_status" = 101 \
    && apt-get -o Acquire::ForceIPv4=true -o Acquire::http::Timeout=30 -o Acquire::Retries=3 update \
    && ssh_version=$(dpkg-query -W -f='${Version}' openssh-client) \
    && DEBIAN_FRONTEND=noninteractive apt-get -o Acquire::ForceIPv4=true -o Acquire::http::Timeout=30 -o Acquire::Retries=3 install -y --no-install-recommends "openssh-server=$ssh_version" \
    && /usr/sbin/update-rc.d -f ssh remove \
    && find /etc/systemd/system -type l \( -lname '*/ssh.service' -o -lname '*/ssh.socket' -o -lname '*/sshd-keygen.service' \) -delete \
    && truncate --size 0 /etc/machine-id \
    && rm -f /etc/ssh/ssh_host_rsa_key /etc/ssh/ssh_host_rsa_key.pub \
        /etc/ssh/ssh_host_ecdsa_key /etc/ssh/ssh_host_ecdsa_key.pub \
        /etc/ssh/ssh_host_ed25519_key /etc/ssh/ssh_host_ed25519_key.pub \
    && rm -rf /var/lib/apt/lists/* \
    && ln -s /usr/sbin/sshd /usr/local/bin/sshd \
    && install -d -m 0755 /run/sshd \
    && test -z "$(find /etc/ssh -maxdepth 1 -name 'ssh_host_*' -print)" \
    && test ! -s /etc/machine-id \
    && test -z "$(find /etc/systemd/system -type l \( -lname '*/ssh.service' -o -lname '*/ssh.socket' -o -lname '*/sshd-keygen.service' \) -print)"

RUN --network=none python3 - <<'PY'
import os
from pathlib import Path
import shutil
import socket
import subprocess
import tempfile
import time

sshd = shutil.which("sshd")
assert sshd and os.path.isabs(sshd)
assert not list(Path("/etc/ssh").glob("ssh_host_*"))
assert not Path("/etc/machine-id").read_bytes()
user = "images-ssh-smoke"
subprocess.run(["/usr/sbin/useradd", "--no-create-home", "--shell", "/bin/sh", "--password", "x", user], check=True)
try:
    with tempfile.TemporaryDirectory(prefix="images-ssh-") as temporary:
        root = Path(temporary)
        root.chmod(0o755)
        host = root / "host"
        identity = root / "identity"
        for key in (host, identity):
            subprocess.run(["ssh-keygen", "-q", "-t", "ed25519", "-N", "", "-f", str(key)], check=True)
        authorized = root / "authorized_keys"
        authorized.write_bytes(identity.with_suffix(".pub").read_bytes())
        authorized.chmod(0o644)
        with socket.socket() as reservation:
            reservation.bind(("127.0.0.1", 0))
            port = reservation.getsockname()[1]
        config = root / "sshd_config"
        config.write_text("\n".join([
            "ListenAddress 127.0.0.1", f"Port {port}", f"HostKey {host}",
            f"PidFile {root / 'sshd.pid'}", f"AuthorizedKeysFile {authorized}",
            "PasswordAuthentication no", "KbdInteractiveAuthentication no",
            "PubkeyAuthentication yes", "UsePAM no", "StrictModes no",
            f"AllowUsers {user}", "AllowTcpForwarding no", "X11Forwarding no",
            "PermitTunnel no", "PermitUserEnvironment no", "LogLevel ERROR", "",
        ]))
        subprocess.run([sshd, "-t", "-f", str(config)], check=True)
        with (root / "sshd.log").open("w+") as log:
            server = subprocess.Popen([sshd, "-D", "-e", "-f", str(config)], stdout=log, stderr=log)
            try:
                for attempt in range(100):
                    assert server.poll() is None, "isolated sshd exited before accepting connections"
                    try:
                        with socket.create_connection(("127.0.0.1", port), timeout=0.1):
                            break
                    except OSError:
                        time.sleep(0.05)
                else:
                    raise AssertionError("isolated sshd did not start within five seconds")
                result = subprocess.run([
                    "ssh", "-F", "/dev/null", "-i", str(identity), "-p", str(port),
                    "-o", "BatchMode=yes", "-o", "IdentitiesOnly=yes",
                    "-o", "StrictHostKeyChecking=no", "-o", "UserKnownHostsFile=/dev/null",
                    "-o", "GlobalKnownHostsFile=/dev/null", "-o", "ConnectTimeout=5",
                    f"{user}@127.0.0.1", "printf images-ssh",
                ], check=True, capture_output=True, text=True, timeout=10)
                assert result.stdout == "images-ssh"
            finally:
                server.terminate()
                try:
                    server.wait(timeout=5)
                except subprocess.TimeoutExpired:
                    server.kill()
                    server.wait(timeout=5)
            with socket.socket() as stopped:
                stopped.settimeout(1)
                assert stopped.connect_ex(("127.0.0.1", port)) != 0
        assert server.poll() is not None
    assert not root.exists()
finally:
    subprocess.run(["/usr/sbin/userdel", user], check=True)
assert not list(Path("/etc/ssh").glob("ssh_host_*"))
assert not Path("/etc/machine-id").read_bytes()
print("isolated OpenSSH startup, authentication and cleanup passed")
PY

RUN --network=none python3 - <<'PY'
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

with tempfile.TemporaryDirectory(prefix="images-clippy-") as temporary:
    root = Path(temporary)
    (root / "src").mkdir()
    (root / "Cargo.toml").write_text('[package]\nname="images-cache-probe"\nversion="0.1.0"\nedition="2024"\n')
    source = root / "src/lib.rs"
    source.write_text("pub fn value(input: bool) -> bool { if input { true } else { false } }\n")
    rustc = subprocess.check_output(["rustup", "which", "rustc"], text=True).strip()
    assert os.path.isabs(rustc)
    environment = dict(os.environ, CARGO_TARGET_DIR=str(root / "target"), CARGO_INCREMENTAL="0", RUSTC=rustc, RUSTC_WRAPPER=shutil.which("sccache"), SCCACHE_DIR=str(root / "cache"), SCCACHE_SERVER_PORT="0")
    control = lambda *args: subprocess.run(["sccache", *args], env=environment, cwd=root, capture_output=True, text=True, check=True)
    started = control("--start-server")
    endpoint = re.search(r"Listening on address 127\.0\.0\.1:(\d+)", started.stdout)
    assert endpoint, started.stdout
    environment["SCCACHE_SERVER_PORT"] = endpoint.group(1)
    results = []

    def compile(name, flag, expected, cached=True, targets=("--lib",), program="clippy"):
        shutil.rmtree(root / "target", ignore_errors=True)
        control("--zero-stats")
        child = environment.copy()
        if not cached:
            child.pop("RUSTC_WRAPPER")
        command = ["cargo", program, "--locked", "--offline", *targets]
        if flag:
            command.extend(["--", flag])
        process = subprocess.run(command, env=child, cwd=root, capture_output=True, text=True, timeout=60)
        stats = json.loads(control("--show-stats", "--stats-format", "json").stdout)["stats"]
        hit = sum(stats["cache_hits"]["counts"].values())
        miss = sum(stats["cache_misses"]["counts"].values())
        assert process.returncode == expected, process.stderr
        assert stats["not_cached"].get("multiple input files", 0) == 0, stats
        results.append(dict(name=name, status=process.returncode, hits=hit, misses=miss, uncacheable=stats["not_cached"]))
        return process, hit, miss

    try:
        subprocess.run(["cargo", "generate-lockfile", "--offline"], env=environment, cwd=root, check=True, capture_output=True)
        _, hit, miss = compile("library-cold", "-Aclippy::needless_bool", 0)
        assert (hit, miss) == (0, 1), results
        _, hit, miss = compile("library-warm-empty-target", "-Aclippy::needless_bool", 0)
        assert (hit, miss) == (1, 0), results
        source.write_text(source.read_text() + "pub const CHANGED: u8 = 1;\n")
        _, hit, miss = compile("source-changed", "-Aclippy::needless_bool", 0)
        assert (hit, miss) == (0, 1), results
        _, hit, miss = compile("source-warm-empty-target", "-Aclippy::needless_bool", 0)
        assert (hit, miss) == (1, 0), results
        denied, hit, miss = compile("lint-denied", "-Dclippy::needless_bool", 101)
        assert "needless_bool" in denied.stderr and hit == 0, results
        direct, _, _ = compile("lint-denied-direct", "-Dclippy::needless_bool", 101, cached=False)
        assert "needless_bool" in direct.stderr
        _, hit, miss = compile("ordinary-rustc-cold", None, 0, program="check")
        assert (hit, miss) == (0, 1), results
        _, hit, miss = compile("ordinary-rustc-warm-empty-target", None, 0, program="check")
        assert (hit, miss) == (1, 0), results
        compile("test-target-limit", "-Aclippy::needless_bool", 0, targets=("--tests",))
        assert results[-1]["uncacheable"].get("crate-type", 0) >= 1, results
        print(json.dumps(dict(rustc=rustc, results=results)))
    finally:
        control("--stop-server")
PY

RUN --network=none python3 - <<'PY'
import hashlib
import json
import os
from pathlib import Path
import shutil
import struct
import subprocess
import tempfile

simplex = shutil.which("simplex")
assert simplex == "/usr/local/bin/simplex", simplex
assert os.path.isabs(simplex)
version = subprocess.run([simplex, "--version"], check=True, capture_output=True, text=True)
assert version.stdout.startswith("simplex v"), version.stdout
digest = hashlib.sha256(Path(simplex).resolve().read_bytes()).hexdigest()
with tempfile.TemporaryDirectory(prefix="images-simplex-") as temporary:
    root = Path(temporary)
    (root / "apps" / "probe").mkdir(parents=True)
    (root / "simplex.toml").write_text('schema = "simplex.workspace/v1"\n')
    (root / "apps" / "probe" / "main.sx").write_text("pub fn main() -> i64 { 0 }\n")
    native = root / "probe-native"
    subprocess.run([simplex, "build", "apps/probe/main.sx", "-o", str(native)], cwd=root, check=True, capture_output=True, text=True)
    executed = subprocess.run([str(native)], cwd=root, check=True, capture_output=True, text=True)
    assert executed.returncode == 0 and executed.stdout == "" and executed.stderr == "", executed
    targets = {
        "linux-x86_64": root / "probe-linux",
        "windows-x86_64": root / "probe-win.exe",
        "darwin-aarch64": root / "probe-mac",
    }
    for target, output in targets.items():
        subprocess.run(
            [simplex, "build", "apps/probe/main.sx", "--target", target, "-o", str(output)],
            cwd=root,
            check=True,
            capture_output=True,
            text=True,
        )
    linux = targets["linux-x86_64"].read_bytes()
    windows = targets["windows-x86_64"].read_bytes()
    darwin = targets["darwin-aarch64"].read_bytes()
    assert linux[:4] == b"\x7fELF", linux[:4]
    assert windows[:2] == b"MZ", windows[:2]
    pe_offset = struct.unpack_from("<I", windows, 0x3C)[0]
    assert windows[pe_offset:pe_offset + 4] == b"PE\0\0", (pe_offset, windows[pe_offset:pe_offset + 4])
    assert darwin[:4] == bytes([0xCF, 0xFA, 0xED, 0xFE]), darwin[:4]
    print(json.dumps({
        "simplex": simplex,
        "version": version.stdout.strip(),
        "sha256": digest,
        "native_exit": executed.returncode,
        "sizes": {
            "linux-x86_64": len(linux),
            "windows-x86_64": len(windows),
            "darwin-aarch64": len(darwin),
        },
    }))
assert not Path(temporary).exists()
print("isolated simplex version, native run and tri-OS cross outputs passed")
PY
