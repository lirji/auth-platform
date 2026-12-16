# auth-platform

**English** · [简体中文](README_CN.md)

Shared sign-in, resource permissions and access reviews for teams running multiple applications.

[Try it locally](#quick-start) · [Check access](#check-access) · [Architecture](#architecture) · [Guides](#guides) · [Contribute](#contribute)

## What can a user do?

A department lead can read a team document without gaining permission to edit it. Casdoor signs the user in. The application asks auth-platform about each action and enforces the result. In the [document model](docs/authz-department-model.md), membership in an ancestor department grants read access, while only the owner can edit.

- **Sign in** The [public portal](project-portal/README.md) lists applications. Each target handles its own login and redirect.
- **Protect resources** Use the [Spring Boot SDK](auth-platform-sdk/) or REST to check one resource, check a batch or list accessible resources.
- **Manage access** In the [console](auth-console/README.md), inspect relationships or use the governance workspace to review requests, assign roles and trace grants.

<details>
<summary>Preview the public portal with the target apps offline</summary>

![Portal with search, category filters and application availability](docs/assets/project-portal.png)

</details>

## Quick start

Clone the repository with Git access. Run each example from the repository root.

```bash
git clone https://github.com/lirji/auth-platform.git
cd auth-platform
```

### Browse the portal

Use Node.js 22.6+ and pnpm 9.15.9. No database or sign-in is required.

```bash
cd project-portal
pnpm install --frozen-lockfile
pnpm dev --host 127.0.0.1 --port 15274 --strictPort
```

Open [the portal](http://127.0.0.1:15274) and search for **权限控制台**. The catalog loads even when health checks mark applications unavailable. This command starts only the portal. Press Ctrl+C to stop it.

## Check access

Run this independent exercise in Bash with JDK 21, Docker, OpenSSL, curl and jq. The [fixture](deploy/spicedb-smoke.sh) replaces the schema and writes relationships. **Use only the disposable in-memory instance below.** Keep the server on loopback because the local REST example uses the default disabled service credential check.

In one terminal, build the server and start the SpiceDB image pinned in [the example configuration](deploy/.env.example). Wait for the smoke checks to pass and Spring Boot to finish starting.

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

In a second terminal, ask whether the same user can read and edit the same document.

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

Expect `{"allowed":true}` then `{"allowed":false}`. Treat a failed request or missing decision as an error and block access. Press Ctrl+C in the first terminal to stop the server and remove the temporary database.

## Architecture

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

The [Java 21 / Spring Boot 3.3.5 build](pom.xml) packages two services. The SDK and core share the [protocol](auth-platform-protocol/) contract. Core adapts it to SpiceDB. The [governance library](auth-platform-governance/README.md) manages relational state. The governance deployment runs a separate projection job, so approval and effective access can differ while an update is pending.

The [schemas](auth-platform-core/src/main/resources/schemas/) for knowledge and HIS load together. Recommendation and risk workspaces use separate SpiceDB instances. The portal and console are independent React 18, TypeScript and Vite applications.

## Guides

Most detailed guides are in Chinese.

| Goal | Documentation |
| --- | --- |
| Evaluate | [Capabilities](docs/平台能力总览.md) · [Components](doc/README.md) · [Capacity planning](docs/性能与容量规划.md) |
| Integrate | [Onboarding](docs/新项目接入指南.md) · [OIDC](docs/统一登录平台接入手册.md) · [Federation](docs/企业SSO联邦接入指南.md) · [Portal](docs/公开能力门户接入指南.md) |
| Operate | [Local services](docs/local-services.md) · [Governance Docker](deploy/governance/README.md) · [Runbook](docs/design/oa-auth-unification/menu-role-governance/OPERATIONS_RUNBOOK.md) |
| Review integrations | [OA](docs/design/oa-auth-unification/README.md) · [Permission pages](docs/design/oa-auth-unification/permission-pages/README.md) · [WMS](docs/design/wms-auth-integration/RUNTIME_SPEC.md) |

## Contribute

Describe the affected application, expected decision and actual result using synthetic identities. Include both allow and deny cases for permission changes. Run the relevant checks and share the results in your pull request.

```bash
./mvnw -B -pl auth-platform-server -am test
(cd project-portal && pnpm install --frozen-lockfile && pnpm test:run && pnpm build)
```

See [backend CI](.github/workflows/authz-ci.yml), [portal CI](.github/workflows/portal-ci.yml) and [module conventions](docs/refactoring/module-packages/PROJECT_REFACTORING_REPORT.md) for additional checks. Keep credentials and personal data out of reports.

**License** · No repository-wide license file is present. Confirm usage and redistribution rights with the owner.
