Attribute VB_Name = "modCom"
' Calls COM interfaces that have no type library (MMDevice API, IPolicyConfig) through their vtables,
' with oleaut32's DispCallFunc. Every argument is passed as a Long (pointer, enum or BOOL).
Option Explicit

Private Declare Function DispCallFunc Lib "oleaut32.dll" (ByVal pvInstance As Long, ByVal oVft As Long, _
    ByVal cc As Long, ByVal vtReturn As Integer, ByVal cActuals As Long, ByVal prgvt As Long, _
    ByVal prgpvarg As Long, pvargResult As Variant) As Long
Private Declare Function CoCreateInstance Lib "ole32.dll" (ByVal rclsid As Long, ByVal pUnkOuter As Long, _
    ByVal dwClsContext As Long, ByVal riid As Long, ppv As Long) As Long
Private Declare Function CLSIDFromString Lib "ole32.dll" (ByVal lpsz As Long, ByVal pclsid As Long) As Long
Public Declare Sub CoTaskMemFree Lib "ole32.dll" (ByVal pv As Long)
Public Declare Function PropVariantClear Lib "ole32.dll" (ByVal pvar As Long) As Long
Private Declare Function lstrlenW Lib "kernel32.dll" (ByVal lpString As Long) As Long
Private Declare Sub CopyMemory Lib "kernel32.dll" Alias "RtlMoveMemory" (ByVal Dest As Long, ByVal Src As Long, ByVal Length As Long)

Public Type GUIDT
    D1 As Long
    D2 As Integer
    D3 As Integer
    D4(7) As Byte
End Type

Public Type PROPKEY
    fmtid As GUIDT
    pid As Long
End Type

Private Const CC_STDCALL As Long = 4
Private Const CLSCTX_INPROC_SERVER As Long = 1

Public Function MakeGuid(ByVal s As String) As GUIDT
    Dim g As GUIDT
    CLSIDFromString StrPtr(s), VarPtr(g)
    MakeGuid = g
End Function

Public Function MakeKey(ByVal fmtid As String, ByVal pid As Long) As PROPKEY
    Dim k As PROPKEY
    k.fmtid = MakeGuid(fmtid)
    k.pid = pid
    MakeKey = k
End Function

' Creates an in-process COM object; returns the interface pointer or 0.
Public Function CreateObj(ByVal clsid As String, ByVal iid As String) As Long
    Dim c As GUIDT, i As GUIDT, p As Long
    c = MakeGuid(clsid)
    i = MakeGuid(iid)
    If CoCreateInstance(VarPtr(c), 0, CLSCTX_INPROC_SERVER, VarPtr(i), p) = 0 Then CreateObj = p
End Function

' Calls method number idx (0 = QueryInterface, 1 = AddRef, 2 = Release, ...) and returns its HRESULT.
Public Function CallV(ByVal pObj As Long, ByVal idx As Long, ParamArray a() As Variant) As Long
    Dim n As Long, i As Long, hr As Long
    Dim v() As Variant, vt() As Integer, pv() As Long, res As Variant
    If pObj = 0 Then CallV = &H80004003: Exit Function    ' E_POINTER
    n = UBound(a) - LBound(a) + 1
    If n > 0 Then
        ReDim v(n - 1): ReDim vt(n - 1): ReDim pv(n - 1)
        For i = 0 To n - 1
            v(i) = CLng(a(LBound(a) + i))
            vt(i) = VarType(v(i))
            pv(i) = VarPtr(v(i))
        Next
        hr = DispCallFunc(pObj, idx * 4, CC_STDCALL, vbLong, n, VarPtr(vt(0)), VarPtr(pv(0)), res)
    Else
        hr = DispCallFunc(pObj, idx * 4, CC_STDCALL, vbLong, 0, 0, 0, res)
    End If
    If hr <> 0 Then CallV = hr Else CallV = res
End Function

Public Sub ReleaseObj(p As Long)
    If p <> 0 Then CallV p, 2
    p = 0
End Sub

' Copies a NUL-terminated UTF-16 string from memory.
Public Function PtrToStr(ByVal p As Long) As String
    Dim n As Long, s As String
    If p = 0 Then Exit Function
    n = lstrlenW(p)
    If n = 0 Then Exit Function
    s = String$(n, vbNullChar)
    CopyMemory StrPtr(s), p, n * 2
    PtrToStr = s
End Function

Public Function HexHr(ByVal hr As Long) As String
    HexHr = "0x" & Right$("00000000" & Hex$(hr), 8)
End Function
