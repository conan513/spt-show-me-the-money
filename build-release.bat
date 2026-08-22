@echo off
setlocal EnableDelayedExpansion

:: ============================================================
::  spt-show-me-the-money  --  Release Build Script
::  Builds Server + Client in Release mode, then creates a
::  versioned ZIP archive ready for distribution.
::
::  Output structure inside the ZIP:
::    SPT\user\mods\com.swiftxp.spt.showmethemoney\
::      SwiftXP.SPT.ShowMeTheMoney.Server.dll
::    BepInEx\plugins\com.swiftxp.spt.showmethemoney\
::      SwiftXP.SPT.ShowMeTheMoney.Client.dll
:: ============================================================

set "ROOT=%~dp0"
set "ROOT=%ROOT:~0,-1%"

set "SERVER_PROJ=%ROOT%\Sources\Server\SwiftXP.SPT.ShowMeTheMoney.Server.csproj"
set "CLIENT_PROJ=%ROOT%\Sources\Client\SwiftXP.SPT.ShowMeTheMoney.Client.csproj"

set "MOD_ID=com.swiftxp.spt.showmethemoney"
set "PUBLISH_ROOT=%ROOT%\Publish"
set "SERVER_OUT=%PUBLISH_ROOT%\SPT\user\mods\%MOD_ID%"
set "CLIENT_OUT=%PUBLISH_ROOT%\BepInEx\plugins\%MOD_ID%"

echo.
echo ============================================================
echo   Show Me The Money  ^|  Release Build
echo ============================================================
echo.

:: ?? 1. Clean old Publish output ??????????????????????????????
echo [1/5] Cleaning previous Publish output...
if exist "%PUBLISH_ROOT%" rmdir /s /q "%PUBLISH_ROOT%"
mkdir "%SERVER_OUT%"
mkdir "%CLIENT_OUT%"

:: ?? 2. Build SERVER (net10.0) ?????????????????????????????????
::  We use `dotnet build` (not publish) to avoid the
::  GenerateLicenseFile MSBuild target that requires
::  dotnet-project-licenses to be installed.
echo.
echo [2/5] Building Server (net10.0, Release)...
dotnet build "%SERVER_PROJ%" ^
    --configuration Release ^
    -p:TreatWarningsAsErrors=false ^
    -p:EnforceCodeStyleInBuild=false

if errorlevel 1 (
    echo.
    echo [ERROR] Server build failed.
    exit /b 1
)

set "SERVER_BIN=%ROOT%\Sources\Server\bin\Release\net10.0"
copy /y "%SERVER_BIN%\SwiftXP.SPT.ShowMeTheMoney.Server.dll" "%SERVER_OUT%\" >nul
echo   Server DLL -^> %SERVER_OUT%

:: ?? 3. Build CLIENT (netstandard2.1, Release) ?????????????????
echo.
echo [3/5] Building Client (netstandard2.1, Release)...
dotnet build "%CLIENT_PROJ%" ^
    --configuration Release ^
    -p:TreatWarningsAsErrors=false ^
    -p:EnforceCodeStyleInBuild=false

if errorlevel 1 (
    echo.
    echo [ERROR] Client build failed.
    exit /b 1
)

set "CLIENT_BIN=%ROOT%\Sources\Client\bin\Release\netstandard2.1"
copy /y "%CLIENT_BIN%\SwiftXP.SPT.ShowMeTheMoney.Client.dll" "%CLIENT_OUT%\" >nul
echo   Client DLL -^> %CLIENT_OUT%

:: ?? 4. Read version from built Client DLL ????????????????????
echo.
echo [4/5] Reading version...
for /f "delims=" %%V in ('powershell -NoProfile -Command ^
    "[System.Reflection.AssemblyName]::GetAssemblyName('%CLIENT_BIN%\SwiftXP.SPT.ShowMeTheMoney.Client.dll').Version.ToString(3)"') do (
    set "MOD_VERSION=%%V"
)
if "!MOD_VERSION!"=="" set "MOD_VERSION=0.0.0"
echo   Version: !MOD_VERSION!

:: ?? 5. Create ZIP archive ?????????????????????????????????????
echo.
echo [5/5] Creating ZIP archive...
set "ZIP_NAME=%ROOT%\%MOD_ID%-!MOD_VERSION!.zip"
if exist "!ZIP_NAME!" del /q "!ZIP_NAME!"

powershell -NoProfile -Command ^
    "Compress-Archive -Path '%PUBLISH_ROOT%\*' -DestinationPath '!ZIP_NAME!' -Force"

if errorlevel 1 (
    echo.
    echo [ERROR] ZIP creation failed.
    exit /b 1
)

echo.
echo ============================================================
echo   BUILD COMPLETE
echo   Archive : !ZIP_NAME!
echo   Version : !MOD_VERSION!
echo ============================================================
echo.

endlocal
