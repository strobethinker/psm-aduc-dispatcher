#AutoIt3Wrapper_UseX64=n
#include "PSMGenericClientWrapper.au3"
#include <AutoItConstants.au3>
#include <StringConstants.au3>
#include <WinAPIFiles.au3>

; ==============================================================================
; CyberArk PSM Dispatcher for Active Directory Users and Computers (ADUC)
; Target OS: Windows Server 2019 (64-bit)
;
; Launches dsa.msc under the vaulted AD account's network credentials
; (equivalent to "runas /netonly") and hands the MMC PID to PSM.
; ==============================================================================

; Dispatcher Constants
Const $DISPATCHER_NAME = "PSM ADUC Dispatcher"
Const $ERROR_MESSAGE_TITLE = "PSM ADUC Connection Error"
Const $LOG_MESSAGE_PREFIX = $DISPATCHER_NAME & " - "

; Global Session Variables
Global $TargetUsername
Global $TargetPassword
Global $TargetAddress
Global $ConnectionClientPID = 0

Exit Main()

Func Main()
    ; 1. Initialize CyberArk PSM Generic Client Wrapper
    If (PSMGenericClient_Init() <> $PSM_ERROR_SUCCESS) Then
        Error(PSMGenericClient_PSMGetLastErrorString())
    EndIf

    LogWrite("Successfully initialized PSM Generic Client.")

    ; 2. Fetch Vaulted Account Properties from the Vault
    FetchSessionProperties()

    ; 3. Split the username into user + domain for RunAs()
    ;    Supports DOMAIN\user, user@domain.fqdn, or plain user (+ Address as domain)
    Local $sUser = $TargetUsername
    Local $sDomain = $TargetAddress
    If StringInStr($TargetUsername, "\") Then
        Local $aParts = StringSplit($TargetUsername, "\", $STR_NOCOUNT)
        $sDomain = $aParts[0]
        $sUser = $aParts[1]
    ElseIf StringInStr($TargetUsername, "@") Then
        $sDomain = "" ; UPN format - domain must be empty
    EndIf

    ; 64-bit paths. Redirection is disabled below so a 32-bit AutoIt process
    ; launches the native 64-bit mmc.exe instead of SysWOW64\mmc.exe.
    Local $sMMCPath = @WindowsDir & "\System32\mmc.exe"
    Local $sMSCPath = @WindowsDir & "\System32\dsa.msc"

    Local $sCommand = '"' & $sMMCPath & '" "' & $sMSCPath & '"'
    If ($TargetAddress <> "") Then
        $sCommand &= " /domain=" & $TargetAddress
    EndIf

    LogWrite("Launching ADUC: " & $sCommand)

    ; 4. Launch MMC with network-only credentials ($RUN_LOGON_NETWORK = runas /netonly)
    ;    Note: runas.exe cannot accept a password over STDIN, so AutoIt's RunAs() is used.
    _WinAPI_Wow64EnableWow64FsRedirection(False)
    $ConnectionClientPID = RunAs($sUser, $sDomain, $TargetPassword, $RUN_LOGON_NETWORK, _
            $sCommand, @SystemDir, @SW_SHOWMAXIMIZED)
    Local $iRunErr = @error
    _WinAPI_Wow64EnableWow64FsRedirection(True)

    ; Clear password variable from memory immediately
    $TargetPassword = ""

    If ($ConnectionClientPID = 0) Then
        Error("Failed to start ADUC (mmc.exe). RunAs error: " & $iRunErr)
    EndIf

    LogWrite("ADUC launched successfully with MMC PID: " & $ConnectionClientPID)

    ; 5. Hand off PID to PSM for recording and session lifecycle management
    If (PSMGenericClient_SendPID($ConnectionClientPID) <> $PSM_ERROR_SUCCESS) Then
        Error(PSMGenericClient_PSMGetLastErrorString())
    EndIf

    ; Terminate wrapper cleanly while PSM monitors mmc.exe
    LogWrite("Terminating Dispatcher Utils.")
    PSMGenericClient_Term()

    Return $PSM_ERROR_SUCCESS
EndFunc

; ==============================================================================
; Helper functions (from the standard CyberArk Generic Client template)
; ==============================================================================

; Displays an error message, logs it, terminates the wrapper and exits
Func Error($ErrorMessage, $Code = -1)
    If (PSMGenericClient_IsInitialized()) Then
        LogWrite($ErrorMessage, $LOG_LEVEL_ERROR)
        PSMGenericClient_Term()
    EndIf

    Local $MessageFlags = BitOR(0, 16, 262144) ; OK + Stop icon + Topmost
    MsgBox($MessageFlags, $ERROR_MESSAGE_TITLE, $ErrorMessage)

    Exit $Code
EndFunc

; Writes a message to the PSM dispatcher log
Func LogWrite($sMessage, $LogLevel = $LOG_LEVEL_TRACE)
    Return PSMGenericClient_LogWrite($LOG_MESSAGE_PREFIX & $sMessage, $LogLevel)
EndFunc

; Fetches the connection properties passed from the Vault/PVWA
Func FetchSessionProperties()
    If (PSMGenericClient_GetSessionProperty("Username", $TargetUsername) <> $PSM_ERROR_SUCCESS) Then
        Error(PSMGenericClient_PSMGetLastErrorString())
    EndIf

    If (PSMGenericClient_GetSessionProperty("Password", $TargetPassword) <> $PSM_ERROR_SUCCESS) Then
        Error(PSMGenericClient_PSMGetLastErrorString())
    EndIf

    If (PSMGenericClient_GetSessionProperty("Address", $TargetAddress) <> $PSM_ERROR_SUCCESS) Then
        Error(PSMGenericClient_PSMGetLastErrorString())
    EndIf
EndFunc
