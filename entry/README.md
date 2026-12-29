# entry

[English](./README_en.md)

## 概述
BangumiArk 的主 HarmonyOS `entry` HAP 模块（`top.myon.BangumiArk`），面向手机、平板与二合一（`2in1`）设备交付完整应用。其 `entry/oh-package.json5` 中的 `"version"` 字段由根目录 `hvigorfile.ts` 在 Hvigor 评估阶段根据 `AppScope/app.json5` 自动同步。

## 子目录与边界
- [src](./src/README.md) - 模块源码容器，包含生产代码与资源的 `main` 目录以及 Hypium 本地单元测试 `test` 目录。
