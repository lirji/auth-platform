# 本地服务与接入维护

[auth-platform](../README.md) · [中文首页](../README_CN.md)

## 选择运行方式

| 用途 | 入口 | 依赖 |
| --- | --- | --- |
| 浏览公开目录 | [独立门户](../project-portal/README.md) | Node.js 22.6+、pnpm 9.15.9 |
| 调试授权工作区 | [dev.sh](../dev.sh) | Docker Compose v2、JDK 21、Node.js、pnpm、curl |
| 管理跨应用权限 | [治理 Docker](../deploy/governance/README.md) | 独立私密配置、治理库、认证和投影任务 |

工作区 Vite 与治理 Docker 共用 5273，二选一。治理入口为 `/governance`。已有 Auth 与 WMS 联合环境须保留专用 overlay，先读[部署记录](deployment/auth-wms-refactor-docker-20261005.md)。以下操作面向独立开发机。

## 初始化工作区环境

从仓库根目录执行。首次将 [deploy/.env.example](../deploy/.env.example) 复制为 `deploy/.env`，替换占位值。已有卷须沿用原数据库凭据。将同一 `SPICEDB_KEY` 安全导出到启动 Java 服务的终端，Compose 读取的文件不会自动成为宿主机环境变量。只在隔离网络使用开发默认配置。

```bash
./dev.sh help
./dev.sh up
./dev.sh status
```

脚本按基础设施、后端、前端顺序启动。首次启动后还需配置身份与模型。按[控制台说明](../auth-console/README.md)从根目录运行 `bash deploy/auth-console-provision.sh`，生成本地配置后重启控制台。脚本会修改 Casdoor 应用和管理组。登录后通过 `/w/{id}` 选择[授权工作区](design/auth-workspaces.md)。请按目标实例加载对应模型，首页实验中的脚本会整体覆盖模型。

| 默认端口 | 服务 |
| --- | --- |
| 5274 / 5273 | Docker 门户 / 控制台 |
| 8000 | Casdoor，发现路径为 `/.well-known/openid-configuration` |
| 8200 / 8201 | 判权服务 / 管理服务 |
| 8543 / 50051 / 9099 | SpiceDB HTTP / gRPC / 指标 |
| 15432 | SpiceDB 的 PostgreSQL |

`./dev.sh logs portal` 跟踪容器日志，宿主机日志在 `logs/`。已有构建可用 `./dev.sh up --skip-build`。按需使用 `--no-infra`、`--no-backend`、`--no-frontend`、`--no-portal`。仅在独占环境使用 `./dev.sh restart` 或 `./dev.sh down`，以免停掉复用的服务。

## 端口和部署

修改 [platform-ports.env](../deploy/platform-ports.env) 后用 `./deploy/platform-ports.sh sync` 同步目录。跨仓检查依赖同级业务仓库，详见[端口注册表](统一门户端口注册表.md)。可用 `show` 查看或 `check` 只读校验。

单独启动基础设施和门户可执行以下命令。默认组合不含治理控制台。

```bash
./deploy/platform-compose.sh auth up -d --build authz-postgres spicedb-migrate spicedb casdoor project-portal
```

治理环境的 `bash deploy/governance/run.sh update` 会重建并更新容器，`restart` 复用镜像。详见[容器化说明](deployment/containerization-report.md)和[菜单治理运行手册](design/oa-auth-unification/menu-role-governance/OPERATIONS_RUNBOOK.md)。

## 专项接入

[部署脚本](../deploy/)可能写入身份、权限或业务数据。先核对组织、实例及凭据输出路径，禁止提交生成的私密文件。

- **身份与部门**　`casdoor-tenant-provision.sh` 为共享应用开通组织，`casdoor-seed.sh` 配置角色作用域。部门同步与层级关系见[部门模型](authz-department-model.md)。专用验证脚本有 `sso-smoke.sh`、`his-smoke.sh` 和 `dept-authz-fixture.sh`。
- **推荐与风控**　`recsys-authz-fixture.sh` 面向广告主实例，`risk-platform-provision.sh` 和 `risk-authz-fixture.sh` 面向风控实例。不要写入知识库实例。对账和权益分别使用 `recon-platform-provision.sh`、`benefit-platform-provision.sh`。
- **交易中心**　从同级交易中心仓库运行 `TRADE_IAM_CREDENTIALS="$PWD/deploy/.env.casdoor.json" python3 ../auth-platform/deploy/transaction-center-provision.py`。该操作会安装租户保护 SQL 并配置独立应用。
- **WMS**　中央权限的组织绑定与机器身份见[运行规范](design/wms-auth-integration/RUNTIME_SPEC.md)和[验收记录](design/wms-auth-integration/W07_TEST_RESULT.md)。旧版 `wms-platform-provision.py` 使用 `WMS_IAM_CREDENTIALS`，不用于重新初始化中央权限用户。
- **OA 与商城**　OA 门户指向 Docker 控制台的 `/login`。职责划分见[统一权限设计](design/oa-auth-unification/README.md)，历史验证见[商城读取链路](implementation/oa-auth/phase-2/P2_DELIVERY_RESULT.md)和[菜单治理记录](design/oa-auth-unification/menu-role-governance/PROGRESS_STATE.md)。
