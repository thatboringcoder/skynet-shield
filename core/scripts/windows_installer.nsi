!include "MUI2.nsh"

Name "Skynet Shield"
OutFile "${OUT_EXE}"
InstallDir "$LOCALAPPDATA\SkynetShield"
RequestExecutionLevel user
SetCompressor /SOLID lzma

!define MUI_ABORTWARNING
!define MUI_FINISHPAGE_RUN "$INSTDIR\skynet_shield.exe"
!define MUI_FINISHPAGE_RUN_TEXT "Launch Skynet Shield now"

!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH

!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES

!insertmacro MUI_LANGUAGE "English"

Section "Install"
  SetOutPath "$INSTDIR"
  File /r "${SRC_DIR}\*.*"

  CreateDirectory "$SMPROGRAMS\Skynet Shield"
  CreateShortcut "$SMPROGRAMS\Skynet Shield\Skynet Shield.lnk" "$INSTDIR\skynet_shield.exe"
  CreateShortcut "$DESKTOP\Skynet Shield.lnk" "$INSTDIR\skynet_shield.exe"
  WriteUninstaller "$INSTDIR\Uninstall.exe"
SectionEnd

Section "Uninstall"
  Delete "$DESKTOP\Skynet Shield.lnk"
  RMDir /r "$SMPROGRAMS\Skynet Shield"
  RMDir /r "$INSTDIR"
SectionEnd
