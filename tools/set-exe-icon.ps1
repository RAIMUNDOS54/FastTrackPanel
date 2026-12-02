#Requires -Version 5.1
# Embeds a multi-size .ico into a PE executable so Explorer and the taskbar use it, without the VB6 IDE.
# It removes any existing RT_ICON / RT_GROUP_ICON (VB6's default form icon), then writes ours under the
# neutral language. Other resources (version info) are kept. Verified with PrivateExtractIcons.
param(
  [Parameter(Mandatory)][string]$Exe,
  [string]$Ico = (Join-Path (Split-Path -Parent $PSScriptRoot) 'assets\icon.ico')
)
$ErrorActionPreference = 'Stop'
if (-not (Test-Path $Exe)) { throw "exe not found: $Exe" }
if (-not (Test-Path $Ico)) { throw "ico not found: $Ico" }

Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.IO;
using System.Runtime.InteropServices;

public static class IconEmbed {
  const uint LOAD_LIBRARY_AS_DATAFILE = 0x2;
  static readonly IntPtr RT_ICON = (IntPtr)3;
  static readonly IntPtr RT_GROUP_ICON = (IntPtr)14;

  delegate bool EnumNameProc(IntPtr hModule, IntPtr lpType, IntPtr lpName, IntPtr lParam);
  delegate bool EnumLangProc(IntPtr hModule, IntPtr lpType, IntPtr lpName, ushort wLang, IntPtr lParam);

  [DllImport("kernel32.dll", SetLastError=true, CharSet=CharSet.Unicode)]
  static extern IntPtr LoadLibraryExW(string f, IntPtr h, uint flags);
  [DllImport("kernel32.dll", SetLastError=true)] static extern bool FreeLibrary(IntPtr h);
  [DllImport("kernel32.dll", SetLastError=true)]
  static extern bool EnumResourceNamesW(IntPtr h, IntPtr type, EnumNameProc proc, IntPtr p);
  [DllImport("kernel32.dll", SetLastError=true)]
  static extern bool EnumResourceLanguagesW(IntPtr h, IntPtr type, IntPtr name, EnumLangProc proc, IntPtr p);
  [DllImport("kernel32.dll", SetLastError=true, CharSet=CharSet.Unicode)]
  static extern IntPtr BeginUpdateResourceW(string f, bool bDeleteExisting);
  [DllImport("kernel32.dll", SetLastError=true)]
  static extern bool UpdateResourceW(IntPtr h, IntPtr type, IntPtr name, ushort lang, byte[] data, uint cb);
  [DllImport("kernel32.dll", SetLastError=true)]
  static extern bool EndUpdateResourceW(IntPtr h, bool discard);

  struct Res { public IntPtr Name; public ushort Lang; }

  public static string Embed(string exe, string ico) {
    byte[] b = File.ReadAllBytes(ico);
    if (BitConverter.ToUInt16(b, 0) != 0 || BitConverter.ToUInt16(b, 2) != 1) throw new Exception("not an .ico");
    int count = BitConverter.ToUInt16(b, 4);

    // 1. collect existing icon resources (name+lang) so we can delete them
    var oldGroups = new List<Res>(); var oldIcons = new List<Res>();
    IntPtr mod = LoadLibraryExW(exe, IntPtr.Zero, LOAD_LIBRARY_AS_DATAFILE);
    if (mod != IntPtr.Zero) {
      EnumNameProc gn = (h,t,n,l) => { EnumResourceLanguagesW(h, RT_GROUP_ICON, n, (h2,t2,n2,lang,l2)=>{ oldGroups.Add(new Res{Name=n2,Lang=lang}); return true; }, IntPtr.Zero); return true; };
      EnumNameProc inp = (h,t,n,l) => { EnumResourceLanguagesW(h, RT_ICON, n, (h2,t2,n2,lang,l2)=>{ oldIcons.Add(new Res{Name=n2,Lang=lang}); return true; }, IntPtr.Zero); return true; };
      EnumResourceNamesW(mod, RT_GROUP_ICON, gn, IntPtr.Zero);
      EnumResourceNamesW(mod, RT_ICON, inp, IntPtr.Zero);
      GC.KeepAlive(gn); GC.KeepAlive(inp);
      FreeLibrary(mod);
    }

    // 2. build the new RT_GROUP_ICON directory and slice out each image
    var ms = new MemoryStream(); var w = new BinaryWriter(ms);
    w.Write((ushort)0); w.Write((ushort)1); w.Write((ushort)count);
    var images = new byte[count][];
    for (int i = 0; i < count; i++) {
      int e = 6 + i * 16;
      uint bytesInRes = BitConverter.ToUInt32(b, e + 8);
      uint imgOff     = BitConverter.ToUInt32(b, e + 12);
      byte[] img = new byte[bytesInRes];
      Array.Copy(b, imgOff, img, 0, (int)bytesInRes);
      images[i] = img;
      w.Write(b, e, 12);              // width,height,colors,res,planes,bits,bytesInRes
      w.Write((ushort)(1 + i));       // RT_ICON id
    }
    w.Flush();
    byte[] grp = ms.ToArray();

    IntPtr hu = BeginUpdateResourceW(exe, false);
    if (hu == IntPtr.Zero) throw new Exception("BeginUpdateResource failed: " + Marshal.GetLastWin32Error());
    try {
      foreach (var g in oldGroups) UpdateResourceW(hu, RT_GROUP_ICON, g.Name, g.Lang, null, 0);
      foreach (var ic in oldIcons)  UpdateResourceW(hu, RT_ICON, ic.Name, ic.Lang, null, 0);
      for (int i = 0; i < count; i++)
        if (!UpdateResourceW(hu, RT_ICON, (IntPtr)(1 + i), 0, images[i], (uint)images[i].Length))
          throw new Exception("UpdateResource RT_ICON " + (1+i) + " failed");
      if (!UpdateResourceW(hu, RT_GROUP_ICON, (IntPtr)1, 0, grp, (uint)grp.Length))
        throw new Exception("UpdateResource RT_GROUP_ICON failed");
      if (!EndUpdateResourceW(hu, false)) throw new Exception("EndUpdateResource failed: " + Marshal.GetLastWin32Error());
    } catch { EndUpdateResourceW(hu, true); throw; }
    return "removed " + oldGroups.Count + " group(s)/" + oldIcons.Count + " icon(s); wrote " + count + " sizes";
  }
}
'@
$msg = [IconEmbed]::Embed((Resolve-Path $Exe).Path, (Resolve-Path $Ico).Path)
"set-exe-icon: $msg"
