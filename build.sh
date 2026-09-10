#!/usr/bin/env bash
set -euo pipefail

# ANSI color codes
CYAN='\033[0;36m'
YELLOW='\033[1;33m'
GREEN='\033[0;32m'
RED='\033[0;31m'
GRAY='\033[0;90m'
NC='\033[0m' # No Color

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SERVER_PROJ="${SCRIPT_DIR}/Sources/Server/SwiftXP.SPT.ShowMeTheMoney.Server.csproj"
CLIENT_PROJ="${SCRIPT_DIR}/Sources/Client/SwiftXP.SPT.ShowMeTheMoney.Client.csproj"

MOD_ID="com.swiftxp.spt.showmethemoney"
PUBLISH_ROOT="${SCRIPT_DIR}/Publish"
DIST_DIR="${SCRIPT_DIR}/dist"
DEFAULT_SPT_PATH="${SPT_INSTALL_PATH:-/home/conan/Games/Heroic/Prefixes/Escape From Tarkov/drive_c/Games/SPP-Tarkov}"

CONFIGURATION="Release"
CLEAN=false
NO_DEPLOY=false
SPT_PATH="${DEFAULT_SPT_PATH}"

usage() {
    cat <<EOF
spt-show-me-the-money Linux Build & Package Script

Usage:
  ./build.sh [options]

Options:
  -c, --configuration <Config>  Build configuration: 'Release' (default) or 'Debug'
  --clean                       Performs a clean build (removes bin, obj, and Publish folders)
  --no-deploy                   Skips copying to the SPT game folder
  --spt-path <Path>             Target SPT installation path (default: '${DEFAULT_SPT_PATH}')
  -h, --help                    Show this help message
EOF
}

# Parse command-line arguments
while [[ $# -gt 0 ]]; do
    case "$1" in
        -c|--configuration)
            CONFIGURATION="$2"
            shift 2
            ;;
        --clean)
            CLEAN=true
            shift
            ;;
        --no-deploy)
            NO_DEPLOY=true
            shift
            ;;
        --spt-path)
            SPT_PATH="$2"
            shift 2
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            echo -e "${RED}[ERROR] Unknown option: $1${NC}" >&2
            usage
            exit 1
            ;;
    esac
done

# Extract version from csproj or AppMetadata.cs
VERSION=$(grep -oP '(?<=<Version>)[^<]+' "${CLIENT_PROJ}" 2>/dev/null || echo "3.0.2")

echo -e "${CYAN}============================================================${NC}"
echo -e "${CYAN}     Show Me The Money  |  Linux Release Builder            ${NC}"
echo -e "${CYAN}     Version: v${VERSION}                                      ${NC}"
echo -e "${CYAN}============================================================${NC}"
echo -e "${GRAY}Configuration : ${CONFIGURATION}${NC}"

# 1. Clean if requested
if [ "$CLEAN" = true ]; then
    echo -e "\n${YELLOW}[1/5] Cleaning previous build output...${NC}"
    rm -rf "${PUBLISH_ROOT}" "${DIST_DIR}"
    rm -rf "${SCRIPT_DIR}/Sources/Server/bin" "${SCRIPT_DIR}/Sources/Server/obj"
    rm -rf "${SCRIPT_DIR}/Sources/Client/bin" "${SCRIPT_DIR}/Sources/Client/obj"
    echo -e "${GREEN}Clean completed.${NC}"
else
    echo -e "\n${GRAY}[1/5] Skipping clean (use --clean to force).${NC}"
fi

# 2. Build Server
echo -e "\n${YELLOW}[2/5] Building Server (${CONFIGURATION})...${NC}"
dotnet build "${SERVER_PROJ}" \
    --configuration "${CONFIGURATION}" \
    -p:TreatWarningsAsErrors=false \
    -p:EnforceCodeStyleInBuild=false \
    --nologo -v minimal

SERVER_BIN="${SCRIPT_DIR}/Sources/Server/bin/${CONFIGURATION}/net10.0"
SERVER_DLL="${SERVER_BIN}/SwiftXP.SPT.ShowMeTheMoney.Server.dll"

if [ ! -f "${SERVER_DLL}" ]; then
    echo -e "${RED}[ERROR] Server DLL not found at: ${SERVER_DLL}${NC}" >&2
    exit 1
fi

# 3. Build Client
echo -e "\n${YELLOW}[3/5] Building Client (${CONFIGURATION})...${NC}"
dotnet build "${CLIENT_PROJ}" \
    --configuration "${CONFIGURATION}" \
    -p:TreatWarningsAsErrors=false \
    -p:EnforceCodeStyleInBuild=false \
    --nologo -v minimal

CLIENT_BIN="${SCRIPT_DIR}/Sources/Client/bin/${CONFIGURATION}/netstandard2.1"
CLIENT_DLL="${CLIENT_BIN}/SwiftXP.SPT.ShowMeTheMoney.Client.dll"

if [ ! -f "${CLIENT_DLL}" ]; then
    echo -e "${RED}[ERROR] Client DLL not found at: ${CLIENT_DLL}${NC}" >&2
    exit 1
fi

echo -e "${GREEN}Build succeeded!${NC}"

# 4. Prepare Staging
echo -e "\n${YELLOW}[4/5] Staging release package...${NC}"
mkdir -p "${DIST_DIR}"
rm -rf "${PUBLISH_ROOT}"

SERVER_OUT="${PUBLISH_ROOT}/SPT/user/mods/${MOD_ID}"
CLIENT_OUT="${PUBLISH_ROOT}/BepInEx/plugins/${MOD_ID}"

mkdir -p "${SERVER_OUT}" "${CLIENT_OUT}"

cp -f "${SERVER_DLL}" "${SERVER_OUT}/"
cp -f "${CLIENT_DLL}" "${CLIENT_OUT}/"

# 5. Create ZIP Archive
echo -e "\n${YELLOW}[5/5] Creating ZIP archive...${NC}"

create_zip() {
    local src_dir="$1"
    local dest_zip="$2"
    if command -v 7z &> /dev/null; then
        (cd "$src_dir" && 7z a -tzip -bso0 -bsp0 "$dest_zip" .)
    elif command -v zip &> /dev/null; then
        (cd "$src_dir" && zip -r -q "$dest_zip" .)
    else
        python3 -c "import shutil, sys; shutil.make_archive(sys.argv[2].removesuffix('.zip'), 'zip', sys.argv[1])" "$src_dir" "$dest_zip"
    fi
}

ZIP_NAME="${MOD_ID}-${VERSION}.zip"
ZIP_PATH="${DIST_DIR}/${ZIP_NAME}"
rm -f "${ZIP_PATH}"

create_zip "${PUBLISH_ROOT}" "${ZIP_PATH}"
echo -e "${GREEN}Release package created: dist/${ZIP_NAME}${NC}"
ls -lh "${ZIP_PATH}"

# 6. Deploy to SPT folder if exists
if [ "$NO_DEPLOY" = false ]; then
    if [ -d "${SPT_PATH}/BepInEx/plugins" ] || [ -d "${SPT_PATH}/user/mods" ]; then
        echo -e "\n${YELLOW}[Deploy] Deploying to SPT install at ${SPT_PATH}...${NC}"
        mkdir -p "${SPT_PATH}/BepInEx/plugins/${MOD_ID}"
        cp -f "${CLIENT_DLL}" "${SPT_PATH}/BepInEx/plugins/${MOD_ID}/"

        if [ -d "${SPT_PATH}/SPT/user/mods" ]; then
            mkdir -p "${SPT_PATH}/SPT/user/mods/${MOD_ID}"
            cp -f "${SERVER_DLL}" "${SPT_PATH}/SPT/user/mods/${MOD_ID}/"
        elif [ -d "${SPT_PATH}/user/mods" ]; then
            mkdir -p "${SPT_PATH}/user/mods/${MOD_ID}"
            cp -f "${SERVER_DLL}" "${SPT_PATH}/user/mods/${MOD_ID}/"
        fi
        echo -e "${GREEN}[Deploy] Successfully deployed to SPT folders.${NC}"
    else
        echo -e "\n${GRAY}[Deploy] SPT game folder not detected at '${SPT_PATH}'. Skipped deployment.${NC}"
    fi
fi

echo -e "\n${CYAN}============================================================${NC}"
echo -e "${CYAN}                     BUILD SUCCESSFUL!                      ${NC}"
echo -e "${CYAN}============================================================${NC}"
