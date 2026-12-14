# GitHub Actions → R2 排期同步

## 已实现与启用状态

`.github/workflows/sync-bulletins.yml` 每 6 小时运行一次（UTC 00:17、06:17、12:17、18:17），也可手动触发。当前只在本地准备了代码；尚未推送仓库、配置 Secrets 或实际执行远程任务。当前 checkout 没有 Git remote，不能据此宣称 GitHub 上已启用。

它拉取 `armanckeser/visa-bulletin-data` 的 `visa_bulletin.json` 与 `uscis_chart.json`，读取 R2 当前版本，合并后校验、上传。无数据变化时零写入；不是按检查日期每天生成一份新版本。

## 1. 推送完整发布文件到 GitHub 默认分支

仓库中必须包含以下文件（不能只上传 workflow）：

- `.github/workflows/sync-bulletins.yml`
- `scripts/sync-bulletins.py`
- `scripts/check-bulletin-publisher.py`
- `scripts/export-bulletins.py`
- `scripts/fetch-upstream-bulletins.py`

工作流依赖 Python 3.12，自动安装固定版本 boto3。它不需要 App 的构建环境、wrangler 登录或 USCIS 账号。定时任务使用默认分支版本；本机 Wrangler 已登录不会给 GitHub runner 授权。

## 2. 创建只用于该 bucket 的 R2 凭证

Cloudflare Dashboard → R2 → 管理 R2 API Tokens → 创建 token：选择 **Object Read & Write**，仅允许 `uscis-status-checker` bucket。保存生成的 **Access Key ID** 和 **Secret Access Key**，并找到账户 **Account ID**。本脚本使用 R2 S3 API；不要把普通 Cloudflare API Token 当成 Secret Access Key。

参考：[Cloudflare boto3 配置](https://developers.cloudflare.com/r2/examples/aws/boto3/)。凭证只放 GitHub Secrets，不写入源码、不放 App，也不要发到聊天里。

## 3. 配置 GitHub Secrets 和 Variables

GitHub 仓库 → **Settings → Secrets and variables → Actions**。

| 类型 | 名称 | 值 |
| --- | --- | --- |
| Repository Secret | `R2_ACCOUNT_ID` | Cloudflare Account ID，32 位十六进制 |
| Repository Secret | `R2_ACCESS_KEY_ID` | 上一步的 R2 S3 Access Key ID |
| Repository Secret | `R2_SECRET_ACCESS_KEY` | 上一步的 R2 S3 Secret Access Key |
| Repository Variable（可选） | `R2_PUBLIC_BUCKET` | 默认 `uscis-status-checker` |
| Repository Variable（可选） | `R2_PUBLIC_URL` | 默认 `https://pub-5d9874c5e6e04631bca5e28e46013887.r2.dev` |

若迁移到自定义域名，修改 `R2_PUBLIC_URL` 并同步修改 App 公共 base URL。域名需已公开读取目标 bucket 的 `v1/`，不能把私有候选数据公开。

## 4. 首次检查与启用

1. 确认仓库 Actions 已允许运行，workflow 已位于默认分支。
2. 打开 **Actions → Sync Visa Bulletins to R2 → Run workflow**，先勾选 **dry_run**。这会读取 R2、下载并校验上游，无远程写入。
3. 再运行一次，取消 **dry_run**。日志应显示 `No public-data changes; zero R2 writes.`，或已发布 release。
4. 此后由 cron 自动执行。GitHub schedule 可能延迟，不是精确实时通知；没有运行记录时检查默认分支、Actions 设置与工作流是否被停用。

参考：[GitHub schedule](https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows#schedule)、[手动运行](https://docs.github.com/en/actions/how-tos/manage-workflow-runs/manually-run-a-workflow)。

## 发布与失败语义

- 首先读取并校验现有 R2 manifest/完整快照。R2 不可读取、校验失败、上游月份/历史字段消失或当月四张表不完整时停止，保留旧发布指针；本流程不是空桶 bootstrap 工具。
- 保留已导入的 USCIS 官方日期、类别/国家例外和官方用表证据。已有官方证据优先于上游较粗的默认规则；修订这些证据须单独重新核验导入。
- 新月份缺失的 USCIS 公告发布日期保持未知，不使用 Git commit、抓取日期或月初冒充。GitHub 同步不会自动突破官网反自动化页面。
- 先上传不可变分片、日期元数据和完整快照，并逐一从公共 URL 校验大小与 SHA-256，再最后更新 manifest；任一分片失败不改变旧 manifest。
- manifest 在 R2 读取确认后成功；CDN 公共 manifest 最多还有约 5 分钟旧缓存。App 本地检查窗口也是 5 分钟，手动下拉刷新可跳过本地窗口。
- 同一仓库发布任务串行执行，不因新任务取消正在发布的任务。GitHub 的权限仅 `contents: read`，不提交数据到 Git，不修改 USCIS 或用户案件数据。

## App 官网刷新独立于 R2

Priority Date 的 Refresh Dates 成功后，结果写入三个 Tab 共用的本地 snapshot/cache，Visa Bulletin 月份选择器和 History 的月份/年份/曲线都能读取新月。重启后继续保留。

本机直接官网核验过的月份带本地 provenance；较旧 R2/GitHub 同月数据不能回滚它。云端后续出现更晚月份仍会加入；旧月本地核验值以再次官网刷新更新。此标识只在设备缓存，不上传到 R2。

弹出官网 WebView 不会取消刷新。只有用户点 Close 才显式取消；成功或没有新月份均不应显示 `Official refresh cancelled`。真实官网的验证与反自动化行为仍需设备联调。

## 本地离线验证

```sh
python3 scripts/check-bulletin-publisher.py
sh scripts/check-bulletin-sync.sh
```

这些检查使用隔离的模拟对象存储/网页，不需要 R2 写入凭证，也不证明远程 workflow 已运行。

本次验证：Xcode 正常 USCISTracker/CaseWidgets 构建成功（2026-12-14 05:28 UTC，零错误、两条既有警告）；原生同步/缓存/取消回归、6 项离线发布测试、66 项 mock 检查、YAML 语法及数据边界检查通过。现有一次性历史导入快照也通过合并校验。未执行远程 Actions、实际 R2 写入或真实官网验证。AppIcon 和 project 引用未改动。
