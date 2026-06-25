# 故障排除指南

本文档帮助你解决使用 WeChat Article Importer 时可能遇到的常见问题。

## 目录

- [安装问题](#安装问题)
- [配置问题](#配置问题)
- [PDF 下载问题](#pdf-下载问题)
- [Markdown 转换问题](#markdown-转换问题)
- [知识库上传问题](#知识库上传问题)
- [分类问题](#分类问题)
- [性能问题](#性能问题)

---

## 安装问题

### 问题: Node.js 未找到

**错误信息:**
```
node: command not found
```

**解决方案:**

1. **Windows:**
   - 下载安装 Node.js: https://nodejs.org/
   - 选择 LTS 版本（推荐）
   - 安装时勾选 "Add to PATH"

2. **macOS:**
   ```bash
   # 使用 Homebrew
   brew install node
   
   # 或使用 nvm
   nvm install --lts
   ```

3. **Linux (Ubuntu/Debian):**
   ```bash
   curl -fsSL https://deb.nodesource.com/setup_lts.x | sudo -E bash -
   sudo apt-get install -y nodejs
   ```

### 问题: Python 未找到

**错误信息:**
```
python: command not found
```

**解决方案:**

1. **Windows:**
   - 下载安装 Python: https://python.org/
   - 选择 Python 3.10 或更高版本
   - **重要:** 安装时勾选 "Add Python to PATH"

2. **macOS:**
   ```bash
   # 使用 Homebrew
   brew install python@3.12
   
   # 或使用 pyenv
   pyenv install 3.12
   pyenv global 3.12
   ```

3. **Linux:**
   ```bash
   sudo apt-get update
   sudo apt-get install python3 python3-pip
   ```

### 问题: scansci-pdf 安装失败

**错误信息:**
```
ERROR: Could not find a version that satisfies the requirement scansci-pdf
```

**解决方案:**

1. 确保 Python 版本 >= 3.10:
   ```bash
   python3 --version
   ```

2. 升级 pip:
   ```bash
   pip install --upgrade pip
   ```

3. 尝试使用 PyPI 镜像:
   ```bash
   pip install scansci-pdf -i https://pypi.tuna.tsinghua.edu.cn/simple
   ```

4. 如果仍然失败，检查是否有网络问题或代理设置

### 问题: markitdown 安装失败

**错误信息:**
```
ERROR: pip's dependency resolver does not currently take into account all the packages that are installed
```

**解决方案:**

1. 使用虚拟环境:
   ```bash
   python3 -m venv venv
   source venv/bin/activate  # Linux/macOS
   # 或 venv\Scripts\activate  # Windows
   
   pip install 'markitdown[all]'
   ```

2. 如果某些可选依赖安装失败，可以只安装核心功能:
   ```bash
   pip install 'markitdown[pdf,docx]'
   ```

---

## 配置问题

### 问题: 配置文件不存在

**错误信息:**
```
配置文件不存在: config.json
```

**解决方案:**

```bash
# 复制配置模板
cp config.example.json config.json

# 编辑配置文件
# Windows: notepad config.json
# macOS: open -e config.json
# Linux: nano config.json
```

### 问题: 配置文件 JSON 格式错误

**错误信息:**
```
配置文件 JSON 格式错误
```

**解决方案:**

1. 使用在线 JSON 验证器: https://jsonlint.com/

2. 常见错误:
   - 缺少逗号: `{"a": 1 "b": 2}` → `{"a": 1, "b": 2}`
   - 多余逗号: `{"a": 1, "b": 2,}` → `{"a": 1, "b": 2}`
   - 引号不匹配: `{"a": "test}` → `{"a": "test"}`

3. 使用 Node.js 验证:
   ```bash
   node -e "JSON.parse(require('fs').readFileSync('config.json', 'utf8'))"
   ```

### 问题: 知识库 ID 未配置

**错误信息:**
```
知识库 ID 未配置或使用默认值
```

**解决方案:**

1. 登录 ima: https://ima.qq.com

2. 获取知识库 ID:
   - 进入你的知识库
   - 查看 URL 或设置页面中的 ID

3. 编辑配置文件:
   ```json
   {
     "ima": {
       "knowledge_base_id": "你的知识库ID",
       "knowledge_base_name": "你的知识库名称"
     }
   }
   ```

### 问题: ima 凭证未配置

**错误信息:**
```
ima 凭证未配置
```

**解决方案:**

**方式 A: 环境变量（推荐）**

```bash
# Linux/macOS - 添加到 ~/.bashrc 或 ~/.zshrc
export IMA_OPENAPI_CLIENTID="your_client_id"
export IMA_OPENAPI_APIKEY="your_api_key"

# Windows PowerShell - 添加到 $PROFILE
$env:IMA_OPENAPI_CLIENTID = "your_client_id"
$env:IMA_OPENAPI_APIKEY = "your_api_key"
```

**方式 B: 配置文件**

```bash
# 创建目录
mkdir -p ~/.config/ima

# 写入凭证
echo "your_client_id" > ~/.config/ima/client_id
echo "your_api_key" > ~/.config/ima/api_key
```

**获取凭证:**
1. 访问 https://ima.qq.com/agent-interface
2. 登录你的账号
3. 创建或查看你的 API 凭证

---

## PDF 下载问题

### 问题: scansci-pdf 找不到

**错误信息:**
```
scansci-pdf: command not found
```

**解决方案:**

1. **确认已安装:**
   ```bash
   pip install scansci-pdf
   ```

2. **检查 PATH:**
   ```bash
   # 查看安装位置
   pip show scansci-pdf
   
   # 确保在 PATH 中
   echo $PATH
   ```

3. **在配置文件中指定路径:**
   ```json
   {
     "paths": {
       "scansci_pdf": "/path/to/scansci-pdf"
     }
   }
   ```

### 问题: PDF 下载失败 - 文件太小

**错误信息:**
```
File size < 100 KB, likely an error page
```

**原因:** 下载的文件可能是 HTML 错误页面而不是真正的 PDF

**解决方案:**

1. **检查网络连接:**
   ```bash
   curl -I https://doi.org/10.1038/s41467-026-73618-8
   ```

2. **修改下载策略:**
   ```json
   {
     "scansci_pdf": {
       "default_strategy": "any"
     }
   }
   ```
   
   策略选项:
   - `oa_first`: 优先开放获取（默认）
   - `any`: 尝试所有来源
   - `scihub`: 使用 Sci-Hub（需要用户明确同意）

3. **检查论文是否可访问:**
   - 某些论文需要机构访问权限
   - 尝试手动访问 DOI 链接

### 问题: PDF 下载超时

**错误信息:**
```
TimeoutError: Download timed out
```

**解决方案:**

1. **增加超时时间:**
   ```json
   {
     "scansci_pdf": {
       "timeout_seconds": 300
     }
   }
   ```

2. **检查网络:**
   - 尝试使用 VPN 或代理
   - 检查防火墙设置

3. **重试:**
   - 等待几分钟后重试
   - 可能是临时网络问题

### 问题: Sci-Hub 下载失败

**错误信息:**
```
Sci-Hub download failed
```

**解决方案:**

1. **确认已启用 Sci-Hub:**
   - 默认情况下不启用 Sci-Hub
   - 需要用户明确同意才能使用

2. **检查 Sci-Hub 可用性:**
   - Sci-Hub 域名经常变化
   - 可能需要更新配置

3. **使用其他策略:**
   ```json
   {
     "scansci_pdf": {
       "default_strategy": "oa_first"
     }
   }
   ```

---

## Markdown 转换问题

### 问题: markitdown 找不到

**错误信息:**
```
markitdown: command not found
```

**解决方案:**

1. **确认已安装:**
   ```bash
   pip install 'markitdown[all]'
   ```

2. **检查 PATH:**
   ```bash
   which markitdown
   ```

3. **在配置文件中指定路径:**
   ```json
   {
     "paths": {
       "markitdown": "/path/to/markitdown"
     }
   }
   ```

### 问题: Markdown 转换质量差

**状态:** Severe - 大部分内容不可读

**原因:**
- PDF 排版复杂（多栏、图表、公式）
- 扫描版 PDF
- 加密或受保护的 PDF

**解决方案:**

1. **这是正常行为:**
   - 系统会自动检测质量
   - 如果质量差，会使用微信文章原文
   - 笔记中会标注 "PDF 排版复杂"

2. **改进 PDF 质量:**
   - 尝试获取更好的 PDF 源
   - 使用 OCR 工具预处理扫描版 PDF

3. **调整质量阈值:**
   ```json
   {
     "scansci_pdf": {
       "min_file_size_kb": 50
     }
   }
   ```

### 问题: 大文件转换失败

**错误信息:**
```
MemoryError: Unable to allocate memory
```

**解决方案:**

1. **跳过大文件转换:**
   - 默认情况下，> 50MB 的 PDF 会跳过转换
   - 可以调整阈值:
   ```json
   {
     "scansci_pdf": {
       "max_file_size_mb": 100
     }
   }
   ```

2. **增加系统内存:**
   - 关闭其他程序
   - 增加虚拟内存

---

## 知识库上传问题

### 问题: 知识库上传失败 - 认证错误

**错误信息:**
```
200002 - Missing auth
```

**解决方案:**

1. **检查凭证配置:**
   ```bash
   # 验证环境变量
   echo $IMA_OPENAPI_CLIENTID
   echo $IMA_OPENAPI_APIKEY
   
   # 验证配置文件
   cat ~/.config/ima/client_id
   cat ~/.config/ima/api_key
   ```

2. **重新获取凭证:**
   - 访问 https://ima.qq.com/agent-interface
   - 重新生成 API Key

3. **检查凭证格式:**
   - 确保没有多余的空格或换行
   - 确保使用正确的编码（UTF-8）

### 问题: 知识库上传失败 - 无效的知识库 ID

**错误信息:**
```
220004 - Invalid KB ID
```

**解决方案:**

1. **验证知识库 ID:**
   - 登录 ima: https://ima.qq.com
   - 进入知识库设置
   - 复制正确的 ID

2. **检查 ID 格式:**
   - 知识库 ID 通常是 Base64 编码的字符串
   - 确保没有截断或添加额外字符

### 问题: 文件夹创建失败

**错误信息:**
```
Failed to create folder "PDF论文"
```

**解决方案:**

1. **使用 [PDF] 前缀回退:**
   - 系统会自动回退到 [PDF] 前缀策略
   - 所有 PDF 会以 "[PDF] " 开头命名
   - 可以通过搜索 "[PDF]" 找到所有 PDF

2. **手动创建文件夹:**
   - 在 ima 中手动创建 "PDF论文" 文件夹
   - 重新运行导入

3. **修改文件夹名称:**
   ```json
   {
     "ima": {
       "pdf_folder_name": "学术论文"
     }
   }
   ```

### 问题: 上传成功但笔记未关联

**现象:** PDF 和笔记都上传成功，但没有关联

**解决方案:**

1. **检查 add_knowledge 调用:**
   - 确保 media_type=11 用于笔记
   - 确保返回 code=0

2. **手动关联:**
   - 在 ima 中手动将笔记添加到知识库
   - 或重新运行导入

---

## 分类问题

### 问题: 文章被错误分类

**现象:** 期刊论文被分为非期刊，或反之

**解决方案:**

1. **检查 DOI 提取:**
   - 文章中是否有明确的 DOI？
   - DOI 格式是否正确？

2. **调整分类阈值:**
   ```json
   {
     "classification": {
       "weak_signal_threshold": 1
     }
   }
   ```

3. **手动指定分类:**
   - 在处理时明确告诉 AI 助手文章类型
   - 例如："这是一篇期刊论文，DOI 是 xxx"

### 问题: 中文期刊未被识别

**现象:** 中文期刊文章被当作英文期刊处理

**解决方案:**

1. **检查期刊列表:**
   - 查看配置文件中的 `chinese_journals.journals`
   - 确保目标期刊在列表中

2. **添加期刊:**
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

3. **调整检测阈值:**
   ```json
   {
     "classification": {
       "chinese_journal_threshold": 1
     }
   }
   ```

### 问题: 模板选择不正确

**现象:** 生物学文章使用了化学模板

**解决方案:**

1. **降低匹配阈值:**
   ```json
   {
     "templates": {
       "match_threshold": 2
     }
   }
   ```

2. **手动指定模板:**
   - 在处理时告诉 AI 助手使用哪个模板
   - 例如："使用生物学模板"

3. **检查关键词:**
   - 文章中的关键词是否与模板匹配？
   - 可能需要添加更多关键词

---

## 性能问题

### 问题: 处理速度慢

**原因:**
- 网络延迟
- PDF 文件大
- 知识库 API 响应慢

**解决方案:**

1. **检查网络:**
   ```bash
   # 测试到 ima 的延迟
   ping ima.qq.com
   ```

2. **优化配置:**
   ```json
   {
     "scansci_pdf": {
       "max_file_size_mb": 30,
       "timeout_seconds": 60
     }
   }
   ```

3. **使用代理:**
   - 配置 HTTP 代理
   - 使用 VPN

### 问题: 内存占用高

**现象:** 处理大 PDF 时内存占用飙升

**解决方案:**

1. **跳过大文件:**
   ```json
   {
     "scansci_pdf": {
       "max_file_size_mb": 50
     }
   }
   ```

2. **关闭其他程序:**
   - 释放内存
   - 增加虚拟内存

3. **分批处理:**
   - 一次只处理一篇文章
   - 等待完成后再处理下一篇

---

## 获取帮助

如果以上方案都无法解决你的问题:

1. **查看日志:**
   - 检查 AI 助手的输出
   - 查看详细的错误信息

2. **运行诊断:**
   ```bash
   bash scripts/validate-config.sh
   ```

3. **提交 Issue:**
   - 访问项目的 GitHub 页面
   - 描述你的问题
   - 附上错误信息和配置（去除敏感信息）

4. **联系作者:**
   - GitHub: [@renxingyuwell](https://github.com/renxingyuwell)

---

## 常见错误代码

| 错误代码 | 含义 | 解决方案 |
|---------|------|---------|
| 200002 | 认证失败 | 检查 ima 凭证配置 |
| 220004 | 无效的知识库 ID | 验证知识库 ID |
| 404 | 页面不存在 | 检查微信文章链接 |
| 403 | 访问被拒绝 | 检查网络或权限 |
| 500 | 服务器错误 | 稍后重试 |
| -100 | 程序错误 | 查看详细错误信息 |
| -200 | Skill 需要更新 | 按提示更新 skill |
