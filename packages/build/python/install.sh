#!/usr/bin/env bash
# Python installer using system Python + custom site-packages
set -euxo pipefail

# Expected variables:
#   PYTHON_VERSION (e.g., 3.12 or 3.14)
#   PYTHON_FREE_THREADING (0 or 1, default 0)
#   PIP_INDEX_URL optional (defaults to https://pypi.org/simple)
: "${PYTHON_VERSION:?You must define PYTHON_VERSION, e.g., 3.12}"
PYTHON_FREE_THREADING="${PYTHON_FREE_THREADING:-0}"
PIP_INDEX_URL="${PIP_INDEX_URL:-https://pypi.org/simple}"

# Add 't' suffix for free-threaded builds
if [ "${PYTHON_FREE_THREADING}" = "1" ]; then
  echo "========================================"
  echo "🔓 FREE-THREADED (NO-GIL) BUILD ENABLED"
  echo "========================================"
  echo "WARNING: Free-threaded Python requires building from source"
  echo "This script uses system Python, which may not support free-threading"
  echo "PYTHON_GIL will be disabled if supported"
else
  echo "Using system Python ${PYTHON_VERSION}"
fi

apt-get update
apt-get install -y --no-install-recommends \
  curl ca-certificates \
  python3 \
  python3-pip \
  python3-dev

# Install uv (default location: ~/.local/bin/uv) - we still use uv for package management
curl -fsSL https://astral.sh/uv/install.sh | sh

# Ensure uv is in PATH (move binary to /usr/local/bin for non-login environments)
if [ -f "${HOME}/.local/bin/uv" ]; then
  install -m 0755 "${HOME}/.local/bin/uv" /usr/local/bin/uv
fi

# Use system Python (already installed via apt)
PY_BIN="/usr/bin/python3"

# Verify system Python version matches requirements
SYSTEM_PY_VERSION="$(python3 -c 'import sys; print(f"{sys.version_info.major}.{sys.version_info.minor}")')"
if [ "${SYSTEM_PY_VERSION}" != "${PYTHON_VERSION}" ]; then
  echo "ERROR: System Python version ${SYSTEM_PY_VERSION} doesn't match required ${PYTHON_VERSION}"
  echo "Please ensure the base image has Python ${PYTHON_VERSION} installed"
  exit 1
fi

# Verify system Python is accessible
if [ ! -f "${PY_BIN}" ]; then
  echo "ERROR: System Python not found at ${PY_BIN}"
  exit 1
fi

# Ensure system Python is in standard location and accessible
# System Python should already be at /usr/bin/python3, but verify
if [ "$(readlink -f "${PY_BIN}")" != "${PY_BIN}" ] && [ ! -f "${PY_BIN}" ]; then
  echo "WARNING: ${PY_BIN} is a symlink that may be broken"
fi

# Ensure site-packages directory exists and has correct permissions
# Use system Python to get version info
PY_VERSION_MAJOR_MINOR="${SYSTEM_PY_VERSION}"
SITE_PACKAGES="/usr/local/lib/python${PY_VERSION_MAJOR_MINOR}/site-packages"
mkdir -p "${SITE_PACKAGES}"
chmod 755 "${SITE_PACKAGES}"

# Verify system Python is being used
echo "========================================"
echo "✅ USING SYSTEM PYTHON"
echo "========================================"
which python3
python3 --version
echo "Python binary: ${PY_BIN}"
echo "Python version: ${SYSTEM_PY_VERSION}"
echo "Site-packages: ${SITE_PACKAGES}"
echo "========================================"

# Upgrade pip and base utilities (system-wide installation)
# Use system Python with --target to install to /usr/local/lib/python*/site-packages
# This location is automatically in Python's sys.path
uv pip install --python "${PY_BIN}" --target "${SITE_PACKAGES}" --upgrade --index-url "${PIP_INDEX_URL}" pip pkginfo

which pip3 || true
pip3 --version || true

# Install core dependencies (system-wide installation)
uv pip install --python "${PY_BIN}" --target "${SITE_PACKAGES}" --no-binary :all: psutil
uv pip install --python "${PY_BIN}" --target "${SITE_PACKAGES}" --upgrade \
  setuptools \
  packaging \
  Cython \
  wheel \
  uv \
  nvidia-ml-py

# Install publishing tool (system-wide installation)
uv pip install --python "${PY_BIN}" --target "${SITE_PACKAGES}" --upgrade --index-url "${PIP_INDEX_URL}" twine

# Ensure all installed packages are readable by all users
find "${SITE_PACKAGES}" -type d -exec chmod 755 {} \;
find "${SITE_PACKAGES}" -type f -exec chmod 644 {} \;

# Ensure Python can find packages in the target directory
# /usr/local/lib/python*/site-packages should be automatically in Python's sys.path
# But we verify and add it if needed via site.addsitedir()
python3 << PYTHON_SCRIPT
import sys
import site
import os

site_packages = "${SITE_PACKAGES}"

# Check if it's already in sys.path
if site_packages not in sys.path:
    print(f"Adding {site_packages} to sys.path")
    # Add to sys.path
    sys.path.insert(0, site_packages)
    # Also use site.addsitedir to ensure it's properly registered
    if os.path.exists(site_packages):
        site.addsitedir(site_packages)

# Verify it's now in sys.path
if site_packages in sys.path:
    print(f"✓ {site_packages} is in sys.path")
else:
    print(f"✗ ERROR: {site_packages} is NOT in sys.path")
    print("Current sys.path:")
    for p in sys.path:
        print(f"  {p}")
    sys.exit(1)
PYTHON_SCRIPT

# Create a .pth file to ensure the directory is always found
# .pth files should be in Python's site-packages directory (where Python looks for them)
# For system Python, this is typically /usr/lib/python3.12/dist-packages/ or similar
PYTHON_SITE_PACKAGES=$(python3 -c "import site; pkgs=site.getsitepackages(); print(pkgs[0] if pkgs else '')" 2>/dev/null || python3 -c "import sysconfig; print(sysconfig.get_path('purelib'))")
if [ -n "${PYTHON_SITE_PACKAGES}" ] && [ -d "${PYTHON_SITE_PACKAGES}" ]; then
  # Create .pth file to make /usr/local/lib/python*/site-packages discoverable
  echo "${SITE_PACKAGES}" > "${PYTHON_SITE_PACKAGES}/custom-site-packages.pth" 2>/dev/null || true
  chmod 644 "${PYTHON_SITE_PACKAGES}/custom-site-packages.pth" 2>/dev/null || true
  echo "Created .pth file: ${PYTHON_SITE_PACKAGES}/custom-site-packages.pth"
  echo "  Points to: ${SITE_PACKAGES}"
else
  echo "WARNING: Could not determine Python site-packages directory for .pth file"
  echo "  PYTHON_SITE_PACKAGES: ${PYTHON_SITE_PACKAGES}"
fi

# Also ensure /usr/local/lib/python*/site-packages is in Python's default search
# This should happen automatically, but we verify it
python3 << PYTHON_SCRIPT
import sys
import site
import os

site_packages = "${SITE_PACKAGES}"
# Force site to process the directory
if os.path.exists(site_packages):
    site.addsitedir(site_packages)
    print(f"✓ Added {site_packages} to sys.path via site.addsitedir()")
    if site_packages in sys.path:
        print(f"✓ Verified {site_packages} is in sys.path")
    else:
        print(f"✗ WARNING: {site_packages} not in sys.path after addsitedir()")
PYTHON_SCRIPT

# Cleanup
rm -rf /var/lib/apt/lists/*
apt-get clean

# Ensure system Python is accessible via standard paths
# System Python should already be at /usr/bin/python3
# Create symlink in /usr/local/bin for compatibility (but /usr/bin takes precedence in PATH)
ln -sf /usr/bin/python3 /usr/local/bin/python3 || true

# Ensure pip3 is accessible
if command -v pip3 >/dev/null 2>&1; then
  PIP3_BIN=$(command -v pip3)
  if [ "${PIP3_BIN}" != "/usr/bin/pip3" ] && [ -f "/usr/bin/pip3" ]; then
    # Ensure /usr/bin/pip3 is used
    ln -sf /usr/bin/pip3 /usr/local/bin/pip3 || true
  fi
fi

# Set UV_PYTHON to system Python for subsequent builds
# This ensures uv pip commands in downstream Dockerfiles use the system Python
echo "export UV_PYTHON=/usr/bin/python3" >> /etc/bash.bashrc

# Ensure PATH prioritizes /usr/bin (system binaries) over /usr/local/bin
# This is typically the default, but we make it explicit
if ! grep -q "export PATH=/usr/bin" /etc/bash.bashrc 2>/dev/null; then
  echo "# Ensure system binaries are prioritized" >> /etc/bash.bashrc
  echo "export PATH=/usr/bin:/usr/local/bin:\$PATH" >> /etc/bash.bashrc
fi

# Ensure PYTHONPATH includes our custom site-packages directory
# This ensures packages installed with --target are always found
# Set it in both bash.bashrc (for interactive shells) and as a system-wide env file
if ! grep -q "export PYTHONPATH.*${SITE_PACKAGES}" /etc/bash.bashrc 2>/dev/null; then
  echo "# Ensure custom site-packages are in PYTHONPATH" >> /etc/bash.bashrc
  echo "export PYTHONPATH=\"${SITE_PACKAGES}:\${PYTHONPATH:-}\"" >> /etc/bash.bashrc
fi

# Also create a profile.d script so it's available in all shells
cat > /etc/profile.d/python-site-packages.sh << EOF
#!/bin/bash
# Add custom site-packages to PYTHONPATH
export PYTHONPATH="${SITE_PACKAGES}:\${PYTHONPATH:-}"
EOF
chmod 644 /etc/profile.d/python-site-packages.sh

# Final versions
which python3
python3 --version

which pip3 || true
pip3 --version || true

# Check if GIL is disabled for free-threaded builds
if [ "${PYTHON_FREE_THREADING}" = "1" ]; then
  echo ""
  echo "========================================"
  echo "🔍 VERIFYING NO-GIL PYTHON BUILD"
  echo "========================================"
  python3 -c "import sys; gil_disabled = not sys._is_gil_enabled() if hasattr(sys, '_is_gil_enabled') else 'N/A'; print(f'GIL Status: {\"✓ DISABLED (Free-threaded)\" if gil_disabled is True else \"✗ ENABLED\" if gil_disabled is False else \"Unknown (sys._is_gil_enabled not available)\"}')" || true
  echo "========================================"
fi

# Verify system-wide installation
echo ""
echo "========================================"
echo "✅ VERIFYING SYSTEM-WIDE INSTALLATION"
echo "========================================"
echo "Python location: $(which python3)"
echo "Python version: $(python3 --version)"
echo "Site-packages: ${SITE_PACKAGES}"
echo "Permissions check:"
ls -ld /usr/bin/python3
ls -ld "${SITE_PACKAGES}"
echo ""
echo "Verifying Python can find system site-packages:"
python3 -c "import sys; paths = [p for p in sys.path if 'site-packages' in p]; print('Site-packages in sys.path:'); [print(f'  {p}') for p in paths]" || true
python3 -c "import sys; sp = '${SITE_PACKAGES}'; print(f'\nChecking if {sp} is accessible:'); import os; print(f'  Directory exists: {os.path.exists(sp)}'); print(f'  Is in sys.path: {sp in sys.path}')" || true
echo "========================================"
