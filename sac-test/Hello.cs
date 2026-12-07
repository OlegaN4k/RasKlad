using System;
using System.IO;

class Hello
{
    static void Main()
    {
        string marker = Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "ran-ok.txt");
        File.WriteAllText(marker, "RasKlad SAC test ran at " + DateTime.Now.ToString("s"));
        Console.WriteLine("OK");
    }
}
