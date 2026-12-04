VERSION 5.00
Begin VB.Form frmMain 
   BorderStyle     =   1  'Fixed Single
   Caption         =   "Fast Track Pro"
   ClientHeight    =   5000
   ClientLeft      =   45
   ClientTop       =   390
   ClientWidth     =   5640
   MaxButton       =   0   'False
   ScaleHeight     =   5000
   ScaleWidth      =   5640
   StartUpPosition =   2  'CenterScreen
   Begin VB.Timer tmrRefresh 
      Interval        =   3000
      Left            =   5160
      Top             =   0
   End
   Begin VB.CommandButton cmdSound 
      Caption         =   "Sound..."
      ToolTipText     =   "Opens the Windows Sound panel"
      Height          =   375
      Left            =   3840
      TabIndex        =   8
      Top             =   4440
      Width           =   1680
   End
   Begin VB.CheckBox chkAuto 
      Caption         =   "Reset the output automatically after logon (fixes the muffled sound)"
      Height          =   480
      Left            =   120
      TabIndex        =   13
      Top             =   4100
      Width           =   5400
   End
   Begin VB.CheckBox chkRestart 
      Caption         =   "Reset by restarting the Fast Track Pro, like replugging it (asks for administrator permission once)"
      Height          =   480
      Left            =   120
      TabIndex        =   15
      Top             =   4580
      Width           =   5400
   End
   Begin VB.CommandButton cmdDriver 
      Caption         =   "Driver..."
      Height          =   375
      Left            =   1440
      TabIndex        =   14
      Top             =   4440
      Width           =   1260
   End
   Begin VB.CommandButton cmdReset 
      Caption         =   "Reset output"
      Height          =   375
      Left            =   120
      TabIndex        =   12
      Top             =   4440
      Width           =   1680
   End
   Begin VB.CommandButton cmdPanel 
      Caption         =   "M-Audio..."
      ToolTipText     =   "Opens the M-Audio Panel"
      Height          =   375
      Left            =   2040
      TabIndex        =   7
      Top             =   4440
      Width           =   1680
   End
   Begin VB.Frame fraIn 
      Caption         =   "Default input"
      Height          =   735
      Left            =   120
      TabIndex        =   5
      Top             =   3240
      Width           =   5400
      Begin VB.OptionButton optIn 
         Caption         =   "-"
         Height          =   300
         Index           =   0
         Left            =   180
         TabIndex        =   6
         Top             =   300
         Width           =   5040
      End
   End
   Begin VB.Frame fraOut 
      Caption         =   "Default output"
      Height          =   735
      Left            =   120
      TabIndex        =   3
      Top             =   2400
      Width           =   5400
      Begin VB.OptionButton optOut 
         Caption         =   "-"
         Height          =   300
         Index           =   0
         Left            =   180
         TabIndex        =   4
         Top             =   300
         Width           =   5040
      End
   End
   Begin VB.Frame fraChannels 
      Caption         =   "Channels"
      Height          =   1455
      Left            =   120
      TabIndex        =   1
      Top             =   840
      Width           =   5400
      Begin VB.CheckBox chkEp 
         Caption         =   "-"
         Height          =   300
         Index           =   0
         Left            =   180
         TabIndex        =   2
         Top             =   300
         Width           =   5040
      End
   End
   Begin VB.Label lblHint 
      Caption         =   ""
      ForeColor       =   &H00808080&
      Height          =   495
      Left            =   120
      TabIndex        =   9
      Top             =   4000
      Width           =   5400
   End
   Begin VB.Label lblDriver 
      Caption         =   ""
      Height          =   300
      Left            =   120
      TabIndex        =   10
      Top             =   480
      Width           =   5400
   End
   Begin VB.Label lblTitle 
      Caption         =   "Fast Track Pro"
      Height          =   375
      Left            =   120
      TabIndex        =   0
      Top             =   60
      Width           =   5400
   End
   Begin VB.Label lblStatus 
      BorderStyle     =   1  'Fixed Single
      Caption         =   ""
      Height          =   300
      Left            =   0
      TabIndex        =   11
      Top             =   4700
      Width           =   5640
   End
End
Attribute VB_Name = "frmMain"
Attribute VB_GlobalNameSpace = False
Attribute VB_Creatable = False
Attribute VB_PredeclaredId = True
Attribute VB_Exposed = False
' FastTrackPanel: turns the Fast Track Pro's channels on and off and picks the default output and input,
' with M-Audio's driver or with Windows' own USB Audio driver. Refreshes every 3 s.
Option Explicit

Private mUpdating As Boolean
Private mSig As String
Private mOutMap() As Long
Private mInMap() As Long

Private Const ROW As Long = 330

Private Sub Form_Load()
    Dim c As Control
    On Error Resume Next
    For Each c In Me.Controls
        c.Font.Name = "Segoe UI"
        c.Font.Size = 9
    Next
    On Error GoTo 0
    lblTitle.Font.Size = 14
    lblTitle.Font.Bold = True
    SetAppIcon Me.hwnd
    lblTitle.ForeColor = &H1E8CE6     ' the M-Audio panel's orange
    If Len(Trim$(Command$)) > 0 Then RunCommandLine Trim$(Command$): Unload Me: Exit Sub
    FinishPendingSwitch
    RefreshUi True
End Sub

' Command line (for scripts and tests), results in FastTrackPanel.out beside the exe:
'   /list   /enable <endpoint id>   /disable <endpoint id>   /default <endpoint id>
Private Sub RunCommandLine(ByVal cmd As String)
    Dim f As Integer, verb As String, arg As String, sp As Long, i As Long, hr As Long, errText As String, detail As String, ok As Boolean, res As String
    sp = InStr(cmd, " ")
    If sp > 0 Then
        verb = LCase$(Left$(cmd, sp - 1)): arg = Trim$(Mid$(cmd, sp + 1))
    Else
        verb = LCase$(cmd)
    End If
    arg = Replace(arg, """", "")
    f = FreeFile
    Open App.Path & "\FastTrackPanel.out" For Output As #f
    Select Case verb
        Case "/list"
            Print #f, "driver=" & CurrentDriver(detail) & " (" & detail & ")"
            If LoadEndpoints(errText) Then
                For i = 0 To EpCount - 1
                    Print #f, IIf(Eps(i).Flow = 0, "out", "in") & vbTab & Eps(i).State & vbTab & IIf(Eps(i).IsDefault, "default", "-") & vbTab & _
                              Eps(i).Id & vbTab & Eps(i).Desc & vbTab & Eps(i).Label
                Next
            Else
                Print #f, "error: " & errText
            End If
        Case "/enable", "/disable"
            hr = SetEndpointEnabled(arg, verb = "/enable")
            Print #f, verb & " " & arg & " -> " & HexHr(hr)
        Case "/default"
            hr = SetDefaultEndpoint(arg)
            Print #f, "/default " & arg & " -> " & HexHr(hr)
        Case "/reset"
            If LCase$(Left$(arg, 6)) = "/delay" Then PauseMs 1000 * IIf(Val(Mid$(arg, 7)) > 600, 600, Val(Mid$(arg, 7)))
            If FinishPendingSwitch() Then LogLine "finished the driver switch after the restart"
            ' after logon (/delay) the light output toggle; Ctrl+Alt+F restarts the device when that is set up
            If Len(arg) = 0 And RestartTaskInstalled() Then ok = RestartDevice(res) Else ok = ResetOutput(res)
            Print #f, res
            LogLine "/reset: " & res
        Case "/restart-device"
            ok = RestartDevice(res)
            Print #f, res
            LogLine "/restart-device: " & res
        Case "/restart-device-elevated"
            RestartDeviceElevated
        Case "/restart-task"
            res = RestartTaskElevated(arg)
            Print #f, "/restart-task " & arg & " -> " & IIf(Len(res) = 0, "ok", res)
        Case "/driver-elevated"
            res = SwitchDriverElevated(arg)
            Print #f, "/driver-elevated " & arg & " -> " & IIf(Len(res) = 0, "ok", res)
        Case "/driver"
            res = SwitchDriver(arg, 0)
            Print #f, "/driver " & arg & " -> " & IIf(Len(res) = 0, "ok", res)
        Case "/install", "/uninstall"
            res = SetAutoReset(verb = "/install")
            Print #f, verb & " -> " & IIf(Len(res) = 0, "ok", res)
        Case Else
            Print #f, "unknown: " & cmd
    End Select
    Close #f
End Sub

Private Sub tmrRefresh_Timer()
    RefreshUi False
End Sub

Private Sub RefreshUi(ByVal force As Boolean)
    Dim errText As String, detail As String, drv As DriverKind
    Dim sig As String, i As Long, n As Long, y As Long, nOut As Long, nIn As Long
    Dim showHint As Boolean, showMAudio As Boolean

    If Not LoadEndpoints(errText) Then EpCount = 0
    drv = CurrentDriver(detail)
    sig = CStr(drv)
    For i = 0 To EpCount - 1
        sig = sig & "|" & Eps(i).Id & ":" & Eps(i).State & ":" & Eps(i).IsDefault & ":" & Eps(i).Label
    Next
    If sig = mSig And Not force Then Exit Sub
    mSig = sig
    mUpdating = True

    For i = chkEp.UBound To 1 Step -1: Unload chkEp(i): Next
    For i = optOut.UBound To 1 Step -1: Unload optOut(i): Next
    For i = optIn.UBound To 1 Step -1: Unload optIn(i): Next

    ' Channels: every endpoint of the device that Windows shows
    y = 300: n = 0
    For i = 0 To EpCount - 1
        If n > 0 Then Load chkEp(n)
        With chkEp(n)
            .Caption = Amp(Eps(i).Label) & IIf(Eps(i).State = STATE_UNPLUGGED, "  (unplugged)", "")
            .Tag = CStr(i)
            .Value = IIf(Eps(i).State = STATE_ACTIVE, vbChecked, vbUnchecked)
            .Enabled = (Eps(i).State <> STATE_UNPLUGGED)
            .Top = y
            .Visible = True
        End With
        y = y + ROW: n = n + 1
    Next
    If n = 0 Then
        chkEp(0).Caption = "No Fast Track Pro channel found"
        chkEp(0).Value = vbUnchecked
        chkEp(0).Enabled = False
        chkEp(0).Tag = "-1"
        chkEp(0).Visible = True
        y = y + ROW
    End If
    fraChannels.Height = y + 90

    ' Default output / input: the active endpoints
    ReDim mOutMap(0): ReDim mInMap(0)
    nOut = 0: nIn = 0
    For i = 0 To EpCount - 1
        If Eps(i).State = STATE_ACTIVE Then
            If Eps(i).Flow = 0 Then
                If nOut > 0 Then Load optOut(nOut)
                ReDim Preserve mOutMap(nOut): mOutMap(nOut) = i
                With optOut(nOut)
                    .Caption = Amp(Eps(i).Label): .Value = Eps(i).IsDefault: .Enabled = True
                    .Top = 300 + nOut * ROW: .Visible = True
                End With
                nOut = nOut + 1
            Else
                If nIn > 0 Then Load optIn(nIn)
                ReDim Preserve mInMap(nIn): mInMap(nIn) = i
                With optIn(nIn)
                    .Caption = Amp(Eps(i).Label): .Value = Eps(i).IsDefault: .Enabled = True
                    .Top = 300 + nIn * ROW: .Visible = True
                End With
                nIn = nIn + 1
            End If
        End If
    Next
    If nOut = 0 Then optOut(0).Caption = "(no active output)": optOut(0).Value = False: optOut(0).Enabled = False: mOutMap(0) = -1: nOut = 1
    If nIn = 0 Then optIn(0).Caption = "(no active input)": optIn(0).Value = False: optIn(0).Enabled = False: mInMap(0) = -1: nIn = 1
    fraOut.Top = fraChannels.Top + fraChannels.Height + 90
    fraOut.Height = 300 + nOut * ROW + 60
    fraIn.Top = fraOut.Top + fraOut.Height + 90
    fraIn.Height = 300 + nIn * ROW + 60

    ' Driver line, hint, buttons, status bar
    Select Case drv
        Case drvMAudio
            lblDriver.Caption = "Driver: M-Audio (" & detail & ")"
            lblHint.Caption = "With M-Audio's driver, the channels turned off in the M-Audio Panel do not appear here; " & _
                              "turn them on there first."
        Case drvWindows
            lblDriver.Caption = "Driver: Windows USB Audio (" & detail & ")"
            lblHint.Caption = "Windows' driver: 16-bit, 44.1 kHz output. Rename a channel in FastTrackPanel.ini, section [Labels]."
        Case drvOther
            lblDriver.Caption = "Driver: " & detail
            lblHint.Caption = ""
        Case Else
            lblDriver.Caption = "Driver: -"
            lblHint.Caption = ""
    End Select
    lblHint.Top = fraIn.Top + fraIn.Height + 60
    ' .Visible reads False until the form is shown, so the layout uses its own flags
    showHint = (Len(lblHint.Caption) > 0)
    showMAudio = (drv = drvMAudio)
    lblHint.Visible = showHint
    cmdPanel.Visible = (showMAudio And Len(MAudioPanelPath()) > 0)
    cmdReset.Visible = showMAudio
    chkAuto.Visible = showMAudio
    chkAuto.Value = IIf(AutoResetInstalled(), vbChecked, vbUnchecked)
    chkAuto.Top = lblHint.Top + IIf(showHint, lblHint.Height + 60, 0)
    chkRestart.Visible = showMAudio
    If showMAudio Then chkRestart.Value = IIf(RestartTaskInstalled(), vbChecked, vbUnchecked)
    chkRestart.Top = chkAuto.Top + IIf(showMAudio, chkAuto.Height, 0)
    cmdPanel.Top = chkRestart.Top + IIf(showMAudio, chkRestart.Height + 120, 0)
    cmdDriver.Visible = (drv = drvMAudio Or drv = drvWindows)
    ' buttons left to right, only the ones that apply
    Dim btn As Variant, x As Long, b As Object
    x = 120
    For Each btn In Array("cmdReset", "cmdDriver", "cmdPanel", "cmdSound")
        Set b = Me.Controls(btn)
        b.Top = cmdPanel.Top
        b.Width = 1290
        If (btn = "cmdReset" And showMAudio) Or (btn = "cmdDriver" And (drv = drvMAudio Or drv = drvWindows)) Or _
           (btn = "cmdPanel" And showMAudio And Len(MAudioPanelPath()) > 0) Or btn = "cmdSound" Then
            b.Left = x: x = x + 1290 + 80
        End If
    Next
    lblStatus.Top = cmdSound.Top + cmdSound.Height + 120
    If drv = drvNone Then
        lblStatus.Caption = " Hardware not connected"
    ElseIf Len(errText) > 0 Then
        lblStatus.Caption = " " & errText
    Else
        lblStatus.Caption = " Hardware connected"
    End If
    Me.Height = Me.Height - Me.ScaleHeight + lblStatus.Top + lblStatus.Height
    mUpdating = False
End Sub

' A single & in a caption marks a keyboard shortcut; && shows the character.
Private Function Amp(ByVal s As String) As String
    Amp = Replace(s, "&", "&&")
End Function

Private Sub chkEp_Click(Index As Integer)
    Dim i As Long, hr As Long
    If mUpdating Then Exit Sub
    i = CLng(chkEp(Index).Tag)
    If i < 0 Then Exit Sub
    hr = SetEndpointEnabled(Eps(i).Id, chkEp(Index).Value = vbChecked)
    If hr <> 0 Then MsgBox "Windows refused to change " & Eps(i).Label & " (" & HexHr(hr) & ").", vbExclamation
    RefreshUi True
End Sub

Private Sub optOut_Click(Index As Integer)
    If mUpdating Then Exit Sub
    MakeDefault mOutMap(Index)
End Sub

Private Sub optIn_Click(Index As Integer)
    If mUpdating Then Exit Sub
    MakeDefault mInMap(Index)
End Sub

Private Sub MakeDefault(ByVal i As Long)
    Dim hr As Long
    If i < 0 Then Exit Sub
    hr = SetDefaultEndpoint(Eps(i).Id)
    If hr <> 0 Then MsgBox "Windows refused to make " & Eps(i).Label & " the default (" & HexHr(hr) & ").", vbExclamation
    RefreshUi True
End Sub

Private Sub cmdDriver_Click()
    Dim d As String, drv As DriverKind, target As String, msg As String, res As String
    drv = CurrentDriver(d)
    If drv = drvMAudio Then
        target = "windows"
        msg = "Switch the Fast Track Pro to Windows' own USB Audio driver?" & vbCrLf & vbCrLf & _
              "+ no muffled sound at startup, no lost sound, no blue screens from the old driver" & vbCrLf & _
              "- 16-bit, 44.1 kHz output; no ASIO; no M-Audio Panel; in our test the voice sounded thinner" & vbCrLf & vbCrLf & _
              "M-Audio's driver is saved first, so you can switch back here at any time." & vbCrLf & _
              "Close Audition, your DAW and other audio programs first." & vbCrLf & _
              "Windows asks for administrator permission. Sound stops for about a minute."
    ElseIf drv = drvWindows Then
        target = "maudio"
        If Not HasDriverBackup() Then
            MsgBox "There is no saved M-Audio driver on this PC. Install it from M-Audio's website (Fast Track Pro, Windows).", vbInformation
            Exit Sub
        End If
        msg = "Switch the Fast Track Pro back to M-Audio's driver (the copy saved when you left it)?" & vbCrLf & vbCrLf & _
              "Windows asks for administrator permission. Sound stops for about a minute."
    Else
        Exit Sub
    End If
    If MsgBox(msg, vbQuestion Or vbYesNo Or vbDefaultButton2, "Fast Track Pro driver") <> vbYes Then Exit Sub
    Me.MousePointer = vbHourglass
    lblStatus.Caption = " Switching the driver..."
    Me.Refresh
    tmrRefresh.Enabled = False
    res = SwitchDriver(target, Me.hwnd)
    tmrRefresh.Enabled = True
    Me.MousePointer = vbDefault
    LogLine "driver -> " & target & ": " & IIf(Len(res) = 0, "ok", res)
    RefreshUi True
    If res = RESTART_NEEDED Then
        MsgBox "Windows needs a restart to finish the driver switch. Restart Windows, then open FastTrackPanel once " & _
               "(or let the logon reset run): it enables the new channels and sets the default output and input.", vbInformation, "Fast Track Pro driver"
        lblStatus.Caption = " Restart Windows to finish the driver switch."
    ElseIf Len(res) > 0 Then
        MsgBox res, vbExclamation, "Fast Track Pro driver"
    Else
        lblStatus.Caption = " Driver switched."
    End If
End Sub

Private Sub cmdPanel_Click()
    Dim p As String
    p = MAudioPanelPath()
    If Len(p) > 0 Then Shell """" & p & """", vbNormalFocus
End Sub

Private Sub cmdSound_Click()
    Shell "control.exe mmsys.cpl", vbNormalFocus
End Sub

Private Sub cmdReset_Click()
    Dim res As String
    Me.MousePointer = vbHourglass
    cmdReset.Enabled = False
    lblStatus.Caption = IIf(RestartTaskInstalled(), " Restarting the Fast Track Pro...", " Resetting the output...")
    lblStatus.Refresh
    If RestartTaskInstalled() Then RestartDevice res Else ResetOutput res
    LogLine "button: " & res
    cmdReset.Enabled = True
    Me.MousePointer = vbDefault
    RefreshUi True
    lblStatus.Caption = " " & res
End Sub

Private Sub chkRestart_Click()
    Dim res As String, want As Boolean
    If mUpdating Then Exit Sub
    want = (chkRestart.Value = vbChecked)
    If want Then
        If MsgBox("Reset by restarting the Fast Track Pro in software, the same as unplugging and replugging it, " & _
                  "but in order (no pulled cable, so no blue screen from the old driver)?" & vbCrLf & vbCrLf & _
                  "Sound stops for a few seconds. Your channels and sample rate stay as they are." & vbCrLf & _
                  "Windows asks for administrator permission once, now; Ctrl+Alt+F and Reset then need no prompt.", _
                  vbQuestion Or vbYesNo, "Fast Track Pro restart") <> vbYes Then RefreshUi True: Exit Sub
    End If
    res = SetRestartTask(want, Me.hwnd)
    If Len(res) > 0 Then MsgBox res, vbExclamation, "Fast Track Pro restart"
    RefreshUi True
End Sub

Private Sub chkAuto_Click()
    Dim res As String
    If mUpdating Then Exit Sub
    res = SetAutoReset(chkAuto.Value = vbChecked)
    If Len(res) > 0 Then MsgBox "Could not change the automatic reset: " & res, vbExclamation
    RefreshUi True
End Sub
