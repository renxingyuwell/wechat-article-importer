#!/bin/bash
# WeChat Article Importer - Configuration Validator
# 验证配置文件和依赖是否正确

set -e

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

print_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

print_success() {
    echo -e "${GREEN}[✓]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[!]${NC} $1"
}

print_error() {
    echo -e "${RED}[✗]${NC} $1"
}

# 获取脚本所在目录
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SKILL_DIR="$(dirname "$SCRIPT_DIR")"

echo ""
echo "=========================================="
echo "  配置验证"
echo "=========================================="
echo ""

ERRORS=0
WARNINGS=0

# 检查配置文件
print_info "检查配置文件..."
CONFIG_FILE="$SKILL_DIR/config.json"

if [ -f "$CONFIG_FILE" ]; then
    print_success "配置文件存在: $CONFIG_FILE"
    
    # 检查 JSON 格式
    if command -v node &> /dev/null; then
        if node -e "JSON.parse(require('fs').readFileSync('$CONFIG_FILE', 'utf8'))" 2>/dev/null; then
            print_success "配置文件 JSON 格式正确"
        else
            print_error "配置文件 JSON 格式错误"
            ERRORS=$((ERRORS + 1))
        fi
    elif command -v python3 &> /dev/null; then
        if python3 -c "import json; json.load(open('$CONFIG_FILE'))" 2>/dev/null; then
            print_success "配置文件 JSON 格式正确"
        else
            print_error "配置文件 JSON 格式错误"
            ERRORS=$((ERRORS + 1))
        fi
    else
        print_warning "无法验证 JSON 格式（需要 node 或 python3）"
        WARNINGS=$((WARNINGS + 1))
    fi
    
    # 检查必要字段
    if command -v node &> /dev/null; then
        KB_ID=$(node -e "
            const config = JSON.parse(require('fs').readFileSync('$CONFIG_FILE', 'utf8'));
            console.log(config.ima?.knowledge_base_id || '');
        " 2>/dev/null)
        
        if [ -n "$KB_ID" ] && [ "$KB_ID" != "你的知识库ID" ]; then
            print_success "知识库 ID 已配置: ${KB_ID:0:20}..."
        else
            print_error "知识库 ID 未配置或使用默认值"
            ERRORS=$((ERRORS + 1))
        fi
    fi
else
    print_error "配置文件不存在: $CONFIG_FILE"
    print_info "请运行: cp config.example.json config.json"
    ERRORS=$((ERRORS + 1))
fi

echo ""

# 检查依赖工具
print_info "检查依赖工具..."

# Node.js
if command -v node &> /dev/null; then
    NODE_VERSION=$(node --version)
    NODE_MAJOR=$(echo "$NODE_VERSION" | sed 's/v//' | cut -d. -f1)
    if [ "$NODE_MAJOR" -ge 18 ]; then
        print_success "Node.js: $NODE_VERSION"
    else
        print_error "Node.js 版本过低: $NODE_VERSION (需要 >= 18)"
        ERRORS=$((ERRORS + 1))
    fi
else
    print_error "Node.js 未找到"
    ERRORS=$((ERRORS + 1))
fi

# Python
if command -v python3 &> /dev/null; then
    PYTHON_VERSION=$(python3 --version)
    PYTHON_MAJOR=$(echo "$PYTHON_VERSION" | grep -oP '\d+\.\d+' | head -1 | cut -d. -f1)
    PYTHON_MINOR=$(echo "$PYTHON_VERSION" | grep -oP '\d+\.\d+' | head -1 | cut -d. -f2)
    if [ "$PYTHON_MAJOR" -ge 3 ] && [ "$PYTHON_MINOR" -ge 10 ]; then
        print_success "Python: $PYTHON_VERSION"
    else
        print_error "Python 版本过低: $PYTHON_VERSION (需要 >= 3.10)"
        ERRORS=$((ERRORS + 1))
    fi
elif command -v python &> /dev/null; then
    PYTHON_VERSION=$(python --version)
    print_success "Python: $PYTHON_VERSION"
else
    print_error "Python 未找到"
    ERRORS=$((ERRORS + 1))
fi

# scansci-pdf
if command -v scansci-pdf &> /dev/null; then
    print_success "scansci-pdf: $(command -v scansci-pdf)"
else
    # 检查配置文件中的路径
    if command -v node &> /dev/null && [ -f "$CONFIG_FILE" ]; then
        SCANSCI_PATH=$(node -e "
            const config = JSON.parse(require('fs').readFileSync('$CONFIG_FILE', 'utf8'));
            console.log(config.paths?.scansci_pdf || '');
        " 2>/dev/null)
        
        if [ -n "$SCANSCI_PATH" ] && [ -f "$SCANSCI_PATH" ]; then
            print_success "scansci-pdf (配置路径): $SCANSCI_PATH"
        else
            print_warning "scansci-pdf 未找到（将在运行时自动查找）"
            WARNINGS=$((WARNINGS + 1))
        fi
    else
        print_warning "scansci-pdf 未找到（将在运行时自动查找）"
        WARNINGS=$((WARNINGS + 1))
    fi
fi

# markitdown
if command -v markitdown &> /dev/null; then
    print_success "markitdown: $(command -v markitdown)"
else
    print_warning "markitdown 未找到（将在运行时自动查找）"
    WARNINGS=$((WARNINGS + 1))
fi

echo ""

# 检查 ima 凭证
print_info "检查 ima 凭证..."

CREDENTIALS_OK=0

# 检查环境变量
if [ -n "$IMA_OPENAPI_CLIENTID" ] && [ -n "$IMA_OPENAPI_APIKEY" ]; then
    print_success "环境变量凭证已配置"
    CREDENTIALS_OK=1
fi

# 检查配置文件
if [ $CREDENTIALS_OK -eq 0 ]; then
    if [ -f "$HOME/.config/ima/client_id" ] && [ -f "$HOME/.config/ima/api_key" ]; then
        print_success "配置文件凭证已存在: ~/.config/ima/"
        CREDENTIALS_OK=1
    fi
fi

if [ $CREDENTIALS_OK -eq 0 ]; then
    print_error "ima 凭证未配置"
    ERRORS=$((ERRORS + 1))
fi

echo ""

# 检查 ima skill 依赖
print_info "检查 ima skill 依赖..."

# 查找 ima skill 目录
IMA_SKILL_DIR=""
for dir in \
    "$HOME/.workbuddy/skills/"*ima* \
    "$HOME/.openclaw/skills/ima-skill" \
    "$HOME/.qclaw/skills/ima-skill"; do
    if [ -d "$dir" ] && [ -f "$dir/ima_api.cjs" ]; then
        IMA_SKILL_DIR="$dir"
        break
    fi
done

if [ -n "$IMA_SKILL_DIR" ]; then
    print_success "ima skill 目录: $IMA_SKILL_DIR"
    
    # 检查关键脚本
    for script in ima_api.cjs; do
        if [ -f "$IMA_SKILL_DIR/$script" ]; then
            print_success "  $script: 存在"
        else
            print_error "  $script: 不存在"
            ERRORS=$((ERRORS + 1))
        fi
    done
    
    # 检查 knowledge-base 脚本
    KB_SCRIPTS_DIR="$IMA_SKILL_DIR/knowledge-base/scripts"
    if [ -d "$KB_SCRIPTS_DIR" ]; then
        for script in preflight-check.cjs cos-upload.cjs; do
            if [ -f "$KB_SCRIPTS_DIR/$script" ]; then
                print_success "  knowledge-base/scripts/$script: 存在"
            else
                print_warning "  knowledge-base/scripts/$script: 不存在"
                WARNINGS=$((WARNINGS + 1))
            fi
        done
    else
        print_warning "knowledge-base/scripts 目录不存在"
        WARNINGS=$((WARNINGS + 1))
    fi
else
    print_error "ima skill 目录未找到"
    print_info "请确保已安装 ima skill"
    ERRORS=$((ERRORS + 1))
fi

echo ""

# 检查输出目录
print_info "检查输出目录..."

if command -v node &> /dev/null && [ -f "$CONFIG_FILE" ]; then
    OUTPUT_DIR=$(node -e "
        const config = JSON.parse(require('fs').readFileSync('$CONFIG_FILE', 'utf8'));
        console.log(config.paths?.output_dir || './output');
    " 2>/dev/null)
    
    # 转换为绝对路径
    if [[ "$OUTPUT_DIR" == ./* ]]; then
        OUTPUT_DIR="$SKILL_DIR/$OUTPUT_DIR"
    fi
    
    if [ -d "$OUTPUT_DIR" ]; then
        print_success "输出目录存在: $OUTPUT_DIR"
    else
        print_info "输出目录不存在，将在运行时自动创建: $OUTPUT_DIR"
    fi
fi

echo ""

# 总结
echo "=========================================="
echo "  验证结果"
echo "=========================================="
echo ""

if [ $ERRORS -eq 0 ] && [ $WARNINGS -eq 0 ]; then
    print_success "所有检查通过！配置正确。"
elif [ $ERRORS -eq 0 ]; then
    print_warning "配置基本正确，但有 $WARNINGS 个警告"
    print_info "警告不会阻止运行，但可能影响某些功能"
else
    print_error "发现 $ERRORS 个错误，$WARNINGS 个警告"
    print_info "请修复错误后再使用"
fi

echo ""
exit $ERRORS
