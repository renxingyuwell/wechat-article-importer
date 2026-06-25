# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [2.0.0] - 2026-06-25

### 🎉 重大更新 - 完全重构为可配置开源版本

### Added
- 配置文件系统 (`config.json`)，移除所有硬编码路径
- 配置文件模板 (`config.example.json`)
- 安装脚本 (`scripts/setup.sh`, `scripts/setup.ps1`)
- 配置验证脚本 (`scripts/validate-config.sh`)
- 故障排除指南 (`references/troubleshooting.md`)
- GitHub 项目文件 (README.md, .gitignore, LICENSE)
- 批量处理支持（多个链接，每行一个）
- 自定义中文期刊列表支持
- 自定义笔记模板目录支持
- 环境变量凭证支持（优先级：环境变量 > 配置文件 > ~/.config/ima/）
- 配置验证和诊断功能

### Changed
- **BREAKING**: 配置方式从硬编码改为配置文件
- **BREAKING**: 配置文件格式全新设计
- arXiv ID 正则表达式扩展，支持旧式分类 ID（如 `hep-ph/0601001`）
- 中文期刊检测阈值从 2 降低到 1（可配置）
- 模板匹配阈值从 3 降低到 2（可配置）
- 弱信号检测阈值从 2 降低到 2（保持不变，但可配置）
- 文件夹创建逻辑完善，支持自动创建和 [PDF] 前缀回退
- 笔记模板添加 BibTeX 引用字段
- 文件清理改为使用系统回收站（可配置）
- 进度报告格式优化

### Fixed
- scansci-pdf 路径不再硬编码，支持自动查找或配置
- Node.js/Python 路径不再硬编码，支持自动查找或配置
- arXiv ID 正则表达式现在支持 5 位数字后缀
- DOI 正则表达式改进，减少误匹配
- 文件夹创建逻辑从注释变为实际实现
- BibTeX 保存逻辑与笔记模板对齐
- API 凭证不再在命令行中暴露（改用环境变量或临时文件）

### Security
- API 凭证传递方式改进，避免命令行暴露
- 敏感配置文件已加入 .gitignore

## [1.0.0] - 2026-06-12

### Added
- 初始版本
- 基本的微信文章处理流程
- DOI/arXiv 智能分类
- scansci-pdf PDF 下载
- markitdown Markdown 转换
- ima 知识库上传
- 笔记模板系统（生物、化学、材料、计算、通用）
- 进度报告
- 错误恢复机制

---

## 版本说明

### 版本号规则

- **主版本号 (MAJOR)**: 不兼容的 API 更改
- **次版本号 (MINOR)**: 向后兼容的功能添加
- **修订号 (PATCH)**: 向后兼容的错误修复

### 更新指南

#### 从 1.x 升级到 2.x

1. 备份你的 `SKILL.md` 文件
2. 创建新的配置文件：
   ```bash
   cp config.example.json config.json
   # 编辑 config.json，填入你的知识库 ID
   ```
3. 运行配置验证：
   ```bash
   bash scripts/validate-config.sh
   ```
4. 测试处理一篇文章，确保一切正常

#### 配置迁移

1.x 版本的硬编码值需要迁移到配置文件：

| 1.x 硬编码位置 | 2.x 配置项 |
|----------------|-----------|
| `<your_kb_id>` | `ima.knowledge_base_id` |
| `<your_output_dir>` | `paths.output_dir` |
| `PDF论文` | `ima.pdf_folder_name` |
