# 商店购买一折

念珠和甲壳购买价格降为原价的 10%，向上取整，收费商品最低 1；免费商品保持免费。例如 100 -> 10，25 -> 3，5 -> 1。

修改 ShopItem.Cost 返回值，原生商品显示、余额判断和 SetPurchased 扣款统一使用该价格；动态 OverrideCostDelegate 及 CostReference 的最终价格也适用。覆盖当前程序集三种 ISimpleShopItem.GetCost 实现，包括简易商店、旅团及旅行菜单，列表、确认页和实际扣款一致。不修改原价格字段，不会因多次打开商店而重复打折，也不写入存档价格。

材料交换所需的物品数量和升级前置条件沿用原逻辑；本插件调整货币价格，不调整任务交付、制作修理消耗或散布在场景 FSM 中的收费设施。

构建：`dotnet build silksong/shop-discount/ShopDiscount.csproj -c Release`。
安装：`silksong/shop-discount/Install.ps1`；新安装可在游戏运行时放置 DLL，正常重启才加载。配置 BepInEx/config/modlab.silksong.shopdiscount.cfg 的 Enabled。

编译无警告错误，Verify.ps1 核对普通商店购买、显示及三个简易商店接口通过。2026-10-06 已安装并在用户退出后重启；日志确认 Shop Discount 0.1.0 与其他九个插件正常加载，未发现新异常。实际购买扣款仍待游戏内验证。
