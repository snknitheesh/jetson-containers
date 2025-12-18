#!/usr/bin/env bash
printf "Installing pybind11[global]\n"
set -ex
apt-get update

# Install pybind11 from both apt and pip, but keep the
# one from pip as it is newer and have apt seem installed
apt-get install -y --no-install-recommends pybind11-dev
rm -rf /var/lib/apt/lists/*
apt-get clean

PYBIND_PKG_CONFIG="/usr/share/pkgconfig/pybind11.pc"
PYBIND_SHARE_CMAKE="/usr/lib/cmake/pybind11"
PYBIND_INCLUDE_DIR="/usr/include/pybind11"

# rm $PYBIND_PKG_CONFIG
rm $PYBIND_SHARE_CMAKE/*.cmake
rm -rf $PYBIND_INCLUDE_DIR

# Get the system Python binary and site-packages location
PY_BIN=$(which python3)
PY_VERSION_MAJOR_MINOR=$(python3 -c 'import sys; print(f"{sys.version_info.major}.{sys.version_info.minor}")')
SITE_PACKAGES="/usr/local/lib/python${PY_VERSION_MAJOR_MINOR}/site-packages"

# Install pybind11 system-wide
uv pip install --python "${PY_BIN}" --target "${SITE_PACKAGES}" --upgrade pybind11[global]

PYTHON_ROOT="$(uv pip show pybind11 | grep Location: | cut -d' ' -f2)"
PYBIND_ROOT="$PYTHON_ROOT/pybind11"

cp $PYBIND_ROOT/share/pkgconfig/pybind11.pc $PYBIND_PKG_CONFIG
cp $PYBIND_ROOT/share/cmake/pybind11/* $PYBIND_SHARE_CMAKE/
cp -r $PYBIND_ROOT/include/pybind11 $PYBIND_INCLUDE_DIR
