; FastTrackPanel installer (NSIS 3, Unicode). Per-user install: no administrator rights needed.
;   makensis /DVERSION=1.0.0 installer\FastTrackPanel.nsi
Unicode true
!ifndef VERSION
  !define VERSION "1.0.0"
!endif
!define APP "FastTrackPanel"
!define PUBLISHER "RAIMUNDOS54"
!define SITE "https://raimundos54.github.io/FastTrackPanel/"
!define UNINST_KEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\${APP}"

Name "${APP} ${VERSION}"
OutFile "..\dist\${APP}-Setup.exe"
InstallDir "$LOCALAPPDATA\Programs\${APP}"
InstallDirRegKey HKCU "Software\${APP}" "InstallDir"
RequestExecutionLevel user
SetCompressor /SOLID lzma
BrandingText "${APP} ${VERSION} - ${SITE}"

VIProductVersion "${VERSION}.0"
VIAddVersionKey /LANG=0 "ProductName" "${APP}"
VIAddVersionKey /LANG=0 "CompanyName" "${PUBLISHER}"
VIAddVersionKey /LANG=0 "FileDescription" "${APP} setup - M-Audio Fast Track Pro helper"
VIAddVersionKey /LANG=0 "FileVersion" "${VERSION}"
VIAddVersionKey /LANG=0 "ProductVersion" "${VERSION}"
VIAddVersionKey /LANG=0 "LegalCopyright" "Copyright (c) 2026 ${PUBLISHER}, MIT License"

!include "MUI2.nsh"
!define MUI_ICON "..\FastTrackPanel.ico"
!define MUI_UNICON "..\FastTrackPanel.ico"
!define MUI_ABORTWARNING
!define MUI_FINISHPAGE_RUN "$INSTDIR\${APP}.exe"
!define MUI_FINISHPAGE_LINK "${SITE}"
!define MUI_FINISHPAGE_LINK_LOCATION "${SITE}"
!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_LICENSE "..\LICENSE"
!insertmacro MUI_PAGE_COMPONENTS
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "English"
!insertmacro MUI_LANGUAGE "PortugueseBR"

LangString SecApp ${LANG_ENGLISH} "FastTrackPanel (required)"
LangString SecApp ${LANG_PORTUGUESEBR} "FastTrackPanel (obrigatorio)"
LangString SecAuto ${LANG_ENGLISH} "Fix the muffled sound automatically after logon"
LangString SecAuto ${LANG_PORTUGUESEBR} "Corrigir o som abafado automaticamente apos o logon"
LangString SecDesk ${LANG_ENGLISH} "Desktop shortcut"
LangString SecDesk ${LANG_PORTUGUESEBR} "Atalho na area de trabalho"
LangString DescApp ${LANG_ENGLISH} "The program, its README files and an uninstaller. Start menu shortcut."
LangString DescApp ${LANG_PORTUGUESEBR} "O programa, os arquivos LEIAME e um desinstalador. Atalho no menu Iniciar."
LangString DescAuto ${LANG_ENGLISH} "30 seconds after every logon, turns the Fast Track Pro output off and on again (M-Audio's driver only; not while audio plays). Can be changed in the program."
LangString DescAuto ${LANG_PORTUGUESEBR} "30 segundos apos cada logon, desliga e liga de novo a saida da Fast Track Pro (so com o driver da M-Audio; nao enquanto o audio toca). Pode ser mudado no programa."
LangString DescDesk ${LANG_ENGLISH} "A FastTrackPanel shortcut on the desktop."
LangString DescDesk ${LANG_PORTUGUESEBR} "Um atalho do FastTrackPanel na area de trabalho."

Function .onInit
  !insertmacro MUI_LANGDLL_DISPLAY
FunctionEnd

Section "!$(SecApp)" SEC_APP
  SectionIn RO
  ; a running copy would lock the exe
  nsExec::Exec 'taskkill /f /im ${APP}.exe'
  SetOutPath "$INSTDIR"
  File "..\${APP}.exe"
  File "..\README.md"
  File "..\README.pt-BR.md"
  File "..\LICENSE"
  File "..\${APP}.ini.example"
  File "..\FastTrackPanel.ico"
  WriteUninstaller "$INSTDIR\Uninstall.exe"
  CreateDirectory "$SMPROGRAMS\${APP}"
  CreateShortcut "$SMPROGRAMS\${APP}\${APP}.lnk" "$INSTDIR\${APP}.exe" "" "$INSTDIR\FastTrackPanel.ico" 0
  CreateShortcut "$SMPROGRAMS\${APP}\Uninstall ${APP}.lnk" "$INSTDIR\Uninstall.exe"
  ; Ctrl+Alt+F anywhere: the output reset, for when the sound turns muffled during playback
  CreateShortcut "$SMPROGRAMS\${APP}\Reset Fast Track Pro output.lnk" "$INSTDIR\${APP}.exe" "/reset" "$INSTDIR\FastTrackPanel.ico" 0 SW_SHOWMINIMIZED "ALT|CONTROL|F" "Fixes the muffled Fast Track Pro sound"
  WriteRegStr HKCU "Software\${APP}" "InstallDir" "$INSTDIR"
  WriteRegStr HKCU "${UNINST_KEY}" "DisplayName" "${APP}"
  WriteRegStr HKCU "${UNINST_KEY}" "DisplayVersion" "${VERSION}"
  WriteRegStr HKCU "${UNINST_KEY}" "Publisher" "${PUBLISHER}"
  WriteRegStr HKCU "${UNINST_KEY}" "URLInfoAbout" "${SITE}"
  WriteRegStr HKCU "${UNINST_KEY}" "DisplayIcon" "$INSTDIR\FastTrackPanel.ico"
  WriteRegStr HKCU "${UNINST_KEY}" "InstallLocation" "$INSTDIR"
  WriteRegStr HKCU "${UNINST_KEY}" "UninstallString" '"$INSTDIR\Uninstall.exe"'
  WriteRegStr HKCU "${UNINST_KEY}" "QuietUninstallString" '"$INSTDIR\Uninstall.exe" /S'
  WriteRegDWORD HKCU "${UNINST_KEY}" "NoModify" 1
  WriteRegDWORD HKCU "${UNINST_KEY}" "NoRepair" 1
  WriteRegDWORD HKCU "${UNINST_KEY}" "EstimatedSize" 200
SectionEnd

Section "$(SecAuto)" SEC_AUTO
  ExecWait '"$INSTDIR\${APP}.exe" /install'
SectionEnd

Section /o "$(SecDesk)" SEC_DESK
  CreateShortcut "$DESKTOP\${APP}.lnk" "$INSTDIR\${APP}.exe" "" "$INSTDIR\FastTrackPanel.ico" 0
SectionEnd

!insertmacro MUI_FUNCTION_DESCRIPTION_BEGIN
  !insertmacro MUI_DESCRIPTION_TEXT ${SEC_APP} $(DescApp)
  !insertmacro MUI_DESCRIPTION_TEXT ${SEC_AUTO} $(DescAuto)
  !insertmacro MUI_DESCRIPTION_TEXT ${SEC_DESK} $(DescDesk)
!insertmacro MUI_FUNCTION_DESCRIPTION_END

Section "Uninstall"
  nsExec::Exec 'taskkill /f /im ${APP}.exe'
  ExecWait '"$INSTDIR\${APP}.exe" /uninstall'
  ; the 1.0.6 device-restart task, if it was set up (removing it may need administrator rights)
  nsExec::Exec 'schtasks /delete /tn "FastTrackPanel - restart the Fast Track Pro" /f'
  Delete "$INSTDIR\${APP}.exe"
  Delete "$INSTDIR\${APP}.out"
  Delete "$INSTDIR\README.md"
  Delete "$INSTDIR\README.pt-BR.md"
  Delete "$INSTDIR\LICENSE"
  Delete "$INSTDIR\${APP}.ini.example"
  Delete "$INSTDIR\FastTrackPanel.ico"
  Delete "$INSTDIR\Uninstall.exe"
  RMDir "$INSTDIR"
  Delete "$SMPROGRAMS\${APP}\${APP}.lnk"
  Delete "$SMPROGRAMS\${APP}\Uninstall ${APP}.lnk"
  Delete "$SMPROGRAMS\${APP}\Reset Fast Track Pro output.lnk"
  RMDir "$SMPROGRAMS\${APP}"
  Delete "$DESKTOP\${APP}.lnk"
  DeleteRegKey HKCU "${UNINST_KEY}"
  DeleteRegKey HKCU "Software\${APP}"
  ; kept on purpose: FastTrackPanel.ini and FastTrackPanel.log in the folder, and the saved M-Audio driver in
  ; %LOCALAPPDATA%\FastTrackPanel (needed to switch back if Windows' driver is in use)
SectionEnd
