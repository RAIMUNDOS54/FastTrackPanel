Attribute VB_Name = "modIcon"
' Window and taskbar icon from the icon embedded in the exe (tools\set-exe-icon.ps1 writes RT_GROUP_ICON 1).
' VB6's LoadPicture cannot read the PNG-compressed 256 px frame, so the icon is loaded with LoadImage and
' set with WM_SETICON on the form and on VB6's hidden owner window (which owns the taskbar button).
Option Explicit

Private Declare Function LoadImageA Lib "user32.dll" (ByVal hInst As Long, ByVal lpszName As Long, ByVal uType As Long, _
    ByVal cxDesired As Long, ByVal cyDesired As Long, ByVal fuLoad As Long) As Long
Private Declare Function SendMessageA Lib "user32.dll" (ByVal hwnd As Long, ByVal wMsg As Long, ByVal wParam As Long, ByVal lParam As Long) As Long
Private Declare Function GetWindow Lib "user32.dll" (ByVal hwnd As Long, ByVal wCmd As Long) As Long
Private Declare Function GetSystemMetrics Lib "user32.dll" (ByVal nIndex As Long) As Long

Private Const IMAGE_ICON As Long = 1
Private Const WM_SETICON As Long = &H80
Private Const ICON_SMALL As Long = 0
Private Const ICON_BIG As Long = 1
Private Const GW_OWNER As Long = 4
Private Const SM_CXICON As Long = 11
Private Const SM_CXSMICON As Long = 49

Public Sub SetAppIcon(ByVal hwnd As Long)
    Dim hBig As Long, hSmall As Long, owner As Long
    hBig = LoadImageA(App.hInstance, 1, IMAGE_ICON, GetSystemMetrics(SM_CXICON), GetSystemMetrics(SM_CXICON), 0)
    hSmall = LoadImageA(App.hInstance, 1, IMAGE_ICON, GetSystemMetrics(SM_CXSMICON), GetSystemMetrics(SM_CXSMICON), 0)
    If hBig = 0 And hSmall = 0 Then Exit Sub              ' running in the IDE, or no icon embedded
    If hBig <> 0 Then SendMessageA hwnd, WM_SETICON, ICON_BIG, hBig
    If hSmall <> 0 Then SendMessageA hwnd, WM_SETICON, ICON_SMALL, hSmall
    owner = GetWindow(hwnd, GW_OWNER)
    If owner <> 0 Then
        If hBig <> 0 Then SendMessageA owner, WM_SETICON, ICON_BIG, hBig
        If hSmall <> 0 Then SendMessageA owner, WM_SETICON, ICON_SMALL, hSmall
    End If
End Sub
