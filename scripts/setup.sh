#!/bin/bash
# WeChat Article Importer - Setup Script
# 适用于 Linux/macOS 和 Git Bash on Windows

set -e

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# 打印带颜色的消息
print_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

print_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# 检查命令是否存在
check_command() {
    if command -v "$1" &> /dev/null; then
        print_success "$1 已安装: $(command -v "$1")"
        return 0
    else
        print_error "$1 未找到"
        return 1
    fi
}

# 获取脚本所在目录
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SKILL_DIR="$(dirname "$SCRIPT_DIR")"

echo ""
echo "=========================================="
echo "  WeChat Article Importer 安装向导"
echo "=========================================="
echo ""

# 步骤 1: 检查依赖
print_info "步骤 1/5: 检查系统依赖..."
echo ""

MISSING_DEPS=0

# 检查 Node.js
if check_command node; then
    NODE_VERSION=$(node --version)
    print_info "Node.js 版本: $NODE_VERSION"
else
    MISSING_DEPS=1
    print_warning "请安装 Node.js >= 18: https://nodejs.org/"
fi

# 检查 Python
if check_command python3; then
    PYTHON_VERSION=$(python3 --version)
    print_info "Python 版本: $PYTHON_VERSION"
elif check_command python; then
    PYTHON_VERSION=$(python --version)
    print_info "Python 版本: $PYTHON_VERSION"
else
    MISSING_DEPS=1
    print_warning "请安装 Python >= 3.10: https://python.org/"
fi

# 检查 pip
if ! check_command pip3 && ! check_command pip; then
    MISSING_DEPS=1
    print_warning "请安装 pip"
fi

echo ""

# 步骤 2: 安装 Python 包
print_info "步骤 2/5: 安装 Python 依赖..."
echo ""

install_pip_package() {
    local package=$1
    local import_name=${2:-$1}
    
    if python3 -c "import $import_name" 2>/dev/null || python -c "import $import_name" 2>/dev/null; then
        print_success "$package 已安装"
    else
        print_info "正在安装 $package..."
        if command -v pip3 &> /dev/null; then
            pip3 install "$package" --quiet
        else
            pip install "$package" --quiet
        fi
        
        if [ $? -eq 0 ]; then
            print_success "$package 安装成功"
        else
            print_error "$package 安装失败"
            MISSING_DEPS=1
        fi
    fi
}

install_pip_package "scansci-pdf" "scansci_pdf"
install_pip_package "markitdown[all]" "markitdown"

echo ""

# 步骤 3: 创建配置文件
print_info "步骤 3/5: 创建配置文件..."
echo ""

CONFIG_FILE="$SKILL_DIR/config.json"
CONFIG_EXAMPLE="$SKILL_DIR/config.example.json"

if [ -f "$CONFIG_FILE" ]; then
    print_warning "配置文件已存在: $CONFIG_FILE"
    print_info "跳过创建。如需重新创建，请先删除现有配置文件。"
else
    if [ -f "$CONFIG_EXAMPLE" ]; then
        cp "$CONFIG_EXAMPLE" "$CONFIG_FILE"
        print_success "配置文件已创建: $CONFIG_FILE"
        print_warning "请编辑配置文件，填入你的知识库 ID"
    else
        print_error "配置模板文件不存在: $CONFIG_EXAMPLE"
        MISSING_DEPS=1
    fi
fi

echo ""

# 步骤 4: 配置 ima 凭证
print_info "步骤 4/5: 检查 ima 凭证..."
echo ""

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
    print_warning "未检测到 ima 凭证"
    echo ""
    echo "请选择配置方式:"
    echo ""
    echo "方式 A: 环境变量（推荐）"
    echo "  export IMA_OPENAPI_CLIENTID=\"your_client_id\""
    echo "  export IMA_OPENAPI_APIKEY=\"your_api_key\""
    echo ""
    echo "方式 B: 配置文件"
    echo "  mkdir -p ~/.config/ima"
    echo "  echo \"your_client_id\" > ~/.config/ima/client_id"
    echo "  echo \"your_api_key\" > ~/.config/ima/api_key"
    echo ""
    echo "获取凭证: https://ima.qq.com/agent-interface"
    echo ""
fi

# 步骤 5: 验证配置
print_info "步骤 5/5: 验证配置..."
echo ""

VALIDATE_SCRIPT="$SKILL_DIR/scripts/validate-config.sh"

if [ -f "$VALIDATE_SCRIPT" ]; then
    bash "$VALIDATE_SCRIPT"
else
    print_warning "验证脚本不存在，跳过验证"
fi

# 完成
echo ""
echo "=========================================="
echo "  安装完成！"
echo "=========================================="
echo ""

if [ $MISSING_DEPS -eq 0 ]; then
    print_success "所有依赖已安装"
else
    print_warning "部分依赖缺失，请查看上面的提示"
fi

echo ""
echo "下一步:"
echo "1. 编辑配置文件: $CONFIG_FILE"
echo "2. 填入你的知识库 ID"
echo "3. 配置 ima 凭证（如果还没有）"
echo "4. 发送微信文章链接给 AI 助手测试"
echo ""
echo "详细文档: $SKILL_DIR/README.md"
echo ""
