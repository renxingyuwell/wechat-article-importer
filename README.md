# WeChat Article Importer

[![Version](https://img.shields.io/badge/version-2.0.0-blue.svg)](https://github.com/renxingyuwell/wechat-article-importer)
[![License](https://img.shields.io/badge/license-MIT-green.svg)](LICENSE)
[![WorkBuddy](https://img.shields.io/badge/WorkBuddy-Skill-orange.svg)](https://workbuddy.com)

> 🤖 自动化处理微信公众号学术文章，一键导入知识库

## ✨ 功能特性

- 📡 **智能抓取** — 自动获取微信文章完整内容
- 🧠 **智能分类** — 通过 DOI/arXiv/关键词自动识别文章类型（期刊论文 / 预印本 / 中文期刊 / 非期刊）
- 📥 **PDF 下载** — 使用 scansci-pdf 自动下载学术论文 PDF
- 📝 **Markdown 转换** — 使用 markitdown 转换 PDF 并验证质量
- 📓 **结构化笔记** — 根据领域自动选择笔记模板（生物 / 化学 / 材料 / 计算 / 通用）
- 📚 **知识库上传** — 自动上传到 ima 知识库，支持 DOI 去重
- 🗑️ **自动清理** — 上传确认后自动清理本地临时文件
- ⚙️ **完全可配置** — 所有路径、阈值、期刊列表均可通过 `config.json` 自定义

## 📋 支持的文章类型

| 类型 | 处理方式 | 输出 |
|------|---------|------|
| 英文期刊论文 | 下载 PDF + 生成笔记 | PDF + 笔记 |
| 预印本 (arXiv/bioRxiv 等) | 下载 PDF + 生成笔记 | PDF + 笔记 |
| 中文期刊论文 | 仅生成笔记（跳过 PDF） | 笔记 |
| 非期刊文章 | 仅生成摘要笔记 | 笔记 |

## 🚀 快速开始

### 前置要求

| 依赖 | 最低版本 | 用途 |
|------|---------|------|
| [Node.js](https://nodejs.org/) | >= 18 | ima API 调用 |
| [Python](https://python.org/) | >= 3.10 | markitdown / scansci-pdf |
| [scansci-pdf](https://pypi.org/project/scansci-pdf/) | latest | 学术论文下载 |
| [markitdown](https://github.com/microsoft/markitdown) | latest | PDF → Markdown 转换 |
| [ima 知识库](https://ima.qq.com) | — | 知识库后端 |
| [ima-skill](https://github.com/nicepkg/ima) | — | ima API 封装 |

### 安装

#### 1. 安装依赖工具

```bash
# 安装 scansci-pdf（学术论文下载）
pip install scansci-pdf

# 安装 markitdown（文档转换）
pip install 'markitdown[all]'
```

#### 2. 配置 ima 凭证

获取凭证：访问 https://ima.qq.com/agent-interface

**方式 A — 环境变量（推荐）：**

```bash
# Linux / macOS
export IMA_OPENAPI_CLIENTID="your_client_id"
export IMA_OPENAPI_APIKEY="your_api_key"

# Windows PowerShell
$env:IMA_OPENAPI_CLIENTID = "your_client_id"
$env:IMA_OPENAPI_APIKEY = "your_api_key"
```

**方式 B — 配置文件：**

```bash
mkdir -p ~/.config/ima
echo "your_client_id" > ~/.config/ima/client_id
echo "your_api_key" > ~/.config/ima/api_key
```

#### 3. 创建配置文件

```bash
# 复制配置模板
cp config.example.json config.json

# 编辑配置文件，填入你的知识库 ID
# 主要修改: ima.knowledge_base_id
```

#### 4. 验证配置

```bash
# 运行配置验证脚本
bash scripts/validate-config.sh
```

或者使用一键安装脚本：

```bash
# Linux / macOS / Git Bash
bash scripts/setup.sh

# Windows PowerShell
.\scripts\setup.ps1
```

## 📖 使用方法

### 基本用法

直接发送微信文章链接给 AI 助手：

```
https://mp.weixin.qq.com/s/xxxxx
```

或者加上指令：

```
帮我处理这篇微信文章：https://mp.weixin.qq.com/s/xxxxx
```

### 批量处理

发送多个链接（每行一个）：

```
帮我处理这些文章：
https://mp.weixin.qq.com/s/article1
https://mp.weixin.qq.com/s/article2
https://mp.weixin.qq.com/s/article3
```

### 处理流程示例

```
⚙️ 配置...       ✅ (KB: 我的知识库)
📡 抓取文章...   ✅
📄 分类...       期刊论文 (DOI: 10.1038/...)
📥 下载PDF...    ✅ Anderson2026_Combined.pdf (5.2 MB)
📝 Markdown...   Good
📓 笔记生成...   ✅
📕 PDF上传...    ✅
🏷️ 标签...       15 个标签
🗑️ 清理...       ✅
```

## ⚙️ 配置说明

### 配置文件结构

```json
{
  "ima": {
    "knowledge_base_id": "你的知识库ID",
    "knowledge_base_name": "我的知识库",
    "pdf_folder_name": "PDF论文"
  },
  "paths": {
    "output_dir": "./output"
  },
  "scansci_pdf": {
    "default_strategy": "oa_first",
    "min_file_size_kb": 100
  },
  "classification": {
    "chinese_journal_threshold": 1,
    "template_match_threshold": 2
  }
}
```

### 主要配置项

| 配置项 | 说明 | 默认值 |
|--------|------|--------|
| `ima.knowledge_base_id` | 知识库 ID（必填） | — |
| `ima.knowledge_base_name` | 知识库名称 | — |
| `ima.pdf_folder_name` | PDF 存储文件夹名 | `PDF论文` |
| `paths.output_dir` | 临时文件输出目录 | `./output` |
| `paths.scansci_pdf` | scansci-pdf 路径（留空自动查找） | `""` |
| `paths.markitdown` | markitdown 路径（留空自动查找） | `""` |
| `scansci_pdf.default_strategy` | 下载策略 | `oa_first` |
| `classification.chinese_journal_threshold` | 中文期刊检测阈值 | `1` |
| `classification.template_match_threshold` | 模板匹配阈值 | `2` |
| `cleanup.use_trash` | 使用系统回收站删除文件 | `true` |

> 完整配置项请参考 [`config.example.json`](config.example.json)

### 高级配置

#### 自定义中文期刊列表

在 `config.json` 的 `chinese_journals.journals` 数组中添加期刊名：

```json
{
  "chinese_journals": {
    "journals": [
      "中国科学", "科学通报",
      "你的期刊名"
    ]
  }
}
```

#### 凭证优先级

1. **环境变量**（最高优先级）— `IMA_OPENAPI_CLIENTID` / `IMA_OPENAPI_APIKEY`
2. **配置文件** — `~/.config/ima/client_id` / `~/.config/ima/api_key`
3. **默认值**（最低优先级）

## 📁 项目结构

```
wechat-article-importer/
├── SKILL.md                    # Skill 主文件（核心工作流定义）
├── config.example.json         # 配置文件模板
├── config.json                 # 用户配置（不提交到 Git）
├── README.md                   # 本文件
├── CHANGELOG.md                # 版本更新日志
├── LICENSE                     # MIT 许可证
├── .gitignore                  # Git 忽略规则
├── scripts/
│   ├── setup.sh                # 安装脚本（Linux/macOS）
│   ├── setup.ps1               # 安装脚本（Windows）
│   └── validate-config.sh      # 配置验证脚本
└── references/
    ├── ima_kb_config.md        # ima 知识库配置参考
    └── troubleshooting.md      # 故障排除指南
```

## 🔧 故障排除

### 常见问题

<details>
<summary><b>scansci-pdf 找不到</b></summary>

```bash
# 确认已安装
pip install scansci-pdf

# 或在 config.json 中指定路径
{
  "paths": {
    "scansci_pdf": "/path/to/scansci-pdf"
  }
}
```
</details>

<details>
<summary><b>PDF 下载失败</b></summary>

- 检查网络连接
- 尝试修改下载策略：`"default_strategy": "any"`
- 某些论文可能需要机构访问权限
</details>

<details>
<summary><b>知识库上传失败 (200002)</b></summary>

检查 ima 凭证配置：

```bash
# 验证环境变量
echo $IMA_OPENAPI_CLIENTID
echo $IMA_OPENAPI_APIKEY

# 验证配置文件
cat ~/.config/ima/client_id
cat ~/.config/ima/api_key
```
</details>

<details>
<summary><b>Markdown 转换质量差</b></summary>

这是 PDF 排版复杂导致的，系统会自动降级：
- 丢弃损坏的 Markdown
- 使用微信文章原文生成笔记
- 在笔记中标注 "PDF 排版复杂"
</details>

> 更多问题请参考 [故障排除指南](references/troubleshooting.md)

## 🌐 平台兼容性

| 平台 | 兼容性 | 说明 |
|------|--------|------|
| **WorkBuddy** | ✅ 完全兼容 | 原生支持，直接使用 |
| **OpenClaw** | ✅ 完全兼容 | 原生支持，直接使用 |
| **qclaw** | ✅ 完全兼容 | 原生支持，直接使用 |
| **Claude (Anthropic)** | ⚠️ 需适配 | 需替换文件操作工具 |
| **ChatGPT (OpenAI)** | ⚠️ 需适配 | 需转换为 GPT/Plugin |
| **Coze / Dify** | ⚠️ 需适配 | 需转换为插件格式 |

## 🤝 贡献

欢迎提交 Issue 和 Pull Request！

1. Fork 本仓库
2. 创建你的特性分支 (`git checkout -b feature/AmazingFeature`)
3. 提交你的改动 (`git commit -m 'Add some AmazingFeature'`)
4. 推送到分支 (`git push origin feature/AmazingFeature`)
5. 打开一个 Pull Request

## 📄 许可证

本项目采用 MIT 许可证 — 详见 [LICENSE](LICENSE) 文件

## 🙏 致谢

- [scansci-pdf](https://pypi.org/project/scansci-pdf/) — 学术论文下载工具
- [markitdown](https://github.com/microsoft/markitdown) — Microsoft 文档转换工具
- [ima](https://ima.qq.com) — 腾讯 IMA 知识库平台
- [WorkBuddy](https://workbuddy.com) — AI 助手平台

---

**如果这个项目对你有帮助，请给个 ⭐ Star 支持一下！**
