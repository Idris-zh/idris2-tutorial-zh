# 中文翻译更新与构建

## 工作方式

- 根目录跟随上游 `idris-community/idris2-tutorial`，不要手动修改根目录的英文内容。
- `translation/` 是完全由 `po4a/po4a-update.sh` 生成的本地构建目录，已加入 `.gitignore`，不会提交到 Git；其中的 Markdown、书籍配置和复制的 Idris 源文件都不要手动编辑。
- 仓库中只提交 `po4a/po/*.po` 中的译文、PO/POT 文件，以及 `po4a/po4a.cfg`、更新脚本和 CI 配置。
- `po4a-update.sh` 会自动扫描 `src/**/*.md` 并生成 `po4a` 的文件列表。同一章的拆分文件共享章节 PO 文件（例如 `src/Tutorial/DataTypes/**.md` 使用 `DataTypes.md.zh_Hans.po`）。
- POT/PO 中的 `POT-Creation-Date` 会统一设为最近一次上游源文件提交时间，避免仅时间戳变化产生无意义 diff。

## 更新翻译

```sh
cd po4a
make update
make check
```

`make update` 会重新生成 `translation/` 目录，并根据上游英文源文件更新 POT/PO。新出现或改写的条目会标记为 fuzzy 或未翻译，此时 `make check` 会失败；完成对应 PO 的翻译并移除 `fuzzy` 标记后再次运行即可。

`make check` 会执行：

- `msgfmt -c` 校验所有 PO 文件，并检查是否存在 fuzzy/未翻译条目
- 检查翻译文档中的本地 Markdown 链接（忽略上游源文件本身就失效的链接）
- 检查 `translation/src/SUMMARY.md` 的链接目标与上游 `SUMMARY.md` 一致
- 检查代码块数量与源文件一致

## 本地构建中文书

中文书的依赖与上游一致：需要 `pack`、`katla`、`raku`、`mdbook` 和 `mdbook-alerts`，可以直接使用上游镜像 `ghcr.io/idris-community/idris2-tutorial:latest`。

```sh
cd translation
pack build
./scripts/build-book
```

构建结果位于 `translation/book/`。

## CI 与发布

- 手动触发 `基于 po4a 更新翻译` 工作流：运行 `make update` 和 `make check`，通过后直接提交并 push 到 `main`。
- `构建并发布中文书` 工作流在 push/PR/翻译更新后运行：
  - 重新生成并校验翻译，确认 PO/POT 与生成输出同步
  - 使用上游镜像构建 `translation/` 并运行 `scripts/build-book`
  - `main` 分支上的构建自动部署到 GitHub Pages

因此需要在 GitHub 仓库设置中把 Pages 来源设为 **GitHub Actions**。

## 同步上游

本仓库使用 rebase 方式保持线性历史：

```sh
git fetch upstream main
git rebase upstream/main
```

解决冲突时根目录英文文件以 `upstream/main` 为准，保留 fork 特有的翻译和 CI 文件。rebase 完成后运行：

```sh
cd po4a && make update
cd po4a && make check
```

然后检查新增或改写的 fuzzy/未翻译条目，并将更新后的 PO/POT 翻译 amend 进对应提交。不要提交 `translation/` 目录。
