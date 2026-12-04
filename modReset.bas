Attribute VB_Name = "modReset"
' "Reset output": with M-Audio's driver, turns the active output channel off and back on, the fix for the muffled
' sound. Since 1.0.8 it talks to the driver directly, the same call M-Audio's Panel makes through its helper
' (DriverInterface.exe): a KS property on the device's topology filter, set {55A8C0F3-67A0-4AF8-9C0D-EC86AE3F6789},
'   id 0x10  channel mask, SET only (0x1 Outputs 1&2, 0x2 Outputs 3&4, 0x4 S/PDIF input, 0x8 Inputs 1&2)
'   id 0x01  configuration block (GET); its second DWORD is the current channel mask
'   id 0x09  streaming (GET): non-zero while audio plays; the Panel locks its channel controls then, and so do we
'   id 0x04  sample rate (GET; never set here)
' No window, no clicks, no administrator rights. Only the bit of the output that is already on is cleared and set
' again; the reset ends with exactly the mask and rate it found, and changes nothing while audio is streaming.
' "Automatic reset": a shortcut in the user's Startup folder runs "/reset /delay 30" after every logon.
Option Explicit

Private Declare Function CreateFileW Lib "kernel32.dll" (ByVal lpFileName As Long, ByVal dwDesiredAccess As Long, ByVal dwShareMode As Long, _
    ByVal lpSecurityAttributes As Long, ByVal dwCreationDisposition As Long, ByVal dwFlagsAndAttributes As Long, ByVal hTemplateFile As Long) As Long
Private Declare Function DeviceIoControl Lib "kernel32.dll" (ByVal hDevice As Long, ByVal dwIoControlCode As Long, ByVal lpInBuffer As Long, _
    ByVal nInBufferSize As Long, ByVal lpOutBuffer As Long, ByVal nOutBufferSize As Long, lpBytesReturned As Long, ByVal lpOverlapped As Long) As Long
Private Declare Function CloseHandle Lib "kernel32.dll" (ByVal hObject As Long) As Long
Private Declare Sub Sleep Lib "kernel32.dll" (ByVal dwMilliseconds As Long)

Private Type KSPROP
    PropSet As GUIDT
    Id As Long
    Flags As Long
End Type

Private Const KS_SET_GUID As String = "{55A8C0F3-67A0-4AF8-9C0D-EC86AE3F6789}"
Private Const TOPOLOGY_SUFFIX As String = "#{dda54a40-1e4c-11d1-a050-405705c10000}\{5ade9773-a38f-4109-9f8a-c76b5ea73ca7}"
Private Const IOCTL_KS_PROPERTY As Long = &H2F0003
Private Const KSPROPERTY_TYPE_GET As Long = 1
Private Const KSPROPERTY_TYPE_SET As Long = 2
Private Const ID_CONFIG As Long = &H1
Private Const ID_RATE As Long = &H4
Private Const ID_STREAMING As Long = &H9
Private Const ID_MASK As Long = &H10
Private Const INVALID_HANDLE As Long = -1
Private Const LINK_NAME As String = "Fast Track Pro output reset.lnk"

Public Sub PauseMs(ByVal ms As Long)
    Sleep ms
End Sub

' Opens the Fast Track Pro's topology filter, or returns INVALID_HANDLE.
Private Function OpenDriver() As Long
    Dim inst As String, path As String
    OpenDriver = INVALID_HANDLE
    inst = FastTrackInstanceId()
    If Len(inst) = 0 Then Exit Function
    path = "\\?\" & LCase$(Replace(inst, "\", "#")) & TOPOLOGY_SUFFIX
    OpenDriver = CreateFileW(StrPtr(path), &HC0000000, 3, 0, 3, 0, 0)     ' read/write, share read/write, OPEN_EXISTING
End Function

' Reads property id into buf; returns the bytes returned, or -1.
Private Function KsGet(ByVal h As Long, ByVal id As Long, buf() As Byte) As Long
    Dim p As KSPROP, n As Long
    p.PropSet = MakeGuid(KS_SET_GUID): p.Id = id: p.Flags = KSPROPERTY_TYPE_GET
    ReDim buf(127)
    If DeviceIoControl(h, IOCTL_KS_PROPERTY, VarPtr(p), LenB(p), VarPtr(buf(0)), 128, n, 0) = 0 Then KsGet = -1 Else KsGet = n
End Function

Private Function KsGetLong(ByVal h As Long, ByVal id As Long, ByVal offset As Long, value As Long) As Boolean
    Dim b() As Byte, n As Long
    n = KsGet(h, id, b)
    If n < offset + 4 Then Exit Function
    value = b(offset) Or (CLng(b(offset + 1)) * &H100&) Or (CLng(b(offset + 2)) * &H10000) Or ((CLng(b(offset + 3)) And &H7F&) * &H1000000)
    If b(offset + 3) And &H80 Then value = value Or &H80000000
    KsGetLong = True
End Function

Private Function KsSetLong(ByVal h As Long, ByVal id As Long, ByVal value As Long) As Boolean
    Dim p As KSPROP, n As Long
    p.PropSet = MakeGuid(KS_SET_GUID): p.Id = id: p.Flags = KSPROPERTY_TYPE_SET
    KsSetLong = (DeviceIoControl(h, IOCTL_KS_PROPERTY, VarPtr(p), LenB(p), VarPtr(value), 4, n, 0) <> 0)
End Function

' Channel mask implied by the Fast Track endpoints Windows shows (an endpoint exists only while its channel is on).
Private Function MaskFromEndpoints() As Long
    Dim e As String, i As Long, m As Long
    If Not LoadEndpoints(e) Then MaskFromEndpoints = -1: Exit Function
    For i = 0 To EpCount - 1
        Select Case LCase$(Eps(i).Desc)
            Case "line 1/2": If Eps(i).Flow = 0 Then m = m Or 1 Else m = m Or 8
            Case "s/pdif": If Eps(i).Flow = 0 Then m = m Or 2 Else m = m Or 4
        End Select
    Next
    MaskFromEndpoints = m
End Function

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

' Read-only report for /status: what the driver says and what the reset would do. Changes nothing.
Public Function DriverStatus() As String
    Dim h As Long, m As Long, s As Long, r As Long, d As String, t As String
    If CurrentDriver(d) <> drvMAudio Then DriverStatus = "Not M-Audio's driver.": Exit Function
    h = OpenDriver()
    If h = INVALID_HANDLE Then DriverStatus = "The Fast Track Pro driver could not be opened.": Exit Function
    t = "instance=" & FastTrackInstanceId()
    If KsGetLong(h, ID_CONFIG, 4, m) Then t = t & vbCrLf & "driver mask=0x" & Hex$(m) Else t = t & vbCrLf & "driver mask=unreadable"
    t = t & vbCrLf & "endpoint mask=0x" & Hex$(MaskFromEndpoints())
    If KsGetLong(h, ID_STREAMING, 0, s) Then t = t & vbCrLf & "streaming=" & s Else t = t & vbCrLf & "streaming=unreadable"
    If KsGetLong(h, ID_RATE, 0, r) Then t = t & vbCrLf & "rate=" & r Else t = t & vbCrLf & "rate=unreadable"
    CloseHandle h
    DriverStatus = t
End Function

Public Function ResetOutput(result As String) As Boolean
    Dim d As String, e As String, i As Long, desc As String, bit As Long, defIn As String, id As String
    Dim h As Long, mask As Long, epMask As Long, streaming As Long, rate As Long, rate2 As Long, after As Long

    If CurrentDriver(d) <> drvMAudio Then result = "Not M-Audio's driver: nothing to reset.": Exit Function
    If Not LoadEndpoints(e) Then result = e: Exit Function
    For i = 0 To EpCount - 1
        If Eps(i).Flow = 0 And Eps(i).State = STATE_ACTIVE And Eps(i).IsDefault Then desc = Eps(i).Desc
        If Eps(i).Flow = 1 And Eps(i).State = STATE_ACTIVE And Eps(i).IsDefault Then defIn = Eps(i).Desc
    Next
    Select Case LCase$(desc)
        Case "s/pdif": bit = 2
        Case "line 1/2": bit = 1
        Case Else: result = "The default output is not a Fast Track Pro output.": Exit Function
    End Select

    h = OpenDriver()
    If h = INVALID_HANDLE Then result = "The Fast Track Pro driver could not be opened; nothing was changed.": Exit Function
    ' every check passes before anything is changed
    epMask = MaskFromEndpoints()
    If Not KsGetLong(h, ID_CONFIG, 4, mask) Then
        result = "The driver did not report its channels; nothing was changed."
    ElseIf mask <> epMask Or (mask And bit) = 0 Then
        result = "The driver's channels (0x" & Hex$(mask) & ") do not match Windows' (0x" & Hex$(epMask) & "); nothing was changed."
    ElseIf Not KsGetLong(h, ID_STREAMING, 0, streaming) Then
        result = "The driver did not report whether audio is playing; nothing was changed."
    ElseIf streaming <> 0 Then
        result = "Audio is playing, and the driver does not take channel changes while it does. Pause playback, then press Ctrl+Alt+F again."
    ElseIf Not KsGetLong(h, ID_RATE, 0, rate) Then
        result = "The driver did not report its sample rate; nothing was changed."
    End If
    If Len(result) > 0 Then CloseHandle h: Exit Function

    If Not KsSetLong(h, ID_MASK, mask And Not bit) Then
        result = "The driver refused the change; nothing was changed."
        CloseHandle h: Exit Function
    End If
    WaitOutput desc, False, 6000
    Sleep 500
    ' setting the full mask is idempotent, so it can be repeated safely
    KsSetLong h, ID_MASK, mask
    If Not WaitOutput(desc, True, 10000) Then
        KsSetLong h, ID_MASK, mask
        If Not WaitOutput(desc, True, 10000) Then result = "The output did not come back yet: wait a moment, or press Ctrl+Alt+F again."
    End If
    If KsGetLong(h, ID_CONFIG, 4, after) Then
        If after <> mask Then KsSetLong h, ID_MASK, mask
    End If
    If KsGetLong(h, ID_RATE, 0, rate2) Then
        If rate2 <> rate Then LogLine "warning: sample rate changed from " & rate & " to " & rate2 & " during the reset (not set by FastTrackPanel)"
    End If
    CloseHandle h
    If Len(result) > 0 Then Exit Function

    Sleep 1000
    id = ActiveOutput(desc)
    If Len(id) > 0 Then SetDefaultEndpoint id
    If Len(defIn) > 0 And LoadEndpoints(e) Then
        For i = 0 To EpCount - 1
            If Eps(i).Flow = 1 And Eps(i).State = STATE_ACTIVE And StrComp(Eps(i).Desc, defIn, vbTextCompare) = 0 Then SetDefaultEndpoint Eps(i).Id
        Next
    End If
    ResetOutput = True
    result = "Output reset (" & desc & ")."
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
