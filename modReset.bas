Attribute VB_Name = "modReset"
' "Reset output": with M-Audio's driver, unticks and re-ticks the active output channel in the M-Audio Panel, the
' manual fix for the muffled sound after Windows starts. The Panel draws its own controls (OpenGL), so the
' checkboxes are reached by posted mouse clicks at fixed client positions (the Panel is not DPI-aware, so they do
' not change with display scaling; positions measured on Panel 6.1.11). Each click is checked: the Windows output
' must disappear after the first and come back after the second; the default output and input are then set again.
' "Automatic reset": a shortcut in the user's Startup folder runs "/reset /delay 30" after every logon.
Option Explicit

Private Declare Function FindWindowA Lib "user32.dll" (ByVal lpClassName As String, ByVal lpWindowName As String) As Long
Private Declare Function PostMessageA Lib "user32.dll" (ByVal hwnd As Long, ByVal wMsg As Long, ByVal wParam As Long, ByVal lParam As Long) As Long
Private Declare Sub Sleep Lib "kernel32.dll" (ByVal dwMilliseconds As Long)
Private Declare Function OpenProcess Lib "kernel32.dll" (ByVal dwDesiredAccess As Long, ByVal bInheritHandle As Long, ByVal dwProcessId As Long) As Long
Private Declare Function WaitForSingleObject Lib "kernel32.dll" (ByVal hHandle As Long, ByVal dwMilliseconds As Long) As Long
Private Declare Function TerminateProcess Lib "kernel32.dll" (ByVal hProcess As Long, ByVal uExitCode As Long) As Long
Private Declare Function CloseHandle Lib "kernel32.dll" (ByVal hObject As Long) As Long

Private Const PANEL_CLASS As String = "{5ADE9773-A38F-4109-9F8A-C76B5EA73CA7}_ControlPanel"
Private Const WM_CLOSE As Long = &H10
Private Const WM_MOUSEMOVE As Long = &H200
Private Const WM_LBUTTONDOWN As Long = &H201
Private Const WM_LBUTTONUP As Long = &H202
Private Const CHECK_X As Long = 22         ' checkbox column in the Panel's client area
Private Const OUT12_Y As Long = 85         ' "Outputs 1 & 2"
Private Const OUT34_Y As Long = 105        ' "Outputs 3 & 4 (S/PDIF and unbalanced)"
Private Const LINK_NAME As String = "Fast Track Pro output reset.lnk"

Public Sub PauseMs(ByVal ms As Long)
    Sleep ms
End Sub

Private Sub ClickAt(ByVal h As Long, ByVal x As Long, ByVal y As Long)
    Dim lp As Long
    lp = y * &H10000 + x
    PostMessageA h, WM_MOUSEMOVE, 0, lp: Sleep 60
    PostMessageA h, WM_LBUTTONDOWN, 1, lp: Sleep 80
    PostMessageA h, WM_LBUTTONUP, 0, lp
End Sub

' Id of the active output with this Windows name, or "".
Private Function ActiveOutput(ByVal desc As String) As String
    Dim e As String, i As Long
    If Not LoadEndpoints(e) Then Exit Function
    For i = 0 To EpCount - 1
        If Eps(i).Flow = 0 And Eps(i).State = STATE_ACTIVE And StrComp(Eps(i).Desc, desc, vbTextCompare) = 0 Then
            ActiveOutput = Eps(i).Id: Exit Function
        End If
    Next
End Function

Private Function WaitOutput(ByVal desc As String, ByVal present As Boolean, ByVal ms As Long) As Boolean
    Dim waited As Long
    Do
        If (Len(ActiveOutput(desc)) > 0) = present Then WaitOutput = True: Exit Function
        Sleep 400: waited = waited + 400
    Loop While waited < ms
End Function

' Closes the Panel this tool opened; the process stays alive after its window closes, so it is ended if needed.
Private Sub ClosePanel(ByVal h As Long, ByVal pid As Long)
    Dim hp As Long
    If h <> 0 Then PostMessageA h, WM_CLOSE, 0, 0
    If pid = 0 Then Exit Sub
    hp = OpenProcess(&H100001, 0, pid)            ' SYNCHRONIZE | PROCESS_TERMINATE
    If hp = 0 Then Exit Sub
    If WaitForSingleObject(hp, 3000) <> 0 Then TerminateProcess hp, 0
    CloseHandle hp
End Sub

Public Function ResetOutput(result As String) As Boolean
    Dim d As String, e As String, i As Long, desc As String, y As Long, waited As Long
    Dim defIn As String, h As Long, pid As Long, p As String, id As String

    If CurrentDriver(d) <> drvMAudio Then result = "Not M-Audio's driver: nothing to reset.": Exit Function
    If Not LoadEndpoints(e) Then result = e: Exit Function
    For i = 0 To EpCount - 1
        If Eps(i).Flow = 0 And Eps(i).State = STATE_ACTIVE And Eps(i).IsDefault Then desc = Eps(i).Desc
        If Eps(i).Flow = 1 And Eps(i).State = STATE_ACTIVE And Eps(i).IsDefault Then defIn = Eps(i).Desc
    Next
    Select Case LCase$(desc)
        Case "s/pdif": y = OUT34_Y
        Case "line 1/2": y = OUT12_Y
        Case Else: result = "The default output is not a Fast Track Pro output.": Exit Function
    End Select

    h = FindWindowA(PANEL_CLASS, vbNullString)
    If h = 0 Then
        p = MAudioPanelPath()
        If Len(p) = 0 Then result = "M-Audio Panel not found.": Exit Function
        pid = Shell("""" & p & """", vbNormalNoFocus)
        Do While h = 0 And waited < 15000
            Sleep 300: waited = waited + 300
            h = FindWindowA(PANEL_CLASS, vbNullString)
        Loop
        If h = 0 Then result = "The M-Audio Panel did not open.": ClosePanel 0, pid: Exit Function
        Sleep 2500                                   ' let it read the hardware state
    End If

    Dim parked As String, parkedMuted As Boolean, ownId As String
    ClickAt h, CHECK_X, y
    If Not WaitOutput(desc, False, 6000) Then
        ' The Panel locks its channel controls while audio is streaming. Move Windows' default output to another
        ' device (muted, so nothing is heard there) so players release the Fast Track, then try again.
        parked = OtherActiveOutput()
        ownId = ActiveOutput(desc)
        If Len(parked) > 0 And Len(ownId) > 0 Then
            parkedMuted = GetEndpointMute(parked)
            SetEndpointMute parked, True
            SetDefaultEndpoint parked
            Sleep 1000
            ' disabling the Windows endpoint closes every stream on it, so the Panel unlocks
            SetEndpointEnabled ownId, False
            Sleep 2500
            ClickAt h, CHECK_X, y
            Sleep 2500
            SetEndpointEnabled ownId, True        ' the Panel's untick already removed it; this only undoes our disable
            If Not WaitOutput(desc, False, 6000) Then
                SetEndpointEnabled ownId, True
                SetDefaultEndpoint ownId
                Sleep 800
                If Not parkedMuted Then SetEndpointMute parked, False
                parked = ""
                result = "Audio is still streaming to the Fast Track (a program holds it). Pause playback, then reset again."
            End If
        Else
            result = "Audio is streaming, and the M-Audio Panel locks its controls while it does. Pause playback, then reset again."
        End If
    End If
    If Len(result) = 0 Then
        Sleep 500
        ClickAt h, CHECK_X, y
        If Not WaitOutput(desc, True, 10000) Then
            ClickAt h, CHECK_X, y                     ' a second try, in case the click was lost
            If Not WaitOutput(desc, True, 10000) Then result = "The output did not come back: open the M-Audio Panel and tick it."
        End If
        If Len(result) = 0 Then
            Sleep 1000
            id = ActiveOutput(desc)
            If Len(id) > 0 Then SetDefaultEndpoint id
            If Len(defIn) > 0 And LoadEndpoints(e) Then
                For i = 0 To EpCount - 1
                    If Eps(i).Flow = 1 And Eps(i).State = STATE_ACTIVE And StrComp(Eps(i).Desc, defIn, vbTextCompare) = 0 Then SetDefaultEndpoint Eps(i).Id
                Next
            End If
            ResetOutput = True
            result = "Output reset (" & desc & ")." & IIf(Len(parked) > 0, " Playback was moved away for a moment and back.", "")
        End If
        If Len(parked) > 0 Then
            Sleep 800
            If Not parkedMuted Then SetEndpointMute parked, False
        End If
    End If
    If pid <> 0 Then ClosePanel h, pid
End Function

Private Function StartupLink() As String
    StartupLink = CreateObject("WScript.Shell").SpecialFolders("Startup") & "\" & LINK_NAME
End Function

Public Function AutoResetInstalled() As Boolean
    On Error Resume Next
    AutoResetInstalled = (Len(Dir$(StartupLink())) > 0)
End Function

' Adds or removes the Startup-folder shortcut that runs the reset after every logon (no administrator rights).
Public Function SetAutoReset(ByVal enable As Boolean) As String
    Dim lnk As Object, path As String
    On Error GoTo failed
    path = StartupLink()
    If enable Then
        Set lnk = CreateObject("WScript.Shell").CreateShortcut(path)
        lnk.TargetPath = App.Path & "\" & App.EXEName & ".exe"
        lnk.Arguments = "/reset /delay 30"
        lnk.WorkingDirectory = App.Path
        lnk.WindowStyle = 7
        lnk.Description = "Fast Track Pro: re-enables the output 30 s after logon (fixes the muffled sound)"
        lnk.Save
    ElseIf Len(Dir$(path)) > 0 Then
        Kill path
    End If
    Exit Function
failed:
    SetAutoReset = Err.Description
End Function

Public Sub LogLine(ByVal s As String)
    Dim f As Integer
    On Error Resume Next
    f = FreeFile
    Open App.Path & "\FastTrackPanel.log" For Append As #f
    Print #f, Format$(Now, "yyyy-mm-dd hh:nn:ss") & "  " & s
    Close #f
End Sub
