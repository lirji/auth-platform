# project-portal

[auth-platform](../README.md) · [中文首页](../README_CN.md)

公开、免登录的统一能力门户。页面读取同源 `/config/catalog.json`，并按配置探测目标应用的健康端点；点击项目后直接进入目标项目，由目标项目独立管理登录与业务权限。

## 开发与验证

在本目录使用 Node.js 22.6+ 和 pnpm 9.15.9。开发服务占用终端，测试和构建可在另一个终端执行。

```bash
pnpm install --frozen-lockfile
pnpm dev       # http://localhost:5274
pnpm test:run
pnpm build
```

本地默认目录在 `public/config/catalog.json`。所有本地入口端口以 `../deploy/platform-ports.env` 为唯一来源；修改注册表后运行 `../deploy/platform-ports.sh sync` 自动更新 catalog 并校验各项目 Compose，禁止手工维护两份端口。登录组织、账号与业务租户见 [`../docs/本地Casdoor账号.md`](../docs/本地Casdoor账号.md)。对账 / 权益 / 营销 / 风控 / 流程走 Casdoor 组织名；权限控制台、交易中心、WMS 与 OA 为独立应用。权限控制台入口为 `http://localhost:5273/governance`，由 Docker 治理控制台提供；交易中心运营台由 Vite `:4180` 提供；WMS 走 Docker 控制台 `:18180`；OA 走 Docker 控制台 `:8404/login`。

门户中的「权限控制台」沿用 `auth-platform` 项目 ID，保留本机卡片排序；点击进入治理工作台，未登录时由目标路由发起统一身份登录，成功后返回 `/governance`。登录组织由目标应用配置决定，门户不公开账号或密码。

每个配置为 `available` 的项目可设置与 `launchUrl` 同源的专用 `healthUrl`。健康端点必须允许门户跨域 GET（本地约定 `Access-Control-Allow-Origin: *`）；门户不携带凭据，仅把 2xx 响应视为可用。检测中暂时禁用入口，非 2xx、超时或网络/CORS 失败显示“当前不可用”，每 30 秒及页面重新可见时自动复检；未配置 `healthUrl` 时仍按静态状态展示。

卡片左上角手柄可拖动调整本机显示顺序（也可用方向键），保存在浏览器 `localStorage`，不写回 `catalog.json`。点「恢复默认顺序」即回到目录里的 `order` 字段。

搜索、类别与「仅看可用项目」可以组合使用，点「清除筛选」统一重置。可用项目数量依据实时检测与当前入口是否可点击计算，不把目录里标记为 `available` 的离线项目算作可用；检测尚未完成时显示检测提示。所有类别按钮自动换行，手机端无需横向滚动。

卡片中的「登录与使用提示」可用鼠标或键盘展开，查看原有组织、货主及链路信息；定时健康检测保留当前展开状态。首屏与卡片间距更紧凑，继续沿用原蓝紫主题。

## 运行时目录

以下 Docker 命令从仓库根目录执行。生产镜像不烘焙真实域名。将 `project-portal/config/catalog.example.json` 复制为 `project-portal/config/catalog.prod.json`，填入浏览器可达的 HTTPS launch URL，然后挂载到容器：

```bash
docker build -t auth-platform/project-portal ./project-portal
docker run --rm -p 8203:80 \
  -v "$PWD/project-portal/config/catalog.prod.json:/usr/share/nginx/html/config/catalog.json:ro" \
  auth-platform/project-portal
```

catalog 是匿名公开内容，不得写入 token、client secret、内部 service DNS、管理地址或个人数据。正式入口不预选 tenant/clientId，避免公开门户替用户猜测组织；租户与 client 的映射由目标项目自己的配置校验。

更新 catalog 不需要重新构建 Vite bundle或镜像。文件由 ConfigMap/volume 更新后，新页面加载会以 `no-store` 重新获取。

## 发布约束

- 生产 launch URL 只允许 HTTPS；`allowHttpLocalhost` 只用于本地 loopback 开发。
- 已接入鉴权的 launch URL 指向目标项目自己的 `/login` 页或带登录守卫的应用入口，可携带经过消毒的站内 `returnTo`/`redirect`，不能直接指向 Casdoor authorize endpoint。权限控制台使用受保护的 `/governance` 入口，由目标应用保留登录回跳；尚未接入鉴权的本地项目可直接指向应用入口。
- `available` 才能点击；生产项目尚未完成目标 OIDC/auth 配置时保持 `maintenance`。
- nginx 对 catalog 禁止缓存，对带 hash 的 assets 使用 immutable 缓存，并设置 CSP、`Referrer-Policy: no-referrer` 和防 framing 安全头。
