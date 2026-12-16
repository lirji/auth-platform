# auth-platform

[English](README.md) · **简体中文**

为多个业务系统统一登录、资源判权和授权审核。

[启动](#快速开始) · [判权](#验证权限) · [架构](#系统架构) · [指南](#使用指南) · [贡献](#参与贡献)

## 用户能做什么

上级部门成员可以阅读下属部门的文档，只有文档所有者可以编辑。用户通过 Casdoor 登录后，业务服务向 auth-platform 分别查询阅读和编辑权限，并执行判定结果。详见[文档授权模型](docs/authz-department-model.md)。

- **登录** [公开门户](project-portal/README.md)展示应用目录，目标应用负责登录和回跳。
- **判权** 通过 [Spring Boot SDK](auth-platform-sdk/) 或 REST 做单次判权、批量判权或查询可访问资源。
- **治理** 在[控制台](auth-console/README.md)查看授权关系，或进入治理工作台审核申请、分配角色、追溯授权来源。

<details>
<summary>查看公开门户实拍图（目标应用离线）</summary>

![门户中的搜索、分类筛选和应用可用状态](docs/assets/project-portal.png)

</details>

## 快速开始

需要仓库读取权限。克隆后，各示例均从仓库根目录执行。

```bash
git clone https://github.com/lirji/auth-platform.git
cd auth-platform
```

### 浏览门户

准备 Node.js 22.6+ 和 pnpm 9.15.9。浏览门户无需数据库或登录。

```bash
cd project-portal
pnpm install --frozen-lockfile
pnpm dev --host 127.0.0.1 --port 15274 --strictPort
```

打开[门户](http://127.0.0.1:15274)，搜索 **权限控制台**。这条命令只启动门户，目标应用健康检查失败时，仍可浏览目录。按 Ctrl+C 停止。

## 验证权限

独立实验需要 Bash、JDK 21、Docker、OpenSSL、curl 和 jq。[初始化脚本](deploy/spicedb-smoke.sh)会替换整个模型并写入关系，**仅可指向下方临时内存实例**。本例沿用 REST 服务凭据校验默认关闭的配置，务必只监听本机回环地址。

在第一个终端构建服务，按[示例配置](deploy/.env.example)指定的镜像启动 SpiceDB。等待冒烟检查通过、Spring Boot 启动完成。

```bash
(
  set -eu
  ./mvnw -B -pl auth-platform-server -am package
  export SPICEDB_HTTP=http://127.0.0.1:18543
  export SPICEDB_KEY="$(openssl rand -hex 32)"
  export SPICEDB_GRPC_PRESHARED_KEY="$SPICEDB_KEY"
  image=$(sed -n 's/^SPICEDB_IMAGE=//p' deploy/.env.example)
  id=$(docker run --rm -d -p 127.0.0.1:18543:8443 \
    -e SPICEDB_GRPC_PRESHARED_KEY "$image" serve \
    --datastore-engine=memory --http-enabled=true)
  trap 'docker stop "$id" >/dev/null' EXIT
  for attempt in {1..120}; do
    if curl -fs --max-time 3 "$SPICEDB_HTTP/healthz"; then break; fi
    sleep 1
  done
  curl -fsS "$SPICEDB_HTTP/healthz"
  bash deploy/spicedb-smoke.sh
  java -jar auth-platform-server/target/auth-platform-server-*.jar \
    --server.address=127.0.0.1 --server.port=18200
)
```

在第二个终端查询同一用户对同一份文档的阅读和编辑权限。

```bash
for action in view edit; do
  curl -fsS http://127.0.0.1:18200/v1/check \
    -H 'Content-Type: application/json' \
    -d "$(jq -nc --arg p "$action" '{
      subject:{type:"user",id:"u_boss"}, permission:$p,
      resource:{type:"document",id:"d_42"}, consistency:{mode:"full"}
    }')" | jq -c .
done
```

应依次返回 `{"allowed":true}` 和 `{"allowed":false}`。请求失败或缺少判定结果时，应按错误处理并阻止访问。在第一个终端按 Ctrl+C 停止服务并移除临时数据库。

## 系统架构

```mermaid
flowchart TB
  Portal[project-portal] -->|launch| App[Application]
  App -->|OIDC| IdP[Casdoor]
  Console[auth-console] -->|OIDC| IdP
  App -->|SDK or REST| Server[auth-platform-server]
  Console -->|admin API| Admin[auth-platform-admin]
  Server --> Core[auth-platform-core]
  Admin --> Core
  Core -->|HTTP/JSON| Graph[(SpiceDB)]
  Server --> Gov[auth-platform-governance]
  Admin --> Gov
  Gov --> DB[(PostgreSQL)]
```

[Java 21 与 Spring Boot 3.3.5 后端](pom.xml)包含两个服务。SDK 与 core 共用[协议模块](auth-platform-protocol/)的契约，core 通过 HTTP 访问 SpiceDB。[治理库](auth-platform-governance/README.md)管理关系库中的授权记录。治理部署另有投影任务，审批通过后，在投影完成前权限可能尚未生效。

[权限模型](auth-platform-core/src/main/resources/schemas/)中，知识库与 HIS 一起加载，推荐和风控工作区各用独立的 SpiceDB 实例。门户与控制台是两个独立的 React 18、TypeScript 和 Vite 应用。

## 使用指南

按使用场景查阅详细文档。

| 场景 | 文档 |
| --- | --- |
| 技术选型 | [平台能力](docs/平台能力总览.md) · [组件与存储](doc/README.md) · [容量规划](docs/性能与容量规划.md) |
| 接入应用 | [双侧清单](docs/新项目接入指南.md) · [统一登录](docs/统一登录平台接入手册.md) · [企业联邦](docs/企业SSO联邦接入指南.md) · [门户接入](docs/公开能力门户接入指南.md) |
| 运行维护 | [本地服务](docs/local-services.md) · [治理 Docker](deploy/governance/README.md) · [故障与回退](docs/design/oa-auth-unification/menu-role-governance/OPERATIONS_RUNBOOK.md) |
| 跨系统协作 | [OA](docs/design/oa-auth-unification/README.md) · [权限页面](docs/design/oa-auth-unification/permission-pages/README.md) · [WMS](docs/design/wms-auth-integration/RUNTIME_SPEC.md) |

## 参与贡献

请用虚构身份说明受影响的应用、预期判定与实际结果。权限改动请覆盖允许和拒绝两种情况，在拉取请求中附上相关检查结果。

```bash
./mvnw -B -pl auth-platform-server -am test
(cd project-portal && pnpm install --frozen-lockfile && pnpm test:run && pnpm build)
```

更多检查见[后端 CI](.github/workflows/authz-ci.yml)、[门户 CI](.github/workflows/portal-ci.yml)和[模块约定](docs/refactoring/module-packages/PROJECT_REFACTORING_REPORT.md)。报告中请勿包含凭据或个人数据。

**许可说明** · 仓库未提供项目级许可证。使用或再分发前请向权利人确认授权。
