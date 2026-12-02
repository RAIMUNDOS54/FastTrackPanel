Attribute VB_Name = "modDriver"
' Switches the Fast Track Pro between M-Audio's driver and Windows' USB Audio driver, and back.
'   To Windows' driver: saves M-Audio's driver package (pnputil /export-driver) into
'     %LOCALAPPDATA%\FastTrackPanel\M-Audio driver, stops M-Audio's monitor service, removes the package
'     (pnputil /delete-driver /uninstall); Windows then loads its own driver.
'   Back to M-Audio's driver: installs the saved package again and restores the monitor service.
' The pnputil/sc part needs administrator rights: the tool starts a second copy of itself through UAC
' ("/driver-elevated <target>"), waits for it, then enables the new channels and restores the default devices.
Option Explicit

Private Type SHELLEXECUTEINFO
    cbSize As Long
    fMask As Long
    hwnd As Long
    lpVerb As String
    lpFile As String
    lpParameters As String
    lpDirectory As String
    nShow As Long
    hInstApp As Long
    lpIDList As Long
    lpClass As String
    hkeyClass As Long
    dwHotKey As Long
    hIcon As Long
    hProcess As Long
End Type

Private Declare Function ShellExecuteExA Lib "shell32.dll" (sei As SHELLEXECUTEINFO) As Long
Private Declare Function OpenProcess Lib "kernel32.dll" (ByVal dwDesiredAccess As Long, ByVal bInheritHandle As Long, ByVal dwProcessId As Long) As Long
Private Declare Function WaitForSingleObject Lib "kernel32.dll" (ByVal hHandle As Long, ByVal dwMilliseconds As Long) As Long
Private Declare Function GetExitCodeProcess Lib "kernel32.dll" (ByVal hProcess As Long, lpExitCode As Long) As Long
Private Declare Function CloseHandle Lib "kernel32.dll" (ByVal hObject As Long) As Long
Private Declare Function CreateDirectoryA Lib "kernel32.dll" (ByVal lpPathName As String, ByVal lpSecurityAttributes As Long) As Long

Private Const SEE_MASK_NOCLOSEPROCESS As Long = &H40
Private Const MONITOR_SERVICE As String = "FastTrackProAudioDevMon"
Private Const MAUDIO_INF As String = "maudiofasttrackpro.inf"
Private mReboot As Boolean
Public Const RESTART_NEEDED As String = "RESTART"

Public Function DataDir() As String
    DataDir = Environ$("LOCALAPPDATA") & "\FastTrackPanel"
    CreateDirectoryA DataDir, 0
End Function

Public Function BackupDir() As String
    BackupDir = DataDir() & "\M-Audio driver"
    CreateDirectoryA BackupDir, 0
End Function

Public Function HasDriverBackup() As Boolean
    HasDriverBackup = (Len(Dir$(BackupDir() & "\" & MAUDIO_INF)) > 0)
End Function

Private Function SysTool(ByVal exe As String) As String
    ' a 32-bit program sees System32 redirected; Sysnative reaches the 64-bit tools (pnputil has no 32-bit copy)
    If Len(Dir$(Environ$("SystemRoot") & "\Sysnative\" & exe)) > 0 Then
        SysTool = Environ$("SystemRoot") & "\Sysnative\" & exe
    Else
        SysTool = Environ$("SystemRoot") & "\System32\" & exe
    End If
End Function

' Runs a command hidden, output appended to the log, and waits up to 3 minutes. Returns the exit code.
Private Function RunWait(ByVal cmdline As String) As Long
    Dim pid As Long, hp As Long, code As Long, logf As String
    logf = DataDir() & "\driver-switch.log"
    LogTo logf, "> " & cmdline
    pid = Shell(Environ$("ComSpec") & " /c " & cmdline & " >> """ & logf & """ 2>&1", vbHide)
    hp = OpenProcess(&H101000, 0, pid)          ' SYNCHRONIZE | PROCESS_QUERY_LIMITED_INFORMATION
    If hp = 0 Then RunWait = -1: Exit Function
    WaitForSingleObject hp, 180000
    GetExitCodeProcess hp, code
    CloseHandle hp
    LogTo logf, "  exit code " & code
    If code = 3010 Then mReboot = True
    RunWait = code
End Function

Private Function PnpOk(ByVal code As Long) As Boolean
    PnpOk = (code = 0 Or code = 3010 Or code = 259)
End Function

Private Sub LogTo(ByVal path As String, ByVal s As String)
    Dim f As Integer
    On Error Resume Next
    f = FreeFile
    Open path For Append As #f
    Print #f, Format$(Now, "yyyy-mm-dd hh:nn:ss") & "  " & s
    Close #f
End Sub

' The elevated half. Returns "" on success or the reason it stopped; writes it to driver-switch.result too.
Public Function SwitchDriverElevated(ByVal target As String) As String
    Dim inf As String, res As String, f As Integer
    Select Case LCase$(target)
        Case "windows"
            inf = MAudioPublishedInf()
            If Len(inf) = 0 Then
                res = "M-Audio's driver is not in use."
            Else
                RunWait SysTool("pnputil.exe") & " /export-driver " & inf & " """ & BackupDir() & """"
                If Not HasDriverBackup() Then
                    res = "M-Audio's driver could not be saved; nothing was changed."
                Else
                    RunWait SysTool("sc.exe") & " stop " & MONITOR_SERVICE
                    RunWait SysTool("sc.exe") & " config " & MONITOR_SERVICE & " start= demand"
                    RunWait SysTool("sc.exe") & " stop Audiosrv"
                    PauseMs 2000
                    If Not PnpOk(RunWait(SysTool("pnputil.exe") & " /delete-driver " & inf & " /uninstall /force")) Then res = "Windows refused to remove M-Audio's driver (see driver-switch.log)."
                    RunWait SysTool("pnputil.exe") & " /scan-devices"
                    RunWait SysTool("sc.exe") & " start Audiosrv"
                End If
            End If
        Case "maudio"
            If Not HasDriverBackup() Then
                res = "No saved M-Audio driver. Install it from M-Audio's website."
            Else
                If Not PnpOk(RunWait(SysTool("pnputil.exe") & " /add-driver """ & BackupDir() & "\" & MAUDIO_INF & """ /install")) Then res = "Windows refused to install M-Audio's driver (see driver-switch.log)."
                RunWait SysTool("pnputil.exe") & " /scan-devices"
                RunWait SysTool("sc.exe") & " config " & MONITOR_SERVICE & " start= auto"
                RunWait SysTool("sc.exe") & " start " & MONITOR_SERVICE
            End If
        Case Else
            res = "Unknown driver: " & target
    End Select
    If Len(res) = 0 And mReboot Then res = RESTART_NEEDED
    LogTo DataDir() & "\driver-switch.log", "result: " & IIf(Len(res) = 0, "ok", res)
    f = FreeFile
    Open DataDir() & "\driver-switch.result" For Output As #f
    Print #f, res
    Close #f
    SwitchDriverElevated = res
End Function

' The normal half: asks UAC to run the elevated half, waits, then prepares the new channels.
Public Function SwitchDriver(ByVal target As String, ByVal hwndOwner As Long) As String
    Dim sei As SHELLEXECUTEINFO, res As String, f As Integer, wasSpdif As Boolean, e As String, i As Long, waited As Long

    If LoadEndpoints(e) Then
        For i = 0 To EpCount - 1
            If Eps(i).Flow = 0 And Eps(i).IsDefault Then wasSpdif = (InStr(1, Eps(i).Label, "3 & 4", vbTextCompare) > 0)
        Next
    End If
    On Error Resume Next
    Kill DataDir() & "\driver-switch.result"
    On Error GoTo 0

    sei.cbSize = LenB(sei)
    sei.fMask = SEE_MASK_NOCLOSEPROCESS
    sei.hwnd = hwndOwner
    sei.lpVerb = "runas"
    sei.lpFile = App.Path & "\" & App.EXEName & ".exe"
    sei.lpParameters = "/driver-elevated " & target
    sei.lpDirectory = App.Path
    sei.nShow = 0
    If ShellExecuteExA(sei) = 0 Or sei.hProcess = 0 Then SwitchDriver = "Administrator permission was not given; nothing was changed.": Exit Function
    WaitForSingleObject sei.hProcess, 300000
    CloseHandle sei.hProcess

    If Len(Dir$(DataDir() & "\driver-switch.result")) = 0 Then SwitchDriver = "The driver switch did not finish (see driver-switch.log).": Exit Function
    f = FreeFile
    Open DataDir() & "\driver-switch.result" For Input As #f
    If Not EOF(f) Then Line Input #f, res
    Close #f
    res = Trim$(res)
    If Len(res) > 0 And res <> RESTART_NEEDED Then SwitchDriver = res: Exit Function

    f = FreeFile
    Open DataDir() & "\driver-switch.pending" For Output As #f
    Print #f, target
    Print #f, IIf(wasSpdif, "spdif", "line")
    Close #f
    If res = RESTART_NEEDED Then
        Do                                            ' pnputil often says so while the new driver is already running
            PauseMs 1000: waited = waited + 1000
            If (target = "windows" And CurrentDriver(e) = drvWindows) Or (target = "maudio" And CurrentDriver(e) = drvMAudio) Then res = ""
        Loop While Len(res) > 0 And waited < 15000
        If Len(res) > 0 Then SwitchDriver = RESTART_NEEDED: Exit Function
        waited = 0
    End If
    Do
        PauseMs 1000: waited = waited + 1000
        If FinishPendingSwitch() Then Exit Do
    Loop While waited < 30000
End Function

' Enables the channels the new driver created disabled and restores the default output/input. Runs right after
' a switch, or at the next start of the tool (or the logon reset) when the switch needed a Windows restart.
Public Function FinishPendingSwitch() As Boolean
    Dim f As Integer, target As String, kind As String, wasSpdif As Boolean, e As String, i As Long, d As String, drv As DriverKind
    If Len(Dir$(DataDir() & "\driver-switch.pending")) = 0 Then Exit Function
    f = FreeFile
    Open DataDir() & "\driver-switch.pending" For Input As #f
    If Not EOF(f) Then Line Input #f, target
    If Not EOF(f) Then Line Input #f, kind
    Close #f
    wasSpdif = (kind = "spdif")
    drv = CurrentDriver(d)
    If Not ((target = "windows" And drv = drvWindows) Or (target = "maudio" And drv = drvMAudio)) Then Exit Function
    If Not LoadEndpoints(e) Then Exit Function
    If EpCount = 0 Then Exit Function
    PauseMs 2000
    If LoadEndpoints(e) Then
        For i = 0 To EpCount - 1
            If Eps(i).State = STATE_DISABLED Then SetEndpointEnabled Eps(i).Id, True
        Next
    End If
    PauseMs 1500
    If LoadEndpoints(e) Then
        For i = 0 To EpCount - 1
            If Eps(i).State = STATE_ACTIVE Then
                If Eps(i).Flow = 1 Then SetDefaultEndpoint Eps(i).Id
                If Eps(i).Flow = 0 And (InStr(1, Eps(i).Label, "3 & 4", vbTextCompare) > 0) = wasSpdif Then SetDefaultEndpoint Eps(i).Id
            End If
        Next
    End If
    On Error Resume Next
    Kill DataDir() & "\driver-switch.pending"
    FinishPendingSwitch = True
End Function
