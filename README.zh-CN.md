<p align="center">
  <img src="assets/branding/app_icon_1024.png" alt="鎏金账本图标" width="120">
</p>

<h1 align="center">鎏金账本 · Aurum Ledger</h1>

<p align="center"><a href="README.md">English</a> | <b>简体中文</b></p>

<p align="center">
  离线优先的 Android 个人记账应用，基于 Flutter 开发。<br>
  金额精确计算，本地数据加密，支持简体中文与英文。
</p>

<p align="center">
  <img alt="版本" src="https://img.shields.io/badge/version-0.6.6-D4A853">
  <img alt="平台" src="https://img.shields.io/badge/Android-12%2B-3DDC84">
  <img alt="Flutter" src="https://img.shields.io/badge/Flutter-3.47-02569B">
  <img alt="许可证" src="https://img.shields.io/badge/license-MIT-lightgrey">
</p>

---

## 简介

鎏金账本在设备本地记录日常收入、支出和转账，不需要注册账号，也不依赖云服务。所有数据都保存在经 SQLCipher 加密的数据库中。唯一的网络请求是可选的汇率查询，请求中只包含货币对和日期。

项目有两个重点：一是准确，所有金额都以最小货币单位的整数存储和计算，从不使用二进制浮点数；二是记账快，大多数账目在计算器键盘上点几下就能记完。

## 功能

### 记账
- 用计算器键盘（`+ − × ÷`）和分类网格记录支出、收入和转账。
- 支持二级分类，内置 158 个分类图标，分为 11 组。
- 账户间转账，可填写手续费，以及到账时的其他币种金额。
- 备注联想：输入备注时列出相似的历史记录，点一下即可复用分类、账户和金额。
- 账目可以编辑、复制和删除，修改会保留审计记录。

### 多币种
- 每个账本有一个主货币，并可添加任意多个其他货币，创建后都可以调整。
- 账户也可以持有多种货币（类似 Wise、Revolut 账户）：每种货币单独计算余额，用账户持有的货币记账时直接记入、不做换算，账户总额按主货币约算显示。账户的币种之后可以调整，已有账目保持原币种。
- 用账户没有的货币输入的金额，按当天汇率换算。汇率来自欧洲央行参考汇率（经 Frankfurter 提供），另有备用数据源。换算采用精确的整数运算，并使用银行家舍入。
- 离线时使用最近一次的汇率，并标记该笔账目；联网后会自动按当天汇率重新计算。也可以手动输入汇率。
- 所有合计都以主货币显示。首页可以选择按币种分别显示收支。

### 概览与分析
- 首页：本月收支概览、每日支出柱状图和最近账目。
- 日历热力图，可查看每天的明细。
- 统计：
  - 支出或收入，可按周、月、年或任意自定义区间查看；
  - 分类环形图和排行，可点进查看具体账目；
  - 趋势图。
- 资产：按类型（现金、银行卡、电子钱包、信用卡、贷款）管理账户，支持对账，并显示净资产。

### 数据
- 任意日期区间导出为 CSV 或 Excel。
- 从 CSV 或 Excel 导入：
  - 自动识别列（支持中英文表头）；
  - 写入前逐行预览；
  - 重复检测，可一键撤销导入。
- 完整的 JSON 备份与恢复。

### 使用体验
- 简体中文与英文界面；跟随系统、浅色、深色和纯黑主题。
- 隐藏金额模式，适合在公共场合使用。

## 下载

每个 [GitHub Release](../../releases) 都附有签名的 APK，需要 Android 12（API 31）或更高版本。

> [!NOTE]
> 鎏金账本目前仍是 1.0 之前的版本。升级前请先自行备份（我的 → 导入与导出 → 完整备份）。

## 从源码构建

### 环境要求
- Flutter 3.47.7 和 Dart 3.13.5。
- JDK 17，以及与 Flutter 3.47 兼容的 Android SDK。
- 真机测试需要 Android 12 及以上的设备或模拟器。

`scripts/setup_android_toolchain.ps1` 会把工具链安装到项目内的 `.tooling/` 目录。在 Windows 上建议使用项目自带的脚本，它们也能处理路径中含空格的情况。

### 常用命令

| 用途 | Windows | Unix |
|---|---|---|
| 格式化、静态检查和测试 | `.\scripts\check.ps1` | `scripts/check.sh` |
| 调试版 APK | `.\scripts\build_apk.ps1 -Mode debug` | `scripts/build_apk.sh` |
| 正式版 APK | `.\scripts\build_apk.ps1 -Mode release` | — |
| 网页版构建 | `.\scripts\build_web.ps1` | — |
| 网页预览 | `.\scripts\run_web_preview.ps1 -Port 7357` | — |
| 其他 Flutter 命令 | `.\scripts\flutter.ps1 <参数>` | `flutter <参数>` |

### 发布签名
只有存在 `android/key.properties` 时，正式版才会签名。这个文件不会提交到仓库，内容如下：

```properties
storeFile=../.secrets/aurum-release.jks
keyAlias=aurum
storePassword=…
keyPassword=…
```

没有这个文件时，构建出的正式版 APK 不带签名，不能对外分发。

### 网页预览
网页预览版与 Android 版运行同一套数据库和财务代码，编译为 WebAssembly。数据以明文形式存放在浏览器的 IndexedDB 中，只能用于虚构数据。打开 `http://127.0.0.1:7357/?sample=1` 可以载入示例数据。

## 架构

```
lib/
  app/        路由、主题、Riverpod providers
  core/       数据库（SQLite/SQLCipher、迁移）、精确金额、领域模型、安全
  data/       BookStore 门面、汇率服务、导入导出
  features/   各页面：首页、记账、日历、统计、资产、我的、数据、引导
  shared/     通用组件、图表、格式化、选择面板
```

- **金额**：所有金额都是以最小货币单位表示的整数，换算使用 `BigInt` 运算。
- **账本**：每次改动都通过有类型的财务事件和带正负号的账户分录完成，并在单个事务中执行。
- **迁移**：数据库迁移按编号依次执行，每个迁移一个事务。
- **测试**：领域规则、数据库迁移、导入导出、汇率和主要使用流程都有自动化测试。

更多细节见 [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md)、[`docs/ERD.md`](docs/ERD.md) 和 [`docs/FINANCIAL_RULES.md`](docs/FINANCIAL_RULES.md)（英文）。

## 隐私与安全

- **加密**：数据库使用 SQLCipher 加密存储，密钥保存在 Android 安全存储中。
- **不追踪**：没有账号、统计分析、遥测、广告或云同步。
- **网络**：只发送汇率查询（货币代码和日期）。
- **导出与备份**：CSV、Excel 和 JSON 备份文件都是明文，写入前应用会给出提示。

详见 [`docs/SECURITY.zh-CN.md`](docs/SECURITY.zh-CN.md)。

## 文档

以下文档目前只有英文版。

| 文档 | 内容 |
|---|---|
| [`docs/UI_UX.md`](docs/UI_UX.md) | 交互与视觉设计 |
| [`docs/IMPORT_FORMAT.md`](docs/IMPORT_FORMAT.md) | 导入、导出和备份格式 |
| [`docs/FINANCIAL_DECISIONS.md`](docs/FINANCIAL_DECISIONS.md) | 已确定的记账规则 |
| [`docs/DEPENDENCIES.md`](docs/DEPENDENCIES.md) | 第三方依赖及其许可证 |

## 许可证

本项目以 [MIT 许可证](LICENSE)发布。第三方依赖遵循各自的许可证，详见 [`docs/DEPENDENCIES.md`](docs/DEPENDENCIES.md)。
