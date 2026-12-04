Attribute VB_Name = "modDevice"
' Which driver runs the Fast Track Pro (USB VID_0763 PID_2012), from the device registry, and the settings file.
Option Explicit

Private Declare Function RegOpenKeyExA Lib "advapi32.dll" (ByVal hKey As Long, ByVal lpSubKey As String, _
    ByVal ulOptions As Long, ByVal samDesired As Long, phkResult As Long) As Long
Private Declare Function RegEnumKeyExA Lib "advapi32.dll" (ByVal hKey As Long, ByVal dwIndex As Long, _
    ByVal lpName As String, lpcbName As Long, ByVal lpReserved As Long, ByVal lpClass As Long, _
    ByVal lpcbClass As Long, ByVal lpftLastWriteTime As Long) As Long
Private Declare Function RegQueryValueExA Lib "advapi32.dll" (ByVal hKey As Long, ByVal lpValueName As String, _
    ByVal lpReserved As Long, lpType As Long, ByVal lpData As String, lpcbData As Long) As Long
Private Declare Function RegCloseKey Lib "advapi32.dll" (ByVal hKey As Long) As Long
Private Declare Function CM_Locate_DevNodeA Lib "cfgmgr32.dll" (pdnDevInst As Long, ByVal pDeviceID As String, _
    ByVal ulFlags As Long) As Long
Private Declare Function GetPrivateProfileStringA Lib "kernel32.dll" (ByVal lpAppName As String, _
    ByVal lpKeyName As String, ByVal lpDefault As String, ByVal lpReturnedString As String, ByVal nSize As Long, _
    ByVal lpFileName As String) As Long

Private Const HKEY_LOCAL_MACHINE As Long = &H80000002
Private Const KEY_READ As Long = &H20019
Private Const USB_ENUM As String = "SYSTEM\CurrentControlSet\Enum\USB"
Private Const HW_PREFIX As String = "VID_0763&PID_2012"

Public Enum DriverKind
    drvNone = 0       ' not connected
    drvMAudio = 1     ' M-Audio's driver (service MAUSBFASTTRACKPRO)
    drvWindows = 2    ' Windows' USB Audio class driver (usbaudio)
    drvOther = 3
End Enum

Private Function SubKeys(ByVal path As String) As Collection
    Dim h As Long, i As Long, name As String, n As Long
    Set SubKeys = New Collection
    If RegOpenKeyExA(HKEY_LOCAL_MACHINE, path, 0, KEY_READ, h) <> 0 Then Exit Function
    Do
        name = String$(260, vbNullChar): n = 260
        If RegEnumKeyExA(h, i, name, n, 0, 0, 0, 0) <> 0 Then Exit Do
        SubKeys.Add Left$(name, n)
        i = i + 1
    Loop
    RegCloseKey h
End Function

Private Function RegString(ByVal path As String, ByVal value As String) As String
    Dim h As Long, t As Long, buf As String, n As Long
    If RegOpenKeyExA(HKEY_LOCAL_MACHINE, path, 0, KEY_READ, h) <> 0 Then Exit Function
    buf = String$(512, vbNullChar): n = 512
    If RegQueryValueExA(h, value, 0, t, buf, n) = 0 And n > 0 Then RegString = Left$(buf, InStr(buf, vbNullChar) - 1)
    RegCloseKey h
End Function

Private Function IsPresent(ByVal deviceId As String) As Boolean
    Dim dn As Long
    IsPresent = (CM_Locate_DevNodeA(dn, deviceId, 0) = 0)     ' 0 = CR_SUCCESS, only devices plugged in now
End Function

' Looks at every connected USB\VID_0763&PID_2012* device (the device itself and, with Windows' driver,
' its interfaces &MI_xx) and reports which driver serves it.
Public Function CurrentDriver(detail As String) As DriverKind
    Dim k As Variant, inst As Variant, svc As String, found As String, kind As DriverKind
    For Each k In SubKeys(USB_ENUM)
        If UCase$(Left$(k, Len(HW_PREFIX))) = HW_PREFIX Then
            For Each inst In SubKeys(USB_ENUM & "\" & k)
                If IsPresent("USB\" & k & "\" & inst) Then
                    svc = RegString(USB_ENUM & "\" & k & "\" & inst, "Service")
                    If Len(svc) > 0 And InStr(1, found, svc, vbTextCompare) = 0 Then found = found & IIf(Len(found), ", ", "") & svc
                    Select Case LCase$(svc)
                        Case "mausbfasttrackpro": kind = drvMAudio
                        Case "usbaudio", "usbaudio2": If kind <> drvMAudio Then kind = drvWindows
                        Case "usbccgp"
                        Case Else: If kind = drvNone Then kind = drvOther
                    End Select
                    If kind = drvNone And Len(svc) > 0 Then kind = drvOther
                End If
            Next
        End If
    Next
    detail = found
    CurrentDriver = kind
End Function

' oemNN.inf of M-Audio's package, for the connected Fast Track Pro running on it ("" when it is not)
Public Function MAudioPublishedInf() As String
    Dim k As Variant, inst As Variant, drv As String
    For Each k In SubKeys(USB_ENUM)
        If UCase$(Left$(k, Len(HW_PREFIX))) = HW_PREFIX Then
            For Each inst In SubKeys(USB_ENUM & "\" & k)
                If IsPresent("USB\" & k & "\" & inst) Then
                    If LCase$(RegString(USB_ENUM & "\" & k & "\" & inst, "Service")) = "mausbfasttrackpro" Then
                        drv = RegString(USB_ENUM & "\" & k & "\" & inst, "Driver")
                        If Len(drv) > 0 Then MAudioPublishedInf = RegString("SYSTEM\CurrentControlSet\Control\Class\" & drv, "InfPath")
                        If Len(MAudioPublishedInf) > 0 Then Exit Function
                    End If
                End If
            Next
        End If
    Next
End Function

' Device instance id of the connected Fast Track Pro running on M-Audio's driver ("" when there is none)
Public Function FastTrackInstanceId() As String
    Dim k As Variant, inst As Variant
    For Each k In SubKeys(USB_ENUM)
        If UCase$(Left$(k, Len(HW_PREFIX))) = HW_PREFIX Then
            For Each inst In SubKeys(USB_ENUM & "\" & k)
                If IsPresent("USB\" & k & "\" & inst) Then
                    If LCase$(RegString(USB_ENUM & "\" & k & "\" & inst, "Service")) = "mausbfasttrackpro" Then
                        FastTrackInstanceId = "USB\" & k & "\" & inst: Exit Function
                    End If
                End If
            Next
        End If
    Next
End Function

Public Function IniPath() As String
    IniPath = App.Path & IIf(Right$(App.Path, 1) = "\", "", "\") & "FastTrackPanel.ini"
End Function

Public Function IniLabel(ByVal endpointId As String) As String
    Dim buf As String, n As Long
    buf = String$(256, vbNullChar)
    n = GetPrivateProfileStringA("Labels", endpointId, "", buf, 256, IniPath())
    If n > 0 Then IniLabel = Left$(buf, n)
End Function

Public Function MAudioPanelPath() As String
    Dim p As Variant
    For Each p In Array(Environ$("ProgramFiles(x86)"), Environ$("ProgramFiles"), "C:\Program Files (x86)")
        If Len(p) > 0 Then
            If Len(Dir$(p & "\M-Audio\Fast Track Pro\Panel.exe")) > 0 Then MAudioPanelPath = p & "\M-Audio\Fast Track Pro\Panel.exe": Exit Function
        End If
    Next
End Function
