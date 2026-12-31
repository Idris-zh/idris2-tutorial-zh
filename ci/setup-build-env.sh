#!/usr/bin/env bash
set -euo pipefail

export PATH="$HOME/.local/bin:$HOME/.raku/bin:$PATH"

sudo apt-get update
sudo apt-get install -y --no-install-recommends \
	build-essential \
	chezscheme \
	curl \
	gettext \
	git \
	libgmp-dev \
	libssl-dev \
	pkg-config \
	python3 \
	rakudo \
	rustc \
	cargo

if ! command -v mdbook >/dev/null 2>&1 ||
	! command -v mdbook-alerts >/dev/null 2>&1; then
	cargo install --root "$HOME/.local" mdbook@0.4.52 mdbook-alerts@0.8.0
fi

if ! raku -e 'use File::Temp; use Shell::Command; use paths;' \
	>/dev/null 2>&1; then
	rm -rf /tmp/zef-src
	git clone --depth=1 https://github.com/ugexe/zef.git /tmp/zef-src
	(
		cd /tmp/zef-src
		raku -I. bin/zef install .
	)
	export PATH="$HOME/.raku/bin:$PATH"
	zef update
	zef install --force-install File::Temp Shell::Command paths
fi

if [ ! -x "$HOME/.local/bin/pack" ]; then
	curl -fsSL \
		https://raw.githubusercontent.com/stefan-hoeck/idris2-pack/main/install.bash \
		-o /tmp/install-pack.bash
	# shellcheck disable=SC2016
	sed -i '/"\$BIN_DIR\/pack" info/d' /tmp/install-pack.bash
	echo scheme | bash /tmp/install-pack.bash
fi

python3 ci/prepare-pack-cache.py

if [ ! -x "$HOME/.local/bin/katla" ]; then
	pack install-app katla
fi
