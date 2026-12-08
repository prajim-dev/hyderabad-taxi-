; Hyderabad Taxi Windows installer (NSIS 3, free and open source).
; Built in CI on Linux: makensis -DVERSION=0.1.0 -DSRC=build/windows -DOUT=build/HyderabadTaxi-Setup.exe tools/installer/hyderabad_taxi.nsi
; Installs for the current user only, so no admin prompt. LZMA keeps the download small.

Unicode true
SetCompressor /SOLID lzma
SetCompressorDictSize 64
RequestExecutionLevel user
ManifestDPIAware true

!ifndef VERSION
  !define VERSION "0.1.0"
!endif
!ifndef SRC
  !define SRC "build/windows"
!endif
!ifndef OUT
  !define OUT "build/HyderabadTaxi-Setup.exe"
!endif

!define APP "Hyderabad Taxi"
!define EXE "HyderabadTaxi.exe"
!define UNINST_KEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\HyderabadTaxi"

Name "${APP}"
OutFile "${OUT}"
InstallDir "$LOCALAPPDATA\Programs\${APP}"
InstallDirRegKey HKCU "Software\QDynamics\HyderabadTaxi" "InstallDir"
BrandingText "Q Dynamics · www.qdynamics.in"

VIProductVersion "${VERSION}.0"
VIAddVersionKey "ProductName" "${APP}"
VIAddVersionKey "CompanyName" "Q Dynamics"
VIAddVersionKey "FileDescription" "${APP} installer"
VIAddVersionKey "FileVersion" "${VERSION}"
VIAddVersionKey "LegalCopyright" "Code MIT. Q Dynamics name, logo and game characters reserved."

!include "MUI2.nsh"
!define MUI_ICON "hyderabad_taxi.ico"
!define MUI_UNICON "hyderabad_taxi.ico"
!define MUI_ABORTWARNING
!define MUI_FINISHPAGE_RUN "$INSTDIR\${EXE}"
!define MUI_FINISHPAGE_RUN_TEXT "Play ${APP} now"

!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "English"

Section "Install"
  SetOutPath "$INSTDIR"
  File "${SRC}/${EXE}"
  File "hyderabad_taxi.ico"
  WriteUninstaller "$INSTDIR\Uninstall.exe"

  CreateShortcut "$SMPROGRAMS\${APP}.lnk" "$INSTDIR\${EXE}" "" "$INSTDIR\hyderabad_taxi.ico"
  CreateShortcut "$DESKTOP\${APP}.lnk" "$INSTDIR\${EXE}" "" "$INSTDIR\hyderabad_taxi.ico"

  WriteRegStr HKCU "Software\QDynamics\HyderabadTaxi" "InstallDir" "$INSTDIR"
  WriteRegStr HKCU "${UNINST_KEY}" "DisplayName" "${APP}"
  WriteRegStr HKCU "${UNINST_KEY}" "DisplayVersion" "${VERSION}"
  WriteRegStr HKCU "${UNINST_KEY}" "Publisher" "Q Dynamics"
  WriteRegStr HKCU "${UNINST_KEY}" "URLInfoAbout" "https://www.qdynamics.in/games/hyderabad-taxi/"
  WriteRegStr HKCU "${UNINST_KEY}" "DisplayIcon" "$INSTDIR\hyderabad_taxi.ico"
  WriteRegStr HKCU "${UNINST_KEY}" "UninstallString" '"$INSTDIR\Uninstall.exe"'
  WriteRegDWORD HKCU "${UNINST_KEY}" "NoModify" 1
  WriteRegDWORD HKCU "${UNINST_KEY}" "NoRepair" 1
SectionEnd

; Saved games live in %APPDATA%\Godot\app_userdata\Hyderabad Taxi and are kept on uninstall.
Section "Uninstall"
  Delete "$INSTDIR\${EXE}"
  Delete "$INSTDIR\hyderabad_taxi.ico"
  Delete "$INSTDIR\Uninstall.exe"
  RMDir "$INSTDIR"
  Delete "$SMPROGRAMS\${APP}.lnk"
  Delete "$DESKTOP\${APP}.lnk"
  DeleteRegKey HKCU "${UNINST_KEY}"
  DeleteRegKey HKCU "Software\QDynamics\HyderabadTaxi"
SectionEnd
