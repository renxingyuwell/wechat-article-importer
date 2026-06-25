---
name: wechat-article-importer
description: |
  Automatically process WeChat article links: fetch content, classify via DOI/arXiv regex extraction (journal paper, preprint, Chinese journal, or non-journal), use scansci-pdf to download PDFs for English/arXiv academic articles, convert to Markdown via markitdown with quality validation and degradation fallback, then upload both a structured Chinese summary note and the PDF to ima knowledge base with DOI-based dedup. PDFs go to a dedicated folder (auto-created on first use), with cross-references. Chinese journals get note-only treatment (no PDF download attempt). Non-journal articles are saved as notes only. All local temporary files are deleted after confirmed upload.
agent_created: true
version: 2.0.0
homepage: https://github.com/renxingyuwell/wechat-article-importer
---

# WeChat Article Importer v2.0

> 🤖 自动化处理微信公众号学术文章，一键导入知识库

## Quick Start

1. **安装依赖**: `pip install scansci-pdf 'markitdown[all]'`
2. **配置**: `cp config.example.json config.json` 并编辑
3. **验证**: `bash scripts/validate-config.sh`
4. **使用**: 发送微信文章链接给 AI 助手

详细安装指南见 [README.md](README.md)

## Overview

Process a WeChat article link (`mp.weixin.qq.com`) through a complete pipeline:

1. **Fetch** article content
2. **Classify** using explicit DOI + arXiv regex extraction → journal paper / preprint / Chinese journal / non-journal
3. **If English academic** (journal or preprint): Download PDF → convert to Markdown with quality check → enrichment → DOI dedup → upload PDF + note → cross-link → clean up
4. **If Chinese journal**: Create note only (keep DOI reference, skip PDF download)
5. **If non-journal**: Create a summary note only
6. **Extract tags** with consistency awareness
7. **Report** incremental progress at each phase

## Trigger

The skill triggers when the user sends a WeChat article URL (`mp.weixin.qq.com/s/...`) and asks to process it — explicitly or implicitly (e.g. "总结这篇文章", "帮我处理这篇", "导入知识库").

## Prerequisites

### Required Tools

| Tool | Purpose | Install |
|------|---------|---------|
| Node.js >= 18 | ima API calls | https://nodejs.org/ |
| Python >= 3.10 | markitdown, scansci-pdf | https://python.org/ |
| scansci-pdf | PDF download | `pip install scansci-pdf` |
| markitdown | PDF → Markdown | `pip install 'markitdown[all]'` |

### Configuration

**Step 1: Create config.json**

```bash
cp config.example.json config.json
```

**Step 2: Edit config.json** (主要配置项)

```json
{
  "ima": {
    "knowledge_base_id": "你的知识库ID",
    "knowledge_base_name": "你的知识库名称",
    "pdf_folder_name": "PDF论文"
  },
  "paths": {
    "output_dir": "./output"
  }
}
```

**Step 3: Configure ima credentials**

优先级: 环境变量 > 配置文件 > ~/.config/ima/

```bash
# 方式 A: 环境变量（推荐）
export IMA_OPENAPI_CLIENTID="your_client_id"
export IMA_OPENAPI_APIKEY="your_api_key"

# 方式 B: 配置文件
mkdir -p ~/.config/ima
echo "your_client_id" > ~/.config/ima/client_id
echo "your_api_key" > ~/.config/ima/api_key
```

获取凭证: https://ima.qq.com/agent-interface

**Step 4: Validate configuration**

```bash
bash scripts/validate-config.sh
```

## Configuration Reference

### Full Configuration Schema

```json
{
  "version": "2.0.0",
  
  "ima": {
    "knowledge_base_id": "必填 - 知识库 ID",
    "knowledge_base_name": "知识库名称",
    "pdf_folder_name": "PDF论文",
    "credentials": {
      "client_id_env": "IMA_OPENAPI_CLIENTID",
      "api_key_env": "IMA_OPENAPI_APIKEY",
      "client_id_file": "~/.config/ima/client_id",
      "api_key_file": "~/.config/ima/api_key"
    }
  },

  "paths": {
    "node": "",
    "python": "",
    "markitdown": "",
    "scansci_pdf": "",
    "ima_skill_dir": "",
    "output_dir": "./output"
  },

  "scansci_pdf": {
    "default_strategy": "oa_first",
    "bibtex": true,
    "min_file_size_kb": 100,
    "max_file_size_mb": 50,
    "retry_without_strategy": true,
    "timeout_seconds": 120
  },

  "classification": {
    "chinese_journal_threshold": 1,
    "template_match_threshold": 2,
    "weak_signal_threshold": 2,
    "ask_user_on_ambiguous": true
  },

  "chinese_journals": {
    "journals": ["中国科学", "科学通报", ...],
    "auto_detect_patterns": ["中国科学:", "学报", "中华", "中国"]
  },

  "templates": {
    "match_threshold": 2,
    "default_template": "general",
    "custom_templates_dir": ""
  },

  "cleanup": {
    "enabled": true,
    "use_trash": true,
    "backup_before_delete": true,
    "backup_dir": "./.backup"
  }
}
```

### Configuration Priority

1. **环境变量** (highest priority)
2. **config.json** 
3. **默认值** (lowest priority)

## Detailed Workflow

### Phase 0: Load Configuration

Before any operation, load and validate configuration:

```bash
# Check config.json exists
CONFIG_FILE="<skill_dir>/config.json"
if [ ! -f "$CONFIG_FILE" ]; then
  echo "❌ 配置文件不存在: $CONFIG_FILE"
  echo "请运行: cp config.example.json config.json"
  exit 1
fi

# Load configuration
CONFIG=$(cat "$CONFIG_FILE")

# Extract key values
KB_ID=$(echo "$CONFIG" | node -e "console.log(JSON.parse(require('fs').readFileSync('/dev/stdin','utf8')).ima.knowledge_base_id)")
OUTPUT_DIR=$(echo "$CONFIG" | node -e "console.log(JSON.parse(require('fs').readFileSync('/dev/stdin','utf8')).paths.output_dir || './output')")

# Validate required fields
if [ -z "$KB_ID" ] || [ "$KB_ID" = "你的知识库ID" ]; then
  echo "❌ 知识库 ID 未配置"
  echo "请编辑 config.json，填入 ima.knowledge_base_id"
  exit 1
fi
```

### Phase 1: Fetch Article Content

Use `WebFetch` to fetch the full text from the WeChat article URL. Extract:
- Article title
- Journal name (if any)
- English paper title
- Paper DOI
- Authors / corresponding author
- Institution
- Full body text
- Publish date

Report progress: "📡 已抓取文章内容"

### Phase 2: Classification — Explicit DOI Extraction First

#### 2a: Extract DOI (highest priority, executed first)

Run a regex extraction on the full fetched text:

```
Pattern: \b(10\.\d{4,}/[^\s"'<>]+)\b
```

- Match `10.XXXX/...` patterns
- Strip trailing punctuation (`.`, `,`, `)`, `]`, `?`, `;`, `:`)
- A successful match is a **strong signal that this is an academic paper**

Also check for DOI URLs: `https://doi.org/`, `https://dx.doi.org/`, `pubs.acs.org/doi/`

#### 2a.5: Extract arXiv ID (executed after DOI extraction)

If no DOI found, extract arXiv ID:

```
Pattern: \b(arXiv:)?(\d{4}\.\d{4,6})(v\d+)?\b
```

- Match `arXiv:2301.00001` or bare `2301.00001` (4-digit year + dot + 4-6 digit number)
- Also support old-style IDs: `hep-ph/0601001`, `math.AG/0601001`
- Canonicalize to `YYYY.NNNNN` format (strip `arXiv:` and version suffix)
- arXiv ID is treated as **fully equivalent to a DOI** for download purposes — scansci-pdf natively supports it
- When arXiv ID is present → classify as **Preprint**, proceed to academic pipeline (Phases 3-7)

#### 2b: Check for Preprint Indicators

If a DOI is found, also check for preprint-specific keywords in the article:
- arXiv, bioRxiv, chemRxiv, medRxiv, Research Square, SSRN, PsyArXiv
- "预印本", "preprint", "Preprint"

If preprint indicators present → classify as **Preprint** (handled same as journal paper: download + summarize + upload).

#### 2c: Confirm Journal Paper via Context — AND Chinese Journal Detection

If DOI/arXiv is present but no explicit preprint indicator, check:

**Step 1 — Chinese academic journal detection (run FIRST):**

Scan for Chinese journal names from configuration:

```bash
# Load from config
CHINESE_JOURNALS=$(echo "$CONFIG" | node -e "
  const c = JSON.parse(require('fs').readFileSync('/dev/stdin','utf8'));
  console.log(c.chinese_journals.journals.join('|'));
")
CHINESE_THRESHOLD=$(echo "$CONFIG" | node -e "
  const c = JSON.parse(require('fs').readFileSync('/dev/stdin','utf8'));
  console.log(c.classification.chinese_journal_threshold || 1);
")
```

**Detection rule:** If journal count >= threshold AND the article primarily describes Chinese-authored research from Chinese institutions → classify as **Chinese journal**.

**Chinese journal → downgrade decision:**

| Scenario | Classification | Action |
|----------|---------------|---------|
| Chinese journal + DOI present | **Chinese Journal** | Phase 9 — note only (keep DOI reference, skip PDF download) |
| Chinese journal + no DOI | **Non-journal article** | Phase 8 — note only |
| Mixed (mentions both Chinese and English journals) | Follow the **English** journal path | Use English journal indicators as primary evidence |

> **Rationale:** scansci-pdf has poor coverage of Chinese journals. Attempting downloads will waste time and produce false failures. The note can still reference the DOI URL for manual access.

**Step 2 — English journal confirmation:**

If NOT a Chinese journal, check for journal confirmation:
- Journal name keywords: Nature, Science, Cell, JACS, Angew, PNAS, ACS, RSC, Wiley, Springer, Elsevier, PLoS, Nat. Commun., Chem. Sci., eLife, etc.
- Chinese phrases: "发表在", "近日...课题组在...杂志", "论文题目"

#### 2d: Fallback — No DOI Found

If no DOI extracted, scan for weaker signals:

**Weak journal signals (need TWO or more):**
- Author names with institutional affiliations
- Standard metadata: "Received:", "Accepted:", "Published:"
- "通讯作者", "第一作者", "Abstract" appearing as section header

**Decision table:**

| Signs | Classification | Actions |
|-------|---------------|---------|
| arXiv ID extracted | **Preprint** | Phases 3-7 (full academic pipeline) |
| DOI + preprint keyword | **Preprint** | Phases 3-7 |
| DOI + Chinese journal name(s) | **Chinese Journal** | Phase 9 — note only with DOI |
| DOI + English journal name | **Journal paper** | Phases 3-7 |
| DOI only, no classification context | **Journal paper** (infer from DOI) | Phases 3-7 |
| No DOI/arXiv, 2+ weak journal signals | **Journal paper** | Phases 3-7 (search DOI on OpenAlex if needed) |
| No DOI/arXiv, 0-1 weak signal | **Non-journal article** | Phase 8 only |

If classification is **ambiguous**, ask the user: "检测到这篇文章似乎包含学术论文内容但未找到DOI，需要作为期刊论文处理（下载PDF）还是仅创建笔记？"

Report progress: "📄 分类: {期刊论文/预印本/中文期刊/非期刊} (依据: {DOI/arXiv/关键词})"

### Phase 3: Download PDF via scansci-pdf

Report progress: "📥 正在通过 scansci-pdf 下载论文 PDF..."

**Locate scansci-pdf:**

```bash
# Check config first
SCANSCI_PATH=$(echo "$CONFIG" | node -e "
  const c = JSON.parse(require('fs').readFileSync('/dev/stdin','utf8'));
  console.log(c.paths.scansci_pdf || '');
")

# If not in config, check PATH
if [ -z "$SCANSCI_PATH" ]; then
  SCANSCI_PATH=$(which scansci-pdf 2>/dev/null || echo "")
fi

# If still not found, error
if [ -z "$SCANSCI_PATH" ]; then
  echo "❌ scansci-pdf 未找到"
  echo "请安装: pip install scansci-pdf"
  echo "或在 config.json 中指定 paths.scansci_pdf"
  exit 1
fi
```

**Load download configuration:**

```bash
STRATEGY=$(echo "$CONFIG" | node -e "
  const c = JSON.parse(require('fs').readFileSync('/dev/stdin','utf8'));
  console.log(c.scansci_pdf.default_strategy || 'oa_first');
")
BIBTEX=$(echo "$CONFIG" | node -e "
  const c = JSON.parse(require('fs').readFileSync('/dev/stdin','utf8'));
  console.log(c.scansci_pdf.bibtex !== false ? 'true' : 'false');
")
MIN_SIZE_KB=$(echo "$CONFIG" | node -e "
  const c = JSON.parse(require('fs').readFileSync('/dev/stdin','utf8'));
  console.log(c.scansci_pdf.min_file_size_kb || 100);
")
```

**Download PDF:**

```bash
cd "$OUTPUT_DIR" && printf '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2024-11-05","capabilities":{},"clientInfo":{"name":"claw","version":"1.0"}}}\n{"jsonrpc":"2.0","method":"notifications/initialized"}\n{"jsonrpc":"2.0","id":3,"method":"tools/call","params":{"name":"scansci_pdf_download","arguments":{"identifier":"<DOI>","output_dir":"'"$OUTPUT_DIR"'","strategy":"'"$STRATEGY"'","bibtex":'"$BIBTEX"'}}}\n' | "$SCANSCI_PATH" run 2>/dev/null
```

**Parameters:**
- `identifier`: DOI (e.g. `10.1038/s41467-026-73618-8`)
- `output_dir`: From config `paths.output_dir`
- `strategy`: From config `scansci_pdf.default_strategy`
- `bibtex`: From config `scansci_pdf.bibtex`

**Result parsing:** Extract `file` path and `size_kb` from the response.

**Validate download:**
- File size must be > `min_file_size_kb` (default 100 KB)
- If size < threshold, retry once without `strategy` parameter
- If still fails, inform user PDF unavailable and skip to Phase 5 (create note with WebFetch content only)

Report progress: "✅ PDF 已下载: `<filename>` ({size_kb} KB, 来源: {source})"

### Phase 4: Convert PDF to Markdown (with Quality Validation)

Report progress: "📝 正在将 PDF 转换为 Markdown..."

**Locate markitdown:**

```bash
MARKITDOWN_PATH=$(echo "$CONFIG" | node -e "
  const c = JSON.parse(require('fs').readFileSync('/dev/stdin','utf8'));
  console.log(c.paths.markitdown || '');
")

if [ -z "$MARKITDOWN_PATH" ]; then
  MARKITDOWN_PATH=$(which markitdown 2>/dev/null || echo "")
fi

if [ -z "$MARKITDOWN_PATH" ]; then
  echo "❌ markitdown 未找到"
  echo "请安装: pip install 'markitdown[all]'"
  exit 1
fi
```

**Check max file size:**

```bash
MAX_SIZE_MB=$(echo "$CONFIG" | node -e "
  const c = JSON.parse(require('fs').readFileSync('/dev/stdin','utf8'));
  console.log(c.scansci_pdf.max_file_size_mb || 50);
")

FILE_SIZE_MB=$(du -m "$PDF_FILE" | cut -f1)
if [ "$FILE_SIZE_MB" -gt "$MAX_SIZE_MB" ]; then
  echo "⚠️ PDF 文件过大 (${FILE_SIZE_MB}MB > ${MAX_SIZE_MB}MB)，跳过转换"
  SKIP_MARKDOWN=true
fi
```

#### 4a: Conversion

```bash
cd "$OUTPUT_DIR" && "$MARKITDOWN_PATH" "<pdf-filename>.pdf" -o "<pdf-filename>.md" 2>&1
```

#### 4b: Quality Validation (CRITICAL)

After conversion, read the first 100 lines of the `.md` file and check:

1. **Content length**: Markdown file must be > 500 bytes
2. **Text coherence**: Search for the Abstract section — does it contain recognizable English sentences?
3. **Header/footer intrusion**: If more than 40% of lines contain "ARTICLE IN PRESS", "S E R P N I E L C I T R A" (column-separated garbage), or page numbers, the layout is **severely corrupted**
4. **Section detection**: At least TWO of these sections should be detectable: Abstract, Introduction, Results, Discussion, Methods

**Decision based on quality check:**

| Quality | Signs | Action |
|---------|-------|--------|
| **Good** | All checks pass | ✅ Use Markdown for full enrichment |
| **Partial** | Sections detectable but some garbage text | ⚠️ Use Markdown + WebFetch for cross-referencing |
| **Severely corrupted** | Most text unreadable, header/footer dominates | ❌ Discard Markdown; use WebFetch content only |

If **severely corrupted**, do NOT spend time trying to parse the garbage. Proceed with WebFetch content only and note: "PDF 排版复杂，由公众号翻译内容生成笔记。"

Report progress: "📝 Markdown 转换: {Good/Partial/Severe/跳过}"

### Phase 5: Template Selection + Generate Enriched Summary Note

Report progress: "📓 正在生成结构化笔记..."

#### 5a: Auto-Select the Best Note Template

Before writing the note, scan all available content (WebFetch article + Markdown conversion if available) for domain-specific keywords. Choose the template with the **highest match score**.

**Load template configuration:**

```bash
TEMPLATE_THRESHOLD=$(echo "$CONFIG" | node -e "
  const c = JSON.parse(require('fs').readFileSync('/dev/stdin','utf8'));
  console.log(c.templates.match_threshold || 2);
")
```

**Template match keywords (ordered by priority):**

| Template | Match Keywords | Score |
|----------|---------------|-------|
| 🧬 生物/合成生物学 | enzyme, strain, cell, bacteria, yeast, E. coli, plasmid, gene, transcription, translation, amino acid, protein, CRISPR, biosynthetic, pathway, fermentation, metabol, codon, tRNA, ribosome, GFP, auxotroph, containment, in vivo, dehydrogenase, reductase, synthase, aminotransferase | +1 per match |
| ⚗️ 化学/有机化学 | synthesis, catalyst, yield, mol%, mmol, rt, reflux, TLC, column, NMR, HPLC, GC-MS, LC-MS, HRMS, substrate, reagent, chiral, enantiomer, diastereomer, ee%, dr, ligand, mechanism, oxidative, reductive, coupling, cross-coupling, Suzuki, Heck, Buchwald, chromatography, recrystallization, equivalents | +1 per match |
| 🧪 材料科学 | material, film, nanoparticle, MOF, COF, polymer, gel, crystal, porosity, surface area, BET, XRD, SEM, TEM, AFM, adsorption, desorption, conductivity, band gap, photovoltaic, battery, electrode, capacitance, mechanical, tensile, modulus, thermal, stability, degradation, composite, coating | +1 per match |
| 💻 计算化学/AI | docking, MD simulation, DFT, force field, basis set, QM/MM, machine learning, deep learning, neural network, algorithm, benchmark, dataset, RMSD, RMSF, scoring, virtual screening, sequence, alignment, genome, transcriptome, NGS, RNA-seq, Alphafold, Rosetta, Schrodinger, Gaussian, VMD, PyMOL, trajectory, ensemble, clustering, PCA, AUC, ROC, F1 score | +1 per match |
| 🏗️ 通用学术 (default) | Always selected when no other template scores at least threshold | N/A |

**Selection rules:**
1. Count keyword matches for each template independently
2. The template with the **highest score** is the primary template
3. If the top score is < threshold (default 2), fall back to **通用学术** template
4. If two templates tie, prefer the one with **more unique matches**
5. Report: "📓 模板: {name} (score: {n})"

#### 5b: Domain-Specific Note Templates

All templates share **论文信息** and **标签** sections. The domain-specific sections follow.

**Shared header (all templates):**

```markdown
# [Chinese Title] | [English Title]

## 论文信息
- **论文题目**: (English title)
- **作者**: Full author list
- **通讯作者**: Name (email)
- **机构**: Department, University, City, Country
- **期刊**: Journal Name (Year)
- **类型**: 期刊论文 / 预印本 / 中文期刊
- **DOI**: DOI link
- **许可**: License type (if available)

## 标签
`tag1` `tag2` `tag3` ...
```

---

**Template 🧬: 生物/合成生物学**

```markdown
## 研究背景
(2-3 paragraphs: biological motivation, knowledge gap, why this system was chosen)

## 研究思路与策略
(Core approach, key innovation, biological design strategy)

## 核心酶/蛋白体系
| 酶/蛋白 | 全称 | 来源物种 | 功能 |
|---------|------|---------|------|
| ... | ... | ... | ... |

## 宿主/细胞体系
(Strain/cell line details, key genetic modifications, knockouts)

## 代谢通路/信号通路
(Pathway description, key intermediates, regulatory nodes)

## 主要研究结果
1. **{Key finding 1}**: (quantitative data)
2. **{Key finding 2}**: (quantitative data)

## 体内/体外验证
(If applicable: animal models, cell assays, clinical relevance)

## 讨论与展望
(Author's forward-looking statements)

## 关键贡献总结
(3-5 bullet points)
```

**Template ⚗️: 化学/有机化学**

```markdown
## 研究背景
(Motivation: what molecule/transformation is needed, why current methods fall short)

## 反应设计与策略
(Retrosynthetic logic, key disconnections, strategy overview)

## 关键反应条件
| Substrate | Reagent/Catalyst | Conditions | Product | Yield |
|-----------|-----------------|------------|---------|-------|
| ... | ... | ... | ... | ...% |

## 底物范围
(Substrate scope: functional group tolerance, limitations)

## 机理研究
(Mechanistic experiments, control reactions, intermediates, proposed catalytic cycle)

## 合成应用
(Late-stage functionalization, natural product synthesis, derivatization)

## 讨论与展望
(Remaining challenges, broader applicability)

## 关键贡献总结
(3-5 bullet points)
```

**Template 🧪: 材料科学**

```markdown
## 研究背景
(What material, what property, what application, why current materials fall short)

## 材料设计与合成策略
(Design rationale, synthesis route, structural innovation)

## 材料表征
| Technique | Key Data |
|-----------|----------|
| XRD | ... |
| SEM/TEM | ... |
| BET | ... |

## 性能测试
(Quantitative metrics: conductivity, capacity, stability, mechanical properties)

## 结构与性能关系
(Why this design achieves better performance)

## 应用前景
(Target application, comparison with existing materials, scalability)

## 关键贡献总结
(3-5 bullet points)
```

**Template 💻: 计算化学/AI/生物信息学**

```markdown
## 研究背景
(What problem, why computation/AI is needed, limitations of existing methods)

## 方法设计
(Algorithm design, model architecture, workflow description)

## 数据集/基准测试
| Dataset | Size | Type | Source |
|---------|------|------|--------|
| ... | ... | ... | ... |

## 计算/实验细节
(Software, force fields, basis sets, hyperparameters, hardware)

## 主要结果
1. **{基准验证结果}**: (quantitative: AUC, RMSE, accuracy)
2. **{关键发现}**: (comparison with baselines, ablation studies)

## 案例研究/应用
(Representative cases, wet-lab validation if applicable)

## 讨论与展望
(Limitations, generalizability, future directions)

## 关键贡献总结
(3-5 bullet points)
```

**Template 🏗️: 通用学术 (default)**

```markdown
## 研究背景
(Motivation, existing approaches and their limitations, knowledge gap)

## 研究思路与策略
(Core approach, key innovation, methodological overview)

## 方法与体系
(Key methodology: equipment, setup, protocols, data sources)

## 主要研究结果
1. **{Key finding 1}**: (quantitative data)
2. **{Key finding 2}**: (quantitative data)

## 讨论与展望
(Significance, limitations, future work)

## 关键贡献总结
(3-5 bullet points)
```

---

**All templates end with this footer:**

```markdown
---

> 原文链接: <wechat-url>
> 原文DOI: <doi-url>
> 笔记模板: {template-name} (score: {n})
> 📕 PDF原文: 已保存至知识库 - `<pdf-filename>.pdf`

## BibTeX 引用
```bibtex
{bibtex-citation-from-scansci-pdf}
```
```

**Tag extraction rules:**
- **Domain tags** (1-3): 合成生物学, 化学生物学, 蛋白质工程, 代谢工程, 药物化学, 材料科学, 有机化学, 分析化学, 计算化学, 结构生物学, 细胞生物学, 分子生物学, etc.
- **Technique tags** (2-5): 遗传密码子扩展, CRISPR, ABPP, NGS, 质谱, 蛋白质组学, 结构生物学, 冷冻电镜, X射线晶体学, 核磁共振, 高通量筛选, DEL, 虚拟筛选, etc.
- **Subject tags** (3-8): 非天然氨基酸, 蛋白质修饰, 生物正交, 定向进化, 共价配体, 半胱氨酸, 酶工程, 代谢途径工程, etc.
- **Journal/venue tag** (1): Journal full name, or "Preprint" for preprints
- **Institution tag** (1-2): 主要通讯作者机构简称
- **Article type tag** (1): `期刊论文`, `预印本`, `中文期刊`, or `综述` (detected from content)
- Use 10-20 tags total, prefer Chinese terms for consistency but include English for well-known methods

**Consistency note:** When selecting tags, prefer terms that have been used in previous notes of the same domain. For example, always use `遗传密码子扩展` not `GCE` or `遗传密码扩展`; use `合成生物学` not `Synthetic Biology`.

### Phase 6: Upload to ima Knowledge Base

#### 6a: Load ima Configuration

```bash
# Find ima skill directory
IMA_SKILL_DIR=$(echo "$CONFIG" | node -e "
  const c = JSON.parse(require('fs').readFileSync('/dev/stdin','utf8'));
  console.log(c.paths.ima_skill_dir || '');
")

# Auto-detect if not configured
if [ -z "$IMA_SKILL_DIR" ]; then
  for dir in \
      "$HOME/.workbuddy/skills/"*ima* \
      "$HOME/.openclaw/skills/ima-skill" \
      "$HOME/.qclaw/skills/ima-skill"; do
    if [ -d "$dir" ] && [ -f "$dir/ima_api.cjs" ]; then
      IMA_SKILL_DIR="$dir"
      break
    fi
  done
fi

if [ -z "$IMA_SKILL_DIR" ]; then
  echo "❌ ima skill 目录未找到"
  exit 1
fi

# Load credentials
load_credentials() {
  # Priority: env var > config file > ~/.config/ima/
  if [ -n "$IMA_OPENAPI_CLIENTID" ] && [ -n "$IMA_OPENAPI_APIKEY" ]; then
    CLIENT_ID="$IMA_OPENAPI_CLIENTID"
    API_KEY="$IMA_OPENAPI_APIKEY"
  elif [ -f "$HOME/.config/ima/client_id" ] && [ -f "$HOME/.config/ima/api_key" ]; then
    CLIENT_ID=$(cat "$HOME/.config/ima/client_id" | tr -d '\n')
    API_KEY=$(cat "$HOME/.config/ima/api_key" | tr -d '\n')
  else
    echo "❌ ima 凭证未配置"
    echo "请设置环境变量或创建 ~/.config/ima/ 配置文件"
    exit 1
  fi
}

load_credentials
OPTS="{\"clientId\":\"$CLIENT_ID\",\"apiKey\":\"$API_KEY\"}"
```

#### 6b: DOI-Based Dedup Check (BEFORE any upload)

Before uploading, search the knowledge base by the paper's DOI to check if it already exists:

```bash
node "$IMA_SKILL_DIR/ima_api.cjs" "openapi/wiki/v1/search_knowledge" \
  '{"query":"<DOI>","knowledge_base_id":"'"$KB_ID"'","cursor":""}' "$OPTS"
```

Also search by the PDF filename (first 15 characters) as a secondary dedup.

**If the paper already exists:**
- Skip PDF upload (already present)
- If the note content is significantly improved, upload a new/updated note
- Inform user: "该论文 PDF 已在知识库中，跳过上传。已更新/创建笔记。"

#### 6c: Ensure PDF Folder Exists

```bash
PDF_FOLDER_NAME=$(echo "$CONFIG" | node -e "
  const c = JSON.parse(require('fs').readFileSync('/dev/stdin','utf8'));
  console.log(c.ima.pdf_folder_name || 'PDF论文');
")

# Search for folder
FOLDER_RESULT=$(node "$IMA_SKILL_DIR/ima_api.cjs" "openapi/wiki/v1/search_knowledge" \
  '{"query":"'"$PDF_FOLDER_NAME"'","knowledge_base_id":"'"$KB_ID"'","cursor":""}' "$OPTS")

# Extract folder_id if exists
FOLDER_ID=$(echo "$FOLDER_RESULT" | node -e "
  const r = JSON.parse(require('fs').readFileSync('/dev/stdin','utf8'));
  const folder = r.data?.results?.find(item => item.title === '"$PDF_FOLDER_NAME"' && item.type === 'folder');
  console.log(folder?.media_id || '');
")
```

**If folder doesn't exist:** Use `[PDF] ` prefix strategy as fallback
**If folder exists:** Use `folder_id` in all subsequent API calls

#### 6d: Upload PDF to Knowledge Base

Report progress: "📕 正在上传 PDF 到知识库..."

Follow the ima knowledge-base upload workflow:
1. `preflight-check.cjs` — validate file type
2. `check_repeated_names` — check for duplicates (in target folder if folder exists)
3. `create_media` — get upload credentials (pass `folder_id` if folder exists)
4. `cos-upload.cjs` — upload to COS
5. `add_knowledge` — register in knowledge base (pass `folder_id` if folder exists)

**If folder_id is available:** Pass it in all relevant API calls.
**If folder_id is NOT available:** Use `[PDF] ` prefix in title as fallback.

#### 6e: Upload Summary Note

Report progress: "📓 正在保存笔记到知识库..."

1. `import_doc` — create a note in ima Notes
2. `add_knowledge` (media_type=11) — link note to the main knowledge base (root, no folder_id)

Report progress: "✅ 笔记已保存: note_id <id>"

### Phase 7: Clean Up Local Files (with Rollback Protection)

Report progress: "🗑️ 正在清理本地临时文件..."

**Load cleanup configuration:**

```bash
CLEANUP_ENABLED=$(echo "$CONFIG" | node -e "
  const c = JSON.parse(require('fs').readFileSync('/dev/stdin','utf8'));
  console.log(c.cleanup.enabled !== false);
")
USE_TRASH=$(echo "$CONFIG" | node -e "
  const c = JSON.parse(require('fs').readFileSync('/dev/stdin','utf8'));
  console.log(c.cleanup.use_trash !== false);
")
BACKUP_ENABLED=$(echo "$CONFIG" | node -e "
  const c = JSON.parse(require('fs').readFileSync('/dev/stdin','utf8'));
  console.log(c.cleanup.backup_before_delete !== false);
")
BACKUP_DIR=$(echo "$CONFIG" | node -e "
  const c = JSON.parse(require('fs').readFileSync('/dev/stdin','utf8'));
  console.log(c.cleanup.backup_dir || './.backup');
")
```

#### 7a: Pre-Cleanup Verification

Before deleting ANY local files, verify that BOTH the PDF upload (Phase 6d) AND the note upload (Phase 6e) returned `code: 0`:

```
Checklist:
[ ] Phase 6d: add_knowledge for PDF returned code=0
[ ] Phase 6e: add_knowledge for note returned code=0
```

**If EITHER failed:**
- **DO NOT delete** any local files
- Keep PDF and Markdown files on disk
- Report: "⚠️ 部分上传失败，本地文件已保留。PDF: {path}, MD: {path}。请手动处理。"

**If BOTH succeeded:**
- Proceed to Phase 7b cleanup

#### 7b: Backup Files (if enabled)

```bash
if [ "$BACKUP_ENABLED" = "true" ]; then
  mkdir -p "$BACKUP_DIR"
  cp "$PDF_FILE" "$BACKUP_DIR/" 2>/dev/null || true
  cp "$MD_FILE" "$BACKUP_DIR/" 2>/dev/null || true
  echo "📦 文件已备份到: $BACKUP_DIR"
fi
```

#### 7c: Delete Local Files

```bash
if [ "$CLEANUP_ENABLED" = "true" ]; then
  if [ "$USE_TRASH" = "true" ]; then
    # Use system trash
    if command -v gio &> /dev/null; then
      # Linux
      gio trash "$PDF_FILE" "$MD_FILE" 2>/dev/null || rm -f "$PDF_FILE" "$MD_FILE"
    elif command -v trash &> /dev/null; then
      # macOS
      trash "$PDF_FILE" "$MD_FILE"
    else
      # Fallback to rm
      rm -f "$PDF_FILE" "$MD_FILE"
    fi
  else
    # Direct delete
    rm -f "$PDF_FILE" "$MD_FILE"
  fi
  
  # Clean up other temp files
  rm -f "$OUTPUT_DIR/article_summary.md"
  rm -f "$OUTPUT_DIR/article.html"
fi
```

Report progress: "🗑️ 本地临时文件已清理"

**Do NOT delete** `.workbuddy/` directory or any configuration files.

### Phase 8: Non-Journal Article Handling

Report progress: "📰 非期刊文章，正在创建笔记..."

1. Extract the full content via WebFetch
2. Generate a structured summary with:
   - Title
   - Source (公众号名称)
   - Summary body
   - 5-10 relevant tags
3. Create a note via `import_doc`
4. Add to knowledge base via `add_knowledge` (media_type=11)
5. Tag with general categories (e.g. `科普`, `行业动态`, `技术方法`, `综述翻译`)

### Phase 9: Chinese Journal Article Handling

Report progress: "🇨🇳 中文期刊文章，正在创建笔记（跳过 PDF 下载）..."

When an article describes a paper published in a Chinese-language or Chinese-publisher journal:

1. Extract the full content via WebFetch
2. Generate a structured summary with the same template as Phase 5, but:
   - Use "中文期刊" tag alongside domain/technique tags
   - Keep the DOI link for reference in the note body
   - Note: "中文期刊，未尝试 PDF 下载"
3. Create a note via `import_doc`
4. Add to knowledge base via `add_knowledge` (media_type=11)
5. Skips Phases 3, 4, 6c, 7 entirely (no PDF operations)

**Rationale:** scansci-pdf has poor coverage for Chinese journals. Skipping the download avoids unnecessary failures and saves time. The DOI reference in the note allows manual access if needed.

> If the article mentions BOTH Chinese and English journals, the English journal takes priority — follow the academic pipeline (Phases 3-7).

## Error Recovery

| Situation | Action |
|-----------|--------|
| config.json not found | Show setup instructions, exit |
| Knowledge base ID not configured | Show configuration guide, exit |
| ima credentials not configured | Show credential setup guide, exit |
| WebFetch fails (404/403) | Inform user, ask for alternative link |
| scansci-pdf not found | Show installation instructions, exit |
| scansci-pdf download fails | Try default strategy; if still fails, create note only, inform user |
| markitdown not found | Show installation instructions, exit |
| markitdown severely corrupted | Discard MD, use WebFetch content only for note |
| COS upload fails | Retry once; if still fails, keep local PDF, inform user |
| add_knowledge fails | Check error code, fix parameters, retry once |
| ima API auth fails | Check credentials, inform user if expired |
| DOI dedup finds existing paper | Skip PDF upload, create/update note only |
| Partial upload (one succeeded, one failed) | Keep ALL local files; do NOT delete; inform user which part failed |
| Phase 7 pre-cleanup check fails | Keep local files, inform user with file paths |

## Results Presentation

After completion, present a summary table (shown incrementally as each phase completes):

| 步骤 | 状态 |
|------|------|
| ⚙️ 配置 | ✅ (KB: {knowledge_base_name}) |
| 📡 抓取文章 | ✅ (来源: {公众号}) |
| 📄 分类 | {期刊论文/预印本/中文期刊/非期刊} ({identifier}) |
| 📥 PDF下载 | ✅ ({filename}, {size}KB) / 跳过(中文期刊/非期刊) |
| 📝 Markdown转换 | {Good/Partial/Severe/跳过} |
| 📓 笔记创建 | ✅ (note_id) |
| 📕 PDF上传至知识库 | ✅ / 已存在(跳过) / 跳过 |
| 🏷️ 标签提取 | {N} 个标签 |
| 🔗 笔记-PDF关联 | 已关联 / 无PDF |
| 🗑️ 本地清理 | ✅ / 已备份 |

## Knowledge Base Structure

Target KB: **{knowledge_base_name}** (`{knowledge_base_id}`)

```
{knowledge_base_name}/
├── 📄 笔记: 文章总结A (含 PDF 引用: {pdf_folder_name}/paperA.pdf)
├── 📄 笔记: 文章总结B
├── 📄 笔记: 非期刊文章总结
├── 📁 {pdf_folder_name}/           ← dedicated folder (auto-created)
│   ├── Anderson2026_Combined.pdf
│   ├── Guo2026_Group.pdf
│   └── ...
└── ...
```

**Fallback (if folder creation unsupported):**

```
{knowledge_base_name}/
├── 📄 笔记A
├── 📄 笔记B
├── 📄 [PDF] Anderson2026_Combined.pdf    ← [PDF] prefix for grouping
├── 📄 [PDF] Guo2026_Group.pdf
└── ...
```

In fallback mode, all PDFs can be found by searching `[PDF]` in the knowledge base.

## Progress Reporting Standards

At EACH phase transition, output a one-line status to the user:

```
⚙️ 配置...       ✅ (KB: {knowledge_base_name})
📡 抓取文章...   ✅
📄 分类...       期刊论文 (DOI: 10.1038/...)
📥 下载PDF...    ✅ Anderson2026_Combined.pdf (5.2 MB)
📝 Markdown...   Good
📓 笔记生成...   ✅
📕 PDF上传...    ✅
🏷️ 标签...       15 个标签
🗑️ 清理...       ✅
```

This gives the user visibility into progress without being overly verbose.

## Important Notes

- **Configuration is required** — always check config.json before proceeding
- **DOI is THE primary identifier** — extract it first with regex, use for dedup, downloads, and cross-references
- **arXiv ID is EQUIVALENT to DOI** — `\d{4}\.\d{4,6}` format goes through the same academic pipeline via scansci-pdf
- **Chinese journals = note only** — no PDF download attempt; scansci-pdf has poor coverage. DOI reference in the note for manual access
- **Preprints are academic papers** — handle identically to English journal papers for download + upload purposes, but tag distinctly
- **Markdown quality is NOT guaranteed** — always validate before relying on converted text; have a degradation path
- **Dedup before upload** — search by DOI + filename prefix to avoid duplicate PDF entries
- **Always** save the complete BibTeX citation returned by scansci-pdf into the note
- **Never** delete the `.workbuddy/` directory or any configuration files
- **Always** verify download file size (>min_file_size_kb for real PDFs; <10KB indicates an HTML error page)
- For very large PDFs (>max_file_size_mb), skip markitdown conversion entirely
- When the note mentions the PDF filename, use the exact filename as stored in ima for searchability
- **Do NOT** use `scihub_enabled`, `use_tor`, or `use_vpnsci` unless the user explicitly requests it

## Troubleshooting

See [references/troubleshooting.md](references/troubleshooting.md) for detailed troubleshooting guide.

## License

MIT License - See [LICENSE](LICENSE) for details

## Contributing

See [README.md](README.md) for contribution guidelines.
