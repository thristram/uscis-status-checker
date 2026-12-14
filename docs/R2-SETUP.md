# R2 / CDN 建立与费用控制

核对日期：2026-12-03（美国太平洋时间）。`uscis-status-checker` bucket 的一次性历史导入已上传并通过公开读取校验：135 个月排期、USCIS 历史用表、日期证据、可下载完整 JSON 和 manifest。尚未部署每日 Worker。当前已准备 GitHub Actions 每 6 小时同步代码，尚待默认分支推送及 Secrets 配置；见 [启用步骤](GITHUB-ACTIONS-R2-SYNC.md)。当前版本与数据语义见 [历史导入记录](BULLETIN-HISTORY-IMPORT.md)，无需重复建立 bucket。下文保留新环境 setup 步骤。

## 推荐方案

App 直接访问 `https://bulletin.example.com/v1/...`，由 Cloudflare CDN 缓存 R2 的公开 JSON。一个小型 Scheduled Worker 每天同步 GitHub、核验并发布新版本；贡献 API 后续加入同一个服务边界，但使用独立限流与私有候选存储。读取无需经过 Vercel，也不逐次调用 Worker。

R2 Standard 的当前免费额度为每月 10 GB-month 存储、100 万次 Class A、1,000 万次 Class B；超额分别按存储和操作计费。R2 出站流量免费，但不是所有服务都免费。Worker 的请求、CPU、账户计划费单独计算；不要为了这个项目直接升级付费计划。每日同步是否适用免费计划，取决于实际 CPU 和批次，后续实现后测量。

官方价格：

- https://developers.cloudflare.com/r2/pricing/
- https://developers.cloudflare.com/workers/platform/pricing/

## 1. 创建两个 bucket

在 Cloudflare Dashboard 打开 **R2 Object Storage → Overview → Create bucket**。若账户首次启用 R2，先阅读界面展示的计划和结算条件，再自行启用。

| Bucket 示例名 | 存储内容 | 公开方式 |
| --- | --- | --- |
| `uscis-bulletins-public` | 已核验的排期、manifest、历史分片 | 仅自定义域名公开读取 |
| `uscis-bulletins-candidates` | 用户贡献的公开内容候选、失败核验记录 | 保持私有，无域名／r2.dev |

选择 **Standard** 存储；这里的数据小且会频繁读取，不采用 Infrequent Access。名字仅使用小写字母、数字和连字符，3～63 字符。初建 bucket 默认私有；建桶不等于已开启公开读取。

也可以在终端使用 Wrangler（下面命令会在你的 Cloudflare 账户创建资源，当前并未执行）：

```sh
npx wrangler@4 login
npx wrangler@4 r2 bucket create uscis-bulletins-public
npx wrangler@4 r2 bucket create uscis-bulletins-candidates
npx wrangler@4 r2 bucket list
```

官方步骤：https://developers.cloudflare.com/r2/buckets/create-buckets/

## 2. 给 public bucket 绑定自定义域名

1. 准备一个在同一 Cloudflare 账户管理的域名，例如 `example.com`。
2. 打开 public bucket → **Settings → Custom Domains → Add / Connect Domain**。
3. 填入 `bulletin.example.com`，确认 DNS 记录，等待状态变成 Active。
4. 生产使用自定义域名；`r2.dev` 可以临时联调，但不提供这里需要的生产 CDN 缓存能力。
5. private candidates bucket 不做上述操作。

连接域名会公开该 bucket 中的对象，故 public bucket 只能存公开且核验后的数据，不能存 cookie、姓名、receipt number 或个人案件 JSON。

官方说明：https://developers.cloudflare.com/r2/buckets/public-buckets/

## 3. 显式缓存 JSON

进入该域名 zone 的 **Caching → Cache Rules → Create rule**，匹配：

```text
(http.host eq "bulletin.example.com" and starts_with(http.request.uri.path, "/v1/"))
```

- Cache eligibility 设为 **Eligible for cache**。JSON 默认不会自动成为缓存对象，不能只绑域名就结束。
- Edge TTL 使用源对象的 Cache-Control；有源头指令时尊重指令，不统一覆盖成一天。
- public publisher 设置每个对象的 HTTP metadata：`Content-Type: application/json` 和下表对应的 Cache-Control。
- 不要把不同 release URL 重写成同一个 key；不添加随机 cache-busting query。
- 可选启用 Smart Tiered Cache，减少多地区 cache miss 引起的 R2 读取。

| 对象 | Cache-Control | 更新策略 |
| --- | --- | --- |
| `/v1/manifest.json` | `public, max-age=300` | 新版本全部就绪后最后更新；最多约 5 分钟正常传播 |
| `/v1/releases/<sha>/...json` | `public, max-age=31536000, immutable` | 原 URL 永不改写；修订生成新 release |

立即发布 manifest 修订时只 purge manifest URL。对旧不可变 release 不做覆盖，避免各地缓存混用新旧内容。对象 Cache-Control、CDN eligibility、客户端 URLSession 缓存策略三层都要生效。

官方说明：https://developers.cloudflare.com/cache/interaction-cloudflare-products/r2/

## 4. 可选设置浏览器 CORS

原生 URLSession 不受浏览器 CORS 约束。若未来网页 mock 需要读取 CDN，在 public bucket 的 **Settings → CORS Policy** 粘贴 `infra/r2/cors.dashboard.example.json`；将示例 Origin 改成自己的网页域名。仅允许 GET / HEAD，允许 `If-None-Match`，暴露 ETag / Cache-Control / CF-Cache-Status。CORS 不授予写入权限，也不能阻止其他原生客户端读取公开 URL。

现有 mock 仍读本地快照，无需现在配置 CORS。修改已有缓存对象的 CORS 后应刷新相应缓存。官方说明：https://developers.cloudflare.com/r2/buckets/cors/

## 5. 上传测试文件并检查缓存

先用独立测试 key 验证基础设施，不冒充已发布 production manifest：

```sh
npx wrangler@4 r2 object put uscis-bulletins-public/v1/bootstrap/bulletins-demo.json \
  --file design/mock/data/bulletins.json \
  --content-type application/json \
  --cache-control 'public, max-age=300' \
  --remote
```

将以下示例域名替换成已激活的真实域名。用真实 GET 检查两次，不只做 HEAD：

```sh
curl -sS -D - -o /dev/null https://bulletin.example.com/v1/bootstrap/bulletins-demo.json
curl -sS -D - -o /dev/null https://bulletin.example.com/v1/bootstrap/bulletins-demo.json
```

检查 `200`、`Content-Type`、`Cache-Control`、`ETag`，同一测试位置缓存预热后预期 `CF-Cache-Status: HIT`。若为 BYPASS / DYNAMIC，先查 Cache Rule 和对象 metadata。再把返回的 ETag 原样放进 `If-None-Match`（含引号），检查是否返回 `304`。CORS 检查需发送 `Origin` header。并非任意请求都一定 HIT；CDN 仍可能淘汰冷缓存。

上传命令参考：https://developers.cloudflare.com/workers/wrangler/commands/r2/

## 6. 后续 publisher 接入方式

- 首选 Worker R2 binding：`PUBLIC_BULLETINS` 绑定 public bucket，`CANDIDATE_BULLETINS` 绑定 private bucket；服务内部不需要 R2 S3 access key。
- 每日一次 cron 示例：`0 13 * * *`（UTC 固定，不随夏令时切换）。失败保留前一 manifest，不把失败页面发布为 JSON。
- 如果改用 CI / S3 上传器，生成仅限目标 bucket 的 Object Read & Write 凭证，保存为 CI secrets；不要给 App。
- `.env.example` 中 Cloudflare API token 仅用于部署／CI。读取 App 只需要公共 CDN base URL。当前仓库没有读取这些环境变量的 production service。
- 首次导入历史分批执行；日常只检查近期月份／变更 commit。不要每天重写全部历史分片。
- 贡献端点先关闭；实现后只接受官方公开排期内容，候选与发布分离、限流、大小限制、内容哈希去重、独立核验。
- 网站验证在设备官方 WebView 由用户完成。防护 token 不从设备搬到服务器，也不保证可跨 IP／会话复用。

## 7. 费用检查

后台观测 Class A/B、存储、CDN 命中率、Worker CPU / 请求量。App 先查小 manifest，版本未变就复用本地内容；按需请求月份／所选国家类别历史分片，避免每次打开都拉完整历史。

例：10,000 DAU、每人每天两个网络读取约 60 万次读取/月（仅为假设，不含重试）。即使全部回源也低于上述 Standard Class B 免费额度；实际还要计算同步任务、共享账户的其他业务和滥用流量。R2 没有 Vercel 带宽费，但 CDN、操作和 Worker 的账单仍要分别看。
