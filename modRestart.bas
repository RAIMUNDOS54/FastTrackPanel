Attribute VB_Name = "modRestart"
' "Restart the device": the software version of unplugging the Fast Track Pro and plugging it back in, for when the
' sound is lost or muffled and toggling the output no longer helps. Windows stops the device in order
' (pnputil /restart-device: query-remove, remove, start) instead of the surprise removal of a pulled cable, which
' this old driver has answered with blue screens. M-Audio's driver then loads again with its own saved settings
' (channels, sample rate); nothing is changed. It needs administrator rights, so it runs through a scheduled task
' created once with the highest privileges (one UAC prompt); the button and Ctrl+Alt+F then start that task
' without a prompt. The logon reset keeps the lighter output toggle (modReset).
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
Private Declare Function TerminateProcess Lib "kernel32.dll" (ByVal hProcess As Long, ByVal uExitCode As Long) As Long
Private Declare Function CloseHandle Lib "kernel32.dll" (ByVal hObject As Long) As Long
Private Declare Function FindWindowA Lib "user32.dll" (ByVal lpClassName As String, ByVal lpWindowName As String) As Long
Private Declare Function GetWindowThreadProcessId Lib "user32.dll" (ByVal hwnd As Long, lpdwProcessId As Long) As Long
Private Declare Function PostMessageA Lib "user32.dll" (ByVal hwnd As Long, ByVal wMsg As Long, ByVal wParam As Long, ByVal lParam As Long) As Long

Public Const TASK_NAME As String = "FastTrackPanel - restart the Fast Track Pro"
Private Const SEE_MASK_NOCLOSEPROCESS As Long = &H40
Private Const PANEL_CLASS As String = "{5ADE9773-A38F-4109-9F8A-C76B5EA73CA7}_ControlPanel"
Private Const MONITOR_SERVICE As String = "FastTrackProAudioDevMon"
Private mTask As Integer          ' 0 not checked yet, 1 installed, 2 not installed

' Runs a program hidden and waits. Returns its exit code, or -1 if it did not start or did not finish in time.
Private Function RunHidden(ByVal cmdline As String, ByVal ms As Long) As Long
    Dim pid As Long, hp As Long, code As Long
    On Error GoTo failed
    pid = Shell(cmdline, vbHide)
    hp = OpenProcess(&H101001, 0, pid)         ' SYNCHRONIZE | PROCESS_QUERY_LIMITED_INFORMATION | PROCESS_TERMINATE
    If hp = 0 Then RunHidden = -1: Exit Function
    If WaitForSingleObject(hp, ms) <> 0 Then
        TerminateProcess hp, 1
        code = -1
    Else
        GetExitCodeProcess hp, code
    End If
    CloseHandle hp
    RunHidden = code
    Exit Function
failed:
    RunHidden = -1
End Function

Private Sub LogRestart(ByVal s As String)
    Dim f As Integer
    On Error Resume Next
    f = FreeFile
    Open DataDir() & "\restart.log" For Append As #f
    Print #f, Format$(Now, "yyyy-mm-dd hh:nn:ss") & "  " & s
    Close #f
End Sub

Public Function RestartTaskInstalled() As Boolean
    If mTask = 0 Then mTask = IIf(RunHidden(SysTool("schtasks.exe") & " /query /tn """ & TASK_NAME & """", 15000) = 0, 1, 2)
    RestartTaskInstalled = (mTask = 1)
End Function

' The normal half: asks UAC once to create (or remove) the task, then checks it.
Public Function SetRestartTask(ByVal enable As Boolean, ByVal hwndOwner As Long) As String
    Dim sei As SHELLEXECUTEINFO
    sei.cbSize = LenB(sei)
    sei.fMask = SEE_MASK_NOCLOSEPROCESS
    sei.hwnd = hwndOwner
    sei.lpVerb = "runas"
    sei.lpFile = App.Path & "\" & App.EXEName & ".exe"
    sei.lpParameters = "/restart-task " & IIf(enable, "install", "remove")
    sei.lpDirectory = App.Path
    sei.nShow = 0
    If ShellExecuteExA(sei) = 0 Or sei.hProcess = 0 Then SetRestartTask = "Administrator permission was not given; nothing was changed.": Exit Function
    WaitForSingleObject sei.hProcess, 60000
    CloseHandle sei.hProcess
    mTask = 0
    If RestartTaskInstalled() <> enable Then SetRestartTask = "Windows did not " & IIf(enable, "create", "remove") & " the task (see restart.log)."
End Function

Private Function XmlText(ByVal s As String) As String
    XmlText = Replace(Replace(Replace(s, "&", "&amp;"), "<", "&lt;"), ">", "&gt;")
End Function

' The elevated half of SetRestartTask.
Public Function RestartTaskElevated(ByVal action As String) As String
    Dim x As String, path As String, f As Integer, b() As Byte, code As Long
    If LCase$(action) = "remove" Then
        code = RunHidden(SysTool("schtasks.exe") & " /delete /tn """ & TASK_NAME & """ /f", 30000)
        LogRestart "task removed, schtasks exit code " & code
        Exit Function
    End If
    x = "<?xml version=""1.0"" encoding=""UTF-16""?>" & vbCrLf & _
        "<Task version=""1.2"" xmlns=""http://schemas.microsoft.com/windows/2004/02/mit/task"">" & vbCrLf & _
        "  <RegistrationInfo><Description>Restarts the M-Audio Fast Track Pro in software, like replugging it (FastTrackPanel).</Description></RegistrationInfo>" & vbCrLf & _
        "  <Principals><Principal id=""Author""><LogonType>InteractiveToken</LogonType><RunLevel>HighestAvailable</RunLevel></Principal></Principals>" & vbCrLf & _
        "  <Settings><MultipleInstancesPolicy>IgnoreNew</MultipleInstancesPolicy><DisallowStartIfOnBatteries>false</DisallowStartIfOnBatteries>" & _
        "<StopIfGoingOnBatteries>false</StopIfGoingOnBatteries><AllowHardTerminate>true</AllowHardTerminate><AllowStartOnDemand>true</AllowStartOnDemand>" & _
        "<Enabled>true</Enabled><Hidden>false</Hidden><ExecutionTimeLimit>PT5M</ExecutionTimeLimit><Priority>5</Priority></Settings>" & vbCrLf & _
        "  <Actions Context=""Author""><Exec><Command>" & XmlText(App.Path & "\" & App.EXEName & ".exe") & "</Command>" & _
        "<Arguments>/restart-device-elevated</Arguments><WorkingDirectory>" & XmlText(App.Path) & "</WorkingDirectory></Exec></Actions>" & vbCrLf & _
        "</Task>" & vbCrLf
    path = DataDir() & "\restart-task.xml"
    b = ChrW$(&HFEFF) & x                                   ' VB strings are UTF-16 LE: BOM + text
    On Error Resume Next
    Kill path
    On Error GoTo 0
    f = FreeFile
    Open path For Binary Access Write As #f
    Put #f, , b
    Close #f
    code = RunHidden(SysTool("schtasks.exe") & " /create /tn """ & TASK_NAME & """ /xml """ & path & """ /f", 30000)
    LogRestart "task created, schtasks exit code " & code
    On Error Resume Next
    Kill path
    If code <> 0 Then RestartTaskElevated = "schtasks exit code " & code
End Function

' Run by the task (elevated): restarts the device and writes pnputil's exit code to restart.result.
Public Sub RestartDeviceElevated()
    Dim id As String, code As Long, f As Integer
    id = FastTrackInstanceId()
    If Len(id) = 0 Then
        code = -2
    Else
        ' M-Audio's monitor service keeps the device open, which would make Windows refuse to stop it
        RunHidden SysTool("sc.exe") & " stop " & MONITOR_SERVICE, 30000
        PauseMs 1500
        code = RunHidden(SysTool("pnputil.exe") & " /restart-device """ & id & """", 120000)
        RunHidden SysTool("sc.exe") & " start " & MONITOR_SERVICE, 30000
    End If
    LogRestart "restart-device " & id & ": pnputil exit code " & code
    f = FreeFile
    Open DataDir() & "\restart.result" For Output As #f
    Print #f, CStr(code)
    Close #f
End Sub

' Closes the M-Audio Panel and its helper, which hold the device open.
Private Sub CloseMAudioPanel()
    Dim h As Long, pid As Long, hp As Long
    h = FindWindowA(PANEL_CLASS, vbNullString)
    If h <> 0 Then
        GetWindowThreadProcessId h, pid
        PostMessageA h, &H10, 0, 0                               ' WM_CLOSE
        hp = OpenProcess(&H100001, 0, pid)
        If hp <> 0 Then
            If WaitForSingleObject(hp, 3000) <> 0 Then TerminateProcess hp, 0
            CloseHandle hp
        End If
    End If
    RunHidden SysTool("taskkill.exe") & " /f /im DriverInterface.exe", 10000
End Sub

' The normal half: starts the task, waits, checks that every Fast Track channel is back, restores the defaults.
Public Function RestartDevice(result As String) As Boolean
    Dim d As String, e As String, i As Long, j As Long, f As Integer, txt As String, waited As Long, back As Boolean
    Dim ids() As String, n As Long, defOut As String, defIn As String, missing As String

    If CurrentDriver(d) <> drvMAudio Then result = "Not M-Audio's driver: nothing to restart.": Exit Function
    If Not RestartTaskInstalled() Then result = "The device restart is not set up (tick it in FastTrackPanel).": Exit Function
    If Not LoadEndpoints(e) Then result = e: Exit Function
    ReDim ids(0)
    For i = 0 To EpCount - 1
        If Eps(i).State = STATE_ACTIVE Then
            ReDim Preserve ids(n): ids(n) = Eps(i).Id: n = n + 1
            If Eps(i).IsDefault Then
                If Eps(i).Flow = 0 Then defOut = Eps(i).Id Else defIn = Eps(i).Id
            End If
        End If
    Next

    CloseMAudioPanel
    On Error Resume Next
    Kill DataDir() & "\restart.result"
    On Error GoTo 0
    If RunHidden(SysTool("schtasks.exe") & " /run /tn """ & TASK_NAME & """", 15000) <> 0 Then
        result = "The restart task did not start. Untick and tick the device restart in FastTrackPanel.": Exit Function
    End If
    Do
        PauseMs 500: waited = waited + 500
    Loop While Len(Dir$(DataDir() & "\restart.result")) = 0 And waited < 150000
    If Len(Dir$(DataDir() & "\restart.result")) = 0 Then result = "The device restart did not finish (see restart.log).": Exit Function
    f = FreeFile
    Open DataDir() & "\restart.result" For Input As #f
    If Not EOF(f) Then Line Input #f, txt
    Close #f
    Select Case Val(txt)
        Case 0
        Case 3010
            result = "Windows could not stop the Fast Track Pro now (a program holds it) and asks for a restart. Close audio programs and try again, or restart Windows."
            Exit Function
        Case -2
            result = "Fast Track Pro not found.": Exit Function
        Case Else
            result = "Windows could not restart the Fast Track Pro (pnputil exit code " & Trim$(txt) & ", see restart.log).": Exit Function
    End Select

    ' wait until every channel that was on is back, then give back the default output and input
    waited = 0
    Do
        PauseMs 500: waited = waited + 500
        back = LoadEndpoints(e)
        If back Then
            For j = 0 To n - 1
                For i = 0 To EpCount - 1
                    If Eps(i).Id = ids(j) And Eps(i).State = STATE_ACTIVE Then Exit For
                Next
                If i >= EpCount Then back = False: Exit For
            Next
        End If
    Loop While Not back And waited < 30000
    If Not back Then
        For j = 0 To n - 1
            For i = 0 To EpCount - 1
                If Eps(i).Id = ids(j) And Eps(i).State = STATE_ACTIVE Then Exit For
            Next
            If i >= EpCount Then missing = missing & IIf(Len(missing), ", ", "") & ids(j)
        Next
        result = "The Fast Track Pro restarted, but not every channel came back yet: " & missing
        Exit Function
    End If
    PauseMs 1000
    If Len(defOut) > 0 Then SetDefaultEndpoint defOut
    If Len(defIn) > 0 Then SetDefaultEndpoint defIn
    RestartDevice = True
    result = "Fast Track Pro restarted (like replugging it)."
End Function
