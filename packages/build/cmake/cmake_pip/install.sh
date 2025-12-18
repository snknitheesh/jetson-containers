#!/usr/bin/env bash
set -ex

# Get the system Python binary and site-packages location
PY_BIN=$(which python3)
PY_VERSION_MAJOR_MINOR=$(python3 -c 'import sys; print(f"{sys.version_info.major}.{sys.version_info.minor}")')
SITE_PACKAGES="/usr/local/lib/python${PY_VERSION_MAJOR_MINOR}/site-packages"

# Install cmake system-wide
uv pip install --python "${PY_BIN}" --target "${SITE_PACKAGES}" --force-reinstall "cmake${1:-<4}"

# Find the cmake executable (it's installed in the bin subdirectory of site-packages)
CMAKE_BIN="${SITE_PACKAGES}/bin/cmake"
if [ ! -f "${CMAKE_BIN}" ]; then
  # Try alternative location
  CMAKE_BIN=$(find "${SITE_PACKAGES}" -name "cmake" -type f -executable | head -n 1)
fi

if [ -f "${CMAKE_BIN}" ]; then
  # Create symlink to /usr/bin/cmake for system-wide access
  ln -sf "${CMAKE_BIN}" /usr/bin/cmake
  # Also ensure the bin directory is in PATH for future sessions
  echo "export PATH=\"${SITE_PACKAGES}/bin:\$PATH\"" >> /etc/bash.bashrc
  # Add to current PATH for immediate use
  export PATH="${SITE_PACKAGES}/bin:$PATH"
else
  echo "Error: cmake executable not found after installation"
  exit 1
fi

cmake --version
which cmake

update-alternatives --force --install /usr/bin/cmake cmake "$(which cmake)" 100

ls -ll /usr/bin/cmake*

# Held packages were changed and -y was used without --allow-change-held-packages
#apt-get update
#apt-mark hold cmake
#apt-get clean
#rm -rf /var/lib/apt/lists/*
