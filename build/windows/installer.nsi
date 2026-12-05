Unicode true
!include "MUI2.nsh"
!include "nsDialogs.nsh"
Name "Valewright"
Caption "Valewright Alpha 0.0.0.4.113 – Installation"
BrandingText "Odenforge · Games aus dem Odenwald"
OutFile "Valewright_Setup_Alpha_0.0.0.4.113.exe"
InstallDir "$PROGRAMFILES64\Odenforge\Valewright"
InstallDirRegKey HKLM "Software\Odenforge\Valewright" "InstallDir"
RequestExecutionLevel admin
SetCompressor /SOLID lzma

; ---- Aussehen ----
!define MUI_ICON "setup_art\valewright.ico"
!define MUI_UNICON "setup_art\valewright.ico"
!define MUI_WELCOMEFINISHPAGE_BITMAP "setup_art\welcome.bmp"
!define MUI_UNWELCOMEFINISHPAGE_BITMAP "setup_art\welcome.bmp"
!define MUI_HEADERIMAGE
!define MUI_HEADERIMAGE_RIGHT
!define MUI_HEADERIMAGE_BITMAP "setup_art\header.bmp"
!define MUI_HEADERIMAGE_UNBITMAP "setup_art\header.bmp"
!define MUI_ABORTWARNING
!define MUI_ABORTWARNING_TEXT "Installation von Valewright wirklich abbrechen?"

; ---- Seiten ----
!define MUI_WELCOMEPAGE_TITLE "Willkommen in Valewright!"
!define MUI_WELCOMEPAGE_TEXT "Ein gemütliches Aufbauspiel im Odenwald von Odenforge.$\r$\n$\r$\nBaue Fachwerkdörfer, lass deine Siedler Holz fällen, Brot backen und Bier brauen – und sieh zu, wie aus ein paar Hütten ein blühendes Tal wird.$\r$\n$\r$\nVersion: Alpha 0.0.0.4.113$\r$\n$\r$\nKlicke auf „Weiter“, um zu beginnen."
!insertmacro MUI_PAGE_WELCOME
Page custom AboutPage
!insertmacro MUI_PAGE_DIRECTORY
!define MUI_COMPONENTSPAGE_SMALLDESC
!insertmacro MUI_PAGE_COMPONENTS
!insertmacro MUI_PAGE_INSTFILES
!define MUI_FINISHPAGE_TITLE "Fertig – viel Spaß beim Siedeln!"
!define MUI_FINISHPAGE_TEXT "Valewright wurde installiert.$\r$\n$\r$\nDu findest das Spiel im Startmenü unter „Odenforge“."
!define MUI_FINISHPAGE_RUN "$INSTDIR\Valewright.exe"
!define MUI_FINISHPAGE_RUN_TEXT "Valewright jetzt starten"
!define MUI_FINISHPAGE_SHOWREADME "$INSTDIR\NEUERUNGEN.txt"
!define MUI_FINISHPAGE_SHOWREADME_TEXT "Neuerungen dieser Version anzeigen"
!define MUI_FINISHPAGE_SHOWREADME_NOTCHECKED
!insertmacro MUI_PAGE_FINISH

!insertmacro MUI_UNPAGE_WELCOME
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_UNPAGE_FINISH
!insertmacro MUI_LANGUAGE "German"

; ---- Seite „Über das Spiel“ ----
Var Dlg
Function AboutPage
  !insertmacro MUI_HEADER_TEXT "Über das Spiel" "Was dich in Valewright erwartet"
  nsDialogs::Create 1018
  Pop $Dlg
  ${NSD_CreateLabel} 0 0 100% 100% "•  Baue ein Dorf im Odenwald – vom einfachen Holzfäller bis zum Herrenhaus.$\r$\n$\r$\n•  Echte Warenketten: Was vor den Gebäuden liegt, ist wirklich im Lager.$\r$\n$\r$\n•  Jeder Siedler hat einen Namen, eigene Gedanken und kleine Eigenheiten.$\r$\n$\r$\n•  Neue Gebäude schalten sich nach und nach frei, sobald deine Bewohner zufrieden sind.$\r$\n$\r$\n•  Verteidige dein Tal mit Wachstuben, Türmen und Soldaten.$\r$\n$\r$\nHinweis: Dies ist eine Alpha-Version. Es kann noch Fehler geben – Spielstände älterer Versionen funktionieren meist, aber nicht immer."
  Pop $0
  nsDialogs::Show
FunctionEnd

; ---- Alte Version vorher sauber entfernen (ohne Spielstände) ----
Function .onInit
  ReadRegStr $0 HKLM "Software\Microsoft\Windows\CurrentVersion\Uninstall\Valewright" "InstallLocation"
  StrCmp $0 "" done
  StrCpy $INSTDIR $0
  done:
FunctionEnd

Section "!Valewright (Spiel)" SecGame
  SectionIn RO
  SetOutPath "$INSTDIR"
  File "Valewright.exe"
  File "NEUERUNGEN.txt"
  File "setup_art\valewright.ico"
  WriteUninstaller "$INSTDIR\Deinstallieren.exe"
  WriteRegStr HKLM "Software\Odenforge\Valewright" "InstallDir" "$INSTDIR"
  !define UK "Software\Microsoft\Windows\CurrentVersion\Uninstall\Valewright"
  WriteRegStr HKLM "${UK}" "DisplayName" "Valewright"
  WriteRegStr HKLM "${UK}" "Publisher" "Odenforge"
  WriteRegStr HKLM "${UK}" "DisplayVersion" "Alpha 0.0.0.4.113"
  WriteRegStr HKLM "${UK}" "DisplayIcon" "$INSTDIR\valewright.ico"
  WriteRegStr HKLM "${UK}" "InstallLocation" "$INSTDIR"
  WriteRegStr HKLM "${UK}" "UninstallString" "$INSTDIR\Deinstallieren.exe"
  WriteRegDWORD HKLM "${UK}" "NoModify" 1
  WriteRegDWORD HKLM "${UK}" "NoRepair" 1
SectionEnd

Section "Startmenü-Eintrag" SecMenu
  CreateDirectory "$SMPROGRAMS\Odenforge"
  CreateShortCut "$SMPROGRAMS\Odenforge\Valewright.lnk" "$INSTDIR\Valewright.exe" "" "$INSTDIR\valewright.ico"
  CreateShortCut "$SMPROGRAMS\Odenforge\Valewright deinstallieren.lnk" "$INSTDIR\Deinstallieren.exe" "" "$INSTDIR\valewright.ico"
SectionEnd

Section "Verknüpfung auf dem Desktop" SecDesk
  CreateShortCut "$DESKTOP\Valewright.lnk" "$INSTDIR\Valewright.exe" "" "$INSTDIR\valewright.ico"
SectionEnd

!insertmacro MUI_FUNCTION_DESCRIPTION_BEGIN
  !insertmacro MUI_DESCRIPTION_TEXT ${SecGame} "Das Spiel selbst (wird immer installiert)."
  !insertmacro MUI_DESCRIPTION_TEXT ${SecMenu} "Valewright im Startmenü unter „Odenforge“."
  !insertmacro MUI_DESCRIPTION_TEXT ${SecDesk} "Ein Symbol auf dem Desktop zum schnellen Starten."
!insertmacro MUI_FUNCTION_DESCRIPTION_END

Section "Uninstall"
  Delete "$INSTDIR\Valewright.exe"
  Delete "$INSTDIR\NEUERUNGEN.txt"
  Delete "$INSTDIR\valewright.ico"
  Delete "$INSTDIR\Deinstallieren.exe"
  RMDir "$INSTDIR"
  RMDir "$PROGRAMFILES64\Odenforge"
  Delete "$SMPROGRAMS\Odenforge\Valewright.lnk"
  Delete "$SMPROGRAMS\Odenforge\Valewright deinstallieren.lnk"
  RMDir "$SMPROGRAMS\Odenforge"
  Delete "$DESKTOP\Valewright.lnk"
  DeleteRegKey HKLM "Software\Microsoft\Windows\CurrentVersion\Uninstall\Valewright"
  DeleteRegKey HKLM "Software\Odenforge\Valewright"
  ; Spielstände & Einstellungen: nachfragen
  MessageBox MB_YESNO|MB_ICONQUESTION "Sollen deine Spielstände und Einstellungen BEHALTEN werden?$\r$\n$\r$\n„Ja“ = behalten (empfohlen)$\r$\n„Nein“ = endgültig löschen" IDYES keep
    SetShellVarContext current
    RMDir /r "$APPDATA\Godot\app_userdata\Valewright"
  keep:
SectionEnd
