using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Linq;
using System.Runtime.InteropServices;
using System.Security.Cryptography;
using System.Text;
using System.Web.Script.Serialization;
using System.Windows.Forms;

namespace ModLab {
public sealed class Feature {
    public string Id, Game, Name, Summary, Detail, Evidence, Binary, Ini;
    public Feature(string id,string game,string name,string summary,string detail,string evidence,string binary,string ini) {
        Id=id; Game=game; Name=name; Summary=summary; Detail=detail; Evidence=evidence; Binary=binary; Ini=ini;
    }
}
public sealed class ResourceFile {
    public string Relative {get;set;} public string OnHash {get;set;} public string OffHash {get;set;}
    public string OnFile {get;set;} public string OffFile {get;set;}
}
public sealed class ResourceProfile {
    public string Id {get;set;} public List<ResourceFile> Files {get;set;}
}
public sealed class State {
    public bool Enabled, Available; public string Label, Reason;
    public State(bool on,bool available,string label,string reason) {Enabled=on;Available=available;Label=label;Reason=reason;}
}
public sealed class Change {
    public string Path, BeforeHash; public byte[] After;
}
public sealed class Settings {
    public string EldenRing {get;set;} public string Sekiro {get;set;}
}
// Settings follow the project name. Read legacy settings until the user next
// saves a directory choice; do not rewrite or remove the old file on startup.
public sealed class SettingsStore {
    readonly string currentPath, legacyPath;
    public SettingsStore(string localAppData) {
        currentPath=Path.Combine(localAppData,"GameModLab","settings.json");
        legacyPath=Path.Combine(localAppData,"FromSoftwareModLab","settings.json");
    }
    public Settings Load(Settings defaults) {
        foreach(string path in new[]{currentPath,legacyPath}) {
            try {
                if(!File.Exists(path))continue;
                var value=new JavaScriptSerializer().Deserialize<Settings>(File.ReadAllText(path));
                if(value==null || (String.IsNullOrWhiteSpace(value.EldenRing)&&String.IsNullOrWhiteSpace(value.Sekiro)))continue;
                return new Settings {
                    EldenRing=String.IsNullOrWhiteSpace(value.EldenRing)?defaults.EldenRing:value.EldenRing,
                    Sekiro=String.IsNullOrWhiteSpace(value.Sekiro)?defaults.Sekiro:value.Sekiro
                };
            } catch { /* A malformed or unreadable file does not hide a valid older one. */ }
        }
        return new Settings {EldenRing=defaults.EldenRing,Sekiro=defaults.Sekiro};
    }
    public void Save(Settings settings) {
        Directory.CreateDirectory(Path.GetDirectoryName(currentPath));
        File.WriteAllText(currentPath,new JavaScriptSerializer().Serialize(settings),Encoding.UTF8);
    }
}
public static class Catalog {
    public static readonly List<Feature> All = new List<Feature> {
        new Feature("CrimsonPool","er","红瓶生命池","把红瓶治疗额度转为生命值","坐赐福等恢复节点，将实际红瓶治疗量兑换为最大与当前 HP。蓝瓶和灵药不参与；保留受伤比例与血条维护。停用后坐赐福正常补瓶。","0.1.4：本机生命值与血条数据已核验；其他装备组合待专项验证。","mods\\CrimsonPool.dll","CrimsonPool.ini"),
        new Feature("InfiniteFP","er","无限 FP","施法时不减少专注值","免除施法 FP 消耗；仍受游戏原有施法条件影响。","已编译；逐种法术效果未完整实测。","mods\\InfiniteFP.dll","InfiniteFP.ini"),
        new Feature("InfiniteLarvalTears","er","泪滴幼体无限使用","重新诞生时不扣除泪滴幼体","至少持有一个原版或 DLC 泪滴幼体，蕾娜菈洗点后数量不减少。保留原生解锁、确认与取消流程；柏克任务交付仍正常消耗。独立 DLL，无需资源补丁。","0.1.0：拦截范围、字节码及编译已检查；游戏内连续洗点待实测。","mods\\InfiniteLarvalTears.dll","mods\\InfiniteLarvalTears.ini"),
        new Feature("AutoSmithStones","er","强化时自动补购锻造石","已解锁的缺少材料折算为卢恩费用","先消耗现有材料，缺口按孪生老妪商店价格补购并在本次强化使用。普通石 1～8、失色石 1～9 需已交相应铃珠。取消不购买；排除古龙石与铃兰。","0.1.0：结构、反汇编与费用计算已核验；实际预览、取消和强化扣款待实测。","mods\\AutoSmithStones.dll",null),
        new Feature("GreatRuneAlways","er","大卢恩装备生效","装备的大卢恩自动激活","取得、修复并装备六枚支持的大卢恩之一后，自动激活原生效果，不消耗卢恩弯弧。","玩家确认传送、读档与切换可用；死亡刷新待专项实测。","mods\\GreatRuneAlways.dll",null),
        new Feature("quest-next","er","未竟篇章 · 下一步","34 条任务的后续地点与条件","已发现 NPC 的菜单提供下一步地点、行动、条件；保留任务历史。281 个指引分支整段显示，不自动推进任务。总开关同时控制任务日志与下一步入口。","玩家确认入口可用；1.0.0-next.3 的整段窗口布局待确认。","mods\\erquestlog.dll",null),
        new Feature("player-air-jump","er","人物无限多段跳","空中再次按原跳跃键继续腾起","人物步行时松开再按跳跃键，可无限次起跳；保留精力、方向和负重条件。排除骑乘、AI、梯子、击飞与死亡。","0.2.0：手柄人物步行实测通过；键盘及特殊战斗状态未专项验证。",null,null),
        new Feature("wall-hints","er","隐藏墙发光提示","未打开的隐藏墙两侧显示金光","覆盖 56 个有效墙面调用及 16 种模型，含 DLC。墙开始消失时清除光效；不自动打开墙、不改开门标记。","事件与模型回读校验通过；实际可见度和遮挡待玩家确认。",null,null),
        new Feature("key-loot-map","er","关键物品地图","原生地图显示尚未拾取的关键道具","2653 个新增标记，支持汉化。此处总开关控制标记资源；各类别开关保存在角色存档中，需进入游戏在赐福的「地图标记设置」调整。关闭总开关保留角色分类选择。","玩家确认地图标记、汉化和开图速度正常。",null,null),
        new Feature("GourdHealth","sekiro","葫芦生命池","将可用葫芦治疗量转为生命值","坐佛或符合条件的回生时兑换实际可用次数，不重复叠加。读档恢复转换额，受伤正常扣血。","只狼 1.06：坐佛、受伤、重复坐佛与读档已实测。","GourdHealth.asi","GourdHealth.ini"),
        new Feature("GourdHealthHUD","sekiro","紧凑血条","缩短扩容后的玩家血条外观","只调整玩家血条宽度，保留真实血量和受伤比例，不改敌人血条。","只狼 1.06：已编译并核验钩子范围。","GourdHealthHUD.asi","GourdHealthHUD.ini"),
        new Feature("InfiniteGoods","sekiro","指定消耗品不减","至少持有一个时使用不扣数量","包括神之飞雪、糖、驱怖粉等明确列表中的物品；排除葫芦、米、细雪、复活与剧情道具。数量为零时恢复原值。","参数行与编译已检查；逐项使用效果未完整实测。","InfiniteGoods.asi","InfiniteGoods.ini"),
        new Feature("InfiniteBuffs","sekiro","指定增益无限持续","糖、神之飞雪等限时增益延长","仅修改明确列出的正面限时消耗品增益；排除持续回血。死亡、休息、传送、覆盖可能影响效果。","参数行与编译已检查；清除增益的场景待实测。","InfiniteBuffs.asi","InfiniteBuffs.ini")
    };
}
public sealed class Backend {
    public const string Suffix=".modlab-disabled";
    public string Root, ProcessName;
    public Func<bool> Running;
    public Action<int> AfterWrite; // fault injection for transaction tests
    static readonly JavaScriptSerializer Json = new JavaScriptSerializer();
    [DllImport("kernel32.dll",CharSet=CharSet.Unicode)] static extern int GetPrivateProfileInt(string section,string key,int fallback,string path);
    [DllImport("kernel32.dll",CharSet=CharSet.Unicode)] static extern bool WritePrivateProfileString(string section,string key,string value,string path);
    public Backend(string root,string processName) {
        Root=Path.GetFullPath(root); ProcessName=processName;
        Running=delegate {var processes=Process.GetProcessesByName(ProcessName); bool result=processes.Length>0; foreach(var p in processes)p.Dispose();return result;};
    }
    public static string Hash(string path) {
        if(!File.Exists(path))return null;
        using(var stream=File.OpenRead(path))using(var sha=SHA256.Create())return BitConverter.ToString(sha.ComputeHash(stream)).Replace("-","");
    }
    public string Resolve(string relative) {
        if(String.IsNullOrWhiteSpace(relative)||Path.IsPathRooted(relative))throw new IOException("配置包含非法路径。");
        string path=Path.GetFullPath(Path.Combine(Root,relative));
        if(!path.StartsWith(Root.TrimEnd('\\')+"\\",StringComparison.OrdinalIgnoreCase))throw new IOException("配置路径超出游戏目录。");
        string parent=path;
        while(parent!=null && parent.Length>=Root.Length) {
            if((Directory.Exists(parent)||File.Exists(parent))&&(File.GetAttributes(parent)&FileAttributes.ReparsePoint)!=0)
                throw new IOException("不通过目录链接修改游戏文件。");
            parent=Path.GetDirectoryName(parent);
        }
        return path;
    }
    public ResourceProfile Profile(Feature feature) {
        string path=Resolve(".modlab\\profiles\\"+feature.Id+".json");
        if(!File.Exists(path))return null;
        var profile=Json.Deserialize<ResourceProfile>(File.ReadAllText(path));
        if(profile==null||profile.Id!=feature.Id||profile.Files==null||profile.Files.Count==0)throw new IOException("资源配置无效。");
        foreach(var file in profile.Files) {
            Resolve(file.Relative);
            if(!file.OnFile.StartsWith(".modlab\\",StringComparison.OrdinalIgnoreCase))throw new IOException("资源快照路径无效。");
            Resolve(file.OnFile);
            if(file.OffFile!=null) {if(!file.OffFile.StartsWith(".modlab\\",StringComparison.OrdinalIgnoreCase))throw new IOException("资源快照路径无效。");Resolve(file.OffFile);}
        }
        return profile;
    }
    public State Inspect(Feature feature) {
        try {
            string exe=feature.Game=="er"?"eldenring.exe":"sekiro.exe";
            if(!File.Exists(Resolve(exe)))return new State(false,false,"未找到游戏","请选择包含 "+exe+" 的目录。");
            if(feature.Binary!=null) {
                bool on=File.Exists(Resolve(feature.Binary)), off=File.Exists(Resolve(feature.Binary+Suffix));
                if(on&&off)return new State(false,false,"文件冲突","启用与停用文件同时存在，请先检查目录。");
                if(!on&&!off)return new State(false,false,"未安装","此工具配置已安装功能，不自动安装插件。");
                bool enabled=on&&(feature.Ini==null||GetPrivateProfileInt(feature.Id,"Enabled",1,Resolve(feature.Ini))!=0);
                return new State(enabled,true,enabled?"已开启":"已关闭","下次启动游戏时采用此设置。");
            }
            var profile=Profile(feature);
            if(profile==null)return new State(false,false,"未登记","资源补丁需先运行 Prepare-LocalProfiles.ps1 登记当前安装和关闭版本。");
            bool allOn=true,allOff=true;
            foreach(var file in profile.Files) {
                if(Hash(Resolve(file.OnFile))!=file.OnHash || (file.OffFile!=null && Hash(Resolve(file.OffFile))!=file.OffHash))
                    return new State(false,false,"快照损坏","资源快照校验失败，请检查 .modlab 目录。");
                string actual=Hash(Resolve(file.Relative)); allOn&=actual==file.OnHash; allOff&=actual==file.OffHash;
            }
            if(!allOn&&!allOff)return new State(false,false,"文件已变化","资源已被其他工具更改，停止覆盖。请检查并重新登记。");
            return new State(allOn,true,allOn?"已开启":"已关闭","已核验资源快照；关闭和恢复不改变存档。");
        } catch(Exception ex) {return new State(false,false,"无法读取",ex.Message);}
    }
    Change PlanFile(string path,byte[] data) {return new Change {Path=path,BeforeHash=Hash(path),After=data};}
    static byte[] ReadOrNull(string path) {return File.Exists(path)?File.ReadAllBytes(path):null;}
    byte[] VerifiedSnapshot(string relative,string expected) {
        byte[] bytes=File.ReadAllBytes(Resolve(relative));
        if(HashBytes(bytes)!=expected)throw new IOException("资源快照在准备期间发生变化。");
        return bytes;
    }
    public List<Change> Plan(Dictionary<Feature,bool> desired) {
        var changes=new List<Change>();
        foreach(var pair in desired) {
            Feature feature=pair.Key;State state=Inspect(feature);
            if(!state.Available)throw new IOException(feature.Name+"："+state.Reason);
            if(state.Enabled==pair.Value)continue;
            if(feature.Binary!=null) {
                string binary=Resolve(feature.Binary), disabled=Resolve(feature.Binary+Suffix);
                if(feature.Ini!=null && File.Exists(binary)) {
                    string ini=Resolve(feature.Ini), scratch=Path.Combine(Path.GetTempPath(),Guid.NewGuid().ToString("N")+".ini");
                    try {
                        if(File.Exists(ini))File.Copy(ini,scratch);else File.WriteAllText(scratch,"["+feature.Id+"]\r\nEnabled=1\r\n",Encoding.ASCII);
                        if(!WritePrivateProfileString(feature.Id,"Enabled",pair.Value?"1":"0",scratch))throw new IOException("无法更新 INI。");
                        changes.Add(PlanFile(ini,File.ReadAllBytes(scratch)));
                    } finally {if(File.Exists(scratch))File.Delete(scratch);}
                } else {
                    if(pair.Value) {changes.Add(PlanFile(binary,File.ReadAllBytes(disabled)));changes.Add(PlanFile(disabled,null));}
                    else {changes.Add(PlanFile(disabled,File.ReadAllBytes(binary)));changes.Add(PlanFile(binary,null));}
                    // A formerly renamed INI plugin may still have Enabled=0.
                    if(pair.Value&&feature.Ini!=null) {
                        string ini=Resolve(feature.Ini), scratch=Path.Combine(Path.GetTempPath(),Guid.NewGuid().ToString("N")+".ini");
                        try {if(File.Exists(ini))File.Copy(ini,scratch);else File.WriteAllText(scratch,"["+feature.Id+"]\r\n",Encoding.ASCII);
                            if(!WritePrivateProfileString(feature.Id,"Enabled","1",scratch))throw new IOException("无法更新 INI。");
                            changes.Add(PlanFile(ini,File.ReadAllBytes(scratch)));
                        }finally{if(File.Exists(scratch))File.Delete(scratch);}
                    }
                }
            } else {
                foreach(var file in Profile(feature).Files) {
                    var change=PlanFile(Resolve(file.Relative),pair.Value?VerifiedSnapshot(file.OnFile,file.OnHash):(file.OffFile==null?null:VerifiedSnapshot(file.OffFile,file.OffHash)));
                    if(change.BeforeHash!=(state.Enabled?file.OnHash:file.OffHash))throw new IOException("资源在准备期间发生变化。");
                    changes.Add(change);
                }
            }
        }
        if(changes.Select(c=>c.Path).Distinct(StringComparer.OrdinalIgnoreCase).Count()!=changes.Count)throw new IOException("功能配置有文件重叠，无法同时应用。");
        return changes;
    }
    static string HashBytes(byte[] data) {if(data==null)return null;using(var sha=SHA256.Create())return BitConverter.ToString(sha.ComputeHash(data)).Replace("-","");}
    static void WriteAtomic(string path,byte[] data) {
        if(data==null){if(File.Exists(path))File.Delete(path);return;}
        Directory.CreateDirectory(Path.GetDirectoryName(path));string temp=path+"."+Guid.NewGuid().ToString("N")+".tmp";
        try {File.WriteAllBytes(temp,data);if(File.Exists(path))File.Replace(temp,path,null);else File.Move(temp,path);}
        finally {if(File.Exists(temp))File.Delete(temp);}
    }
    public string Apply(Dictionary<Feature,bool> desired) {
        if(Running())throw new IOException("请正常退出游戏后再应用更改。");
        string stateDir=Resolve(".modlab");Directory.CreateDirectory(stateDir);
        using(var fileLock=new FileStream(Path.Combine(stateDir,"manager.lock"),FileMode.OpenOrCreate,FileAccess.ReadWrite,FileShare.None)) {
            var changes=Plan(desired);if(changes.Count==0)return null;
            string backup=Path.Combine(stateDir,"backups",DateTime.Now.ToString("yyyyMMdd-HHmmss")+"-"+Guid.NewGuid().ToString("N").Substring(0,8));
            Directory.CreateDirectory(backup);
            var originals=new Dictionary<string,byte[]>();var records=new List<object>();
            foreach(var change in changes) {
                if(Hash(change.Path)!=change.BeforeHash)throw new IOException("文件在准备期间发生变化。");
                byte[] bytes=ReadOrNull(change.Path);originals[change.Path]=bytes;
                string relative=change.Path.Substring(Root.TrimEnd('\\').Length+1);
                if(bytes!=null){string copy=Path.Combine(backup,relative);Directory.CreateDirectory(Path.GetDirectoryName(copy));File.WriteAllBytes(copy,bytes);}
                records.Add(new {Relative=relative,BeforeHash=change.BeforeHash,AfterHash=HashBytes(change.After)});
            }
            File.WriteAllText(Path.Combine(backup,"transaction.json"),Json.Serialize(new {Game=Root,Files=records}),Encoding.UTF8);
            var written=new List<Change>();
            try {
                foreach(var change in changes) {
                    if(Running())throw new IOException("游戏已启动，撤销本次更改。");
                    if(Hash(change.Path)!=change.BeforeHash)throw new IOException("文件已被其他程序修改。");
                    written.Add(change);WriteAtomic(change.Path,change.After);
                    if(Hash(change.Path)!=HashBytes(change.After))throw new IOException("写入后校验失败。");
                    if(AfterWrite!=null)AfterWrite(written.Count);
                }
                if(Running())throw new IOException("游戏已启动，撤销本次更改。");
                File.WriteAllText(Path.Combine(backup,"completed.txt"),"Applied "+DateTime.Now.ToString("O"));
                return backup;
            } catch(Exception original) {
                var failures=new List<string>();
                foreach(var change in written.AsEnumerable().Reverse())try {WriteAtomic(change.Path,originals[change.Path]);}catch(Exception ex){failures.Add(ex.Message);}
                if(failures.Count>0)throw new IOException("自动恢复未全部完成。备份："+backup+"\r\n"+String.Join("\r\n",failures),original);
                throw new IOException("本次更改已撤销："+original.Message+"\r\n备份："+backup,original);
            }
        }
    }
}
public sealed class Dashboard : Form {
    static readonly Color Background=Color.FromArgb(19,23,29), Surface=Color.FromArgb(28,34,42), Ink=Color.FromArgb(232,235,239), Muted=Color.FromArgb(155,166,181), Accent=Color.FromArgb(211,178,108);
    readonly SettingsStore settingsStore=new SettingsStore(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData));
    Settings settings;string game="er";Backend backend;bool loading;
    DataGridView grid;TextBox path;Label subtitle,stats,notice,detailTitle,detailText,evidence,pending;Button apply,filter;int filterIndex;TextBox search;
    Dictionary<Feature,State> states=new Dictionary<Feature,State>();Dictionary<Feature,bool> desired=new Dictionary<Feature,bool>();
    public Dashboard() {
        settings=settingsStore.Load(new Settings {EldenRing=@"D:\SteamLibrary\steamapps\common\ELDEN RING\Game",Sekiro=@"D:\SteamLibrary\steamapps\common\Sekiro"});
        Text="Game Mod Lab · 预览与配置";ClientSize=new Size(1180,880);MinimumSize=new Size(1120,860);StartPosition=FormStartPosition.CenterScreen;
        BackColor=Background;ForeColor=Ink;Font=new Font("Microsoft YaHei UI",10);AutoScaleMode=AutoScaleMode.Dpi;
        var sidebar=new Panel {Dock=DockStyle.Left,Width=190,BackColor=Surface};Controls.Add(sidebar);
        AddLabel(sidebar,"GAME MOD LAB",20,28,155,30,11,Accent);AddLabel(sidebar,"预览与配置",20,67,155,30,11,Muted);
        var er=ButtonAt(sidebar,"艾尔登法环",16,145,158,48);er.Click+=delegate{Switch("er");};
        var sekiro=ButtonAt(sidebar,"只狼",16,205,158,48);sekiro.Click+=delegate{Switch("sekiro");};
        AddLabel(sidebar,"独立配置入口\r\n\r\n游戏关闭时应用\r\n下次启动生效",20,320,155,130,10,Muted);
        var backups=ButtonAt(sidebar,"打开备份目录",16,710,158,40);backups.Anchor=AnchorStyles.Left|AnchorStyles.Bottom;
        backups.Click+=delegate{Try(delegate{string folder=backend.Resolve(".modlab\\backups");Directory.CreateDirectory(folder);Process.Start(folder);});};
        var open=ButtonAt(sidebar,"打开游戏目录",16,762,158,40);open.Anchor=AnchorStyles.Left|AnchorStyles.Bottom;open.Click+=delegate{Try(delegate{Process.Start(backend.Root);});};
        var main=new Panel {Dock=DockStyle.Fill,Padding=new Padding(26)};Controls.Add(main);main.BringToFront();
        AddLabel(main,"功能总览",26,22,550,42,24,Ink);subtitle=AddLabel(main,"",28,72,800,28,10,Muted);
        path=new TextBox {Left=28,Top=113,Width=720,Height=30,BackColor=Surface,ForeColor=Ink,BorderStyle=BorderStyle.FixedSingle,ReadOnly=true,Anchor=AnchorStyles.Top|AnchorStyles.Left|AnchorStyles.Right};main.Controls.Add(path);
        var browse=ButtonAt(main,"选择目录",760,108,95,38);browse.Anchor=AnchorStyles.Top|AnchorStyles.Right;browse.Click+=delegate{if(desired.Count>0){MessageBox.Show(this,"先应用更改，或点刷新放弃勾选。","尚有待应用更改");return;}using(var picker=new FolderBrowserDialog {Description="选择包含游戏 EXE 的目录",SelectedPath=path.Text})if(picker.ShowDialog(this)==DialogResult.OK){if(game=="er")settings.EldenRing=picker.SelectedPath;else settings.Sekiro=picker.SelectedPath;SaveSettings();RefreshData();}};
        var refresh=ButtonAt(main,"刷新",865,108,75,38);refresh.Anchor=AnchorStyles.Top|AnchorStyles.Right;refresh.Click+=delegate{desired.Clear();RefreshData();};
        stats=AddLabel(main,"",28,161,900,35,13,Accent);stats.Anchor=AnchorStyles.Top|AnchorStyles.Left|AnchorStyles.Right;
        search=new TextBox {Left=28,Top=211,Width=440,BackColor=Surface,ForeColor=Ink,BorderStyle=BorderStyle.FixedSingle};main.Controls.Add(search);search.TextChanged+=delegate{Populate();};
        filter=ButtonAt(main,"全部功能  ▾",480,205,156,34);
        var filterMenu=new ContextMenuStrip {BackColor=Surface,ForeColor=Ink};
        string[] filterNames={"全部功能","已开启","已关闭","不可配置"};
        for(int i=0;i<filterNames.Length;i++){int index=i;filterMenu.Items.Add(filterNames[i],null,delegate{filterIndex=index;filter.Text=filterNames[index]+"  ▾";Populate();});}
        filter.Click+=delegate{filterMenu.Show(filter,new Point(0,filter.Height));};FormClosed+=delegate{filterMenu.Dispose();};
        AddLabel(main,"搜索名称或功能",648,211,275,25,9,Muted);
        grid=new DataGridView {Left=28,Top=255,Width=610,Height=450,Anchor=AnchorStyles.Top|AnchorStyles.Left|AnchorStyles.Bottom|AnchorStyles.Right,BackgroundColor=Surface,BorderStyle=BorderStyle.None,AllowUserToAddRows=false,AllowUserToDeleteRows=false,AllowUserToResizeRows=false,RowHeadersVisible=false,SelectionMode=DataGridViewSelectionMode.FullRowSelect,MultiSelect=false,AutoSizeColumnsMode=DataGridViewAutoSizeColumnsMode.Fill,EnableHeadersVisualStyles=false,GridColor=Color.FromArgb(48,55,66)};
        grid.ColumnHeadersDefaultCellStyle=new DataGridViewCellStyle {BackColor=Surface,ForeColor=Muted,Font=new Font(Font.FontFamily,9),SelectionBackColor=Surface};
        grid.DefaultCellStyle=new DataGridViewCellStyle {BackColor=Surface,ForeColor=Ink,SelectionBackColor=Color.FromArgb(51,61,74),SelectionForeColor=Ink,Padding=new Padding(5)};
        grid.ColumnHeadersHeight=38;grid.RowTemplate.Height=50;
        grid.Columns.Add(new DataGridViewCheckBoxColumn {Name="enabled",HeaderText="开关",FillWeight=14});
        grid.Columns.Add(new DataGridViewTextBoxColumn {Name="name",HeaderText="功能",ReadOnly=true,FillWeight=47});
        grid.Columns.Add(new DataGridViewTextBoxColumn {Name="status",HeaderText="当前配置",ReadOnly=true,FillWeight=24});
        grid.Columns.Add(new DataGridViewTextBoxColumn {Name="change",HeaderText="更改",ReadOnly=true,FillWeight=15});main.Controls.Add(grid);
        grid.CurrentCellDirtyStateChanged+=delegate{if(grid.IsCurrentCellDirty)grid.CommitEdit(DataGridViewDataErrorContexts.Commit);};
        grid.CellValueChanged+=delegate(object sender,DataGridViewCellEventArgs e){if(loading||e.RowIndex<0||e.ColumnIndex!=0)return;var f=(Feature)grid.Rows[e.RowIndex].Tag;if(!states[f].Available)return;bool on=Convert.ToBoolean(grid.Rows[e.RowIndex].Cells[0].Value);if(on==states[f].Enabled)desired.Remove(f);else desired[f]=on;grid.Rows[e.RowIndex].Cells[3].Value=desired.ContainsKey(f)?"待应用":"";UpdatePending();};
        grid.SelectionChanged+=delegate{ShowDetail();};
        var details=new Panel {Left=656,Top=255,Width=284,Height=450,BackColor=Surface,Anchor=AnchorStyles.Top|AnchorStyles.Bottom|AnchorStyles.Right};main.Controls.Add(details);
        AddLabel(details,"功能预览",18,16,245,24,9,Accent);detailTitle=AddLabel(details,"",18,53,245,55,17,Ink);
        detailText=AddLabel(details,"",18,113,245,240,10,Ink);evidence=AddLabel(details,"",18,363,245,85,9,Muted);evidence.Anchor=AnchorStyles.Left|AnchorStyles.Bottom;
        notice=AddLabel(main,"",28,724,900,42,10,Muted);notice.Anchor=AnchorStyles.Left|AnchorStyles.Right|AnchorStyles.Bottom;
        pending=AddLabel(main,"",28,790,640,46,10,Ink);pending.Anchor=AnchorStyles.Left|AnchorStyles.Right|AnchorStyles.Bottom;
        apply=ButtonAt(main,"应用更改",760,787,180,48);apply.BackColor=Accent;apply.ForeColor=Background;apply.Anchor=AnchorStyles.Right|AnchorStyles.Bottom;apply.Click+=delegate{Try(delegate{grid.EndEdit();string backup=backend.Apply(desired);desired.Clear();RefreshData();if(backup!=null)MessageBox.Show(this,"已应用，下次启动游戏生效。\r\n备份："+backup,"配置已保存");});};
        var timer=new System.Windows.Forms.Timer {Interval=1500};timer.Tick+=delegate{UpdatePending();};timer.Start();FormClosed+=delegate{timer.Dispose();};
        FormClosing+=delegate(object sender,FormClosingEventArgs e){if(desired.Count>0&&MessageBox.Show(this,"还有未应用的开关，关闭会放弃这些勾选。继续关闭？","未应用更改",MessageBoxButtons.YesNo)==DialogResult.No)e.Cancel=true;};
        RefreshData();
    }
    Label AddLabel(Control parent,string text,int x,int y,int w,int h,int size,Color color){var label=new Label {Text=text,Left=x,Top=y,Width=w,Height=h,ForeColor=color,Font=new Font("Microsoft YaHei UI",size),BackColor=Color.Transparent};parent.Controls.Add(label);return label;}
    Button ButtonAt(Control parent,string text,int x,int y,int w,int h){var button=new Button {Text=text,Left=x,Top=y,Width=w,Height=h,FlatStyle=FlatStyle.Flat,BackColor=Surface,ForeColor=Ink,Cursor=Cursors.Hand};button.FlatAppearance.BorderColor=Color.FromArgb(65,74,87);parent.Controls.Add(button);return button;}
    void Try(Action action){try{action();}catch(Exception ex){MessageBox.Show(this,ex.Message,"未能应用",MessageBoxButtons.OK,MessageBoxIcon.Information);RefreshData(false);}}
    void SaveSettings(){settingsStore.Save(settings);}
    void Switch(string next){if(game==next)return;if(desired.Count>0){MessageBox.Show(this,"先应用更改，或点刷新放弃勾选，再切换游戏。","尚有待应用更改");return;}game=next;search.Text="";filterIndex=0;filter.Text="全部功能  ▾";RefreshData();}
    void RefreshData(){RefreshData(true);}
    void RefreshData(bool reset){if(reset)desired.Clear();backend=new Backend(game=="er"?settings.EldenRing:settings.Sekiro,game=="er"?"eldenring":"sekiro");path.Text=backend.Root;states.Clear();foreach(var f in Catalog.All.Where(f=>f.Game==game))states[f]=backend.Inspect(f);subtitle.Text=(game=="er"?"艾尔登法环":"只狼")+"  /  已有功能与当前配置  /  以实际文件为准";stats.Text=String.Format("{0} 个功能     {1} 已开启     {2} 已关闭     {3} 不可配置",states.Count,states.Values.Count(s=>s.Available&&s.Enabled),states.Values.Count(s=>s.Available&&!s.Enabled),states.Values.Count(s=>!s.Available));Populate();UpdatePending();}
    void Populate(){if(grid==null||filter==null)return;loading=true;grid.Rows.Clear();foreach(var f in Catalog.All.Where(f=>f.Game==game)){State s;if(!states.TryGetValue(f,out s))continue;string term=search.Text.Trim();if(term.Length>0&&(f.Name+f.Summary+f.Detail).IndexOf(term,StringComparison.OrdinalIgnoreCase)<0)continue;if(filterIndex==1&&(!s.Available||!s.Enabled)||filterIndex==2&&(!s.Available||s.Enabled)||filterIndex==3&&s.Available)continue;int index=grid.Rows.Add(desired.ContainsKey(f)?desired[f]:s.Enabled,f.Name,s.Label,desired.ContainsKey(f)?"待应用":"");var row=grid.Rows[index];row.Tag=f;row.Cells[0].ReadOnly=!s.Available;row.Cells[2].Style.ForeColor=!s.Available?Muted:(s.Enabled?Color.FromArgb(127,206,159):Muted);row.Cells[0].ToolTipText=s.Reason;}loading=false;ShowDetail();}
    void ShowDetail(){if(detailTitle==null)return;if(grid.SelectedRows.Count==0){detailTitle.Text="选择一个功能";detailText.Text="查看功能效果、适用条件与验证范围。";evidence.Text="";return;}var f=grid.SelectedRows[0].Tag as Feature;if(f==null)return;detailTitle.Text=f.Name;detailText.Text=f.Summary+"\r\n\r\n"+f.Detail;evidence.Text="验证记录\r\n"+f.Evidence;notice.Text=states[f].Reason;}
    void UpdatePending(){if(backend==null)return;bool running=backend.Running();apply.Enabled=desired.Count>0&&!running;pending.Text=running?"游戏正在运行 · 可预览，正常退出后再应用":desired.Count>0?desired.Count+" 个开关待应用 · 将备份文件，下次启动生效":"配置已同步 · 勾选开关后点击应用更改";}
}
public static class Program {
    [STAThread] public static int Main(string[] args) {
        if(args.Length>0&&args[0]=="--self-test")return Tests.Run(args.Length>1?args[1]:"self-test.txt");
        if(args.Length==3&&args[0]=="--installed-test")return Tests.Installed(args[1],args[2]);
        Application.EnableVisualStyles();Application.SetCompatibleTextRenderingDefault(false);
        if(args.Length==2&&args[0]=="--preview") {using(var form=new Dashboard()){form.Show();Application.DoEvents();using(var bitmap=new Bitmap(form.Width,form.Height)){form.DrawToBitmap(bitmap,new Rectangle(0,0,form.Width,form.Height));bitmap.Save(Path.GetFullPath(args[1]));}form.Close();}return 0;}
        Application.Run(new Dashboard());return 0;
    }
}
public static class Tests {
    static int count;static void Check(bool condition,string name){if(!condition)throw new Exception(name);count++;}
    // Copy only managed files to a fixture, then exercise actual local resource profiles.
    public static int Installed(string game,string report) {
        string root=Path.Combine(Path.GetTempPath(),"modlab-installed-test-"+Guid.NewGuid().ToString("N"));Directory.CreateDirectory(root);
        try {
            var source=new Backend(game,"eldenring");var mirror=new Backend(root,"eldenring");mirror.Running=delegate{return false;};
            File.WriteAllText(Path.Combine(root,"eldenring.exe"),"fixture");
            var originals=new Dictionary<string,string>();var wanted=new Dictionary<Feature,bool>();
            Action<string> copy=delegate(string relative){string from=source.Resolve(relative),to=mirror.Resolve(relative);if(File.Exists(from)){Directory.CreateDirectory(Path.GetDirectoryName(to));File.Copy(from,to);}};
            foreach(var feature in Catalog.All.Where(f=>f.Game=="er")) {
                State state=source.Inspect(feature);Check(state.Available,"local feature ready: "+feature.Id);wanted[feature]=state.Enabled;
                if(feature.Binary!=null){copy(feature.Binary);copy(feature.Binary+Backend.Suffix);if(feature.Ini!=null)copy(feature.Ini);}
                else {var profile=source.Profile(feature);copy(".modlab\\profiles\\"+feature.Id+".json");foreach(var file in profile.Files){copy(file.Relative);copy(file.OnFile);if(file.OffFile!=null)copy(file.OffFile);}}
            }
            foreach(var file in Directory.GetFiles(root,"*",SearchOption.AllDirectories))originals[file.Substring(root.Length+1)]=Backend.Hash(file);
            mirror.Apply(wanted.ToDictionary(p=>p.Key,p=>!p.Value));foreach(var pair in wanted)Check(mirror.Inspect(pair.Key).Enabled!=pair.Value,"local switch flipped: "+pair.Key.Id);
            mirror.Apply(wanted);foreach(var pair in wanted)Check(mirror.Inspect(pair.Key).Enabled==pair.Value,"local switch restored: "+pair.Key.Id);
            foreach(var pair in originals)Check(Backend.Hash(mirror.Resolve(pair.Key))==pair.Value,"byte exact restoration: "+pair.Key);
            foreach(var feature in wanted.Keys)Check(source.Inspect(feature).Enabled==wanted[feature],"live game untouched: "+feature.Id);
            File.WriteAllText(report,"PASS: "+count+" checks; all local ER features toggled and restored in isolated copied fixture; live game untouched.");return 0;
        }catch(Exception ex){File.WriteAllText(report,"FAIL: "+ex);return 1;}
        finally{Directory.Delete(root,true);}
    }
    public static int Run(string report) {
        string root=Path.Combine(Path.GetTempPath(),"modlab-test-"+Guid.NewGuid().ToString("N"));Directory.CreateDirectory(root);
        try {
            string configRoot=Path.Combine(root,"config");var store=new SettingsStore(configRoot);
            var defaults=new Settings {EldenRing="default-er",Sekiro="default-sekiro"};
            Check(store.Load(defaults).EldenRing=="default-er","settings defaults");
            string legacy=Path.Combine(configRoot,"FromSoftwareModLab","settings.json"),current=Path.Combine(configRoot,"GameModLab","settings.json");
            Directory.CreateDirectory(Path.GetDirectoryName(legacy));File.WriteAllText(legacy,"{\"EldenRing\":\"old-er\",\"Sekiro\":\"old-sekiro\"}");
            Check(store.Load(defaults).EldenRing=="old-er" && !File.Exists(current),"legacy settings read without migration write");
            store.Save(new Settings {EldenRing="new-er",Sekiro="new-sekiro"});
            Check(store.Load(defaults).EldenRing=="new-er" && File.ReadAllText(legacy).Contains("old-er"),"new settings take precedence and preserve legacy");
            File.WriteAllText(current,"{broken");Check(store.Load(defaults).Sekiro=="old-sekiro","invalid new settings fall back to legacy");
            File.WriteAllText(current,"{\"EldenRing\":\"partial-er\"}");var partial=store.Load(defaults);
            Check(partial.EldenRing=="partial-er" && partial.Sekiro=="default-sekiro","partial settings use defaults");
            File.WriteAllText(Path.Combine(root,"eldenring.exe"),"fixture");Directory.CreateDirectory(Path.Combine(root,"mods"));File.WriteAllText(Path.Combine(root,"mods","CrimsonPool.dll"),"binary");
            File.WriteAllText(Path.Combine(root,"CrimsonPool.ini"),";keep\r\n[CrimsonPool]\r\nEnabled=1\r\nOther=42\r\n[Separate]\r\nValue=8\r\n");
            var backend=new Backend(root,"eldenring");backend.Running=delegate{return false;};var crimson=Catalog.All.First(f=>f.Id=="CrimsonPool");
            Check(backend.Inspect(crimson).Enabled,"reads INI");string backup=backend.Apply(new Dictionary<Feature,bool>{{crimson,false}});
            Check(!backend.Inspect(crimson).Enabled,"disables INI");Check(File.ReadAllText(Path.Combine(root,"CrimsonPool.ini")).Contains("Other=42")&&File.ReadAllText(Path.Combine(root,"CrimsonPool.ini")).Contains("Value=8"),"preserves unrelated settings");Check(File.Exists(Path.Combine(backup,"CrimsonPool.ini")),"backs up before editing");backend.Apply(new Dictionary<Feature,bool>{{crimson,true}});Check(backend.Inspect(crimson).Enabled,"reenables INI");
            var rune=Catalog.All.First(f=>f.Id=="GreatRuneAlways");File.WriteAllText(Path.Combine(root,"mods","GreatRuneAlways.dll"),"rune");backend.Apply(new Dictionary<Feature,bool>{{rune,false}});Check(!backend.Inspect(rune).Enabled,"DLL disabled");backend.Apply(new Dictionary<Feature,bool>{{rune,true}});Check(File.ReadAllText(Path.Combine(root,"mods","GreatRuneAlways.dll"))=="rune","DLL round trip");
            backend.Running=delegate{return true;};bool blocked=false;try{backend.Apply(new Dictionary<Feature,bool>{{rune,false}});}catch(IOException){blocked=true;}Check(blocked&&backend.Inspect(rune).Enabled,"running game blocks write");backend.Running=delegate{return false;};
            byte[] before=File.ReadAllBytes(Path.Combine(root,"CrimsonPool.ini"));backend.AfterWrite=delegate(int n){throw new IOException("injected failure");};try{backend.Apply(new Dictionary<Feature,bool>{{crimson,false},{rune,false}});}catch(IOException){}Check(before.SequenceEqual(File.ReadAllBytes(Path.Combine(root,"CrimsonPool.ini")))&&backend.Inspect(rune).Enabled,"failed batch rolls back");backend.AfterWrite=null;
            backend.Running=delegate{return false;};blocked=false;try{backend.Resolve("..\\outside");}catch(IOException){blocked=true;}Check(blocked,"path traversal rejected");
            string dir=Path.Combine(root,".modlab","profiles");Directory.CreateDirectory(dir);string on=Path.Combine(root,".modlab","jump-on");File.WriteAllText(on,"jump");var jump=Catalog.All.First(f=>f.Id=="player-air-jump");string target=backend.Resolve("mod\\action\\script\\c0000.hks");Directory.CreateDirectory(Path.GetDirectoryName(target));File.Copy(on,target);
            var profile=new ResourceProfile {Id=jump.Id,Files=new List<ResourceFile>{new ResourceFile {Relative="mod\\action\\script\\c0000.hks",OnFile=".modlab\\jump-on",OnHash=Backend.Hash(on)}}};File.WriteAllText(Path.Combine(dir,jump.Id+".json"),new JavaScriptSerializer().Serialize(profile));
            Check(backend.Inspect(jump).Enabled,"resource state derived from hashes");backend.Apply(new Dictionary<Feature,bool>{{jump,false}});Check(!File.Exists(target)&&backend.Inspect(jump).Available&&!backend.Inspect(jump).Enabled,"resource disables to original game");backend.Apply(new Dictionary<Feature,bool>{{jump,true}});Check(Backend.Hash(target)==Backend.Hash(on),"resource restored exactly");File.WriteAllText(target,"external edit");Check(!backend.Inspect(jump).Available,"external resource edits protected");
            File.WriteAllText(Path.Combine(root,"mods","GreatRuneAlways.dll"+Backend.Suffix),"conflict");Check(!backend.Inspect(rune).Available,"binary conflict protected");
            File.WriteAllText(report,"PASS: "+count+" checks\r\nINI preservation, DLL/resource round trips, game lock, rollback, path safety and external edits.");return 0;
        }catch(Exception ex){File.WriteAllText(report,"FAIL: "+ex);return 1;}
        finally{Directory.Delete(root,true);}
    }
}
}
