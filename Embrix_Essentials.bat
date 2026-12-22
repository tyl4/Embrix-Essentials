@echo off
:: ============================================================================
::  EMBRIX ESSENTIALS                                  (c) 2026 Embrix Services
::  Downloads and installs the runtimes Windows games and apps depend on.
::
::  - Every file comes straight from Microsoft's own servers.
::  - Every file is verified before it runs (known SHA-256, or a valid
::    Microsoft digital signature). Anything that fails is deleted, not run.
::  - Never restarts the PC by itself.
::
::  Optional:  "Embrix_Essentials.bat" /all    installs everything, no menu
:: ============================================================================

:: ---- Admin first, before anything else -------------------------------------
"%SystemRoot%\System32\fltmc.exe" >nul 2>&1
if not errorlevel 1 goto :admin
if /i "%~1"=="--elevated" goto :noadmin
set "EMBRIX_SELF=%~f0"
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -Command "$q=[char]34; try { Start-Process -FilePath $env:ComSpec -ArgumentList ('/d /s /c '+$q+$q+$env:EMBRIX_SELF+$q+' --elevated %~1'+$q) -Verb RunAs -ErrorAction Stop } catch { exit 1 }"
if errorlevel 1 goto :noadmin
exit /b 0

:noadmin
echo.
echo   Embrix Essentials needs administrator rights to install runtimes.
echo   Run it again and choose Yes on the Windows prompt.
echo.
pause
exit /b 1

:admin
setlocal EnableExtensions EnableDelayedExpansion
title Embrix Essentials
set "SYS=%SystemRoot%\System32"
:: Restart as 64-bit if a 32-bit program launched us
if defined PROCESSOR_ARCHITEW6432 (
    "%SystemRoot%\Sysnative\cmd.exe" /d /s /c ""%~f0" %*"
    exit /b
)
set "PS=%SYS%\WindowsPowerShell\v1.0\powershell.exe"
set "PSModulePath="
set "ARG=%~1"
if /i "%ARG%"=="--elevated" set "ARG=%~2"

:: ---- Theme (Embrix pink on charcoal) ---------------------------------------
mode con cols=100 lines=50 >nul 2>&1
for /f %%a in ('echo prompt $E^| cmd /d') do set "E=%%a"
set "BG=%E%[48;2;19;18;23m"
set "WHT=%E%[38;2;253;230;236m"
set "PNK=%E%[38;2;244;160;184m"
set "ROS=%E%[38;2;192;96;124m"
set "MUT=%E%[38;2;160;150;162m"
set "GRN=%E%[38;2;62;207;142m"
set "RED=%E%[38;2;255;107;107m"
set "UP=%E%[1A%E%[2K"

:: ---- Compatibility ---------------------------------------------------------
set "BUILD=0"
for /f "tokens=3" %%b in ('reg query "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion" /v CurrentBuildNumber 2^>nul ^| find "REG_SZ"') do set "BUILD=%%b"
if /i not "%PROCESSOR_ARCHITECTURE%"=="AMD64" (
    set "STOPMSG=Embrix Essentials supports 64-bit Intel and AMD PCs only."
    goto :stop
)
if %BUILD% LSS 17763 (
    set "STOPMSG=Embrix Essentials needs Windows 10 version 1809 or newer, or Windows 11."
    goto :stop
)
if not exist "%SYS%\curl.exe" (
    set "STOPMSG=curl.exe is missing from this copy of Windows, so nothing can be downloaded."
    goto :stop
)

set "LOGDIR=%ProgramData%\Embrix"
set "LOG=%LOGDIR%\essentials.log"
if not exist "%LOGDIR%" md "%LOGDIR%" >nul 2>&1

if /i "%ARG%"=="/all" (
    set "PICK=1"
    goto :picked
)

:: ---- Menu ------------------------------------------------------------------
:menu
call :banner
echo   %PNK%[1]%WHT%  Install everything       %MUT%Visual C++, .NET, DirectX and game extras
echo   %PNK%[2]%WHT%  Visual C++ only          %MUT%2005 to 2026, x86 and x64
echo   %PNK%[3]%WHT%  .NET only                %MUT%.NET 8, 9, 10, 11 and Framework 3.5, 4.8.1
echo   %PNK%[4]%WHT%  DirectX and game extras  %MUT%DirectX June 2010, XNA 4.0, WebView2
echo   %PNK%[5]%WHT%  Everything + old .NET    %MUT%Adds .NET Core 3.1, .NET 5, 6 and 7
echo   %PNK%[0]%WHT%  Exit
echo.
echo   %MUT%Installs run silently. By continuing you accept Microsoft's license terms for each package.
echo.
echo   %PNK%Choose an option:%WHT%
"%SYS%\choice.exe" /c 123450 /n >nul
set "PICK=%errorlevel%"
if "%PICK%"=="6" goto :bye
if "%PICK%"=="0" goto :bye
if "%PICK%"=="255" goto :bye

:picked
set "DO_VC=" & set "DO_NET=" & set "DO_OLD=" & set "DO_DX="
if "%PICK%"=="1" set "DO_VC=1" & set "DO_NET=1" & set "DO_DX=1"
if "%PICK%"=="2" set "DO_VC=1"
if "%PICK%"=="3" set "DO_NET=1"
if "%PICK%"=="4" set "DO_DX=1"
if "%PICK%"=="5" set "DO_VC=1" & set "DO_NET=1" & set "DO_DX=1" & set "DO_OLD=1"
set /a TOTAL=0, NUM=0, N_OK=0, N_HAVE=0, N_BAD=0
if defined DO_VC  set /a TOTAL+=12
if defined DO_NET set /a TOTAL+=10
if defined DO_OLD set /a TOTAL+=8
if defined DO_DX  set /a TOTAL+=3
set "REBOOT="
for /f "delims==" %%v in ('set BAD_ 2^>nul') do set "%%v="

call :banner
echo   %MUT%Checking connection...
"%SYS%\curl.exe" -sIL -o nul --connect-timeout 15 --max-time 30 https://download.microsoft.com
if errorlevel 1 (
    echo %UP%  %RED%Can't reach Microsoft's download servers.%MUT% Check your internet connection and try again.
    echo.
    if /i "%ARG%"=="/all" exit /b 1
    pause
    goto :menu
)
set "WORK=%SystemRoot%\Temp\EmbrixEssentials_%RANDOM%%RANDOM%"
md "%WORK%" >nul 2>&1
if not exist "%WORK%\" (
    set "STOPMSG=Could not create a temporary folder in %SystemRoot%\Temp."
    goto :stop
)
echo %UP%  %MUT%Keep this window open. Clicking inside it pauses the install; press Enter to resume.
echo.
call :log "==== Started, option %PICK%, Windows build %BUILD% ===="

if defined DO_VC  call :group_vc
if defined DO_NET call :group_net
if defined DO_OLD call :group_old
if defined DO_DX  call :group_dx
goto :summary

:: ============================================================================
::  PACKAGES
::  call :pkg "Name" "file" "SHA-256, or SIG" "url" "backup url"
::  X_ARGS holds the silent switches.
:: ============================================================================
:group_vc
set "X_ARGS=/Q /C:"msiexec /i vcredist.msi /qn /norestart""
call :pkg "Visual C++ 2005 x86" "vc2005_x86.exe" "8648C5FC29C44B9112FE52F9A33F80E7FC42D10F3B5B42B2121542A13E44ADFD" "https://download.microsoft.com/download/8/B/4/8B42259F-5D70-43F4-AC2E-4B208FD8D66A/vcredist_x86.EXE"
call :pkg "Visual C++ 2005 x64" "vc2005_x64.exe" "4487570BD86E2E1AAC29DB2A1D0A91EB63361FCAAC570808EB327CD4E0E2240D" "https://download.microsoft.com/download/8/B/4/8B42259F-5D70-43F4-AC2E-4B208FD8D66A/vcredist_x64.EXE"
set "X_ARGS=/qn /norestart"
call :pkg "Visual C++ 2008 x86" "vc2008_x86.exe" "8742BCBF24EF328A72D2A27B693CC7071E38D3BB4B9B44DEC42AA3D2C8D61D92" "https://download.microsoft.com/download/5/D/8/5D8C65CB-C849-4025-8E95-C3966CAFD8AE/vcredist_x86.exe"
call :pkg "Visual C++ 2008 x64" "vc2008_x64.exe" "C5E273A4A16AB4D5471E91C7477719A2F45DDADB76C7F98A38FA5074A6838654" "https://download.microsoft.com/download/5/D/8/5D8C65CB-C849-4025-8E95-C3966CAFD8AE/vcredist_x64.exe"
set "X_ARGS=/quiet /norestart"
call :pkg "Visual C++ 2010 x86" "vc2010_x86.exe" "99DCE3C841CC6028560830F7866C9CE2928C98CF3256892EF8E6CF755147B0D8" "https://download.microsoft.com/download/1/6/5/165255E7-1014-4D0A-B094-B6A430A6BFFC/vcredist_x86.exe"
call :pkg "Visual C++ 2010 x64" "vc2010_x64.exe" "F3B7A76D84D23F91957AA18456A14B4E90609E4CE8194C5653384ED38DADA6F3" "https://download.microsoft.com/download/1/6/5/165255E7-1014-4D0A-B094-B6A430A6BFFC/vcredist_x64.exe"
set "X_ARGS=/install /quiet /norestart"
call :pkg "Visual C++ 2012 x86" "vc2012_x86.exe" "B924AD8062EAF4E70437C8BE50FA612162795FF0839479546CE907FFA8D6E386" "https://download.microsoft.com/download/1/6/B/16B06F60-3B20-4FF2-B699-5E9B7962F9AE/VSU_4/vcredist_x86.exe"
call :pkg "Visual C++ 2012 x64" "vc2012_x64.exe" "681BE3E5BA9FD3DA02C09D7E565ADFA078640ED66A0D58583EFAD2C1E3CC4064" "https://download.microsoft.com/download/1/6/B/16B06F60-3B20-4FF2-B699-5E9B7962F9AE/VSU_4/vcredist_x64.exe"
call :pkg "Visual C++ 2013 x86" "vc2013_x86.exe" "53B605D1100AB0A88B867447BBF9274B5938125024BA01F5105A9E178A3DCDBD" "https://aka.ms/highdpimfc2013x86enu" "https://download.visualstudio.microsoft.com/download/pr/10912113/5da66ddebb0ad32ebd4b922fd82e8e25/vcredist_x86.exe"
call :pkg "Visual C++ 2013 x64" "vc2013_x64.exe" "A4BBA7701E355AE29C403431F871A537897C363E215CAFE706615E270984F17C" "https://aka.ms/highdpimfc2013x64enu" "https://download.visualstudio.microsoft.com/download/pr/10912041/cee5d6bca2ddbcd039da727bf4acb48a/vcredist_x64.exe"
call :pkg "Visual C++ 2015-2026 x86" "vc14_x86.exe" "SIG" "https://aka.ms/vc14/vc_redist.x86.exe" "https://download.visualstudio.microsoft.com/download/pr/78d061c5-9ef3-42ab-98ed-3309d1095dc4/7B0117E6E20E9E349029C000A8A2715A52CF37C15B6BB697B2908E8BC7066CDF/VC_redist.x86.exe"
call :pkg "Visual C++ 2015-2026 x64" "vc14_x64.exe" "SIG" "https://aka.ms/vc14/vc_redist.x64.exe" "https://download.visualstudio.microsoft.com/download/pr/78d061c5-9ef3-42ab-98ed-3309d1095dc4/9C02C9ED120F671B900E6B9471D890E3B2414117A7E53F4AE2E855466FA2B7C9/VC_redist.x64.exe"
exit /b

:group_net
call :net35
call :net481
set "NETBASE=https://builds.dotnet.microsoft.com/dotnet/WindowsDesktop"
set "X_ARGS=/install /quiet /norestart"
:: .NET 8 and 9 have had their final release. 10 and 11 always fetch the newest patch.
for %%a in (x86 x64) do call :pkg ".NET 8 Desktop Runtime %%a"  "net8_%%a.exe"  "SIG" "%NETBASE%/8.0.34/windowsdesktop-runtime-8.0.34-win-%%a.exe"
for %%a in (x86 x64) do call :pkg ".NET 9 Desktop Runtime %%a"  "net9_%%a.exe"  "SIG" "%NETBASE%/9.0.23/windowsdesktop-runtime-9.0.23-win-%%a.exe"
for %%a in (x86 x64) do call :pkg ".NET 10 Desktop Runtime %%a" "net10_%%a.exe" "SIG" "https://aka.ms/dotnet/10.0/windowsdesktop-runtime-win-%%a.exe" "%NETBASE%/10.0.16/windowsdesktop-runtime-10.0.16-win-%%a.exe"
for %%a in (x86 x64) do call :pkg ".NET 11 Desktop Runtime %%a" "net11_%%a.exe" "SIG" "https://aka.ms/dotnet/11.0/windowsdesktop-runtime-win-%%a.exe" "%NETBASE%/11.0.1/windowsdesktop-runtime-11.0.1-win-%%a.exe"
exit /b

:group_old
set "NETBASE=https://builds.dotnet.microsoft.com/dotnet/WindowsDesktop"
set "X_ARGS=/install /quiet /norestart"
call :pkg ".NET Core 3.1 Desktop Runtime x86" "net31_x86.exe" "SIG" "https://download.visualstudio.microsoft.com/download/pr/3f353d2c-0431-48c5-bdf6-fbbe8f901bb5/542a4af07c1df5136a98a1c2df6f3d62/windowsdesktop-runtime-3.1.32-win-x86.exe"
call :pkg ".NET Core 3.1 Desktop Runtime x64" "net31_x64.exe" "SIG" "https://download.visualstudio.microsoft.com/download/pr/b92958c6-ae36-4efa-aafe-569fced953a5/1654639ef3b20eb576174c1cc200f33a/windowsdesktop-runtime-3.1.32-win-x64.exe"
for %%a in (x86 x64) do call :pkg ".NET 5 Desktop Runtime %%a" "net5_%%a.exe" "SIG" "%NETBASE%/5.0.17/windowsdesktop-runtime-5.0.17-win-%%a.exe"
for %%a in (x86 x64) do call :pkg ".NET 6 Desktop Runtime %%a" "net6_%%a.exe" "SIG" "%NETBASE%/6.0.36/windowsdesktop-runtime-6.0.36-win-%%a.exe"
for %%a in (x86 x64) do call :pkg ".NET 7 Desktop Runtime %%a" "net7_%%a.exe" "SIG" "%NETBASE%/7.0.20/windowsdesktop-runtime-7.0.20-win-%%a.exe"
exit /b

:group_dx
call :directx
set "X_ARGS=/qn /norestart"
call :pkg "XNA Framework 4.0" "xna40.msi" "2B03C130C4BB5F106B9619BEA8150201F7E982709CFE9A0CC8BDE75FF0A83B27" "https://download.microsoft.com/download/5/3/A/53A804C8-EC78-43CD-A0F0-2FB4D45603D3/xnafx40_redist.msi"
call :webview2
exit /b

:: ---- Packages that need their own handling ---------------------------------
:net35
call :begin ".NET Framework 3.5"
reg query "HKLM\SOFTWARE\Microsoft\NET Framework Setup\NDP\v3.5" /v Install 2>nul | find "0x1" >nul
if not errorlevel 1 goto :have
:: Windows 11 26H1 (build 28000) removed 3.5 as a Windows feature
if %BUILD% GEQ 28000 (
    set "WHY=get the installer at go.microsoft.com/fwlink/?LinkID=2337635"
    goto :bad
)
call :state "installing, can take a few minutes"
"%SYS%\dism.exe" /online /enable-feature /featurename:NetFx3 /all /norestart /quiet >nul 2>&1
set "RC=!errorlevel!"
goto :result

:net481
call :begin ".NET Framework 4.8.1"
set "REL=0"
for /f "tokens=3" %%r in ('reg query "HKLM\SOFTWARE\Microsoft\NET Framework Setup\NDP\v4\Full" /v Release 2^>nul ^| find "REG_DWORD"') do set /a "REL=%%r"
if !REL! GEQ 533320 goto :have
if %BUILD% LSS 19042 (
    set "WHY=needs Windows 10 20H2 or newer"
    goto :bad
)
set "X_ARGS=/q /norestart"
call :fetch "net481.exe" "C0CA2E0C9CD18A24A0A77369A13FAE2C2C4E8BC83355DD24E5DDC00F9D791FE3" "https://download.microsoft.com/download/4/b/2/cd00d4ed-ebdd-49ee-8a33-eabc3d1030e3/NDP481-x86-x64-AllOS-ENU.exe"
if errorlevel 1 goto :bad
goto :run

:directx
call :begin "DirectX June 2010 Runtime"
call :fetch "directx.exe" "SIG" "https://download.microsoft.com/download/8/4/a/84a35bf1-dafe-4ae8-82af-ad2ae20b6b14/directx_Jun2010_redist.exe"
if errorlevel 1 goto :bad
call :state "unpacking"
md "%WORK%\dx" >nul 2>&1
start "" /wait "%X_FILE%" /Q /C /T:%WORK%\dx
if not exist "%WORK%\dx\DXSETUP.exe" (
    set "WHY=could not unpack"
    goto :bad
)
set "X_FILE=%WORK%\dx\DXSETUP.exe"
set "X_ARGS=/silent"
goto :run

:webview2
call :begin "WebView2 Runtime"
reg query "HKLM\SOFTWARE\WOW6432Node\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}" /v pv 2>nul | find "REG_SZ" | find /v "0.0.0.0" >nul
if not errorlevel 1 goto :have
set "X_ARGS=/silent /install"
call :fetch "webview2.exe" "SIG" "https://go.microsoft.com/fwlink/p/?LinkId=2124703"
if errorlevel 1 goto :bad
goto :run

:: ============================================================================
::  ENGINE
:: ============================================================================
:pkg
call :begin "%~1"
call :fetch "%~2" "%~3" "%~4" "%~5"
if errorlevel 1 goto :bad
goto :run

:begin
set /a NUM+=1
set "NAME=%~1"
set "WHY="
set "PN=  !NUM!"
set "PAD=!NAME!                                        "
set "HEAD=  %ROS%[!PN:~-2!/%TOTAL%]  %WHT%!PAD:~0,38!"
echo !HEAD!%MUT%starting
title Embrix Essentials  [!NUM!/%TOTAL%]  !NAME!
exit /b

:state
echo %UP%!HEAD!%PNK%%~1...
exit /b

:: Download, then verify. Falls back to the second link if the first one fails.
:fetch
set "X_FILE=%WORK%\%~1"
set "X_HASH=%~2"
call :try "%~3"
if not errorlevel 1 exit /b 0
if "%~4"=="" exit /b 1
call :try "%~4"
exit /b

:try
call :state "downloading"
<nul set /p "=%PNK%"
"%SYS%\curl.exe" -L --fail --retry 3 --connect-timeout 20 --speed-limit 1000 --speed-time 60 -# -o "%X_FILE%" "%~1"
set "RC=!errorlevel!"
if not "!RC!"=="0" (
    set "WHY=download failed, curl code !RC!"
    call :log "!NAME!: !WHY! from %~1"
    del /f /q "%X_FILE%" >nul 2>&1
    echo.
    exit /b 1
)
:: Clear the progress bar line
<nul set /p "=%UP%"
call :state "verifying"
"%PS%" -NoProfile -ExecutionPolicy Bypass -Command "$f=$env:X_FILE; if ($env:X_HASH -ne 'SIG' -and (Get-FileHash -LiteralPath $f -Algorithm SHA256).Hash -eq $env:X_HASH) { exit 0 }; $s=Get-AuthenticodeSignature -LiteralPath $f; if ($s.Status -eq 'Valid' -and $s.SignerCertificate.Subject -match 'O=Microsoft Corporation(,|$)') { exit 0 }; exit 1" >nul 2>&1
if errorlevel 1 (
    set "WHY=failed verification, deleted without running"
    call :log "!NAME!: !WHY! from %~1"
    del /f /q "%X_FILE%" >nul 2>&1
    exit /b 1
)
exit /b 0

:run
call :state "installing"
set "TRIES=0"
:run_again
if /i "%X_FILE:~-4%"==".msi" (
    start "" /wait "%SYS%\msiexec.exe" /i "%X_FILE%" !X_ARGS!
) else (
    start "" /wait "%X_FILE%" !X_ARGS!
)
set "RC=!errorlevel!"
:: 1618 = Windows Installer is busy with something else
if "!RC!"=="1618" if !TRIES! LSS 6 (
    set /a TRIES+=1
    call :state "waiting for another installer to finish"
    "%SYS%\ping.exe" -n 16 127.0.0.1 >nul
    goto :run_again
)
del /f /q "%X_FILE%" >nul 2>&1

:result
if "!RC!"=="0"    goto :good
if "!RC!"=="3010" set "REBOOT=1" & goto :good
if "!RC!"=="1641" set "REBOOT=1" & goto :good
:: Same or newer version already installed
for %%c in (1638 5100 -2147219416 -2147219187) do if "!RC!"=="%%c" goto :have
set "WHY=installer error !RC!"
if "!RC!"=="1602" set "WHY=cancelled"
if "!RC!"=="112"  set "WHY=not enough disk space"
:: Windows Update service disabled or blocked by policy
for %%c in (1058 -2147023838 -2146498220 -2146498298 -2146498299 -2146498297 -2145124306) do if "!RC!"=="%%c" set "WHY=needs Windows Update, turn it on and retry"
goto :bad

:good
set /a N_OK+=1
echo %UP%!HEAD!%GRN%installed
call :log "!NAME!: installed, code !RC!"
exit /b 0

:have
set /a N_HAVE+=1
echo %UP%!HEAD!%MUT%already installed
call :log "!NAME!: already installed"
exit /b 0

:bad
set /a N_BAD+=1
set "BAD_!N_BAD!=!NAME!: !WHY!"
echo %UP%!HEAD!%RED%not installed
call :log "!NAME!: NOT INSTALLED, !WHY!"
exit /b 1

:log
>>"%LOG%" echo %date% %time:~0,8%  %~1
exit /b

:: ============================================================================
::  SCREENS
:: ============================================================================
:banner
echo %BG%%WHT%%E%[2J%E%[H
echo.
echo %E%[48;2;19;18;23m            %E%[48;2;253;230;236m  %E%[48;2;244;160;184m  %E%[48;2;19;18;23m
echo %E%[48;2;19;18;23m            %E%[48;2;253;230;236m  %E%[48;2;244;160;184m  %E%[48;2;19;18;23m
echo %E%[48;2;19;18;23m          %E%[48;2;253;230;236m    %E%[48;2;244;160;184m    %E%[48;2;19;18;23m            %E%[48;2;253;230;236m        %E%[48;2;19;18;23m  %E%[48;2;253;230;236m  %E%[48;2;19;18;23m      %E%[48;2;253;230;236m  %E%[48;2;19;18;23m  %E%[48;2;253;230;236m      %E%[48;2;19;18;23m    %E%[48;2;253;230;236m      %E%[48;2;19;18;23m    %E%[48;2;253;230;236m  %E%[48;2;19;18;23m  %E%[48;2;253;230;236m  %E%[48;2;19;18;23m      %E%[48;2;253;230;236m  %E%[48;2;19;18;23m
echo %E%[48;2;19;18;23m      %E%[48;2;222;136;160m    %E%[48;2;253;230;236m    %E%[48;2;244;160;184m    %E%[48;2;247;184;202m    %E%[48;2;19;18;23m        %E%[48;2;250;208;220m  %E%[48;2;19;18;23m        %E%[48;2;250;208;220m    %E%[48;2;19;18;23m  %E%[48;2;250;208;220m    %E%[48;2;19;18;23m  %E%[48;2;250;208;220m  %E%[48;2;19;18;23m    %E%[48;2;250;208;220m  %E%[48;2;19;18;23m  %E%[48;2;250;208;220m  %E%[48;2;19;18;23m    %E%[48;2;250;208;220m  %E%[48;2;19;18;23m  %E%[48;2;250;208;220m  %E%[48;2;19;18;23m    %E%[48;2;250;208;220m  %E%[48;2;19;18;23m  %E%[48;2;250;208;220m  %E%[48;2;19;18;23m
echo %E%[48;2;19;18;23m    %E%[48;2;222;136;160m        %E%[48;2;253;230;236m  %E%[48;2;244;160;184m  %E%[48;2;247;184;202m        %E%[48;2;19;18;23m      %E%[48;2;244;160;184m      %E%[48;2;19;18;23m    %E%[48;2;244;160;184m  %E%[48;2;19;18;23m  %E%[48;2;244;160;184m  %E%[48;2;19;18;23m  %E%[48;2;244;160;184m  %E%[48;2;19;18;23m  %E%[48;2;244;160;184m      %E%[48;2;19;18;23m    %E%[48;2;244;160;184m      %E%[48;2;19;18;23m    %E%[48;2;244;160;184m  %E%[48;2;19;18;23m      %E%[48;2;244;160;184m  %E%[48;2;19;18;23m
echo %E%[48;2;19;18;23m    %E%[48;2;247;184;202m          %E%[48;2;208;112;142m  %E%[48;2;188;94;122m        %E%[48;2;19;18;23m      %E%[48;2;222;136;160m  %E%[48;2;19;18;23m        %E%[48;2;222;136;160m  %E%[48;2;19;18;23m      %E%[48;2;222;136;160m  %E%[48;2;19;18;23m  %E%[48;2;222;136;160m  %E%[48;2;19;18;23m    %E%[48;2;222;136;160m  %E%[48;2;19;18;23m  %E%[48;2;222;136;160m  %E%[48;2;19;18;23m  %E%[48;2;222;136;160m  %E%[48;2;19;18;23m    %E%[48;2;222;136;160m  %E%[48;2;19;18;23m    %E%[48;2;222;136;160m  %E%[48;2;19;18;23m  %E%[48;2;222;136;160m  %E%[48;2;19;18;23m
echo %E%[48;2;19;18;23m      %E%[48;2;247;184;202m    %E%[48;2;163;66;92m    %E%[48;2;208;112;142m    %E%[48;2;188;94;122m    %E%[48;2;19;18;23m        %E%[48;2;192;96;124m        %E%[48;2;19;18;23m  %E%[48;2;192;96;124m  %E%[48;2;19;18;23m      %E%[48;2;192;96;124m  %E%[48;2;19;18;23m  %E%[48;2;192;96;124m      %E%[48;2;19;18;23m    %E%[48;2;192;96;124m  %E%[48;2;19;18;23m    %E%[48;2;192;96;124m  %E%[48;2;19;18;23m  %E%[48;2;192;96;124m  %E%[48;2;19;18;23m  %E%[48;2;192;96;124m  %E%[48;2;19;18;23m      %E%[48;2;192;96;124m  %E%[48;2;19;18;23m
echo %E%[48;2;19;18;23m          %E%[48;2;163;66;92m    %E%[48;2;208;112;142m    %E%[48;2;19;18;23m
echo %E%[48;2;19;18;23m            %E%[48;2;163;66;92m  %E%[48;2;208;112;142m  %E%[48;2;19;18;23m              %WHT%ESSENTIALS%MUT%   Every runtime your games and apps expect.
echo %E%[48;2;19;18;23m            %E%[48;2;163;66;92m  %E%[48;2;208;112;142m  %E%[48;2;19;18;23m              %PNK%Performance, Perfected.%MUT%   embrix.cc
echo.
echo   %ROS%------------------------------------------------------------------------------------------------
echo.
exit /b

:summary
if defined WORK rd /s /q "%WORK%" >nul 2>&1
title Embrix Essentials
echo.
echo   %ROS%------------------------------------------------------------------------------------------------
echo.
if %N_BAD%==0 (
    echo   %PNK%All done.%WHT%  %N_OK% installed, %N_HAVE% already on this PC.
) else (
    echo   %PNK%Finished.%WHT%  %N_OK% installed, %N_HAVE% already on this PC, %RED%%N_BAD% not installed%WHT%:
    for /f "tokens=1* delims==" %%a in ('set BAD_') do echo      %RED%-%WHT% %%b
)
if defined REBOOT echo   %WHT%Restart your PC when you're ready to finish setup.
echo.
echo   %MUT%Log: %LOG%
echo   %MUT%Need a hand? Open a ticket at %PNK%embrix.cc%MUT%
echo.
call :log "==== Finished: %N_OK% installed, %N_HAVE% already present, %N_BAD% not installed ===="
if /i "%ARG%"=="/all" if %N_BAD%==0 exit /b 0
if /i "%ARG%"=="/all" exit /b 1
echo   %PNK%[M]%WHT% Menu   %PNK%[X]%WHT% Exit
"%SYS%\choice.exe" /c MX /n >nul
if "%errorlevel%"=="1" goto :menu
:bye
endlocal
exit /b 0

:stop
echo.
echo   %RED%!STOPMSG!%WHT%
echo.
if /i not "%ARG%"=="/all" pause
exit /b 1
