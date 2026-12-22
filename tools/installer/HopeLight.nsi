Unicode true
ManifestDPIAware true
RequestExecutionLevel user
SetCompressor /SOLID lzma
SetCompressorDictSize 32

!include "MUI2.nsh"
!include "x64.nsh"

!define UNINSTALL_KEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\HopeLight"
Name "Hope Light ${VERSION}"
Caption "Hope Light · ${VERSION}"
OutFile "${INSTALLER_EXE}"
InstallDir "$LOCALAPPDATA\Programs\Hope Light"
InstallDirRegKey HKCU "${UNINSTALL_KEY}" "InstallLocation"
VIProductVersion "${VERSION_RESOURCE}"
VIFileVersion "${VERSION_RESOURCE}"
VIAddVersionKey /LANG=1033 "LegalCopyright" "Copyright belongs to the respective contributors. See CREDITS.txt."
VIAddVersionKey /LANG=1033 "ProductName" "Hope Light"
VIAddVersionKey /LANG=1033 "ProductVersion" "${VERSION}"
VIAddVersionKey /LANG=1033 "FileVersion" "${VERSION}"
VIAddVersionKey /LANG=1033 "FileDescription" "Hope Light Windows Installer"

!define MUI_ICON "${ART_DIR}\HopeLight.ico"
!define MUI_UNICON "${ART_DIR}\HopeLight.ico"
!define MUI_WELCOMEFINISHPAGE_BITMAP "${ART_DIR}\wizard.bmp"
!define MUI_UNWELCOMEFINISHPAGE_BITMAP "${ART_DIR}\wizard.bmp"
!define MUI_HEADERIMAGE
!define MUI_HEADERIMAGE_RIGHT
!define MUI_HEADERIMAGE_BITMAP "${ART_DIR}\header.bmp"
!define MUI_HEADERIMAGE_UNBITMAP "${ART_DIR}\header.bmp"
!define MUI_ABORTWARNING

!define MUI_WELCOMEPAGE_TITLE "Hope Light ${VERSION}"
!define MUI_WELCOMEPAGE_TEXT "$(WelcomeText)"
!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_INSTFILES
!define MUI_FINISHPAGE_RUN "$INSTDIR\HopeLight.exe"
!define MUI_FINISHPAGE_RUN_TEXT "$(LaunchText)"
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES

!insertmacro MUI_LANGUAGE "English"
!insertmacro MUI_LANGUAGE "Russian"

LangString WelcomeText ${LANG_ENGLISH} "The Fourth Knock$\r$\n$\r$\nAt home you knock three times. Masha knocks once in reply. Tonight, forty metres underground, someone knows the signal.$\r$\n$\r$\nSelect Next to install Hope Light ${VERSION} for Windows (64-bit)."
LangString WelcomeText ${LANG_RUSSIAN} "Четвёртый стук$\r$\n$\r$\nДома ты стучишь три раза. Маша отвечает одним ударом. Сегодня твой стук узнали в сорока метрах под землёй.$\r$\n$\r$\nНажмите «Далее», чтобы установить Hope Light ${VERSION} для Windows (64-разрядная версия)."
LangString LaunchText ${LANG_ENGLISH} "Play Hope Light"
LangString LaunchText ${LANG_RUSSIAN} "Запустить Hope Light"
LangString NeedsX64 ${LANG_ENGLISH} "Hope Light requires 64-bit Windows."
LangString NeedsX64 ${LANG_RUSSIAN} "Для Hope Light нужна 64-разрядная Windows."

Function .onInit
  ${IfNot} ${RunningX64}
    MessageBox MB_OK|MB_ICONSTOP "$(NeedsX64)"
    Abort
  ${EndIf}
FunctionEnd

Section
  SetShellVarContext current
  SetOutPath "$INSTDIR"
  File /oname=HopeLight.exe "${GAME_EXE}"
  File "${ART_DIR}\HopeLight.ico"
  File "${ART_DIR}\CREDITS.txt"
  WriteUninstaller "$INSTDIR\Uninstall.exe"
  CreateShortCut "$SMPROGRAMS\Hope Light.lnk" "$INSTDIR\HopeLight.exe" "" "$INSTDIR\HopeLight.ico"

  WriteRegStr HKCU "${UNINSTALL_KEY}" "DisplayName" "Hope Light"
  WriteRegStr HKCU "${UNINSTALL_KEY}" "DisplayVersion" "${VERSION}"
  WriteRegStr HKCU "${UNINSTALL_KEY}" "InstallLocation" "$INSTDIR"
  WriteRegStr HKCU "${UNINSTALL_KEY}" "DisplayIcon" "$INSTDIR\HopeLight.ico"
  WriteRegStr HKCU "${UNINSTALL_KEY}" "UninstallString" '$\"$INSTDIR\Uninstall.exe$\"'
  WriteRegDWORD HKCU "${UNINSTALL_KEY}" "NoModify" 1
  WriteRegDWORD HKCU "${UNINSTALL_KEY}" "NoRepair" 1
SectionEnd

Section "Uninstall"
  SetShellVarContext current
  Delete "$SMPROGRAMS\Hope Light.lnk"
  Delete "$INSTDIR\HopeLight.exe"
  Delete "$INSTDIR\HopeLight.ico"
  Delete "$INSTDIR\CREDITS.txt"
  Delete "$INSTDIR\Uninstall.exe"
  RMDir "$INSTDIR"
  DeleteRegKey HKCU "${UNINSTALL_KEY}"
SectionEnd
