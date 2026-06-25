# ima Knowledge Base Configuration Reference

This document describes how to configure the ima knowledge base backend.

## Target Knowledge Base

| Field | Value |
|-------|-------|
| Name | Configured in `config.json` → `ima.knowledge_base_name` |
| OpenAPI KB ID | Configured in `config.json` → `ima.knowledge_base_id` |

> **Note:** The KB ID is a Base64-encoded string obtained from the ima console.

## Credential Locations

Credentials are resolved in priority order:

1. **Environment variables** (highest priority)
   - `IMA_OPENAPI_CLIENTID`
   - `IMA_OPENAPI_APIKEY`

2. **Config files**
   - `~/.config/ima/client_id`
   - `~/.config/ima/api_key`

3. **Obtain credentials:** Visit https://ima.qq.com/agent-interface

## API Base URL

- `https://ima.qq.com`

## ima Skill Directory

The importer relies on the [ima-skill](https://github.com/nicepkg/ima) for API access. The directory is auto-detected from the following locations:

| Platform | Path |
|----------|------|
| WorkBuddy | `~/.workbuddy/skills/skill_*/` |
| OpenClaw | `~/.openclaw/skills/ima-skill/` |
| qclaw | `~/.qclaw/skills/ima-skill/` |

You can also specify it manually in `config.json` → `paths.ima_skill_dir`.

## DOI Extraction Regex

```
Primary: \b(10\.\d{4,}/[^\s"'<>]+)\b
Cleanup: strip trailing [.,;:)}\]>] characters
```

## Folder Strategy

### Primary: Dedicated PDF Folder

Search for a folder named (configured in `config.json` → `ima.pdf_folder_name`) in the knowledge base. Use its `media_id` as `folder_id` in API calls.

```bash
node "$IMA_SKILL_DIR/ima_api.cjs" "openapi/wiki/v1/search_knowledge" \
  '{"query":"<folder_name>","knowledge_base_id":"<kb_id>","cursor":""}' "$OPTS"
```

Filter results for entries matching the folder name. Extract its `media_id`.

### Fallback: [PDF] Prefix

If folder creation is not supported by the ima API, use `[PDF] ` prefix on all PDF titles:

- Upload PDFs to knowledge base root
- Title format: `[PDF] AuthorYear_ShortTitle.pdf`
- Searchable via query `[PDF]` in ima
- Note cross-reference uses the full `[PDF]` prefixed filename

## Dedup Workflow

### Step 1: Search by DOI
```bash
node "$IMA_SKILL_DIR/ima_api.cjs" "openapi/wiki/v1/search_knowledge" \
  '{"query":"<DOI>","knowledge_base_id":"<kb_id>","cursor":""}' "$OPTS"
```

### Step 2: Search by filename prefix (fallback)
```bash
node "$IMA_SKILL_DIR/ima_api.cjs" "openapi/wiki/v1/search_knowledge" \
  '{"query":"<FirstAuthor><Year>","knowledge_base_id":"<kb_id>","cursor":""}' "$OPTS"
```

### Step 3: Decision
- If DOI match found → PDF exists, skip upload
- If filename match found → PDF exists, skip upload
- If neither → proceed with upload

## Quality Validation Reference

### Markitdown output quality levels

| Level | Line 1-100 indicators | MD size | Action |
|-------|----------------------|---------|--------|
| Good | Legible abstract, minimal garbage | >2KB | Full enrichment |
| Partial | Some sections readable, 20-40% garbage | 1-2KB | Cross-ref with WebFetch |
| Severe | Dominated by "ARTICLE IN PRESS"/column fragments | <1KB | Discard, WebFetch only |

### Garbage detection keywords
- "ARTICLE IN PRESS" appearing >5 times in first 100 lines
- Single-letter column artifacts: "S E R P N I E L C I T R A"
- Lines with only numbers (page numbers)
- Empty lines >60% of content

## Common API Patterns

### Upload PDF (with folder if exists)
```
check_repeated_names → folder_id: <pdf_folder_id> (if available)
create_media → folder_id: <pdf_folder_id> (if available)
cos-upload.cjs
add_knowledge → folder_id: <pdf_folder_id> (if available)
```

### Upload Note
```
import_doc → content_format: 1 (Markdown)
add_knowledge → media_type: 11
```

## Error Codes Reference

| Code | Meaning | Action |
|------|---------|--------|
| 200002 | Missing auth | Check ~/.config/ima/ files or env vars |
| 220004 | Invalid KB ID | Verify KB ID in config.json |
| 0 | Success | Continue |

## Runtime Binary Paths

All binary paths are auto-detected from `PATH` or can be manually configured in `config.json` → `paths`:

| Binary | Config Key | Auto-detect |
|--------|-----------|-------------|
| Node.js | `paths.node` | `which node` |
| Python | `paths.python` | `which python3` / `which python` |
| markitdown | `paths.markitdown` | `which markitdown` |
| scansci-pdf | `paths.scansci_pdf` | `which scansci-pdf` |
| ima_api.cjs | `paths.ima_skill_dir` | Auto-detect from platform skill dirs |
