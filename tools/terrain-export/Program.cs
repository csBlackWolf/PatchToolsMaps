using TACTSharp;
using System.Text.Json;
if(args.Length is not (4 or 5)) throw new ArgumentException("Usage: TerrainExport <game root> <product> <local output> <UiMapAssignment.json> [comma-separated UiMapIDs], or <game root> <product> <local output> --interior <listfile.csv>");
Directory.CreateDirectory(args[2]);
    var gameRoot=Path.GetFullPath(args[0]);
    var product=args[1];
    var info=File.ReadAllLines(Path.Combine(gameRoot,".build.info"));
    var fields=info[0].Split('|').Select(s=>s.Split('!')[0]).ToArray();
    var productIndex=Array.IndexOf(fields,"Product");
    var config=info.Skip(1).Select(s=>s.Split('|')).First(r=>r.Length>productIndex && r[productIndex]==product);
    var clientVersion=config[Array.IndexOf(fields,"Version")];
    var build=new BuildInstance();
    build.Settings.BaseDir=gameRoot;
    build.Settings.Product=product;
    build.Settings.Locale=Enum.Parse<RootInstance.LocaleFlags>(Environment.GetEnvironmentVariable("MAPEXTRACT_LOCALE") ?? "enUS");
    build.Settings.TryCDN=false;
    build.Settings.ListfileFallback=false;
    build.Settings.CacheDir=Path.Combine(args[2],"cache");
    build.LoadConfigs(config[Array.IndexOf(fields,"Build Key")],config[Array.IndexOf(fields,"CDN Key")]);
    try { build.Load(); }
    catch(FileNotFoundException) when(build.Root != null) {
        // Map extraction needs the loaded root and encoding, not the executable
        // install manifest read last by TACTSharp. Individual reads still fail
        // normally if a required table or texture is unavailable locally.
        Console.WriteLine("Install manifest unavailable; continuing with loaded map-data root.");
    }

if(args[3]=="--interior") {
    if(args.Length!=5) throw new ArgumentException("Interior export needs a filename-to-ID listfile");
    InteriorExport.Run(build,args[2],args[4]);
    return;
}
if(args[3]=="--tram") {
    if(args.Length!=5) throw new ArgumentException("Tram export needs a filename-to-ID listfile");
    InteriorExport.RunTram(build,args[2],args[4]);
    return;
}
var mapIds=args.Length==5 ? args[4].Split(',').Select(int.Parse).ToArray() : Enumerable.Range(1411,48).Where(id=>id!=1414 && id!=1415 && id!=1455 && id!=1458).ToArray();
using var assignments=JsonDocument.Parse(File.ReadAllText(args[3]));
var regions=assignments.RootElement.EnumerateArray().Where(r=>mapIds.Contains(r.GetProperty("UiMapID").GetInt32())
 && r.GetProperty("MapID").GetInt32() is 0 or 1 or 2991 or 2997
 && r.GetProperty("UiMin")[0].GetDouble()==0 && r.GetProperty("UiMin")[1].GetDouble()==0
 && r.GetProperty("UiMax")[0].GetDouble()==1 && r.GetProperty("UiMax")[1].GetDouble()==1).ToArray();
if(regions.Length<(args.Length==5 ? 1 : 40)) throw new Exception("Missing mainland map regions");
var tiles=new List<object>();
foreach(var continent in new[]{(map:0,wdt:775971),(map:1,wdt:782779),(map:2991,wdt:7198644),(map:2997,wdt:7251908)}.Where(c=>regions.Any(r=>r.GetProperty("MapID").GetInt32()==c.map))) {
var bytes=build.OpenFileByFDID((uint)continent.wdt);
File.WriteAllBytes(Path.Combine(args[2],$"continent{continent.map}.wdt"),bytes);
for(int pos=0;pos+8<=bytes.Length;) {
 var name=System.Text.Encoding.ASCII.GetString(bytes,pos,4);
 int length=BitConverter.ToInt32(bytes,pos+4); int start=pos+8;
 if(length<0 || start+length>bytes.Length) throw new Exception("Invalid WDT chunk");
 if(name=="DIAM") {
  if(length!=64*64*32) throw new Exception("Unexpected MAID layout");
  for(int y=0;y<64;y++) for(int x=0;x<64;x++) {
   double size=1600.0/3, left=(32-x)*size, top=(32-y)*size;
   if(!regions.Where(r=>r.GetProperty("MapID").GetInt32()==continent.map).Any(r=> { var b=r.GetProperty("Region"); return Math.Min(left,b[4].GetDouble())>Math.Max(left-size,b[1].GetDouble())
     && Math.Min(top,b[3].GetDouble())>Math.Max(top-size,b[0].GetDouble()); })) continue;
   uint id=BitConverter.ToUInt32(bytes,start+(y*64+x)*32+28);
   if(id==0) continue;
   var texture=build.OpenFileByFDID(id);
   if(System.Text.Encoding.ASCII.GetString(texture,0,4)!="BLP2") throw new Exception("Not BLP2");
   tiles.Add(new {map=continent.map,x,y,id,width=BitConverter.ToUInt32(texture,12),height=BitConverter.ToUInt32(texture,16)});
   // Local visual verification only. The addon references the client's FDIDs.
   File.WriteAllBytes(Path.Combine(args[2],$"map{continent.map}_{x}_{y}.blp"),texture);
  }
 }
 pos=start+length;
}
}
if(tiles.Count==0) throw new Exception("No terrain tiles available");
File.WriteAllText(Path.Combine(args[2],"tiles.json"),JsonSerializer.Serialize(new {clientVersion,product,tiles}));
Console.WriteLine($"Verified {tiles.Count} minimap tiles for {clientVersion}");
