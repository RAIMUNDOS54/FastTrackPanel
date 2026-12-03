Attribute VB_Name = "modAudio"
' The Fast Track Pro's Windows audio endpoints (Core Audio / MMDevice API), with either driver:
' M-Audio's (endpoints "Line 1/2", "S/PDIF", ...) or Windows' own USB Audio driver.
' Enable/disable and default device go through IPolicyConfig, the interface the Windows Sound panel uses.
Option Explicit

Public Type EndpointInfo
    Id As String          ' {0.0.0.00000000}.{guid}
    Desc As String        ' Windows name, e.g. "S/PDIF"
    Adapter As String     ' e.g. "M-Audio Fast Track Pro"
    Flow As Long          ' 0 = output (render), 1 = input (capture)
    State As Long         ' 1 active, 2 disabled, 8 unplugged
    IsDefault As Boolean
    Label As String
    Pin As Long           ' KS pin of the endpoint (Windows' driver: 0 = outputs 1/2, 1 = outputs 3/4)
End Type

Public Eps() As EndpointInfo
Public EpCount As Long

Private Const CLSID_MMDeviceEnumerator As String = "{BCDE0395-E52F-467C-8E3D-C4579291692E}"
Private Const IID_IMMDeviceEnumerator As String = "{A95664D2-9614-4F35-A746-DE8DB63617E6}"
Private Const CLSID_PolicyConfigClient As String = "{870AF99C-171D-4F9E-AF0D-E63DF40C2BC9}"
Private Const IID_IPolicyConfig As String = "{F8679F50-850A-41CF-9C72-430F290290C8}"

Public Const STATE_ACTIVE As Long = 1
Public Const STATE_DISABLED As Long = 2
Public Const STATE_UNPLUGGED As Long = 8

' Hardware the endpoint belongs to: "{1}.USB\VID_0763&PID_2012\..." for the Fast Track Pro
Private Const KEY_HW As String = "{B3F8FA53-0004-438E-9003-51A46E139BFC}"
Private Const KEY_DEVICE As String = "{A45C254E-DF1C-4EFD-8020-67D146A850E0}"   ' ,2 = name ("S/PDIF")
Private Const KEY_IFACE As String = "{026E516E-B814-414B-83CD-856D6FEF4822}"    ' ,2 = adapter name
Private Const FAST_TRACK_HW As String = "VID_0763&PID_2012"
Private Const KEY_PIN As String = "{9A82A7DB-3EBB-41B4-83BA-18B7311718FC}"    ' ,1 = filter/pin

Private Function GetEndpointId(ByVal pDev As Long) As String
    Dim p As Long
    If CallV(pDev, 5, VarPtr(p)) = 0 Then
        GetEndpointId = PtrToStr(p)
        CoTaskMemFree p
    End If
End Function

Private Function PropString(ByVal pStore As Long, ByVal fmtid As String, ByVal pid As Long) As String
    Dim k As PROPKEY, pv(3) As Long
    k = MakeKey(fmtid, pid)
    If CallV(pStore, 5, VarPtr(k), VarPtr(pv(0))) = 0 Then
        If (pv(0) And &HFFFF&) = 31 Then PropString = PtrToStr(pv(2))   ' VT_LPWSTR
        PropVariantClear VarPtr(pv(0))
    End If
End Function

Private Function PropLong(ByVal pStore As Long, ByVal fmtid As String, ByVal pid As Long) As Long
    Dim k As PROPKEY, pv(3) As Long, vt As Long
    k = MakeKey(fmtid, pid)
    PropLong = -1
    If CallV(pStore, 5, VarPtr(k), VarPtr(pv(0))) = 0 Then
        vt = pv(0) And &HFFFF&
        If vt = 19 Or vt = 3 Then PropLong = pv(2)         ' VT_UI4, VT_I4
        PropVariantClear VarPtr(pv(0))
    End If
End Function

Private Function DefaultId(ByVal pEnum As Long, ByVal flow As Long) As String
    Dim pDev As Long
    If CallV(pEnum, 4, flow, 0, VarPtr(pDev)) = 0 Then   ' GetDefaultAudioEndpoint(flow, eConsole)
        DefaultId = GetEndpointId(pDev)
        ReleaseObj pDev
    End If
End Function

' Fills Eps() with the Fast Track Pro's endpoints that Windows shows (active, disabled or unplugged).
Public Function LoadEndpoints(errText As String) As Boolean
    Dim pEnum As Long, pColl As Long, pDev As Long, pStore As Long
    Dim flow As Long, cnt As Long, i As Long, st As Long, hr As Long
    Dim id As String, hw As String, defId As String
    EpCount = 0
    ReDim Eps(0)
    pEnum = CreateObj(CLSID_MMDeviceEnumerator, IID_IMMDeviceEnumerator)
    If pEnum = 0 Then errText = "Windows audio (MMDevice API) is not available": Exit Function
    For flow = 0 To 1
        defId = DefaultId(pEnum, flow)
        hr = CallV(pEnum, 3, flow, STATE_ACTIVE Or STATE_DISABLED Or STATE_UNPLUGGED, VarPtr(pColl))
        If hr = 0 Then
            cnt = 0
            CallV pColl, 3, VarPtr(cnt)
            For i = 0 To cnt - 1
                If CallV(pColl, 4, i, VarPtr(pDev)) = 0 Then
                    id = GetEndpointId(pDev)
                    st = 0
                    CallV pDev, 6, VarPtr(st)
                    If CallV(pDev, 4, 0, VarPtr(pStore)) = 0 Then     ' OpenPropertyStore(STGM_READ)
                        hw = PropString(pStore, KEY_HW, 2)
                        If InStr(1, hw, FAST_TRACK_HW, vbTextCompare) > 0 Then
                            ReDim Preserve Eps(EpCount)
                            With Eps(EpCount)
                                .Id = id
                                .Flow = flow
                                .State = st
                                .Desc = PropString(pStore, KEY_DEVICE, 2)
                                .Adapter = PropString(pStore, KEY_IFACE, 2)
                                .IsDefault = (StrComp(id, defId, vbTextCompare) = 0)
                                .Pin = PropLong(pStore, KEY_PIN, 1)
                                .Label = ChannelLabel(Eps(EpCount))
                            End With
                            EpCount = EpCount + 1
                        End If
                        ReleaseObj pStore
                    End If
                    ReleaseObj pDev
                End If
            Next
            ReleaseObj pColl
        End If
    Next
    ReleaseObj pEnum
    LoadEndpoints = True
End Function

' Name shown in the tool: an override from FastTrackPanel.ini ([Labels] <endpoint id>=<text>), else the
' M-Audio Panel's own wording for the names M-Audio's driver uses, else the Windows name.
Public Function ChannelLabel(ep As EndpointInfo) As String
    Dim s As String
    s = IniLabel(ep.Id)
    If Len(s) > 0 Then ChannelLabel = s: Exit Function
    Select Case LCase$(ep.Desc)
        Case "line 1/2"
            If ep.Flow = 0 Then s = "Outputs 1 & 2 (balanced and unbalanced)" Else s = "Inputs 1 & 2 (balanced)"
        Case "s/pdif"
            If ep.Flow = 0 Then s = "Outputs 3 & 4 (S/PDIF and unbalanced)" Else s = "S/PDIF Input (stereo)"
        Case "multichannel"
            s = "All inputs (multichannel)"
        Case "speakers"
            If ep.Flow = 0 Then s = "All outputs (multichannel)"
        Case "analog connector"                       ' Windows' USB Audio driver
            If ep.Flow = 1 Then
                s = "Inputs 1 & 2 (balanced)"
            ElseIf ep.Pin >= 0 Then
                If (ep.Pin And &HFFFF&) = 0 Then s = "Outputs 1 & 2 (balanced and unbalanced)"
                If (ep.Pin And &HFFFF&) = 1 Then s = "Outputs 3 & 4 (S/PDIF and unbalanced)"
            End If
    End Select
    If Len(s) = 0 Then s = ep.Desc
    ChannelLabel = s
End Function

' An active output that is not the Fast Track Pro (to park the sound on for a moment), or "".
Public Function OtherActiveOutput() As String
    Dim pEnum As Long, pColl As Long, pDev As Long, pStore As Long, cnt As Long, i As Long
    pEnum = CreateObj(CLSID_MMDeviceEnumerator, IID_IMMDeviceEnumerator)
    If pEnum = 0 Then Exit Function
    If CallV(pEnum, 3, 0, STATE_ACTIVE, VarPtr(pColl)) = 0 Then
        CallV pColl, 3, VarPtr(cnt)
        For i = 0 To cnt - 1
            If CallV(pColl, 4, i, VarPtr(pDev)) = 0 Then
                If CallV(pDev, 4, 0, VarPtr(pStore)) = 0 Then
                    If InStr(1, PropString(pStore, KEY_HW, 2), FAST_TRACK_HW, vbTextCompare) = 0 And Len(OtherActiveOutput) = 0 Then
                        OtherActiveOutput = GetEndpointId(pDev)
                    End If
                    ReleaseObj pStore
                End If
                ReleaseObj pDev
            End If
        Next
        ReleaseObj pColl
    End If
    ReleaseObj pEnum
End Function

' IAudioEndpointVolume of an endpoint (caller releases), or 0.
Private Function EndpointVolume(ByVal id As String) As Long
    Dim pEnum As Long, pDev As Long, iid As GUIDT, p As Long
    pEnum = CreateObj(CLSID_MMDeviceEnumerator, IID_IMMDeviceEnumerator)
    If pEnum = 0 Then Exit Function
    If CallV(pEnum, 5, StrPtr(id), VarPtr(pDev)) = 0 Then              ' GetDevice
        iid = MakeGuid("{5CDF2C82-841E-4546-9722-0CF74078229A}")
        If CallV(pDev, 3, VarPtr(iid), 23, 0, VarPtr(p)) = 0 Then EndpointVolume = p   ' Activate, CLSCTX_ALL
        ReleaseObj pDev
    End If
    ReleaseObj pEnum
End Function

Public Function GetEndpointMute(ByVal id As String) As Boolean
    Dim p As Long, m As Long
    p = EndpointVolume(id)
    If p = 0 Then Exit Function
    If CallV(p, 15, VarPtr(m)) = 0 Then GetEndpointMute = (m <> 0)        ' GetMute
    ReleaseObj p
End Function

Public Sub SetEndpointMute(ByVal id As String, ByVal muted As Boolean)
    Dim p As Long
    p = EndpointVolume(id)
    If p = 0 Then Exit Sub
    CallV p, 14, IIf(muted, 1, 0), 0                                       ' SetMute
    ReleaseObj p
End Sub

' Enables or disables an endpoint, like right-click > Enable/Disable in the Windows Sound panel.
Public Function SetEndpointEnabled(ByVal id As String, ByVal enabled As Boolean) As Long
    Dim p As Long
    p = CreateObj(CLSID_PolicyConfigClient, IID_IPolicyConfig)
    If p = 0 Then SetEndpointEnabled = &H80004002: Exit Function
    SetEndpointEnabled = CallV(p, 14, StrPtr(id), IIf(enabled, 1, 0))   ' SetEndpointVisibility
    ReleaseObj p
End Function

' Makes an endpoint the default for all three roles (console, multimedia, communications).
Public Function SetDefaultEndpoint(ByVal id As String) As Long
    Dim p As Long, role As Long, hr As Long
    p = CreateObj(CLSID_PolicyConfigClient, IID_IPolicyConfig)
    If p = 0 Then SetDefaultEndpoint = &H80004002: Exit Function
    For role = 0 To 2
        hr = CallV(p, 13, StrPtr(id), role)                                  ' SetDefaultEndpoint
        If hr <> 0 Then SetDefaultEndpoint = hr
    Next
    ReleaseObj p
End Function
