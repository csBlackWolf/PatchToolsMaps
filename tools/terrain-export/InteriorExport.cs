using TACTSharp;

// Extraction inputs only. Addon packages contain identifiers/quads, never BLPs.
static class InteriorExport
{
    public static void RunTram(BuildInstance build, string output, string listfile)
    {
        var wdt=build.OpenFileByFDID(780788);
        File.WriteAllBytes(Path.Combine(output,"780788.bin"),wdt);
        uint rootID=0;
        for(int pos=0;pos+8<=wdt.Length;)
        {
            var length=BitConverter.ToInt32(wdt,pos+4);
            if(length<0 || pos+8+length>wdt.Length) throw new InvalidDataException("Invalid tram WDT");
            if(System.Text.Encoding.ASCII.GetString(wdt,pos,4)=="FDOM") rootID=BitConverter.ToUInt32(wdt,pos+8);
            pos+=8+length;
        }
        var basename=rootID switch {7952546=>"21075",108690=>"subway",_=>throw new InvalidDataException($"Unknown tram WMO {rootID}")};
        File.WriteAllBytes(Path.Combine(output,$"{rootID}.bin"),build.OpenFileByFDID(rootID));
        var count=0;
        foreach(var line in File.ReadLines(listfile).Distinct())
        {
            var parts=line.Split(';',2);
            if(parts.Length!=2 || !uint.TryParse(parts[0],out var id)) continue;
            if(!parts[1].StartsWith("world/minimaps/wmo/") || !parts[1].Contains($"/{basename}_")) continue;
            byte[] bytes;
            try { bytes=build.OpenFileByFDID(id); }
            catch(Exception e) when(e is FileNotFoundException || e.Message=="File not found in root") { continue; }
            if(System.Text.Encoding.ASCII.GetString(bytes,0,4)!="BLP2") throw new InvalidDataException($"Invalid tram BLP {id}");
            File.WriteAllBytes(Path.Combine(output,$"{id}.bin"),bytes); count++;
        }
        if(count==0) throw new InvalidDataException("No local tram minimap textures found");
        Console.WriteLine($"Verified {count} tram minimap textures, WMO {rootID}");
    }

    public static void Run(BuildInstance build, string output, string listfile)
    {
        void Save(uint id, string name)
        {
            try
            {
                var bytes=build.OpenFileByFDID(id);
                if(name.EndsWith(".blp") && System.Text.Encoding.ASCII.GetString(bytes,0,4)!="BLP2")
                    throw new InvalidDataException($"Invalid interior BLP {id}");
                File.WriteAllBytes(Path.Combine(output,name),bytes);
            }
            catch(Exception e) when(e is FileNotFoundException || e.Message=="File not found in root")
            {
                // The cross-client listfile also contains assets absent in this product.
            }
        }
        foreach(var id in new uint[]{113992,114612,7801267,7675285}) Save(id,$"{id}.wmo");
        foreach(var line in File.ReadLines(listfile).Distinct())
        {
            var parts=line.Split(';',2);
            if(parts.Length!=2 || !uint.TryParse(parts[0],out var id)) continue;
            var name=parts[1];
            if(name.StartsWith("world/minimaps/wmo/") &&
                (name.Contains("/ironforge/ironforge_") || name.Contains("/undercity/undercity_") ||
                 name.Contains("/ironforge/20884_") || name.Contains("/undercity/20736_")))
                Save(id,$"{id}.blp");
        }
        // Native MODF placements around the two cities supply translation/yaw.
        var wdt=build.OpenFileByFDID(775971);
        for(int pos=0;pos+8<=wdt.Length;)
        {
            int length=BitConverter.ToInt32(wdt,pos+4);
            if(length<0 || pos+8+length>wdt.Length) throw new InvalidDataException("Invalid WDT chunk");
            if(System.Text.Encoding.ASCII.GetString(wdt,pos,4)=="DIAM")
            {
                if(length!=64*64*32) throw new InvalidDataException("Invalid WDT MAID size");
                foreach(var area in new[]{(x:34,y:41),(x:31,y:29)})
                    for(int y=area.y-1;y<=area.y+1;y++)
                        for(int x=area.x-1;x<=area.x+1;x++)
                            for(int slot=0;slot<2;slot++)
                            {
                                var id=BitConverter.ToUInt32(wdt,pos+8+(y*64+x)*32+slot*4);
                                if(id>0) Save(id,$"adt_{x}_{y}_{slot}.bin");
                            }
            }
            pos+=8+length;
        }
        Console.WriteLine($"Exported native interior inputs to {output}");
    }
}
