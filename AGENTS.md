# Images

工作开始时及交付或关闭 Issue 前，均须阅读 [PerishLab 交付治理](https://github.com/PerishLab/.github/blob/main/GOVERNANCE.md)。组织级 Issue、pull request 与验收政策以它为准；本文件只保留本仓章程与硬约束。

## Question

如何为 perish.code Guard 提供一份可复现、可匿名核验的共享执行镜像内容，使多语言构建与投影客户端处在同一环境，而不把仓库策略、runner 生命周期或凭据权威塞进镜像？此前该成本由散落的语言镜像、未钉死工具链与各仓自行拼装的执行世界分别承担。

## Responsibility

Images 拥有唯一共享 Guard 执行镜像的配方与内容。GitHub 为本仓权威源；`ghcr.io/perishlab/images` 为公开 OCI 权威。Wharf 分发已跟踪配方；Plumb 拥有 Guard 策略、前置解析与执行世界证据；`PerishLab/.github` 拥有组织工作流采用。`https://releases.images.perish.uk` 是 Wharf 分发记录（发布证据），不是第二镜像权威。

核心对象：

- **配方源**：根级 `Containerfile`，定义唯一共享 Guard 执行镜像。
- **窄补丁**：`sccache.patch`，对 checksum 钉死的 sccache 源归档施加 Clippy 参数修正。
- **布局与身份**：`plumb.toml`（`[layout]`、`[identity] ns = "images"`、`[release]` / `[release.oci]`）。
- **已采用工具面**：Rust、Node、独立 pnpm、Python、Simplex、常见 Unix 构建工具、sccache，以及 Docker、Buildx、regctl、Helm、AWS 等投影客户端（其运行权威来自调用环境）。

## Invariants

- 镜像只供给已采用工具，不拥有仓库策略；不拥有 runner、注册、daemon、主机生命周期、凭据、私有 CA、依赖镜像或 endpoint。
- Rust / Node / 独立 pnpm / Python / Simplex / Unix 构建工具 / sccache / 投影客户端构成单一环境；无独立已采用 job 契约前，禁止拆成语言镜像。Corepack 不属于 bootstrap 或消费契约。
- 所有 base 与下载工具均为公开来源，并以 digest 或 checksum 钉死；配方须在构建时证明精确已采用版本与混合语言能力。
- 配方不得导出可遮蔽 Plumb 所记录仓库世界的 cache、compiler 或 build-policy 环境变量。
- 镜像不得携带生成的机器身份：构建后须清空 `/etc/machine-id`，并移除 `/etc/ssh/ssh_host_*` 主机密钥。
- 发布仅为自已提交源树的 attachment-only Wharf release，且须在匿名 digest readback 成功后才算成功。已发布 digest 不可变；轮换与退役须从 Issue 起步，并发布新的 marker 与 digest。

## Non-goals

- 不拥有 Guard 策略、前置解析、执行世界证据（归 Plumb）或组织 workflow 采用（归 `PerishLab/.github`）。
- 不拥有 runner、主机注册/daemon、凭据保管、私有 CA、依赖 mirror 或服务 endpoint。
- 不把 Docker / Buildx / regctl / Helm / AWS 的调用权威收进本仓；它们只是客户端。
- 不把 Corepack 纳入 bootstrap 或消费契约；不在缺少独立 job 契约时拆分语言镜像。
- 不把 `https://releases.images.perish.uk` 当作第二 OCI 镜像权威。

## Authorities

- 原生记录：本仓 GitHub Issues。
- 组织法源：[PerishLab 交付治理](https://github.com/PerishLab/.github/blob/main/GOVERNANCE.md)；封域骨架见 [governance/bailiwick.md](https://github.com/PerishLab/.github/blob/main/governance/bailiwick.md)。
- 仓库形状与发布声明：根级 `plumb.toml`（`[layout]`、`[identity]`、`[release]`、`[release.oci]`）。
- 镜像配方与钉死补丁：`Containerfile`、`sccache.patch`。
- 公开 OCI 权威：`ghcr.io/perishlab/images`（`registry = "ghcr.io"`，`image = "perishlab/images"`）。
- Wharf 分发记录（发布证据）：`https://releases.images.perish.uk`。

## Verification

- 标题骨架：`plumb doctor .`（须零 `document.charter-skeleton`、零 `unknown to the skeleton` findings）。
- 布局与身份：核对 `plumb.toml` 中 `ns = "images"`、`[release].authority` 与 `[release.oci]` 与章程一致。
- 配方钉死与构建期证明：以已提交 `Containerfile` / `sccache.patch` 构建，确认 digest/checksum 钉死、版本探针、混合语言能力，以及无机器身份残留；发布路径须完成匿名 digest readback。
- 仓库 Guard：按组织 Guard 工作流对暂存树取证。

## Exit

- **Split**：某一语言或投影客户端形成独立已采用 job 契约，且满足 Standing 五项条件时，方可拆出独立镜像封域。
- **Fuse**：与 Plumb 执行世界、Wharf 分发或组织 Guard 工作流出现双主权或高频锁步共变时，聚合为唯一公开接口与权责方。
- **交接**：转移镜像内容权责时，一并转移 `Containerfile`、`sccache.patch`、`plumb.toml` release/OCI 声明、OCI 标签谱系与匿名 readback 核验命令。
- **Retire**：共享 Guard 执行镜像能力已下沉为宿主/组织原生机制，或组织不再需要独立 images 封域时，按 Wharf 归档流程冻结并退役；历史 digest 与 Issue 证据须可追溯。
