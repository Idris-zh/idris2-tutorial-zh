#!/usr/bin/env sh

set -eu

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
PO4A_DIR="${ROOT_DIR}/po4a"
TRANSLATION_DIR="${ROOT_DIR}/translation"
GENERATED_CONFIG="${PO4A_DIR}/.po4a.generated.cfg"

cleanup() {
	rm -f "${GENERATED_CONFIG}"
}
trap cleanup EXIT INT TERM

cd "${ROOT_DIR}"

# 使用最近一次上游源文件提交的时间作为 POT 时间戳，保证重复运行结果稳定
SOURCE_DATE_EPOCH="$(git log -1 --format=%ct -- README.md src 2>/dev/null || true)"

# translation/ 完全由本脚本生成，先清理再重建，避免残留已删除或改名的文件
rm -rf "${TRANSLATION_DIR}"
mkdir -p "${TRANSLATION_DIR}/scripts"

# 同步与翻译无关的项目文件
cp pack.toml tutorial.ipkg CONTRIBUTING.md LICENSE "${TRANSLATION_DIR}/"
cp scripts/build-book "${TRANSLATION_DIR}/scripts/"

# 从上游 book.toml 生成中文书籍配置，保持其余构建选项同步
sed \
	-e 's/^language = "en"/language = "zh-Hans"/' \
	-e 's/^title = "Idris 2 Tutorial"/title = "Idris 2 教程"/' \
	-e 's#^git-repository-url = .*#git-repository-url = "https://github.com/Idris-zh/idris2-tutorial-zh/tree/main/translation"#' \
	book.toml >"${TRANSLATION_DIR}/book.toml"

# 复制不需要翻译的 Idris 源文件
find src -type f ! -name '*.md' -print | while IFS= read -r file; do
	mkdir -p "${TRANSLATION_DIR}/$(dirname "${file}")"
	cp "${file}" "${TRANSLATION_DIR}/${file}"
done

# 复制所有 Markdown 源文件作为 po4a 的初始目标文件，
# 随后由 po4a 使用 PO 文件中的译文覆盖生成最终翻译。
cp README.md "${TRANSLATION_DIR}/README.md"
find src -type f -name '*.md' -print | while IFS= read -r file; do
	mkdir -p "${TRANSLATION_DIR}/$(dirname "${file}")"
	cp "${file}" "${TRANSLATION_DIR}/${file}"
done

# 根据源文件自动生成 po4a 配置中的 [type: md] 条目。
# 同一章的拆分文件共享一个 PO 文件（例如 Tutorial/DataTypes/**.md
# 都使用 DataTypes.md），从而复用原有章节译文并避免同名文件冲突。
cp "${PO4A_DIR}/po4a.cfg" "${GENERATED_CONFIG}"

add_mapping() {
	master="$1"
	rel="${master#../}"
	case "${rel}" in
	src/Tutorial/*)
		rest="${rel#src/Tutorial/}"
		chapter="${rest%%/*}"
		case "${chapter}" in
		*.md) pot="${chapter}" ;;
		*) pot="${chapter}.md" ;;
		esac
		;;
	*)
		pot="$(basename "${rel}")"
		;;
	esac
	printf "[type: md] ../%s \$lang:../translation/%s pot=%s\\n" \
		"${rel}" "${rel}" "${pot}" >>"${GENERATED_CONFIG}"
}

printf "[type: md] ../README.md \$lang:../translation/README.md pot=README.md\\n" >>"${GENERATED_CONFIG}"
find src -type f -name '*.md' -print | LC_ALL=C sort | while IFS= read -r file; do
	add_mapping "${file}"
done

cd "${PO4A_DIR}"
po4a -v "${GENERATED_CONFIG}"

if [ -n "${SOURCE_DATE_EPOCH}" ]; then
	DATE_STR="$(date -u -d "@${SOURCE_DATE_EPOCH}" '+%Y-%m-%d %H:%M+0000')"
else
	DATE_STR="$(date -u '+%Y-%m-%d %H:%M+0000')"
fi

# 统一 POT/PO 的生成时间，避免仅时间戳变化导致无意义 diff
sed -i -E 's/(POT-Creation-Date: )[^\\"]*/\1'"${DATE_STR}"'/g' po/*.po po/*.pot
