# AgroLog 农艺与园艺记录系统

基于 **Dart / Flutter / SQLite** 构建的跨平台（PC & Android）农业与园艺记录系统，采用 **Joplin 式 WebDAV 双向同步模式**，PC 端内置 WebDAV 服务端。

## 核心功能
1. **大量元素肥料管理**：支持名称、品牌、剂型、N-P₂O₅-K₂O 含量、液体比重、参考 EC/pH、单价与备注。
2. **中微量元素肥料管理**：内置 Ca, Mg, S, Si, Fe, Mn, Zn, Cu, B, Mo, Cl, Ni, Co, Se 全部常用元素，点选即可填写百分比含量。
3. **生长调节剂 & 农药管理**：支持默认倍率或 ppm 用法、安全间隔期 (PHI)、使用间隔期及抗性组别 (IRAC/FRAC/HRAC)，自动计算安全采收日期。
4. **植物管理与一键打卡**：支持盆栽/花坛/温室/果园/大田等多场景，为每种植物定制打卡方案并一键记录施肥/用药，同时支持手动补录与采收记录。
5. **精确养分统计与可视化图表**：内置 `fl_chart` 柱状图与饼图，精确计算肥料总量、N、P₂O₅、K₂O、纯磷 (P)、纯钾 (K) 及各中微量元素用量；默认选中最近一次施肥的作物，日期范围默认今年第一天至今天并自动记忆用户修改。
6. **非阻塞 WebP 图像日志**：支持当日或补录日期，后台 Isolate 自动按用户配置的分辨率与质量压缩为 WebP；支持多维度标签筛选（如跨年份查询「落叶」）。
7. **PC 内置 WebDAV 服务与双向同步**：采用 Joplin 同款 `/locks`、`/items/<uuid>.json`、`/resources/<uuid>.webp` 与软删除 tombstone 机制。

## GitHub Actions 自动编译
解压后直接上传至 GitHub 仓库根目录，`.github/workflows/build.yml` 将自动运行 `flutter analyze`、`flutter test` 并编译生成 Android APK、Windows、Linux 与 macOS 产物。
