# USCIS Tracker — 产品与技术规格

版本：0.4.0 · 2026-12-02（美国太平洋时间）

状态：设计评审稿。可交互原型已按第四轮反馈修订；原生 iOS 初始实现已开始，完整构建与真机集成尚未验证。本规格不代表原生集成已经验证成功，也不代表用户已批准所有建议默认项。

## 1. 目标与已确认决策

将 USCIS 多账号案件状态、个人优先日期及公开排期历史整合到原生移动应用。iOS 先实现，Android 随后实现；遵循各平台最新稳定系统设计语言。

| ID | 已确认决策 | 结果 |
| --- | --- | --- |
| D01 | 工作顺序 | 需求与 UI → interactive mock → spec 编写与 review → 原生实现 |
| D02 | 四个主 Tab | My cases、Priority date、Visa Bulletin、History；中文对应我的案件、我的排期、排期总览、历史走势 |
| D03 | 历史走势位置 | 独立第四个 Tab；个人排期和总览类别可直接跳转并携带筛选 |
| D04 | USCIS 多账号 | 同时保存多个账号；查看全部或按账号筛选，账号会话隔离 |
| D05 | 第一版通知 | 不做案件通知、排期通知或通知 Tab；不请求通知权限 |
| D06 | 案件获取 | 官网 WebView 登录，读取案件列表，复用会话读取详情 JSON |
| D07 | 案件信息覆盖 | 覆盖 uscis-tracker/uscis-tracker.github.io 展示的各类信息 |
| D08 | 排期上游 | armanckeser/visa-bulletin-data；后台保存并通过自有 CDN 分发 |
| D09 | 历史范围 | 第一版从 2015-10 开始；更早数据后续回填，不阻塞第一版 |
| D10 | 客户端贡献 | 官网刷新成功后，可以贡献公开排期内容给后台核验 |
| D11 | 刷新 | 打开 App 按规则自动刷新，手动刷新仅用下拉；移除页面刷新按钮 |
| D12 | Widget | 距 RD 天数、RD+N 倒计时、单案件状态、多案件状态；N 默认 180 |
| D13 | 语言 | English 为基础与回退语言；匹配系统语言，设置支持 English／简体中文／跟随系统 |
| D14 | 首次使用引导 | 填写签证类别和出生地／归属地，自动用于个人排期、总览与历史默认筛选；设置可修改 |
| D15 | 首屏密度 | 优先可读性；个人排期与表格允许滚动，不为一屏容纳而缩小文字；不堆放重复标题和汇总卡片 |
| D16 | 案件列表 | 移除日期、账号下拉、统计卡、正在跟踪和管理账号；筛选移入设置 |
| D17 | 案件详情 | 表格类型为标题、收件号为副标题；状态和阶段合并，时间线首屏可见 |
| D18 | 收件号展示 | 默认完整显示；Settings 提供 Hide partial case number，长按可复制完整号码 |
| D19 | 状态高亮 | 事件类型、原始代码、Silent update 和 flags 使用有语义颜色的圆角标签 |
| D20 | 排期筛选布局 | A/B 第一行；Employment／Family、月份、国家 dropdown 共用第二行；随后为表格／图表 |

## 2. 本稿采用的建议默认项

以下默认项用于让原型和规格可以继续评审，均可随反馈修改。

| 项目 | 建议默认 |
| --- | --- |
| 第一阶段设备 | 以 iPhone 为主；Extra Large 另做 iPadOS 适配，不承诺 iPhone 4×6 |
| 原生技术 | iOS：SwiftUI、WebKit、WidgetKit；Android：Kotlin、Jetpack Compose、Material 3 Expressive |
| 最低 iOS 版本 | 暂定 iOS 26，采用可用的系统 Liquid Glass 组件；实现前按目标 SDK 复核 |
| Android 版本范围 | 第二阶段再冻结最低版本与目标 SDK |
| 外观 | 正式 App 默认跟随系统，可手动浅色／深色；原型默认浅色便于评审 |
| 语言 | 已确认：原型与正式版均提供 English／简体中文／跟随系统，官方英文原文保留 |
| 排期资料 | 第一版一个个人 PD profile，与 USCIS 登录账号解耦 |
| 案件排序 | 用户置顶优先，其余稳定排序；刷新不能让列表无意义跳动 |
| 缓存 | 保留最近一次有效数据；先展示缓存再同步 |
| 后台排期检查 | 每天至少一次，可按新公告发布情况调整；仅表示产品后台任务，不创建聊天自动化 |
| 用户账户体系 | 不另建产品账号；USCIS 账号仅用于设备侧连接 |
| 跨设备同步 | 第一版不承诺；不把 USCIS 会话上传到云端 |
| 商业化 | 未定义，不加入付费墙、打赏或订阅流程 |

## 3. 原型范围与使用方式

原型是可在浏览器操作的设计评审工具。网页中的玻璃效果是近似效果；实际 iOS 材质、系统动画和无障碍行为须在原生实现时验证。

原型入口：index.html。桌面左侧可选择四个主页面、widget 和首次引导，并切换正常、未登录、过期、离线、部分失败、RFE、全部阶段七种案件状态；手机宽度下直接呈现 App 布局。首次访问展示引导，继续后展示未登录首页。右上角切换外观或重置。Spec 通过 spec.html 阅读。

| 功能 | 原型行为 | 原生版本目标 |
| --- | --- | --- |
| 案件列表／详情 | 6 个虚构案件、2 个示例账号；设置中筛选，阶段／RFE 可演示 | 从真实登录会话获取 |
| 登录／MFA／challenge | 明确标识的模拟页面，不收集凭证 | 原样展示官网登录与验证 |
| 刷新 | 模拟等待、成功、失败和恢复 | 真实请求并独立记录每项结果 |
| 排期 | 2026-12-02 保存的上游快照，2015-10～2026-12 | 自有 CDN 最新有效版本 |
| USCIS 用表规则 | 当前快照缺少 2026-12，显示待确认 | 独立采集和核验 |
| 官网核验／回传 | 模拟流程，无网络上传 | 客户端抓取，提交公开内容候选 |
| Widget | 尺寸、模式、案件、天数和姓名隐藏配置预览 | WidgetKit 实际扩展与深链 |
| JSON | 查看、复制、导出虚构示例 | 本机真实原始响应，用户主动导出 |
| 偏好保存 | 本机保存主题、语言、引导完成状态、演示登录状态、时区、收件号隐藏选项和排期资料 | 原生本地持久化 |

快照来自所选 GitHub 仓库，含 135 个公告月份。它是原型数据，不宣称每个单元格已经独立与官网核验。发现上游的特殊分类代码时，保留原始标识，不未经核验合并历史类别。

## 4. 信息架构与视觉规范

| 页面 ID | 页面 | 主要入口／出口 |
| --- | --- | --- |
| C01 | 我的案件 | 第一个 Tab；详情、账号筛选、账号管理 |
| C02 | 案件详情 | 点击案件卡片；返回列表、通知详情、原始 JSON |
| C03 | 账号选择 | 设置内的 Show cases from；全部或指定账号 |
| C04 | 账号管理 | 设置内添加、重连及移除账号；可扩展账号别名 |
| C05 | 官方登录 | WebView；MFA、challenge、登录取消及成功恢复 |
| P01 | 我的排期 | 第二个 Tab；编辑、历史走势、官网核验 |
| P02 | 排期资料设置 | 类别、国家／地区、PD、是否已递交 |
| B01 | 排期总览 | 独立第三个 Tab；亲属／职业、月份、国家、A/B，筛选之后直接是表格 |
| H01 | 历史走势 | 独立第四个 Tab，或 B01／P01 快捷入口 |
| O01 | 首次引导 | 启动时填写签证类别、出生地，PD 可稍后补充；之后可从设置重开 |
| W01 | Widget 配置 | 设置页入口及系统 widget 编辑入口 |
| S01 | 设置 | 页面右上角；账号、显示、时区、来源 |
| S02 | 数据来源 | 公告／用表来源、版本、获取／核验时间 |

正式 App 使用标准系统导航、sheet、菜单、日期选择、列表及文本样式。所有布尔偏好使用系统 on/off：iOS SwiftUI Toggle（switch 样式）、Android Material 3 Switch，不使用方形 checkbox。网页 mock 用共享 Switch 适配器近似表现，不能冒充已验证的原生控件。图标通过单一 IconRegistry 管理，mock 使用本地 Font Awesome Free 7.3.1 SVG 子集并附许可证，禁止页面各自加载图标字体或远程 kit。原生页面通过统一语义键映射 SF Symbols／平台或本地图标资产。iOS 玻璃主要用于导航与控件；正文卡片采用稳定背景。页面右上角的设置、更多、关闭等操作统一为圆形 Liquid Glass icon button，sheet、引导和预览工具栏亦保持一致；按钮提供可访问名称，减少透明度时降级为不透明背景。Android 对应系统 Material icon button。进度条首尾节点与同卡片底部分隔线的左右内容边界一致；Notices 每行标题与副标题左对齐。排期变化 badge 必须保留至少上下 3px／左右 7px 的 mock 内边距，小屏不能覆盖为零。Android 使用自己的返回、navigation bar 与 bottom sheet 模式。

支持 Dynamic Type、VoiceOver／TalkBack、高对比度、减少透明度及减少动态效果。状态不能仅靠颜色区分。正文优先系统正文尺寸，完整支持大字体换行；点击区域按平台原生标准实现。原型的小号元数据不是原生字号验收依据。

不将普通查询描述为预测，不显示未经依据的审批百分比，不采用“等 N 天必获批”等文案。

## 5. 案件账号与认证

### 5.1 连接流程

用户添加 USCIS 账号后，创建独立网站数据存储；打开官方登录 URL。用户在官网完成密码、MFA 及所需验证。检测进入已登录区域后，读取该账号案件列表，再获取每个案件 JSON。成功后回到原生列表。

登录成功的判断基于受保护页面／响应的实际状态，不能仅凭登录页消失或存在某个 cookie。不持久化 USCIS 密码，不在 App 自建表单收集密码或验证码，不要求用户把原始 cookie 粘贴给 App。

### 5.2 会话复用

优先复用隔离的 WKWebsiteDataStore。原生 URLSession 请求能否完整继承 cookie、CSRF、请求头和网站防护上下文必须做技术验证。必要时由原登录 WebView 的同源上下文执行读取，再将响应传给原生解析层。

具体私有 API 和案件列表接口属于待验证集成，不承诺其稳定性。用户给出的参考项目只证明它能解析指定格式，不能证明所有账号和所有表格都能从同一接口获取完整信息。

会话只绑定所属账号。WebKit 会话存储、Keychain 中确有必要的凭证与本地加密缓存各司其职；不能简单声称“cookie 全部在 Keychain”而忽略 WebKit 的持久化行为。正式版对数据库和文件使用平台数据保护，不把凭证写入日志、备份导出包或 widget 快照。

### 5.3 生命周期与异常

| 情形 | 行为 |
| --- | --- |
| 登录取消 | 返回原页面，不清除其他账号和旧缓存 |
| 登录过期 | 当前账号标记需重连，保留缓存；其他账号继续同步 |
| 403／验证页面 | 区分权限、网站验证与普通网络错误；需要用户操作时展示官网 |
| 无权限案件 | 显示不可访问／未关联，不推断案件关闭 |
| 部分案件失败 | 每个案件单独记录结果，成功内容保留 |
| 重复添加同一账号 | 提示合并或改用原连接，不能创建重复案件卡片 |
| 移除账号 | 账号专属会话、缓存、索引、widget 引用清除；其他账号不受影响 |
| 官网结构变化 | 显示暂不支持／重试入口，不提交虚构空列表 |

账号去重的稳定标识须在技术验证阶段确认；不得把原始邮箱作为唯一的长期身份键。账号别名可编辑。

## 6. 我的案件与刷新

列表页直接显示 My cases 和设置入口，不出现日期／星期、账号下拉、6 个案件／29 天汇总、正在跟踪标题或管理账号入口。账号筛选与管理统一放在 Settings。

每个案件卡片分为上下两区。上区左侧是阶段图标，右侧仅两行：表格类型（例如 I-485）和 Receipt Number。下区左侧申请人，右侧具体状态；状态最多一行，超出省略并保留完整无障碍名称及详情入口。无需点击即可看清主要身份与状态，不在卡片重复显示冗余日期和说明段落。

阶段包括 Filed、Background checks、Interview、Post-interview、Decision（Approved / Denied）。每种阶段使用不同图形与颜色；有待处理 RFE 时，黄色／琥珀色三角 attention 图标优先覆盖一般阶段图标。Approved 用绿色勾选，Denied 用红色叉号。RFE 仍保留原始基础阶段，不把覆盖图标当成阶段倒退。阶段必须有记录支持，不从时间推测。

首次未登录页有一个 Sign in to USCIS 主按钮，底部有 Browse the visa bulletin 入口。无需连接 USCIS 即可使用三个排期 Tab。已登录但无案件与抓取失败仍分开处理。

| 刷新触发 | 规则 |
| --- | --- |
| 冷启动／进入前台 | 先展示缓存，按数据过期阈值刷新；不重复发起并发任务 |
| 下拉 | 刷新当前范围内账号的案件；账户范围清楚 |
| 手动刷新入口 | 页面没有刷新按钮；通过下拉触发，不能要求滚动到底部才能刷新 |
| 案件详情刷新 | 更新该案件及列表／widget 共用快照 |
| 连续刷新 | 合并同类正在运行任务；短时间防抖，处理限流和退避 |

同步状态至少包括 idle、loading、success、partialFailure、offline、reauthRequired、unsupported。失败保留最近有效数据；首次失败显示重试，不显示假数据。

正式版建议打开 App 时对超过 60 秒的案件缓存尝试刷新，作为可调整默认；这不是 USCIS 速率许可。遇到 429、Retry-After 或网站防护立即遵守并退避，不用反复重试制造流量。

第一版不承诺关闭 App 后持续检查案件。widget 的有限刷新不等于后台常驻，也不引入通知功能。

## 7. 案件详情与参考项目覆盖

详情标题使用 Form Type（如 I-765），副标题使用 Receipt Number。当前状态、处理阶段条及简短受理／更新时间合并为一个紧凑卡片。时间线紧接其后，在正常字号的首屏看到标题和至少首条事件；申请资料及完整 flags 继续保留在下方。阶段条是离散记录导航，不是百分比。

收件号默认完整显示，适用于案件列表、详情标题下方、申请资料和 widget 收件号。Settings 的 Hide partial case number 默认关闭；启用后展示首 5 位、四个圆点及末 4 位，原始号码、案件身份及 JSON 不变。长按号码打开复制菜单；详情号码也可点击进入同一菜单，键盘与辅助功能可操作。复制始终使用完整号码；移动超过手势阈值或开始滚动时取消长按，完成长按不误触案件导航。

申请资料包含 Receipt Number、Form Type、Form Name、Applicant Name、Filed、Last Updated、Filing Channel。Form Type 使用圆角高亮标签。Case Flags & Status 包含案件开放／关闭、审理系统确认、普通／加急、Group Status、Action Required、Evidence Requests、可得的旅行授权字段。显示友好标签，并在 JSON 中保留原始值；unknown 不渲染成已确认 false。

| 参考项目能力 | 本产品呈现 | 数据边界 |
| --- | --- | --- |
| Application information | 表格、名称、申请人、收件号、提交日期、渠道、更新时间 | 保留原始字段；缺失显示未提供 |
| Flags | closed、ackedByAdjudicatorAndCms、isPremiumProcessed、组状态、旅行授权、actionRequired 等 | true／false／null／missing 分开 |
| Events | 完整事件时间线、代码与解释、原始时间／记录时间 | 未知代码原样保留 |
| Silent updates | 对比快照的记录变化 | 不能等同于 officer touch |
| Summary | 当前已知状态、事实摘要、需要操作提示 | 事实与推断分开，引用对应记录 |
| Progress | 依据记录整理的阶段 | 无百分比，无预计审批时间 |
| Statistics | 距 RD 天数、事件数量、通知数量 | 明确去重口径 |
| Notices | 通知类型、生成日期、可得的预约信息 | 仅在确有授权文件链接时提供文件查看 |
| Evidence requests | 补件类型、响应截止时间、状态 | 缺失不等于从未补件 |
| Timezone | 系统时区默认，可切换并查看原始值 | 日期型字段不转换 |
| Raw JSON | 技术详情、复制、主动导出 | 导出提示含个人信息，日志默认脱敏 |

时间线事件标题旁以金色圆角方块显示原始代码（如 IAF／FTA0），下方以类型标签区分 Filed（蓝）、Bg Checks（紫）、Interview（蓝）、Post-Interview（青）、批准（绿）、拒绝（红）、RFE（黄）。未知代码保留原文并使用中性色。Silent update 使用青色记录变化标签，明确为 App 对比快照得出的变化，而非伪造 USCIS event code；不能据此推断人工查看。

Case flags & status 使用颜色和文字共同表达：开放／无需操作／无待回复补件为绿，需要响应／待回复／审理系统确认为黄，拒绝为红，普通处理／未提供为中性；关闭且已批准显示绿。每项仍保留标签及未知状态，不因配色掩盖不确定性。

原始 API 信息与应用解释通过标签和版式区分。参考项目的事件字典可用于研究并在满足许可证要求时复用；扩展解读必须逐项检查来源，不把 NIEM 通用定义直接当作 USCIS 当前业务流程的完整证据。

特别规则：FTA0 等事件不能自动证明“全部 FBI 检查已完成”；updatedAt 变化不能自动证明人工查看。未知代码不映射为批准或拒绝。审理阶段有分支和跳步，不能强迫所有表格经过同一条线性流程。

RFE、拒绝、批准、面试及制卡等状态要由相应事实触发。待办提示只展示记录支持的事项；没有响应截止日时不自行生成截止日。

### 7.1 时间与去重

RD／submissionDate／PD 作为日期值保存；不因 UTC 到本地转换移到前一天。事件的 eventDateTime 与 createdAtTimestamp 分开保存和展示，排序规则确定且一致。若采用记录时间倒序，界面明确标识，不把它伪装成实际事件发生时间。

有稳定事件 ID 时按 ID 去重；无 ID 时使用账号、案件、代码、两个时间字段和原始内容摘要形成复合键。相同代码不同时间可能是不同事件，不能仅按代码去重。

预约时间优先保留正式通知原文与已知时区；时区不明时不盲目转换。夏令时用 IANA 时区处理，不硬编码 UTC-8。

## 8. 我的排期与资格状态

个人 profile 包含移民大类、具体类别、出生地／排期归属国家地区、可选 PD、是否已递交 I-485。账号连接不是使用排期功能的前提。

首次 splash／welcome 是可操作的资料引导，不是仅展示标志的延时动画。类别和出生地用于个人排期、总览、历史的默认类别与国家。PD 可选，未填时不计算个人资格，仍可查看公开表格。支持稍后设置；可从 Settings 修改资料。保存新资料时重置三个排期页面的默认类别和国家，普通临时浏览筛选仍不反向修改个人资料。

默认按系统选择英文或中文，不支持的语言回退 English。Settings 的手动语言优先于系统；切回 System 后重新匹配。所有 App 页面、表单、空态、错误、图标名称和读屏标签同步切换。官方状态英文原文与用户姓名不被错误翻译。

国家通常按出生地确定，但跨国归属等例外由用户选择和确认。F1 等亲属类别与 EB-3 Other Workers、EB-4 Religious Workers、EB-5 各预留类别必须独立。

国务院 A/B 表与 USCIS 当月用表规则是两个数据集。用表规则按月份、亲属／职业及必要的类别例外记录，不能只存一个全局 A/B 开关。

个人排期首屏包括类别／归属地、PD、是否已递交、个人状态、当前公告月份、A/B 截止日与较上月变化、用表状态、历史／官网核验入口。长篇说明和来源明细放在 sheet。标准字号下不需要滑动才能看到 A/B 表或用表状态。

### 8.1 月份与判断

界面分别维护 latestPublishedMonth 和 effectiveMonth。下个月公告提前发布时可预览，但不提前改变本月递交判断。当前月份缺失或只有旧公告时显示“当前月份数据待获取”，不能把旧月份标为当前生效。

| 条件 | 状态／行为 |
| --- | --- |
| 截止日是普通日期 | 只有 PD 严格早于截止日才满足该日期条件；相等不满足 |
| 截止日为 C | 该表日期条件无排期限制，仍有其他条件 |
| 截止日为 U | 对应该表不可用，不能按一个日期处理 |
| 表 B 已满足但 USCIS 用表未知 | 显示 PD 已早于表 B，递交用表待确认 |
| USCIS 指定 A | 用 A 判断本月递交的日期条件 |
| USCIS 指定 B | 用 B 判断本月递交的日期条件 |
| 官方有类别例外或临时说明 | 应用到对应类别，保留说明和来源 |
| A 已满足 | 显示最终裁定日期条件已满足，不宣告必然批准 |
| 规则过期／来源冲突 | 不给出确定的可递交结论 |

已递交用户更突出最终裁定日期和状态；仍可查看递交表及所依据月份。数值差距为两个日期之间的日历天数，并标明不等于剩余等待时间。

公告无可靠发布日期时，显示首次检测时间与最近核验时间；不把 Git commit 时间当成国务院发布时间。暂不做通知或预测。

## 9. 排期总览与历史

排期总览与历史走势分别占第三、第四个 Tab，不再使用总览／历史页内切换。总览包括亲属／职业、公告月份、国家／地区、A/B 表。默认当前已取得的最新月份；若不是当前生效月需明确。列表对比所选国家与 ROW；选择 ROW 时可对比中国大陆，列标题随之变化。

总览直接呈现表格，不在表格上方插入介绍卡、重复区块标题或通知入口。标准字号下，当前职业移民全部 10 类（含子类别）的类别／两个国家日期／月度变化应完整出现在首屏，不能被悬浮 Tab 遮挡。筛选固定顺序：第一行是 A/B toggle，第二行是 Employment／Family、公告月份、国家／地区三个 dropdown，第三块直接是表格；较小高度也保留该顺序。字体放大时允许自然滚动，不锁死内容高度。

每个单元格显示日期、C 或 U，与前一公告月份的变化。缺失前月时显示无可比数据，不能显示无变化。C→日期、U→日期等作为状态变化，不计算虚假天数。前进 +N days 使用蓝色圆角方块，倒退 −N days 使用红色圆角方块；Unchanged 保留原有灰色纯文本样式，零变化不加彩色块。

History 与 Visa Bulletin 使用相同的两行筛选顺序和三 dropdown 布局；历史专用类别入口放在图表卡片标题处，范围控制跟在共用筛选之后。月份选择表示历史范围的结束月。逐月历史列表的变化沿用上述圆角方块／Unchanged 样式。

历史图横轴为公告月份，纵轴为该月截止日期。使用阶梯曲线，不跨缺失值连线。C／U 置于单独状态区，不放在任意数值日期高度；可用准确表格替代不适合绘制的点。

支持 3 个月、1／2／5 年及全部、A/B、类别、国家切换与月份点选；个人 PD 参考线可开关。逐月表格至少可访问所选范围所有记录；原型图显示全范围，列表先展示最近 12 个月并可加载更多；正式版使用分页或完整展开。

点击总览类别带入对应的类别／国家／月份／表。个人首页进入历史时带入 profile；普通浏览筛选不能改写 profile。2015-10 之前显示尚未收录，不伪造 B 表或填补类别制度变化。

类别、国家列表依据所选时期可用数据生成。已退休国家列与 EB-5 历史分类保留原始身份和有效区间，避免把不同时代的类别直接串成一条同义曲线。

## 10. 公开排期数据服务

### 10.1 来源与采集

主要上游为 armanckeser/visa-bulletin-data。后台每日条件拉取，记录 repo、精确 commit SHA、文件路径与内容哈希；采用固定版本解析，不直接执行上游脚本或把其代码变更自动部署到生产。

自有服务发布稳定 schema，App 不直接依赖 GitHub raw URL。读取路径为 App → R2 自定义域名的 Cloudflare CDN，不经过 Vercel 或业务 Worker。一个小型 Cloudflare Scheduled Worker 负责每日同步、校验及发布；贡献接收入口独立限流，先写私有 candidates bucket，不能覆盖已发布版本。该服务尚处于设计阶段，未部署。R2 出站流量无 egress 费，但存储、读写操作、Worker 请求／CPU 仍可能收费。公开 JSON 必须显式 Cache Rule 设为缓存 eligible；不使用 r2.dev 作为生产源。上游最新月份、任务成功、数据完整及官方核验分别计量；GitHub Actions success 不当作新公告抓取成功。

需要时从国务院公告与 USCIS 用表页面独立核验。对当前月、下一已发布月和近期公告重复检查修订，不只检查“缺失月份”。上游已知只补缺的逻辑不原样成为本服务的修订策略。

### 10.2 校验与发布

| 检查 | 要求 |
| --- | --- |
| 来源 | 记录原始官方 URL、上游路径／commit 和获取方式；客户端自报 URL 不是来源真实性证明 |
| 月份 | 文档标题、内容月份与目标月份一致 |
| Schema | 明确版本；未知字段保留，未知必需类别／列不静默猜测 |
| 完整性 | 按月份制度检查表、类别、国家、重复键；不强行要求所有年代都是 150 格 |
| 值 | 仅接受有效日期、C、U、明确缺失状态；无效值阻止发布 |
| 差异 | 大幅推进／倒退进入复核，不能因为“与上月差太大”就擅自改成旧值 |
| 分类 | 保留 rawCategory 与 canonicalCategory 及映射版本；可疑映射待核验 |
| 官方文本 | 同步保留影响日期解释的脚注、类别例外、修订与失效说明 |
| 冲突 | HTML／PDF、官方／上游不同值保留双方证据，待复核 |
| 发布 | 不可变版本先写入，校验后原子切换 manifest；可回滚 |

新月份或实质修订必须完成官方独立核验或维护者对官方原文的人工核验后，才能成为共享权威版本。第三方一致性是辅助证据，不自动等于官方核验。无法核验时保留旧有效版本与明确状态，不悄悄标为最新已确认。

### 10.3 API 草案

| API | 功能 |
| --- | --- |
| GET /v1/manifest.json | schemaVersion、dataVersion、latestPublishedMonth、覆盖范围、各数据集版本与核验状态 |
| GET /v1/bulletins/YYYY-MM.json | 当月四张表、值、脚注、source／retrieval／verification 信息 |
| GET /v1/filing-charts/YYYY-MM.json | 亲属／职业及类别例外、A/B 指定、来源；未知明确标示 |
| GET /v1/history/{kind}/{category}/{country}.json | 按月份的 A/B 序列、缺失、类别有效区间 |
| POST /v1/contributions | 接收客户端取得的公开官方内容，返回候选 ID 与接收状态 |

GET 支持 ETag／If-None-Match。不可变版本可长缓存；manifest 建议短缓存（初始 15 分钟，可调），允许在网络失败时使用旧有效数据并显示年龄。上游检查时间与官方核验时间各自更新，未重新访问官网不能刷新“官方已核验”时间。

新旧数据版本切换在一个读取快照中完成，避免用户看到当月 A 表与另一版本 B 表混合。数据服务返回可解释的缺失状态，而非用空数组替代所有失败。

## 11. 客户端官网抓取与公开内容贡献

用户选择从官网核验，客户端访问对应公开页面。challenge 时展示实际官网 WebView；用户完成后尽量复用本机同站点会话。会话令牌不上传服务器，不假设其可跨设备、IP、客户端或长期复用。

客户端保存本次获取的公开内容以及来源／获取时间。需要读取另一域名的用表规则时单独处理，不把 travel.state.gov 验证当成 uscis.gov 验证。

| 允许上传 | 不随贡献上传 |
| --- | --- |
| 公开公告表格、必要正文或官方 PDF | USCIS 登录 cookie、CSRF、bearer token |
| 官方来源 URL、公告月份、页面标题 | 个人案件 JSON、姓名、收件号 |
| 取得时间、原始与规范化内容哈希 | 用户个人 PD 和其他设置 |
| parserVersion、schemaVersion | 浏览历史、账号邮箱、整份浏览器存储 |

按已知官方页面类型提取公开内容，排除隐藏登录字段、脚本和非必要个性化内容。后台重新解析，客户端解析 JSON 仅作对照。传输采用 HTTPS；上传重试使用内容幂等键并限制大小／频率，避免重复任务。

进入贡献队列后，状态至少有 received、parsed、duplicate、needsVerification、conflict、published、rejected。内容哈希用于完整性与去重，不证明官网真实性；多个相同来源设备也不能单凭数量将候选变成权威版本。

贡献失败不阻塞用户本地查看已取得内容。贡献属于功能说明中的公开数据共享，正式版设置提供“贡献公开排期更新”开关，初始产品建议开启，并在首次使用前清楚说明上传范围；不引入单独强制弹窗。该默认仍属可评审项。

## 12. Widget

Widget 不作为独立 Tab，添加和配置全部由系统小组件库与 Edit Widget 完成；App 内仅提供说明。实际大小由 WidgetKit family 与设备适配，不写死屏幕像素或格数。

| 模式 | Small | Medium | Large | Extra Large |
| --- | --- | --- | --- | --- |
| 距某案件 RD 天数 | 是 | 是 | 否 | 否 |
| RD+N 天倒计时 | 是 | 是 | 否 | 否 |
| 单案件最新状态 | 是 | 是 | 否 | 否 |
| 多案件状态 | 否 | 否 | 是 | iPad 等支持的平台 |

iPhone 主屏幕没有要求中的 4×6 family。若产品范围仅 iPhone，就交付前三种支持的系统尺寸；Extra Large 在 iPadOS 支持工作中交付，不能假装是 iPhone 第四种大小。

倒计时目标为某个案件的 RD 加用户指定 N 个日历天，默认 N=180。RD 当天 elapsed=0。目标日前显示还剩；目标当天显示已达目标日；之后显示已超过，避免负数。不得将 180 天标为保证获批或自动具备任何法定资格。

单案件显示表格、状态、可选姓名、USCIS 更新时间与最近同步时间。多案件可按账号筛选及稳定顺序显示，超过容量显示“另有 N 个”，不依赖 widget 内滚动。支持隐藏姓名；收件号跟随全局 Hide partial case number，默认完整显示。

日期变化通过可预测 timeline 更新。案件状态主要复用 App Group 中最小化的最新成功快照，App 成功同步后请求 reloadTimelines。WidgetKit 自主调度，不保证实时或固定分钟数；第一版不要求 widget 直接持有 USCIS 登录会话。

点击单案件／倒计时进入该案件，点击列表入口进入相应账号范围。账号被移除、案件不再可访问、会话过期时显示清楚的空态／旧状态提示，不访问其他账号的替代案件。

## 13. 数据模型草案

| 模型 | 关键字段 |
| --- | --- |
| AccountConnection | localID、displayName、sessionStoreID、status、lastSuccessAt、lastError |
| CaseRecord | accountID、receiptNumber、formType、officialStatus、rdDate、officialUpdatedAt、lastFetchedAt、rawSnapshotID |
| CaseEvent | caseID、eventID、eventCode、eventDateTime、createdAtTimestamp、rawFields |
| CaseSnapshot | accountID、caseID、fetchedAt、contentHash、schemaVersion、encryptedRawBody |
| PriorityProfile | kind、category、chargeability、priorityDate、hasFiled |
| BulletinCell | month、kind、chart、rawCategory、canonicalCategory、country、valueType、cutoffDate |
| FilingChartRule | month、kind、categoryOverrides、chart、status、source、verifiedAt |
| PublishedDataset | dataVersion、schemaVersion、upstreamCommit、sourceURLs、fetchedAt、verifiedAt、hashes |
| PublicContribution | contributionID、sourceURL、bulletinMonth、receivedAt、contentHash、parserVersion、status |
| WidgetConfiguration | family、mode、caseID／accountFilter、targetDays、hideName、sortOrder |

单独保存日期和时间戳类型。布尔字段使用 true、false、null／missing 四态，不在解码时用默认 false 丢失含义。所有主键按账号隔离；同一 receipt 跨账号出现时不擅自合并凭证边界。

后台只维护公开排期数据、贡献队列及发布信息；第一版不建立个人案件数据库。原始案件数据和凭证不进入产品分析事件。

## 14. 验收条件

| ID | 验收场景 | 预期 |
| --- | --- | --- |
| AC01 | 首次启动未登录 | 可连接账号；排期功能可独立使用 |
| AC02 | 连接两个账号 | 全部／单账号筛选正确；会话相互隔离 |
| AC03 | 账号 A 过期 | A 缓存可见，B 正常刷新，重连可恢复 A |
| AC04 | 用户取消登录 | 无已有数据丢失，不影响其他账号 |
| AC05 | 一个案件读取失败 | 其他案件成功更新，失败项保留旧数据与失败标识 |
| AC06 | 连续多次下拉 | 同一范围合并任务，不重复并发，无页面刷新按钮 |
| AC07 | 断网打开 | 已有缓存可查看，显示最后成功同步；首次使用可重试 |
| AC08 | 官方更新时间不变 | 刷新成功只更新同步时间，不伪造案件变化 |
| AC09 | updatedAt 变化但无事件 | 标为记录变化，不声称人工处理或审批推进 |
| AC10 | 未知事件代码 | 原样展示，解释未知，原始 JSON 保留 |
| AC11 | 切换时区与夏令时 | RD／PD 不变；事件转换准确，原值可查 |
| AC12 | PD 等于 cutoff | 不视为严格早于 |
| AC13 | C、U、缺失值 | 分别处理，图表不生成虚假日期 |
| AC14 | 新月公告提前发布 | 可预览，但本月递交判断仍按本月规则 |
| AC15 | B 满足但用表未知 | 不显示确定的可递交结论 |
| AC16 | 总览筛选改变 | 不改写个人 profile；历史入口继承浏览上下文 |
| AC17 | EB-5 历史类别变化 | 原始类别与有效期保留，不跨制度错误合并 |
| AC18 | CDN／官网获取失败 | 最后有效版本继续服务，来源和年龄明确 |
| AC19 | 用户提交伪造／冲突内容 | 不直接覆盖共享版本；进入核验／冲突流程 |
| AC20 | 相同内容多次回传 | 幂等、去重，不反复发布版本 |
| AC21 | 官方同月修订 | 能检测、生成新版本、保留历史与回滚能力 |
| AC22 | 原子切换数据版本 | A/B 与对应元数据来自一致快照 |
| AC23 | RD+180 边界 | 目标前／当天／之后文案正确，跨年和闰年正确 |
| AC24 | Widget 模式／尺寸 | 只允许支持组合，Extra Large 不宣称支持 iPhone |
| AC25 | Widget 超出容量 | 显示可读条目与剩余数量，点击进入完整列表 |
| AC26 | 移除账号 | 仅该账号会话／缓存／widget 引用清除 |
| AC27 | 大字体／读屏／深色 | 信息可访问、无关键遮挡、状态不只依赖颜色 |
| AC28 | 第一版通知权限 | 不请求通知权限，不出现通知 Tab 或通知承诺 |
| AC29 | 案件导出 | 仅由用户主动触发；原型文件明确虚构 |
| AC30 | 2015-10 之前 | 明确未收录，不补造历史数据 |
| AC31 | 主导航 | 四个 Tab，排期总览／历史独立，切换不丢失相应筛选 |
| AC32 | 首屏密度 | 390×844 与 375×667、标准字号、中英文下，个人排期关键信息和当前职业总览全部 10 行出现在 Tab 上方 |
| AC33 | 语言切换 | System／English／简体中文可选，重启保留；不支持语言回退英文 |
| AC34 | 首次引导 | 类别与出生地保存后同步到个人排期、总览和历史；设置修改同样同步 |
| AC35 | 案件卡片 | 上区仅类型＋收件号，下区申请人＋单行状态，无汇总和账号下拉 |
| AC36 | 阶段和 RFE | 不同阶段图形与颜色不同；RFE 优先使用黄色三角，不靠颜色单独传意 |
| AC37 | 详情首屏 | 类型标题、收件号副标题，状态和阶段合并；时间线首条事件可见 |
| AC38 | 未登录首页 | Sign in to USCIS 主按钮，底部排期入口可直接使用，无登录依赖 |
| AC39 | 账号筛选位置 | 仅 Settings 内切换全部／指定账号，不占案件首页空间 |
| AC40 | 下拉手势 | 仅列表顶部下拉触发；普通滚动不触发，失败保留旧内容 |
| AC41 | 默认收件号 | 首次访问及旧偏好迁移默认完整显示所有收件号 |
| AC42 | 收件号隐私选项 | Settings 可部分隐藏，重启保留；不改变原始数据或身份 |
| AC43 | 复制收件号 | 长按打开菜单，复制完整号码；滚动取消，点击详情亦可访问 |
| AC44 | 英文主导航 | 精确显示 My cases、Priority date、Visa Bulletin、History |
| AC45 | 事件标签 | 类型与代码分别高亮；Silent update 明确标识为快照差异，未知代码保留 |
| AC46 | Flags 标签 | 有语义颜色与文字，RFE 黄色；未提供不显示成已确认状态 |
| AC47 | 总览／历史筛选 | 第一行 A/B，第二行类别群组／月份／国家三个 dropdown，随后是表格或图表 |
| AC48 | 排期变化样式 | 正负天数蓝／红圆角方块，Unchanged 仍灰色纯文本；历史同步 |
| AC49 | On/off 控件 | 所有布尔偏好用共享 Switch，支持标签、键盘、读屏、disabled；原生用系统控件 |
| AC50 | 图标 | 所有图标使用统一语义 registry，本地 SVG 子集和许可证；未知键有回退 |
| AC51 | 详情对齐 | 首尾节点对齐分隔线内容边界；Notices 标题与日期左边缘相同 |
| AC52 | 变化内边距 | 所有屏幕高度下 badge 有垂直与水平 padding，Unchanged 不变 |
| AC53 | 右上角操作 | 页面／sheet 右上操作统一圆形玻璃，读屏名称和降级样式完整 |
| AC54 | 公开数据分发 | R2 自定义域名、JSON Cache Rule、ETag 与版本缓存；App 无服务器凭证 |
| AC55 | 项目维护 | mock／spec／setup／env 模板同仓，基础设施集中，Codebase Memory 优先定位后核对源代码 |

## 15. 实现前技术验证与评审

以下项目不阻止 UI／spec 评审，但必须在原生功能承诺落地前验证。

| ID | 待验证项 | 完成证据 |
| --- | --- | --- |
| T01 | WKWebView 能否完成当前 USCIS 登录、MFA 与网站验证 | 受控真机测试结果，含取消／过期路径 |
| T02 | 网页案件列表读取方法和覆盖范围 | 当前页面结构、可用接口、账号类型限制与失败样本 |
| T03 | case API 所需上下文 | cookie／CSRF／请求头；原生请求与同源 WebView 路径测试 |
| T04 | 多账号存储隔离 | 切换、重启、过期和删除不串账号 |
| T05 | 真实 JSON 模型覆盖 | 脱敏的 I-485／I-765／I-131／其他表格、未知字段与异常样本 |
| T06 | 字典解释可信度 | 原始状态优先级及事件代码映射逐项 review，标明不确定性 |
| T07 | 上游类别与来源质量 | 当前 EB-5 特殊 raw code、历史有效期与官方表格核对 |
| T08 | USCIS 当月用表采集 | 独立获取、亲属／职业及类别例外、缺失降级测试 |
| T09 | iOS WidgetKit 与 iPad 范围 | 支持 family、App Group、深链、移除账号与更新时间测试 |
| T10 | 官方访问与分发条件 | 在发布前核对当前官方条款、接口政策和商店要求，不先假定私有接口获官方支持 |

本稿已完成一轮内部一致性 review，记录如下：

| 发现 | 处理 |
| --- | --- |
| 总览表格被导航和空白挤到首屏之外 | 四个 Tab，历史独立；首屏先呈现表格 |
| 不做通知但截图有通知入口 | 原型和第一版规格去除通知功能 |
| iPhone 第四种 4×6 widget 不受支持 | 按系统 family，Extra Large 独立标为 iPad |
| 上游有最新 A/B 但用表文件滞后 | 两套数据独立维护，原型显示待确认 |
| 缓存更新时间易误认为 USCIS 动作 | 两类时间分开展示 |
| 客户端来源不具备服务器可验证真实性 | 候选队列，独立核验后发布 |
| 上游只抓缺失月份可能漏修订 | 增加近期月份重复核验 |
| 日期时区转换可能使 RD 提前一天 | 日期型字段不转换，时间戳单独转换 |

用户 review 重点：信息密度、案件详情顺序、个人排期状态措辞、总览／历史筛选、widget 展示及建议默认项。用户后续已授权原生实现；当前规格仍是 review draft，不能将目标功能视为已完成。后续每次需求修改，原型、规格与验收条件同版本更新。

## 16. 版本与后续工作

| 版本 | 变更 |
| --- | --- |
| 0.4.0 | 系统开关、Font Awesome 图标、进度／通知对齐、badge 内边距、圆形玻璃操作；源码模块化、R2/CDN 方案、setup 与环境模板；55 条验收 |
| 0.3.0 | 完整收件号默认与隐藏偏好、长按复制、精确 Tab 名称、表格类型详情标题、事件／flags 标签、统一两行排期筛选、变化天数高亮、48 条验收 |
| 0.2.0 | 紧凑首屏、四个 Tab、中英文切换、首次资料引导、简化案件卡片、阶段／RFE 图标、合并详情状态和进度、40 条验收 |
| 0.1.0 | 首版交互原型、需求决策、技术边界、数据服务、widget、验收与待验证清单 |

后续范围：2015-10 之前回填、Android 原生版本、更完整 iPad 布局、多个人 PD profile、跨设备同步、通知功能。未确定的后续功能不作为第一版验收要求。

维护方式：源文件、原型和 spec 同一版本；CHANGELOG 记录用户需求变化。每次修改先更新相关需求 ID，再更新受影响页面、状态与验收案例。Spec 状态只有在用户明确 review 通过后变为 approved。

## 17. 参考与数据来源

- 案件详情参考：https://github.com/uscis-tracker/uscis-tracker.github.io
- 选定排期上游：https://github.com/armanckeser/visa-bulletin-data
- 国务院 Visa Bulletin：https://travel.state.gov/content/travel/en/legal/visa-law0/visa-bulletin.html
- USCIS 用表规则：https://www.uscis.gov/visabulletininfo
- Apple Materials：https://developer.apple.com/design/human-interface-guidelines/materials
- Apple Widgets：https://developer.apple.com/design/human-interface-guidelines/widgets
- WidgetKit 更新：https://developer.apple.com/documentation/widgetkit/keeping-a-widget-up-to-date
- WKWebsiteDataStore：https://developer.apple.com/documentation/webkit/wkwebsitedatastore
- Android Material 3：https://developer.android.com/reference/kotlin/androidx/compose/material3/package-summary

上游代码声明 MIT，数据声明 CC0；集成时保留适用许可证文本。未来若引用其他数据源，按其许可和署名要求单独处理。


## 17. 项目结构与实现约束

项目目标路径为 /Users/thristram/Developer/uscis-status-checker。design/mock 保存可编辑原型，design/spec 保存规格，dist 是构建产物。apps/ios 已包含初始 SwiftUI 工程、设备会话和数据模型；apps/android 仍为实现边界说明。具体完成状态见 docs/IOS-IMPLEMENTATION.md，不能将目标规格中的功能等同于已完成。docs/ARCHITECTURE.md 规定模块边界，docs/SETUP.md 记录构建，docs/R2-SETUP.md 记录新建 bucket／自定义域名／缓存规则，.env.example 仅包含样例配置。

iOS 按 App composition → Features → Domain → Data adapters 分层；Features 通过 repository/use-case 使用数据，不直接创建 URLSession／WKWebView。HTTPClient 统一公共请求、错误、取消、超时和条件缓存；OfficialSessionCoordinator 统一每账号 WebView 数据存储、登录／challenge／过期。公开 BulletinClient 永不携带 USCIS 会话；CaseRepository 仅访问设备隔离会话。Storage、日期计算、状态映射、图标与控件分别集中管理。Android 对应实现相同接口契约与原生适配器，不强求共享 UI runtime。

R2 对象以不可变 release SHA 分版本，先上传各月／历史分片，再原子更新短缓存 manifest。App 先检查小 manifest，版本未变时复用本地数据，只加载所选月份／国家／类别历史；支持 ETag 304、后台退避与最后有效数据，不每次下载全历史。不缓存或上传个人案件数据；公开域名只连接已核验的 public bucket。

后续工作必须先查 Codebase Memory 状态和相关符号／依赖，再读取必要源文件确认。索引存在 excluded／partial／stale 范围时显式回退到精确文本搜索；索引成功不代表不存在遗漏。UI／mock／spec／验收条目保持同版本。


实现补充：USCIS 请求统一由 OfficialSessionCoordinator 管理。iOS WebKit 使用真实设备默认 WebKit 标识，并集中追加 Safari-compatible application User-Agent token（Version 基于运行系统）。同源 API fetch 沿用同一个 WebView 的 UA、cookie 与验证上下文，不在 JavaScript 中设置浏览器禁止修改的 User-Agent header；真实接口、分页和防护兼容性仍需设备测试。


## 21. 原生 UI 对齐与 R2 联调补充（2026-12-02）

本次没有更换已批准的视觉方向；原生界面必须继续对齐仓库内 v0.4 mock，不能以早期无卡片截图作为基准。使用 grouped 背景、对比清晰的圆角卡片、紧凑标题、单层圆形 glass action；A/B 和三个单行 dropdown 的顺序不变。表格以默认文字尺寸在典型 iPhone 首屏显示当月十个职业类别；辅助大字体允许滚动。历史图截止日期向上递增，轴包含年份，C/U/缺失不连接日期曲线。点击排期类别保留用表、国家和月份进入历史。

现有 R2 bucket 为 `uscis-status-checker`，开发公开 URL 已接入原生 `BulletinConfiguration`。`GET /v1/manifest.json` 包含 schemaVersion、release、snapshot、latest、uscisCharts 和月份分片 key/SHA-256/bytes。初始数据源和生成契约见 `docs/UI-REPAIR-AND-CLOUD.md`。清单五分钟自动检查节流，下拉可主动检查；月份内容未变复用本地数据，发生变化才下载并在整批校验成功后提交。公开数据校验不等于 USCIS 已确认递交用表。API 错误和缺失规则不被显示成成功状态。

`r2.dev` 仅用于联调；生产需自定义域名和 JSON Cache Rule。初始发布脚本已实现，但未由本次修改执行云端上传；每日上游任务和用户贡献独立核验服务尚未部署。账号、cookie、验证码、receipt number、个人 case JSON 不进入公开分片。最新验证和未完成项以 `docs/IOS-IMPLEMENTATION.md` 为准。


## 22. 原生仅真实网络数据与登录确认补充

Debug / Release 原生构建均不打包排期快照或示例案件；web mock 和测试 fixture 仅在各自目录。排期数据优先 R2；R2 不可用时直接读取已选定 GitHub 上游，并明确显示实际来源。三个排期页面共用结果；无有效下载缓存且网络失败时为空状态，禁止用示例兜底。官网抓取、每日 R2 发布和用户贡献服务仍待实现，不能以来源链接冒充已抓取。

USCIS 登录前仅创建内存草稿，成功读取官网案件后才持久化账号。未登录／401 自动打开相应账号的官网登录页，403／非 JSON 验证页面进入同一账号的交互式 WebView；通用网络错误不等同于登录失效。旧版无来源标记的账号、案件和排期缓存不进入新的官方数据存储，既有安装需重新连接真实账号。关闭未完成的新账号登录不留下已绑定占位；其他账号案件与会话隔离。具体缓存版本、验证和发布步骤见 docs/LIVE-DATA-AND-LOGIN.md。


## 23. 案件 UI／解释器与自动登录转接

原生 My cases 必须使用独立紧凑卡片，而不是将全部案件放入一张 List 卡片；每张卡片保持阶段色图标、表格／收件号两行和申请人／单行状态下区。详情保持表格类型标题、可复制收件号副标题、合并阶段与状态、紧随其后的时间线、资料／彩色状态标签／通知和原始 JSON。置顶保存在设备受保护缓存，刷新不丢失。

事件解释以 uscis-tracker/uscis-tracker.github.io 的 js/main.js 字典为来源，共 64 项加 SA；不能依赖 API 中并不存在的 statusTitle。优先展示明确采集的同收件号官网状态；否则展示有来源的代码解读。事件按 createdAtTimestamp 优先排序，保留 eventDateTime 原值和重复代码的独立事件。受理日期固定 UTC；H008 等批准事件不能被 closed 延迟值掩盖，NOID 不当作最终拒绝，缺失字段不当作 false。观察到的 silent update 必须来自前后快照对比，不能证明人工审理；不从缺少面试事件推断豁免或预测批准时间。参考项目 MIT 许可与源码哈希记录在仓库和 App 来源页。

官网登录／MFA／challenge 由用户完成后，App 自动跟随观察到的官方 SSO/My USCIS 路径，在同一账号 WebView 会话内进入案件列表并获取 JSON，成功后自动关闭登录页。无需用户手动跳站或点击 Sync cases；Retry sync 仅用于失败恢复。不得读取密码／OTP 输入值，不得混用不同账号 cookies；取消的草稿不能因延迟网络返回被保存。详见 docs/CASE-PARSING-AND-UI.md。

## 13. 字号、留白与原生导航修订（2026-12-02）

- 原生正文使用系统 Body（默认 17pt），次要内容 Subheadline（15pt），元数据与 badge 最小 Footnote（13pt），标题使用 Large Title／Headline。全部跟随 Dynamic Type；不把 mock 的小字直接换算成原生 pt。
- 页面左右 20pt，卡片内边距 18pt，卡片间距 16–20pt；表格常规行高至少 64pt。小屏允许纵向滚动，取消压缩所有类别进首屏的要求。状态描述可换行。
- 四个主页面及案件详情使用系统 NavigationStack 与大标题。内容上滑时由 UINavigationBar 将标题收为顶部居中标题，下拉恢复。Settings／Profile 使用相同系统 Form 与标题机制；登录保留紧凑的原生栏，将空间留给官网。
- 返回使用原生箭头、原生交互式返回与 VoiceOver 语义，通过 backButtonDisplayMode minimal 隐藏旁边文字，不用自绘返回按钮替代。
- 根页面正文区域横划切换四个主 Tab，边界不循环；底部系统 Tab bar 不挂载自定义横划识别器。进入案件详情后优先系统右划返回。回到案件列表后，从右侧 32pt 边缘左划可重新进入刚返回的案件。历史图表区域保留横向选点，避免触发切页。
- 网页 mock 同步较大的字号、留白、箭头返回和收起标题预览；这是浏览器近似行为，不代表系统导航手势已经完成真机验证。

本轮验证结果与环境限制见 docs/UI-TYPOGRAPHY-NAVIGATION.md。

筛选栏按三个菜单的自然文字宽度先保留空间，再分配剩余宽度；常规字号保持三个按钮同排同高，禁止 Employment 在单词中间断行。大字体或可用宽度不足时使用纵向菜单布局。

切页性能约束（2026-12-03）：案件展示快照只解析／排序一次事件，正文标签复用结果；日期解析不在渲染中重复创建 ICU 格式器。历史月记录按可见范围惰性布局。图表位置偏好只更新手势适配器，不使四个导航栈一起刷新。检查版默认关闭定时巡览。


## 14. 列表、状态节点和排期图修订（2026-12-03）

- 英文页面／表格／分区标题使用 Title Case，of、the、and 等非首尾小词保持小写，USCIS/JSON/PD/RD 等缩写不变。分区标题使用原生 Title 3 粗体／mock 21px；中文保留原文。
- My Cases 副标题为 Case Number (Name)，下一行左侧状态、右侧灰色 RD，日期按 App 语言显示；左上圆形原生排序菜单提供 RD 新旧、Filed→Checks→Interview→Review→Decision 正反序，未知日期最后，置顶优先且相同值顺序稳定。
- 详情号码贴近原生大标题，17pt 等宽；旁边复制图标直接复制完整号码。阶段轨道五个节点，已完成实心绿、当前空心蓝、待处理灰；批准终点实心绿、拒绝红、attention/RFE 黄且当前节点为警示三角。mock 场景 Evidence request · Attention 直接打开补件详情。
- 第一张状态卡底部以分割线划出 Case Status 行，字号与 Timeline 相同；右箭头展开后朝下。正文左边界一致，USCIS Official Status 与 Explanation 分开，原生缺失字段省略。深色白字，浅色采用系统主文字色保持对比。
- 时间线代码在标题左侧，等宽 Caption；类型标签与代码框使用低透明填充、较明显描边，时间 Caption、说明 Footnote。移除每条事件的 Original Record & Interpretation。申请／flags 的值常规字号尽量单行并有限缩小，辅助字体允许换行。
- Notices 顶行圆角色块图标、标题、时间，分隔线下显示可用预约时间、Letter ID；不再展开原始记录。View JSON / Export JSON 两个等宽按钮填满可用正文宽度。
- Visa Bulletin 三列居中，表头和日期提高字号，留白和圆角参考本轮图3；Current 与前进／后退天数使用圆角胶囊；无变化保持灰色文字。
- History 筛选仅类型与国家，图表范围独立；类别左侧，日期值及变化在右侧 meta 中，值比原来小。选点显示横竖虚线及焦点；C/U/missing 不虚构纵坐标。Show My Priority Date 为独立卡片表项，有 padding 与分割线。
- Monthly Record 右侧选年份，月记录独立于图表范围，每年最多12个月，最新在前。左侧副标题 Published 显示源提供的官方发布日期。当前源快照无此字段时明确“未提供”，不使用快照日期、月份第一天或抓取时间代替。可选 publicationDates 元数据支持向后兼容。


### 14.1 详情对齐与字体收敛（2026-12-03，替代上文混色节点规则）

- 进度已走过的线、已完成实心节点和当前空心节点，仅使用最新状态的同一种色：进行中蓝／完成绿／拒绝红／attention-RFE 黄。未来阶段轨道与节点保持灰；当前 attention 节点为警示三角。非当前阶段标签为次要文字色。
- 统一列表字体层级：TableType.title = Headline Semibold（17pt），subtitle/content = Subheadline（15pt）次要色，tag/date = Footnote（13pt），代码采用同字号等宽字体。语义状态色保持一致，不能把日期或一般正文染成状态色。英文标题大小写规则继续生效。
- Case Status 行与 My Cases 表项主标题使用同一个 title token，不再使用分区的 Title3；44pt 最小点击区域，不叠加额外上下 padding。展开正文复用15pt内容样式。
- 详情所有卡片统一18pt内边距。时间线每行左侧细线／蓝色空心节点，内容左边界贯通标题、类型标签、说明；代码靠右，日期靠右与类型标签同一行，行间以横线分隔。继续隐藏逐条 Original Record & Interpretation。
- 状态卡标题为17pt主文字色、副标题15pt次要色，不再右置重复事件码。底部受理／天数／更新为13pt灰色单排，空间或辅助字号不足时自适应重排。


### 14.2 Detail row spacing and chart inspection stability

- Detail card containers add horizontal insets only. Each row owns equal vertical spacing, including first/last rows; application/flag rows have a 54pt minimum height. Status header and notice contents retain their own row insets.
- Case Status has a 44pt target and no extra card-bottom inset. The receipt aligns with the native large-title leading edge, sits closer to it, and uses a secondary-colored overlapping-square copy icon.
- Timeline rails connect across row boundaries from first to last marker. Separators start at the event title, beyond the marker gutter. Stage labels center on the same coordinates as their nodes.
- Detail information labels use 15pt semibold; JSON actions use 15pt semibold and 44pt minimum height. Bulletin table labels/dates use 15pt, headers 15pt, and comparison text 12pt.
- History chart movement labels omit arrows. Unchanged has a gray capsule, and all chart comparison states share the same font, vertical padding and minimum 28pt height. Changing the inspected month must not shift the plot vertically. Other bulletin comparison styles remain independent.

## 15. Settings, Priority Date and system widgets revision

This revision supersedes earlier filed-state controls, timezone menus and in-app widget editors.

- One timezone preference lives in Settings. Displayed timestamps use a 24-hour clock and omit timezone suffixes. Date-only RD/PD values remain calendar dates. Group travel authorization is not displayed.
- Priority Profile fields are embedded in Settings, with section headings aligned to the card edge. Profile links open that section directly. Welcome/Settings/Priority Date have no I-485 Filed field. Missing or invalid PD shows a setup splash in Priority Date.
- Cases sorting exposes Receive Date, Last Update and Status. Selecting the current field reverses its arrow/order; changing to a date field starts newest first. Pinned records stay first and unknown timestamps stay last.
- Detail title and receipt move slightly right with more separation. Copy shows an adjacent temporary Copied message. The status-card date metadata is a readable sentence at 13pt with dates/counts emphasized. Notice title/date align vertically on the leading side, and each metadata field has its own line.
- Bulletin table fields use 13pt labels/dates, at most two lines, then tail truncation. Comparison labels remain 12pt.
- Priority Date contains profile, date-condition status, Latest Bulletin and Current Bulletin cards, followed by full-width Refresh Dates and View History actions. Latest may refer to an upcoming bulletin; current always means the actual calendar month. Current table rows include category/country, a verified Table B open/closed tag, A/B cutoff dates and movement capsules. Missing filing rules remain explicitly unconfirmed.
- Status colors: neither date current is yellow; B current and accepted is blue; B current but not accepted is blue with an explanation about already-filed applications; A current is green. Date eligibility still uses strict earlier-than comparisons and does not promise approval. The user's repeated not-current wording for the fourth case is treated as a typo for both current.
- Latest Bulletin uses a full month name and explicit publication metadata only. Unknown publication dates are never inferred from download dates, last-modified metadata or the first of a month.
- Refresh Dates reads the official DOS index, follows observed allowlisted monthly links, parses all four tables and verifies USCIS filing instructions separately. Updates are transactional. Website verification uses a separate public-only WebView, shows only when needed, continues navigation afterward and dismisses automatically. Cancel/failure preserves cached dates. No private case credentials reach this public reader.

### Official-page verification and publication metadata clarification

- Missing upstream metadata never deletes a known cached monthly filing rule. Both official and cloud refreshes merge into the latest in-memory snapshot at commit time, per month and visa family, then atomically persist the merged result. Relaunch plus a sparse GitHub refresh must preserve Table B availability. Explicit replacement values remain applicable.
- Historical filing rules can differ by category and country within one month. The public contract optionally carries `uscisChartExceptions[month][kind][category][country]`, which takes precedence over the monthly default. Priority status/tag calculations use that effective rule.
- The one-time history import preserves source URLs, source hashes, declared USCIS page publication dates, DOS document dates and dated bulletin announcements separately. An unverified DOS first-publication date remains null. Source evidence is published alongside cutoff shards; no recurring job is introduced by the one-time import.

- USCIS account login must remain on `myaccount.uscis.gov/auth` until the user completes MFA. Auth route variants and visible password/OTP fields override signed-in markers and portal links. Probe results alone cannot trigger a handoff: the actual SSO click/dashboard fallback checks the live authentication state again. Only after the site leaves MFA can automatic myUSCIS navigation and case synchronization resume. The app never reads or submits the MFA code.
- Login starts at `https://myaccount.uscis.gov/sign-in`; the post-authentication destination is `https://my.uscis.gov/account/applicant`. Preserve observed SSO handlers; if their completed handoff lands on the unblocked `my.uscis.gov/` root, enter applicant explicitly. Applicant self-links must not cause refresh loops. Native navigation/sync rejects probes whose origin/path no longer matches the live nonloading WebView.
- Case sync requests `/api/cases/{receipt}` and `/api/case_status/{receipt}` as one concurrent pair in the same account session. A known expired/challenged session blocks later receipt requests and subsequent automatic refreshes until a new login succeeds; persist this state across relaunch and preserve cached cases. Stop failed login-sync automation instead of recursively repeating API calls. Offer Sign In Again for recovery.
- A persisted expired session opens the official sign-in page on app launch, foreground activation or manual refresh without first calling the case APIs again. Do not show Sync needs attention for this authentication condition. An already open sign-in/MFA flow is preserved across activation and refresh; no duplicate login or API read is started. Other expired accounts are queued for sign-in.
- Jurisdiction appears immediately below Application Information and above Case Flags & Status. Settings applies its own live language preference to the sheet's locale environment. The root locale wraps all presentations, so sheet titles/sections/controls update without dismissing Settings, restarting the app, or recreating active authentication flows.
- Keep the raw `case_status` response separate. Show its official title and plain-text `statusText` above Explanation, and display `jurisdiction`/`jurisdictionDescription` in a separate Jurisdiction box with capture time. Missing fields are unavailable; transient optional-endpoint failure retains the previous snapshot/time without inventing an office.

- A failed public HTTP read presents a full-size native WebView before browser navigation begins. Keep WebKit's default user agent, JavaScript and isolated public-session cookies across sequential bulletin pages. Never start a challenge in a hidden 1×1 viewport. Allow HTTPS challenge subframes plus `about:blank`/`about:srcdoc`; top-level navigation stays on the official DOS/USCIS hosts.
- Inspect the committed DOM even while subresources load. A Cloudflare block is a terminal error, separate from an interactive challenge. Navigation failures, cancelled refreshes and timeouts preserve saved dates. The mock offers explicitly simulated success and block outcomes; it does not access the live website.
- The approved GitHub row schema has no monthly release timestamp. Only explicit source publication metadata may populate `publicationDates`; the R2 exporter, manifest and native reader preserve it when available. `CA/VO` document dates, HTTP modification dates, Git commits and dataset check times are separate concepts and must not be presented as a confirmed first public release time.

### Priority cards and shared public cache (December 3 follow-up)

- Priority Date, Visa Bulletin and History consume the same AppStore snapshot. Ordinary loads prefer R2, fall back to the approved GitHub source on failure, and preserve the last valid on-device cache. Explicit Refresh Dates reads official pages and merges into that same cache.
- A persisted successful check suppresses automatic requests for five minutes, including across relaunch. Manual refresh bypasses the throttle. Unchanged monthly hashes and the historical metadata hash reuse cached data; subsequent checks normally read only the manifest. Legacy caches without historical metadata upgrade on the next load.
- Priority profile card: person icon plus My Priority Date Classification in subtitle style, classification/country in item-title style, then Priority Date with the date emphasized.
- Latest Bulletin labels the selected USCIS monthly filing-chart page date as USCIS Published. Elapsed days mean today's calendar date in the selected display timezone minus that date. Keep its source URL in metadata; do not label it as the DOS first-release date. Missing dates remain unavailable.
- Latest and Current share a card layout: icon/subtitle, full bulletin month title with trailing green/gray Table B tag, USCIS publication row, divider, and Table A/B cutoff rows with movement capsules. Latest cutoff/date capsules are smaller than Current. Current is omitted when the calendar month equals Latest, and never shows elapsed days.
- History Monthly Record uses the same `uscis.publishedOn` source as Priority and labels it USCIS Published. It does not read the separate DOS `publicationDates` field for this label. Calendar dates use the selected language's numeric format. A genuinely missing USCIS date remains Not provided.
- Priority's filing-rule badge is pinned to the top trailing row beside the card label, independently of the bulletin month/title and publication wrapping. Its localized Text observes the SwiftUI locale environment so changing Settings language updates it immediately.
- The initial December 3, 2026 (Pacific) R2 check returned 404. The subsequent one-time history import is now uploaded and publicly verified: 135 monthly cutoffs/rules, category/country exceptions, date provenance and downloadable JSON. No daily scheduler was installed. See `docs/BULLETIN-HISTORY-IMPORT.md` for current evidence.
- USCIS login WebView has one close button and no manual Sync toolbar action. Existing successful automatic account sync dismisses the sheet.
- Widgets are implemented as a real embedded WidgetKit extension. All setup/add/edit actions belong to the system Home/Lock Screen widget gallery, with case/account/mode/N-day/name options via App Intents. Small, Medium, Large, iPad Extra Large and accessory families are declared. Form/application names are excluded from widget display and the shared snapshot contract; form identifiers remain. App Groups contain sanitized display fields only, never cookies or raw payloads. The app reloads widget timelines after case sync or account removal. Countdown/elapsed timelines advance at the chosen timezone's midnight. Widget links open existing case records without authenticating or submitting data.

### Widget layout revision — December 4

- Size restrictions are enforced in the system edit UI: 2×2 offers filing days/countdown; 2×4 adds Case Status; 4×4 offers status with official description or All Cases; 4×6 offers All Cases only. The portrait extra-large family requires iOS 27. Existing iPad extra-large and accessory support remains compatible.
- Calendar tiles follow the supplied reference: full-width orange heading, centered large number on subtle white graph paper, calendar date along the bottom. Both small and medium use this composition.
- Case Status reuses the native first detail card, with form/receipt replacing the stage heading and no Case Status disclosure. The larger variant includes the complete official description below its divider. Shared components, stage colors and attention symbols match the application.
- All Cases reuses the My Cases item without RD; status spans the available width. Limit to three rows in 4×4 or four in 4×6, each wrapped in a tinted rounded card, with a distinct divided See All link at the bottom. The list follows case ordering and pins; row links open detail, while See All opens the account list.
- Widgets use sanitized saved display fields only. No new authentication or API polling is introduced. See docs/WIDGETS-2026-12-04.md for the configuration and validation boundaries.


### Widget typography follow-up — December 4

- The system Display option reads Case Status for both medium and large families; large retains the official-description section.
- Case Status and All Cases share larger widget-only typography: 18pt titles, 15pt subtitle/content, 40pt icon tiles. The progress track, nodes and labels scale proportionally. Status content aligns to the top with retained outer padding. A compact 17/14pt candidate handles shorter canvases without changing native app typography.
- All Cases removes the row/footer chevrons and uses primary-colored status text. Every item has its own tinted rounded rectangle. Receipt labels have no context-menu interaction in WidgetKit; the native app still supports copying. Multi-line statuses reserve their required height before fitting.
- Preserve user-added AppIcon resources and project configuration during this work.


### Case Status reference styling — December 4

- Apply the supplied financial-card hierarchy to medium and large Case Status widgets: circular tinted 52–56pt icon; small gray receipt caption; bold 26–28pt form heading and a rounded elapsed-day capsule; official status subtitle. Keep 24pt horizontal and 18pt vertical padding.
- Retain all five phases and labels. Use an 8pt rounded track, small filled stage dots, and a prominent hollow ring for the current phase. Track tint still reflects ongoing/completed/denied/attention states. Attention uses a warning triangle and approved completion fills the last dot.
- Place Filed and Updated facts at opposite bottom edges, with dates emphasized and localized. The large widget continues with the full official description below a divider; use height-fitting variants for long records.
- This supersedes the earlier widget header/date-sentence typography. Native case-detail cards and All Cases retain their current presentation. AppIcon resources and project configuration remain intact.


### Reuse the approved Case Status card — December 4 follow-up

- Preserve the user's latest Case Status widget spacing and outer insets exactly, including 20/24pt before date facts and 12/16pt before an optional description divider. Extract reuse through a default-on date-region flag; do not retune the original widget.
- All Cases rows reuse this approved header and elapsed-day capsule. Hide both the five-node progress track and Filed/Updated date facts; remove row tint. Keep three/four visible rows, dividers, typography and account filtering. See All has 12pt vertical padding. Applicant names are absent in this exact card style, so All Cases no longer exposes an ineffective name option.
- Native My Cases rows use the same presentation, including date facts. Case Detail removes the separate title/subtitle and uses the identical presentation above its Case Status disclosure. Remove USCIS Official Status from the disclosure and omit the Official Description heading; keep official description text followed by Explanation when provided. Receipt copying remains available in native menus/application information.
- The preceding separate native/table and tinted All Cases specifications are superseded for these three surfaces only. Preserve all AppIcon resources and project references.

### Calendar captions and Detail-only copying — December 4 follow-up

- Small and medium calendar headers both use `FORM · Days Since Filing` or `FORM · Days to Target`. Hide the legacy applicant-name option. Footer dates use localized textual months: `Since Jan 1, 2000` for filing days and `Target: May 8, 2027` for countdowns. The target still equals received date plus configured days; date math and past-target behavior are unchanged.
- Only Case Detail adds a secondary-colored overlapping-square copy icon to the right of the receipt caption. Copy the full case number and show a temporary Copied popup. My Cases and WidgetKit headers do not gain this control.
- Add 12pt bottom padding to the collapsed Case Status disclosure, preserving expanded spacing. Standalone Case Status widgets retain the user's exact spacing, track and date facts.

### History monthly filing-rule indicator

- A 6pt green dot follows each Monthly Record month title only when the effective USCIS filing rule for that month and selected visa family, category and country is Dates for Filing (Table B). Respect category/country exceptions; missing or closed rules have no dot. This is independent of the selected chart A/B and does not indicate priority-date eligibility.
- Keep the existing month-title font and line height. Beneath the record list, show a green-dot legend labeled Table B Open (表 B 开放). Publication metadata, row padding and cutoff/movement values remain unchanged.

### Persistent USCIS browser recovery

- Reuse the saved account UUID as the persistent WebKit profile identifier; preserve cookies and website data across browser recreation and authentication failures. Delete a confirmed profile only on explicit account removal, and keep accounts isolated.
- Recreated browsers enter the protected applicant route and attempt bounded official SSO recovery before requesting credentials. Existing password/MFA pages and in-flight navigation survive reopening the sheet. Never bypass a pending MFA page or change the user’s USCIS trust/keep-signed-in choices.
- Only confirmed authentication expiry persists the API suspension flag. Generic 403, maintenance/non-JSON responses and loading timeouts preserve browser state and cached cases without automatically prompting for sign-in. Identified website challenges remain interactive; rejected batches stop their remaining API calls.
- The mock sign-in sheet explains saved-profile reuse but remains a simulation. Actual cookie/trusted-device persistence and service-driven MFA require a real-device integration check.

### Official refresh lifetime and shared local bulletin updates

- The official-refresh operation belongs to AppStore, independent of SwiftUI refreshable/view cancellation when its verification sheet appears. Only explicit Close cancels it; programmatic completion dismissal must not invoke cancellation. No new month is a successful refresh, not cancellation.
- All three date tabs read one persisted snapshot. Directly verified official months carry local-only provenance and remain authoritative over lagging R2/GitHub tables/rules/date metadata across relaunch. New cloud months still merge in. Visa Bulletin and History can display locally discovered future bulletins before R2 publishes them.
- `.github/workflows/sync-bulletins.yml` defines a six-hour/manual public-data sync with no-change suppression and manifest-last publication. Existing official date evidence is retained; unknown new-month publication dates remain unknown. Activation requires pushing the workflow/dependencies to a GitHub default branch and setting bucket-scoped R2 S3 secrets. See docs/GITHUB-ACTIONS-R2-SYNC.md; local code is not proof of an enabled remote job.
