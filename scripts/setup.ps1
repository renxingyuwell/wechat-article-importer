# WeChat Article Importer - Setup Script (Windows PowerShell)
# 适用于 Windows PowerShell 5.1+

#Requires -Version 5.1

param(
    [switch]$Minimal  # 跳过可选依赖
)

$ErrorActionPreference = "Continue"

# 颜色函数
function Write-Info {
    param([string]$Message)
    Write-Host "[INFO] $Message" -ForegroundColor Blue
}

function Write-Success {
    param([string]$Message)
    Write-Host "[SUCCESS] $Message" -ForegroundColor Green
}

function Write-Warning {
    param([string]$Message)
    Write-Host "[WARNING] $Message" -ForegroundColor Yellow
}

function Write-Error {
    param([string]$Message)
    Write-Host "[ERROR] $Message" -ForegroundColor Red
}

# 检查命令是否存在
function Test-Command {
    param([string]$Command)
    $null = Get-Command $Command -ErrorAction SilentlyContinue
    return $?
}

# 获取脚本目录
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$SkillDir = Split-Path -Parent $ScriptDir

Write-Host ""
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host "  WeChat Article Importer 安装向导" -ForegroundColor Cyan
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host ""

# 步骤 1: 检查依赖
Write-Info "步骤 1/5: 检查系统依赖..."
Write-Host ""

$MissingDeps = 0

# 检查 Node.js
if (Test-Command "node") {
    $NodeVersion = node --version
    Write-Success "Node.js 已安装: $NodeVersion"
} else {
    $MissingDeps = 1
    Write-Warning "请安装 Node.js >= 18: https://nodejs.org/"
}

# 检查 Python
$PythonCmd = $null
if (Test-Command "python") {
    $PythonCmd = "python"
    $PythonVersion = python --version
    Write-Success "Python 已安装: $PythonVersion"
} elseif (Test-Command "python3") {
    $PythonCmd = "python3"
    $PythonVersion = python3 --version
    Write-Success "Python 已安装: $PythonVersion"
} else {
    $MissingDeps = 1
    Write-Warning "请安装 Python >= 3.10: https://python.org/"
}

# 检查 pip
$PipCmd = $null
if (Test-Command "pip") {
    $PipCmd = "pip"
} elseif (Test-Command "pip3") {
    $PipCmd = "pip3"
} else {
    $MissingDeps = 1
    Write-Warning "请安装 pip"
}

Write-Host ""

# 步骤 2: 安装 Python 包
Write-Info "步骤 2/5: 安装 Python 依赖..."
Write-Host ""

function Install-PipPackage {
    param(
        [string]$Package,
        [string]$ImportName = $Package
    )
    
    if ($PythonCmd) {
        $TestResult = & $PythonCmd -c "import $ImportName" 2>&1
        if ($LASTEXITCODE -eq 0) {
            Write-Success "$Package 已安装"
        } else {
            Write-Info "正在安装 $Package..."
            & $PipCmd install $Package --quiet
            if ($LASTEXITCODE -eq 0) {
                Write-Success "$Package 安装成功"
            } else {
                Write-Error "$Package 安装失败"
                $script:MissingDeps = 1
            }
        }
    } else {
        Write-Warning "无法安装 $Package - Python 未找到"
    }
}

Install-PipPackage -Package "scansci-pdf" -ImportName "scansci_pdf"
Install-PipPackage -Package "markitdown[all]" -ImportName "markitdown"

Write-Host ""

# 步骤 3: 创建配置文件
Write-Info "步骤 3/5: 创建配置文件..."
Write-Host ""

$ConfigFile = Join-Path $SkillDir "config.json"
$ConfigExample = Join-Path $SkillDir "config.example.json"

if (Test-Path $ConfigFile) {
    Write-Warning "配置文件已存在: $ConfigFile"
    Write-Info "跳过创建。如需重新创建，请先删除现有配置文件。"
} else {
    if (Test-Path $ConfigExample) {
        Copy-Item $ConfigExample $ConfigFile
        Write-Success "配置文件已创建: $ConfigFile"
        Write-Warning "请编辑配置文件，填入你的知识库 ID"
    } else {
        Write-Error "配置模板文件不存在: $ConfigExample"
        $MissingDeps = 1
    }
}

Write-Host ""

# 步骤 4: 配置 ima 凭证
Write-Info "步骤 4/5: 检查 ima 凭证..."
Write-Host ""

$CredentialsOk = $false

# 检查环境变量
if ($env:IMA_OPENAPI_CLIENTID -and $env:IMA_OPENAPI_APIKEY) {
    Write-Success "环境变量凭证已配置"
    $CredentialsOk = $true
}

# 检查配置文件
if (-not $CredentialsOk) {
    $ClientIdFile = Join-Path $env:USERPROFILE ".config\ima\client_id"
    $ApiKeyFile = Join-Path $env:USERPROFILE ".config\ima\api_key"
    
    if ((Test-Path $ClientIdFile) -and (Test-Path $ApiKeyFile)) {
        Write-Success "配置文件凭证已存在: ~/.config/ima/"
        $CredentialsOk = $true
    }
}

if (-not $CredentialsOk) {
    Write-Warning "未检测到 ima 凭证"
    Write-Host ""
    Write-Host "请选择配置方式:" -ForegroundColor Yellow
    Write-Host ""
    Write-Host "方式 A: 环境变量（推荐）" -ForegroundColor Yellow
    Write-Host '  $env:IMA_OPENAPI_CLIENTID = "your_client_id"'
    Write-Host '  $env:IMA_OPENAPI_APIKEY = "your_api_key"'
    Write-Host ""
    Write-Host "方式 B: 配置文件" -ForegroundColor Yellow
    Write-Host "  mkdir ~/.config/ima -Force"
    Write-Host '  "your_client_id" | Out-File ~/.config/ima/client_id -Encoding UTF8'
    Write-Host '  "your_api_key" | Out-File ~/.config/ima/api_key -Encoding UTF8'
    Write-Host ""
    Write-Host "获取凭证: https://ima.qq.com/agent-interface" -ForegroundColor Cyan
    Write-Host ""
}

# 步骤 5: 验证配置
Write-Info "步骤 5/5: 验证配置..."
Write-Host ""

$ValidateScript = Join-Path $SkillDir "scripts\validate-config.sh"

if (Test-Path $ValidateScript) {
    # 在 Windows 上运行 bash 脚本需要 Git Bash 或 WSL
    if (Test-Command "bash") {
        bash $ValidateScript
    } else {
        Write-Warning "无法运行验证脚本（需要 bash）"
        Write-Info "请手动验证配置文件: $ConfigFile"
    }
} else {
    Write-Warning "验证脚本不存在，跳过验证"
}

# 完成
Write-Host ""
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host "  安装完成！" -ForegroundColor Cyan
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host ""

if ($MissingDeps -eq 0) {
    Write-Success "所有依赖已安装"
} else {
    Write-Warning "部分依赖缺失，请查看上面的提示"
}

Write-Host ""
Write-Host "下一步:" -ForegroundColor Yellow
Write-Host "1. 编辑配置文件: $ConfigFile"
Write-Host "2. 填入你的知识库 ID"
Write-Host "3. 配置 ima 凭证（如果还没有）"
Write-Host "4. 发送微信文章链接给 AI 助手测试"
Write-Host ""
Write-Host "详细文档: $(Join-Path $SkillDir 'README.md')" -ForegroundColor Cyan
Write-Host ""
