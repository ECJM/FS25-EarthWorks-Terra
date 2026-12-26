# Proefdraai van Earthworks buiten het spel: voert proefdraai.lua uit (de scripts van de mod met een nagebootst spel),
# toont het verslag en tekent wat het scherm getekend heeft als png. Het beeld recht van voren komt in
# docs\scherm-voorbeeld.png.
#   powershell -ExecutionPolicy Bypass -File tools\proefdraai.ps1
# Er staat geen Lua op deze pc; de LuaJIT van OBS Studio (lua51.dll) voert het uit. Met een andere Lua 5.1-dll: -LuaDll.
param(
    [string]$LuaDll = "C:\Program Files\obs-studio\bin\64bit\lua51.dll"
)
$mod = Split-Path -Parent $PSScriptRoot
$dir = Join-Path $env:TEMP "$(Split-Path -Leaf $mod)-proefdraai" # per mod: beide mods kunnen tegelijk
New-Item -ItemType Directory -Force $dir | Out-Null
if (-not (Test-Path $LuaDll)) { throw "Geen Lua gevonden: $LuaDll" }
# De mappen gaan als globale waarden mee in een startbestandje (de dll ziet omgevingsvariabelen van PowerShell niet)
$start = Join-Path $dir "start.lua"
$lines = foreach ($pair in @(@("EW_MOD", $mod), @("EW_OUT", $dir), @("dofile", "$PSScriptRoot\proefdraai.lua"))) {
    $path = $pair[1] -replace '\\', '/'
    if ($pair[0] -eq "dofile") { "dofile([[$path]])" } else { "$($pair[0]) = [[$path/]]" }
}
[System.IO.File]::WriteAllLines($start, [string[]]$lines)
Add-Type -TypeDefinition (@'
using System;
using System.Runtime.InteropServices;
public static class LuaRun {
    const string D = @"LUA_DLL";
    [DllImport(D, CallingConvention = CallingConvention.Cdecl)] static extern IntPtr luaL_newstate();
    [DllImport(D, CallingConvention = CallingConvention.Cdecl)] static extern void luaL_openlibs(IntPtr L);
    [DllImport(D, CallingConvention = CallingConvention.Cdecl)] static extern int luaL_loadfile(IntPtr L, string f);
    [DllImport(D, CallingConvention = CallingConvention.Cdecl)] static extern int lua_pcall(IntPtr L, int a, int r, int e);
    [DllImport(D, CallingConvention = CallingConvention.Cdecl)] static extern IntPtr lua_tolstring(IntPtr L, int i, IntPtr len);
    [DllImport(D, CallingConvention = CallingConvention.Cdecl)] static extern void lua_close(IntPtr L);
    public static string Run(string file) {
        IntPtr L = luaL_newstate();
        luaL_openlibs(L);
        int rc = luaL_loadfile(L, file);
        if (rc == 0) rc = lua_pcall(L, 0, 0, 0);
        string result = rc == 0 ? "lua: uitgevoerd" : "lua FOUT: " + Marshal.PtrToStringAnsi(lua_tolstring(L, -1, IntPtr.Zero));
        lua_close(L);
        return result;
    }
}
'@).Replace("LUA_DLL", $LuaDll)
Remove-Item "$dir\report.txt", "$dir\draws*.txt" -ErrorAction SilentlyContinue
[LuaRun]::Run($start)
if (Test-Path "$dir\report.txt") { Get-Content "$dir\report.txt" -Encoding UTF8 }

Add-Type -AssemblyName System.Drawing
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System; using System.IO; using System.Collections.Generic; using System.Drawing; using System.Drawing.Imaging; using System.Globalization;
public static class Picture {
  static double D(string s){ return double.Parse(s, CultureInfo.InvariantCulture); }
  static double[] L(string s){ var p=s.Split(','); var r=new double[p.Length]; for(int i=0;i<p.Length;i++) r[i]=D(p[i]); return r; }
  static double S(double v){ return Math.Pow(Math.Max(0,Math.Min(1,v)),1/2.2); }
  public static void Draw(string file,string outp,string[] textures){
    // draws_glas: glas van 1,2 (de Volvo)
    int W=1142,H=Path.GetFileNameWithoutExtension(file)=="draws_glas"?(int)(W/1.2):730;
    var imgs=new Dictionary<string,Bitmap>();
    foreach(var t in textures) imgs[Path.GetFileName(t)]=new Bitmap(t);
    using(var bmp=new Bitmap(W,H)) using(var g=Graphics.FromImage(bmp)){
      g.SmoothingMode=System.Drawing.Drawing2D.SmoothingMode.AntiAlias; g.InterpolationMode=System.Drawing.Drawing2D.InterpolationMode.HighQualityBilinear;
      g.Clear(Color.FromArgb(255,60,20,60)); // paars = hier is niets getekend
      foreach(var line in File.ReadAllLines(file)){
        var p=line.Split('|'); var c=L(p[1]); var r=L(p[2]); double rot=D(p[3]);
        double cx=(r[0]+r[2]/2)*W, cy=(r[1]+r[3]/2)*H, hw=r[2]*W/2, hh=r[3]*H/2, ex=Math.Cos(rot), ey=Math.Sin(rot);
        PointF ul=new PointF((float)(cx-hw*ex-hh*ey),(float)(H-(cy-hw*ey+hh*ex))), ur=new PointF((float)(cx+hw*ex-hh*ey),(float)(H-(cy+hw*ey+hh*ex)));
        PointF ll=new PointF((float)(cx-hw*ex+hh*ey),(float)(H-(cy-hw*ey-hh*ex))), lr=new PointF((float)(cx+hw*ex+hh*ey),(float)(H-(cy+hw*ey-hh*ex)));
        if(p[4]==""||p[0]=="pixel.png"){ using(var b=new SolidBrush(Color.FromArgb((int)(255*c[3]),(int)(255*S(c[0])),(int)(255*S(c[1])),(int)(255*S(c[2]))))) g.FillPolygon(b,new[]{ul,ur,lr,ll}); }
        else { var img=imgs[p[0]]; var u=L(p[4]); int iw=img.Width, ih=img.Height;
          // uv: linksonder, linksboven, rechtsonder, rechtsboven. Een staande letter wordt een kwartslag gedraaid getekend, dus:
          // het omsluitende vak in de afbeelding, en waar de hoeken daarvan op het beeld komen.
          double ax=u[0]*iw, ay=(1-u[1])*ih, bx=u[2]*iw-ax, by=(1-u[3])*ih-ay, dx=u[4]*iw-ax, dy=(1-u[5])*ih-ay, det=bx*dy-by*dx;
          double x0=1e9,x1=-1e9,y0=1e9,y1=-1e9; for(int i=0;i<8;i+=2){ x0=Math.Min(x0,u[i]*iw); x1=Math.Max(x1,u[i]*iw); y0=Math.Min(y0,(1-u[i+1])*ih); y1=Math.Max(y1,(1-u[i+1])*ih);} 
          Func<double,double,PointF> m=(qx,qy)=>{ double al=((qx-ax)*dy-(qy-ay)*dx)/det, be=(bx*(qy-ay)-by*(qx-ax))/det; return new PointF((float)(ll.X+al*(ul.X-ll.X)+be*(lr.X-ll.X)),(float)(ll.Y+al*(ul.Y-ll.Y)+be*(lr.Y-ll.Y))); };
          var cm=new ColorMatrix(); cm.Matrix00=(float)S(c[0]); cm.Matrix11=(float)S(c[1]); cm.Matrix22=(float)S(c[2]); cm.Matrix33=(float)c[3];
          using(var ia=new ImageAttributes()){ ia.SetColorMatrix(cm); g.DrawImage(img,new[]{m(x0,y0),m(x1,y0),m(x0,y1)},new RectangleF((float)x0,(float)y0,(float)(x1-x0),(float)(y1-y0)),GraphicsUnit.Pixel,ia);} }
      }
      bmp.Save(outp,ImageFormat.Png);
    } } }
'@
$textures = "$mod\textures\shapes.png", "$mod\textures\triangle.png", "$mod\textures\icons.png", "$mod\textures\font_regular.png", "$mod\textures\font_bold.png"
foreach ($file in Get-ChildItem "$dir\draws*.txt") {
    $out = Join-Path $dir ($file.BaseName + ".png")
    if ($file.BaseName -eq "draws") { $out = Join-Path $mod "docs\scherm-voorbeeld.png" }
    [Picture]::Draw($file.FullName, $out, [string[]]$textures)
    "getekend: $out"
}
