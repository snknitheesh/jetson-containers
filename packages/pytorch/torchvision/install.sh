#!/usr/bin/env bash
set -ex

# Get the system Python binary and site-packages location
PY_BIN=$(which python3)
PY_VERSION_MAJOR_MINOR=$(python3 -c 'import sys; print(f"{sys.version_info.major}.{sys.version_info.minor}")')
SITE_PACKAGES="/usr/local/lib/python${PY_VERSION_MAJOR_MINOR}/site-packages"

if [ "$FORCE_BUILD" == "on" ]; then
	echo "Forcing build of torchvision ${TORCHVISION_VERSION}"
	exit 1
fi

uv pip install --python "${PY_BIN}" --target "${SITE_PACKAGES}" torchvision~=${TORCHVISION_VERSION} || \
uv pip install --python "${PY_BIN}" --target "${SITE_PACKAGES}" --prerelease=allow "torchvision>=${TORCHVISION_VERSION}.dev,<=${TORCHVISION_VERSION}"

if [ "$(lsb_release -rs)" = "20.04" ]; then
    # https://github.com/conda/conda/issues/13619
    uv pip install --python "${PY_BIN}" --target "${SITE_PACKAGES}" pyopenssl==24.0.0
fi
